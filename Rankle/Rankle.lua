-- Rankle - Rankle.lua
-- Warns when you cast a lower rank of a spell than the one you know.
--
-- The classic vanilla trap: you train Rank 5, your action bar still holds
-- Rank 4, and nothing tells you. Rankle watches your successful casts and
-- compares each one against the highest rank in your spellbook. It also
-- checks your action bars whenever you learn a new rank.
--
-- Dormant if this client has no spell ranks at all. Forever is a
-- Cataclysm-era hybrid, so the spellbook scan decides that rather than an
-- assumption here.

local ADDON_NAME, R = ...
_G.Rankle = R

R.VERSION = "0.7.3"
R.ADDON_NAME = ADDON_NAME

local DEFAULTS = {
	enabled = true,       -- warn on downranked casts
	sound = false,        -- quest-failed sound with each warning
	quietLogin = false,   -- no chat line at login
	checkBars = true,     -- at login, look for old ranks on your bars
	autoFix = true,       -- after learning a rank, put it on your bars and in macros
	introSeen = false,    -- the one-time notice about auto-replacing has been shown
	announceFix = true,   -- say in chat when a spell is auto-replaced
	trainAllButton = true, -- show the Train all panel beside class trainers
	throttle = 20,        -- seconds before the same spell can warn again
	tooltipLine = true,   -- add rank and training info to spell tooltips
	cityReminder = true,  -- mention waiting ranks when you reach an inn or city
	profCap = true,       -- say when a profession needs its next tier
	trainConfirm = false, -- Train all asks for a second click
	reserve = 0,          -- gold Train all always leaves you with

	-- Training planner
	planAlerts = true,    -- on level-up, say what's newly trainable
	planShowTrained = false,
	planShowTalents = false,
	planShowHidden = false,
	planHidden = {},      -- spells you never want recommended, by lowercase name

	-- Spells you downrank on purpose, keyed by lowercase name.
	--   true            -> every rank of the spell
	--   { [3] = true }  -> only those ranks
	ignore = {},
}
R.DEFAULTS = DEFAULTS

local COLOR = {
	brand = "|cffd9a441Rank|r|cfff2e6c8le|r",
	gold  = "|cffffd200",
	bad   = "|cffff8080",
	good  = "|cff9fd45a",
	cmd   = "|cfff2e6c8",
	dim   = "|cff9a8f80",
}
R.COLOR = COLOR

-------------------------------------------------
-- Utilities
-------------------------------------------------

function R:Print(msg)
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage(COLOR.brand .. ": " .. tostring(msg))
	end
end

local function copyDefaults(dst, src)
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then dst[k] = {} end
			copyDefaults(dst[k], v)
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
	return dst
end

-- A value on this client can be "secret": Blizzard's UI can show it, but any
-- comparison or string operation on it from addon code throws. That happens
-- during encounters even with InCombatLockdown() false, so test the value
-- itself. Returns the value, or nil if it can't be used.
local function readable(v)
	local t = type(v)                  -- type() is permitted on secrets
	if t == "nil" then return nil end

	if type(_G.issecretvalue) == "function" then
		local ok, secret = pcall(_G.issecretvalue, v)
		if ok then return (not secret) and v or nil end
	end

	local ok = true
	if t == "number" then
		ok = pcall(function() return v < 0 end)
	elseif t == "string" then
		ok = pcall(function() return v .. "" end)
	end
	return ok and v or nil
end

local function rankText(spellID)
	if not spellID then return nil end
	if C_Spell and C_Spell.GetSpellSubtext then
		local ok, sub = pcall(C_Spell.GetSpellSubtext, spellID)
		if ok and sub and sub ~= "" then return sub end
	end
	if type(_G.GetSpellSubtext) == "function" then
		local ok, sub = pcall(_G.GetSpellSubtext, spellID)
		if ok and sub and sub ~= "" then return sub end
	end
	return nil
end

local function rankNumber(text)
	if type(text) ~= "string" then return nil end
	return tonumber(text:match("(%d+)"))
end
R.RankNumber = function(_, text) return rankNumber(text) end

local function spellName(spellID)
	if C_Spell and C_Spell.GetSpellInfo then
		local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
		if ok and info and info.name then return info.name end
	end
	if type(_G.GetSpellInfo) == "function" then
		local ok, name = pcall(_G.GetSpellInfo, spellID)
		if ok and name then return name end
	end
	return nil
end
R.Readable = function(_, v) return readable(v) end
R.SpellName = function(_, id) return readable(spellName(id)) end

function R:SpellIcon(spellID)
	if not spellID then return nil end
	if C_Spell and C_Spell.GetSpellInfo then
		local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
		if ok and info and info.iconID then return info.iconID end
	end
	if type(_G.GetSpellTexture) == "function" then
		local ok, tex = pcall(_G.GetSpellTexture, spellID)
		if ok and tex then return tex end
	end
	return nil
end

-- Anything showing Rankle state (the menu) registers here to be told when
-- that state changes.
local listeners = {}
function R:OnChange(fn) table.insert(listeners, fn) end
function R:Changed()
	for _, fn in ipairs(listeners) do pcall(fn) end
end


-------------------------------------------------
-- Spellbook
-------------------------------------------------
-- One entry per spell name, holding the highest rank you actually know.
-- The spellbook also carries greyed-out future spells, passives and
-- off-spec lines, so each row has to prove it's learned first.

local function playerRanges()
	local ranges = {}
	if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines
		and C_SpellBook.GetSpellBookSkillLineInfo then
		local okN, n = pcall(C_SpellBook.GetNumSpellBookSkillLines)
		if okN and type(n) == "number" and n > 0 then
			for line = 1, n do
				local ok, info = pcall(C_SpellBook.GetSpellBookSkillLineInfo, line)
				if ok and info and info.numSpellBookItems and info.itemIndexOffset
					and (not info.offSpecID or info.offSpecID == 0) then
					table.insert(ranges, {
						from = info.itemIndexOffset + 1,
						to = info.itemIndexOffset + info.numSpellBookItems,
					})
				end
			end
		end
	end
	return ranges
end

-- allowPassive: the downrank check ignores passives (you never cast them),
-- but the training planner needs to know you've learned them.
local function isKnown(index, bank, item, allowPassive)
	if Enum and Enum.SpellBookItemType and item.itemType ~= nil
		and item.itemType ~= Enum.SpellBookItemType.Spell then
		return false
	end
	if item.isOffSpec then return false end
	if item.isPassive and not allowPassive then return false end

	if C_SpellBook and C_SpellBook.IsSpellBookItemKnown then
		local ok, known = pcall(C_SpellBook.IsSpellBookItemKnown, index, bank)
		if ok and known ~= nil then return known and true or false end
	end

	local id = item.spellID or item.actionID
	if id and C_Spell then
		for _, fn in ipairs({ C_Spell.IsSpellKnownOrOverridesKnown, C_Spell.IsSpellKnown }) do
			if type(fn) == "function" then
				local ok, known = pcall(fn, id)
				if ok and known ~= nil then return known and true or false end
			end
		end
	end
	return true
end

R.upgraded = {}   -- spells that gained a rank since the last rescan()
R.awaiting = {}   -- spell IDs whose text the client is still loading

function R:ScanSpellbook()
	-- byName: castable spells, for the downrank check.
	-- learned: everything learned, passives included, for the planner.
	local byName, learned, hasRanks = {}, {}, false
	-- ids[name][rank] = spell ID for every rank the spellbook shows, learned
	-- or not (Forever lists future spells greyed out). Used for tooltips.
	local ids = {}
	local function remember(name, id, rank)
		if type(name) ~= "string" or not id then return end
		local key = name:lower()
		ids[key] = ids[key] or {}
		ids[key][rankNumber(rank) or 1] = id
	end

	-- The rank as the spellbook shows it, or as the spell itself reports it.
	-- The client can still be loading a spell's text, so ask for it: the
	-- book is read again when it arrives.
	local function bookRank(item, id)
		local sub = item.subName
		if type(sub) == "string" and sub ~= "" then return sub end
		sub = rankText(id)
		if not sub and id and C_Spell and C_Spell.IsSpellDataCached and C_Spell.RequestLoadSpellData then
			local ok, cached = pcall(C_Spell.IsSpellDataCached, id)
			if ok and cached == false then
				R.awaiting[id] = true
				pcall(C_Spell.RequestLoadSpellData, id)
			end
		end
		return sub
	end

	-- A book with ranks can list a spell once per rank. Keep the highest;
	-- with no legible rank, later in the book is the best guess.
	local function addTo(target, name, id, slot, rank)
		if type(name) ~= "string" or name == "" or not id then return end
		local entry = { name = name, id = id, rank = rank or rankText(id), slot = slot or 0 }
		if rankNumber(entry.rank) then hasRanks = true end

		local key = name:lower()
		local prev = target[key]
		if prev then
			local a, b = rankNumber(entry.rank) or 0, rankNumber(prev.rank) or 0
			if a > b or (a == b and entry.slot > prev.slot) then
				target[key] = entry
			end
		else
			target[key] = entry
		end
	end
	local function add(name, id, slot, rank)
		addTo(byName, name, id, slot, rank)
		addTo(learned, name, id, slot, rank)
	end

	if C_SpellBook and C_SpellBook.GetSpellBookItemInfo and Enum and Enum.SpellBookSpellBank then
		local bank = Enum.SpellBookSpellBank.Player
		local ranges = playerRanges()
		if #ranges == 0 then
			ranges = { { from = 1, to = 500, stopOnGap = true } }
		end
		for _, range in ipairs(ranges) do
			local misses = 0
			for i = range.from, range.to do
				local ok, item = pcall(C_SpellBook.GetSpellBookItemInfo, i, bank)
				if ok and item and item.name then
					misses = 0
					local id = item.spellID or item.actionID
					local rank = bookRank(item, id)
					remember(item.name, id, rank)
					if isKnown(i, bank, item) then
						add(item.name, id, i, rank)
					elseif item.isPassive and isKnown(i, bank, item, true) then
						addTo(learned, item.name, id, i, rank)
					end
				else
					misses = misses + 1
					if range.stopOnGap and misses >= 8 then break end
				end
			end
		end
	end

	-- Legacy fallback, in case this build still exposes it.
	if next(byName) == nil and type(_G.GetSpellBookItemName) == "function" then
		for i = 1, 500 do
			local ok, name, _, id = pcall(_G.GetSpellBookItemName, i, "spell")
			if not ok or not name then break end
			local known = true
			if id and type(_G.IsSpellKnown) == "function" then
				local okK, k = pcall(_G.IsSpellKnown, id)
				if okK and k ~= nil then known = k and true or false end
			end
			if known then add(name, id, i) end
		end
	end

	-- Note every spell that just went up a rank. This happens here, not in
	-- the caller, because several things rescan the book and whichever gets
	-- there first would otherwise swallow the upgrade before auto-replace
	-- saw it.
	for key, e in pairs(byName) do
		local was = R.book and R.book[key] and rankNumber(R.book[key].rank)
		local now = rankNumber(e.rank)
		if was and now and now > was then R.upgraded[key] = true end
	end

	R.book = byName
	R.learned = learned
	R.spellIDs = ids
	R.hasRanks = hasRanks
	R.bookDirty = false
	return byName
end


function R:KnownRank(name)
	local e = R.book and R.book[(name or ""):lower()]
	return e and rankNumber(e.rank) or nil, e
end

-------------------------------------------------
-- Ignore list
-------------------------------------------------

local function titleCase(s)
	return (s:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end))
end

function R:DisplayName(key)
	local e = R.book and R.book[key]
	return e and e.name or titleCase(key)
end

function R:IsIgnored(name, castNum)
	local e = R.db.ignore[(name or ""):lower()]
	if e == true then return true end
	if type(e) == "table" and castNum and e[castNum] then return true end
	return false
end

-- rank nil means every rank. Returns a short description of what changed.
function R:AddIgnore(name, rank)
	name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if name == "" then return nil, "Type a spell name first." end
	local key = name:lower()
	local ig = R.db.ignore

	if not rank then
		ig[key] = true
	elseif ig[key] == true then
		return nil, ("Every rank of %s is already ignored."):format(R:DisplayName(key))
	else
		if type(ig[key]) ~= "table" then ig[key] = {} end
		ig[key][rank] = true
	end
	R:Changed()

	local label = rank and ("%s Rank %d"):format(R:DisplayName(key), rank)
		or ("%s (all ranks)"):format(R:DisplayName(key))
	if not (R.book and R.book[key]) then
		return label, "Not in your spellbook -- check the spelling. Added anyway."
	end
	return label
end

function R:RemoveIgnore(key, rank)
	local ig = R.db.ignore
	if rank and type(ig[key]) == "table" then
		ig[key][rank] = nil
		if next(ig[key]) == nil then ig[key] = nil end
	else
		ig[key] = nil
	end
	R:Changed()
end

-- One row per ignored rank, or one row for an all-ranks entry.
function R:IgnoreRows()
	local rows = {}
	for key, v in pairs(R.db.ignore) do
		if v == true then
			table.insert(rows, { key = key, name = R:DisplayName(key) })
		elseif type(v) == "table" then
			for rank in pairs(v) do
				if type(rank) == "number" then
					table.insert(rows, { key = key, name = R:DisplayName(key), rank = rank })
				end
			end
		end
	end
	table.sort(rows, function(a, b)
		if a.key ~= b.key then return a.key < b.key end
		return (a.rank or 0) < (b.rank or 0)
	end)
	return rows
end

-------------------------------------------------
-- Downrank detection
-------------------------------------------------

local lastWarned = {}
R.recent = {}
local RECENT_MAX = 12

-- True only when we're reasonably sure this was a downrank, not merely a
-- spell ID that differs from the spellbook entry for some other reason.
local function isDownrank(castID, castRank, known)
	if not known or not known.id or known.id == castID then return false end

	-- Only a real rank number on both sides counts. A spell with no ranks
	-- can still be cast under a different ID from its spellbook entry
	-- (Comprehend Scroll does this), and that is not a downrank -- nor a
	-- reason for auto-replace or /rankle fix to touch a bar slot.
	local castNum, knownNum = rankNumber(castRank), rankNumber(known.rank)
	if castNum and knownNum then return castNum < knownNum end
	return false
end

R.IsDownrank = function(id, known) return isDownrank(id, readable(rankText(id)), known) end

-- Plays on the Master channel so it isn't lost when Sound Effects are
-- turned down. Tries the raid-warning horn, then the quest-failed buzz,
-- by name and by raw ID in case this client's SOUNDKIT table differs.
local SOUND_IDS = { 8959, 847 }   -- RAID_WARNING, IG_QUEST_FAILED
local function playAlert()
	local tries = {}
	if SOUNDKIT then
		if SOUNDKIT.RAID_WARNING then table.insert(tries, SOUNDKIT.RAID_WARNING) end
		if SOUNDKIT.IG_QUEST_FAILED then table.insert(tries, SOUNDKIT.IG_QUEST_FAILED) end
	end
	for _, id in ipairs(SOUND_IDS) do table.insert(tries, id) end

	if type(_G.PlaySound) ~= "function" then return false, "PlaySound is missing on this client" end
	local lastErr = "client declined to play it"
	for _, id in ipairs(tries) do
		local ok, willPlay = pcall(_G.PlaySound, id, "Master")
		if ok and willPlay ~= false then return true, "sound " .. id end
		if not ok then lastErr = tostring(willPlay) end
	end
	return false, lastErr
end
R.PlayAlert = function() return playAlert() end

-- The first failure is reported once rather than on every cast.
local reported = {}
local function alert()
	if R.db.sound then
		local ok, how = playAlert()
		if not ok and not reported.sound then
			reported.sound = true
			R:Print("|cffff6060warning sound failed|r: " .. how)
		end
	end
end
R.Alert = function() alert() end

local function remember(name, castRank, known, spellID)
	local castNum = rankNumber(castRank)
	local head = R.recent[1]
	if head and head.key == name:lower() and head.castNum == castNum then
		head.count = head.count + 1
		head.at = date and date("%H:%M") or ""
	else
		table.insert(R.recent, 1, {
			key = name:lower(), name = name, spellID = spellID,
			castRank = castRank, castNum = castNum, knownRank = known.rank,
			count = 1, at = date and date("%H:%M") or "",
		})
		while #R.recent > RECENT_MAX do table.remove(R.recent) end
	end
	R:Changed()
end

-- Clickable words in Rankle's chat lines.
local links = {}
function R:ChatLink(label, onClick)
	if type(_G.hooksecurefunc) ~= "function" then return "" end
	table.insert(links, onClick)
	return ("|cff7fb8e8|Haddon:Rankle:%d|h[%s]|h|r"):format(#links, label)
end
if type(_G.hooksecurefunc) == "function" and type(_G.SetItemRef) == "function" then
	pcall(_G.hooksecurefunc, "SetItemRef", function(link)
		local n = type(link) == "string" and tonumber(link:match("^addon:Rankle:(%d+)"))
		if n and links[n] and R.db then links[n]() end
	end)
end

-- On the warning itself: one click and that rank never warns again.
function R:IgnoreLink(name, rank)
	return R:ChatLink("ignore this rank", function()
		local label = R:AddIgnore(name, rank)
		if label then R:Print(("ignoring %s%s|r. Undo it under |cfff2e6c8/rankle bars|r."):format(COLOR.gold, label)) end
	end)
end

local function warn(name, castRank, known, spellID)
	remember(name, castRank, known, spellID)

	local now = GetTime()
	local throttle = tonumber(R.db.throttle) or 20
	if lastWarned[name] and (now - lastWarned[name]) < throttle then return end
	lastWarned[name] = now

	R:Print(("%sdownranked|r %s -- cast %s%s|r, %s%s available|r  %s"):format(
		COLOR.gold, name,
		COLOR.bad, castRank or "a lower rank",
		COLOR.good, known.rank or "A higher rank",
		R:IgnoreLink(name, rankNumber(castRank))))

	alert()
end

local function onCast(unit, _, spellID)
	if unit ~= "player" then return end
	if not R.active or not R.db.enabled then return end

	-- Rescan lazily after the book changed, but never mid-combat.
	if R.bookDirty and not InCombatLockdown() then R:ScanSpellbook() end
	if not R.hasRanks then return end

	spellID = readable(spellID)
	if not spellID then return end

	local name = readable(spellName(spellID))
	if not name then return end

	local known = R.book and R.book[name:lower()]
	if not known then return end

	local castRank = readable(rankText(spellID))
	if R:IsIgnored(name, rankNumber(castRank)) then return end
	if isDownrank(spellID, castRank, known) then
		warn(name, castRank, known, spellID)
	end
end

-------------------------------------------------
-- Action bar check
-------------------------------------------------
-- Catches the stale rank before you cast it. Reads only; never touches
-- your bars, so nothing here is protected.

local MAX_ACTION_SLOT = 180

local function actionSpellID(slot)
	if type(_G.GetActionInfo) ~= "function" then return nil end
	local ok, kind, id = pcall(_G.GetActionInfo, slot)
	if not ok then return nil end
	kind, id = readable(kind), readable(id)
	if not kind or not id then return nil end
	if kind == "spell" then return id end
	if kind == "macro" and type(_G.GetMacroSpell) == "function" then
		local okM, sid = pcall(_G.GetMacroSpell, id)
		if okM then return readable(sid), true end
	end
	return nil
end

R.ActionSpellID = function(_, slot) return actionSpellID(slot) end

-- Slots as Blizzard's Edit Mode names them. Slot numbers don't follow bar
-- numbers: "Action Bar 2" is slots 61-72, for instance.
local BARS = { [0] = "Action Bar 1", "Action Bar 1, page 2", "Action Bar 4", "Action Bar 5",
	"Action Bar 3", "Action Bar 2", "stance bar 1", "stance bar 2", "stance bar 3", "stance bar 4",
	[12] = "Action Bar 6", [13] = "Action Bar 7", [14] = "Action Bar 8" }
function R:SlotLabel(slot)
	local bar = math.floor((slot - 1) / 12)
	return ("%s, button %d"):format(BARS[bar] or ("bar " .. (bar + 1)), (slot - 1) % 12 + 1)
end

-- Names (lowercase) of every spell on your bars, macros included.
function R:SpellsOnBars()
	local set = {}
	for slot = 1, MAX_ACTION_SLOT do
		local id = actionSpellID(slot)
		local name = id and readable(spellName(id))
		if name then set[name:lower()] = true end
	end
	return set
end

-- onlyKeys: optional set of lowercase names to restrict the check to.
-- quiet: don't announce a change (the Bars tab scans while drawing itself).
function R:ScanBars(onlyKeys, quiet)
	local found = {}
	if not R.hasRanks or not R.book then return found end
	for slot = 1, MAX_ACTION_SLOT do
		local id, viaMacro = actionSpellID(slot)
		if id then
			local name = readable(spellName(id))
			local key = name and name:lower()
			if key and (not onlyKeys or onlyKeys[key]) then
				local known = R.book[key]
				local rank = readable(rankText(id))
				if known and isDownrank(id, rank, known)
					and not R:IsIgnored(name, rankNumber(rank)) then
					table.insert(found, {
						slot = slot, id = id, name = name, rank = rank,
						knownRank = known.rank, macro = viaMacro,
					})
				end
			end
		end
	end
	if not quiet then R:Changed() end
	return found
end

function R:ReportBars(found, heading)
	if #found == 0 then
		R:Print(COLOR.good .. "your action bars are up to date.|r")
		return
	end
	R:Print(heading or ("%s%d|r old rank%s on your action bars:"):format(
		COLOR.gold, #found, #found == 1 and "" or "s"))
	for _, f in ipairs(found) do
		R:Print(("  %s %s%s|r on %s%s -- %s%s available|r"):format(
			f.name, COLOR.bad, f.rank or "lower rank", R:SlotLabel(f.slot),
			f.macro and " (macro)" or "", COLOR.good, f.knownRank or "Higher rank"))
	end
	R:Print(("%s/rankle fix|r puts your highest ranks in their place."):format(COLOR.cmd))
end

-------------------------------------------------
-- Fixing old ranks
-------------------------------------------------
-- Swaps each old rank on your bars for the one you know, in the same slot,
-- and rewrites "(Rank N)" in macros. Out of combat only; each change is
-- checked afterwards, and if the client refuses one Rankle stops rather
-- than trying the rest.

local function cursorHoldsSpell()
	if type(_G.GetCursorInfo) ~= "function" then return true end   -- can't tell; assume ok
	local ok, kind = pcall(_G.GetCursorInfo)
	return ok and kind == "spell"
end

local function clearCursor()
	if type(_G.ClearCursor) == "function" then pcall(_G.ClearCursor) end
end

-- Puts the given known spell (highest rank) on the cursor.
local function pickUp(known)
	local tries = {}
	if known.slot and C_SpellBook and C_SpellBook.PickupSpellBookItem and Enum and Enum.SpellBookSpellBank then
		table.insert(tries, function() C_SpellBook.PickupSpellBookItem(known.slot, Enum.SpellBookSpellBank.Player) end)
	end
	if C_Spell and C_Spell.PickupSpell then
		table.insert(tries, function() C_Spell.PickupSpell(known.id) end)
	end
	if type(_G.PickupSpell) == "function" then
		table.insert(tries, function() _G.PickupSpell(known.id) end)
	end
	for _, try in ipairs(tries) do
		clearCursor()
		if pcall(try) and cursorHoldsSpell() then return true end
	end
	clearCursor()
	return false
end

local function escapePattern(s)
	return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

-- Macros holding an explicit old rank. Returns a list of
-- { index, name, body, newBody, changes = { "Frostbolt 3 -> 4", ... } }.
-- onlyKeys: optional set of lowercase spell names to limit the check to.
function R:ScanMacros(onlyKeys)
	local out = {}
	if not R.book or type(_G.GetNumMacros) ~= "function" or type(_G.GetMacroInfo) ~= "function" then
		return out
	end
	local okN, general, perChar = pcall(_G.GetNumMacros)
	if not okN then return out end
	local indices = {}
	for i = 1, (tonumber(general) or 0) do table.insert(indices, i) end
	local charStart = (tonumber(_G.MAX_ACCOUNT_MACROS) or 120) + 1
	for i = charStart, charStart + (tonumber(perChar) or 0) - 1 do table.insert(indices, i) end

	for _, index in ipairs(indices) do
		local ok, name, _, body = pcall(_G.GetMacroInfo, index)
		body = ok and readable(body)
		if type(body) == "string" and body:find("%(") then
			local changes, items, newBody = {}, {}, body
			for key, known in pairs(R.book) do
				local have = rankNumber(known.rank)
				if have and (not onlyKeys or onlyKeys[key]) then
					-- "Frostbolt(Rank 3)", or "Frostblitz(Rang 3)": whatever word
					-- this client uses, taken from the rank you know.
					local word = known.rank:gsub("%d+", ""):gsub("%s+", ""):lower()
					local pat = "(" .. escapePattern(known.name) .. ")(%s*%()([^()]*)(%))"
					newBody = newBody:gsub(pat, function(spell, open, inner, close)
						local n = rankNumber(inner)
						if n and n < have and inner:gsub("%d+", ""):gsub("%s+", ""):lower() == word
							and not R:IsIgnored(spell, n) then
							table.insert(changes, ("%s %d -> %d"):format(spell, n, have))
							table.insert(items, { name = spell, from = n, to = have })
							return spell .. open .. inner:gsub("%d+", tostring(have), 1) .. close
						end
					end)
				end
			end
			if #changes > 0 then
				table.insert(out, { index = index, name = name, body = body, newBody = newBody, changes = changes, items = items })
			end
		end
	end
	return out
end

-- Returns a result table: barsFixed, barsFailed, macrosFixed, macrosFailed,
-- blocked (string or nil).
-- onlyKeys: optional set of lowercase spell names to limit the fix to.
function R:FixOldRanks(onlyKeys)
	local res = { barsFixed = 0, barsFailed = 0, macrosFixed = 0, macrosFailed = 0, lines = {}, changes = {} }
	if InCombatLockdown() then res.blocked = "you're in combat"; return res end
	if R.bookDirty then R:ScanSpellbook() end

	-- Bars: only plain spells; macros are handled by rewriting their text.
	for _, f in ipairs(R:ScanBars(onlyKeys)) do
		if not f.macro and not res.blocked then
			local known = R.book[f.name:lower()]
			local ok = false
			if known and pickUp(known) then
				pcall(_G.PlaceAction, f.slot)
				clearCursor()   -- drops the old rank that PlaceAction handed back
				ok = (actionSpellID(f.slot) == known.id)
			end
			if ok then
				res.barsFixed = res.barsFixed + 1
				table.insert(res.lines, ("%s %s -> %s on %s"):format(f.name, f.rank or "?", known.rank or "?", R:SlotLabel(f.slot)))
				table.insert(res.changes, { name = f.name, from = rankNumber(f.rank), to = rankNumber(known.rank), where = "bar" })
			else
				res.barsFailed = res.barsFailed + 1
				if res.barsFixed == 0 then res.blocked = "the client wouldn't let Rankle change your action bars" end
			end
		end
	end
	clearCursor()

	-- Macros
	if type(_G.EditMacro) == "function" then
		for _, m in ipairs(R:ScanMacros(onlyKeys)) do
			local ok = pcall(_G.EditMacro, m.index, nil, nil, m.newBody)
			if not ok then ok = pcall(_G.EditMacro, m.index, m.name, nil, m.newBody) end
			local okR, _, _, after = pcall(_G.GetMacroInfo, m.index)
			if ok and okR and after == m.newBody then
				res.macrosFixed = res.macrosFixed + 1
				table.insert(res.lines, ("macro %s: %s"):format(m.name or m.index, table.concat(m.changes, ", ")))
				for _, it in ipairs(m.items or {}) do
					table.insert(res.changes, { name = it.name, from = it.from, to = it.to, where = "macro", macro = m.index })
				end
			else
				res.macrosFailed = res.macrosFailed + 1
			end
		end
	end

	R:Changed()
	return res
end

-- One line per spell: "replaced Frostbolt Rank 3 with Rank 4 (2 bar slots, 1 macro)".
function R:SummarizeChanges(changes)
	local by, order = {}, {}
	for _, c in ipairs(changes or {}) do
		local e = by[c.name]
		if not e then
			e = { name = c.name, from = {}, to = c.to, bars = 0, macros = {}, macroCount = 0 }
			by[c.name] = e
			table.insert(order, e)
		end
		if c.from then e.from[c.from] = true end
		if c.to and (not e.to or c.to > e.to) then e.to = c.to end
		if c.where == "bar" then
			e.bars = e.bars + 1
		elseif not e.macros[c.macro or 0] then
			e.macros[c.macro or 0] = true
			e.macroCount = e.macroCount + 1
		end
	end

	local lines = {}
	for _, e in ipairs(order) do
		local froms = {}
		for r in pairs(e.from) do table.insert(froms, r) end
		table.sort(froms)
		local fromText
		if #froms == 0 then
			fromText = "the old rank"
		elseif #froms == 1 then
			fromText = "Rank " .. froms[1]
		else
			local last = table.remove(froms)
			fromText = "Ranks " .. table.concat(froms, ", ") .. " and " .. last
		end
		local where = {}
		if e.bars > 0 then table.insert(where, ("%d bar slot%s"):format(e.bars, e.bars == 1 and "" or "s")) end
		if e.macroCount > 0 then table.insert(where, ("%d macro%s"):format(e.macroCount, e.macroCount == 1 and "" or "s")) end
		table.insert(lines, ("%sreplaced|r %s %s%s|r with %sRank %s|r  %s(%s)|r"):format(
			COLOR.good, e.name, COLOR.bad, fromText, COLOR.good, tostring(e.to or "?"),
			COLOR.dim, table.concat(where, ", ")))
	end
	return lines
end

function R:ReportFix(res)
	if res.blocked == "you're in combat" then
		R:Print("can't change your bars in combat -- try again after.")
		return
	end
	local fixed = res.barsFixed + res.macrosFixed
	if fixed == 0 and res.barsFailed == 0 and res.macrosFailed == 0 then
		R:Print(COLOR.good .. "nothing to fix -- your bars and macros use your highest ranks.|r")
		return
	end
	if fixed > 0 then
		R:Print(("%supdated %d|r: %d on your bars, %d macro%s."):format(COLOR.good, fixed,
			res.barsFixed, res.macrosFixed, res.macrosFixed == 1 and "" or "s"))
		for _, line in ipairs(res.lines) do R:Print("  " .. line) end
	end
	if res.barsFailed + res.macrosFailed > 0 then
		R:Print(("|cffff6060couldn't update %d|r%s. Drag the new rank from your spellbook instead."):format(
			res.barsFailed + res.macrosFailed, res.blocked and (" -- " .. res.blocked) or ""))
	end
end

-------------------------------------------------
-- Settings export
-------------------------------------------------
-- /rankle export hands you a ready-made Settings.lua. Only needed if your
-- client forgets addon settings, which the September beta did.

function R:ExportSettings()
	local db = R.db
	local out = {
		"-- Rankle - Settings.lua",
		"-- Generated by /rankle export. Paste over the whole file, then",
		"-- restart the client.",
		"",
		"RankleSettings = {",
		"",
	}
	local function line(k, comment)
		local v = db[k]
		if type(v) == "string" then v = ("%q"):format(v) else v = tostring(v) end
		table.insert(out, ("\t%s = %s,%s"):format(k, v, comment and ("  -- " .. comment) or ""))
	end
	line("enabled", "warn on downranked casts")
	line("sound", "play a sound with each warning")
	line("quietLogin", "no chat message at login")
	line("checkBars", "check bars for old ranks at login")
	line("autoFix", "auto-replace spells when you learn a rank")
	line("announceFix", "say in chat when a spell is replaced")
	line("trainAllButton", "show Train all beside class trainers")
	line("throttle", "seconds between repeat warnings")
	line("tooltipLine", "rank and training info in spell tooltips")
	line("cityReminder", "mention waiting ranks at inns and cities")
	line("profCap", "say when a profession needs its next tier")
	line("trainConfirm", "Train all asks for a second click")
	line("reserve", "gold Train all always leaves you with")
	line("planAlerts", "say what to train when you level")
	line("planShowTrained", "planner: list ranks you already have")
	line("planShowTalents", "planner: list talent ranks you don't have")
	line("planShowHidden", "planner: list spells you've hidden")
	line("introSeen", "the first-run notice has been dismissed")
	table.insert(out, "")
	table.insert(out, "\t-- true = every rank; { [3] = true } = only those ranks")
	table.insert(out, "\tignore = {")

	local keys = {}
	for k in pairs(db.ignore) do table.insert(keys, k) end
	table.sort(keys)
	for _, k in ipairs(keys) do
		local v = db.ignore[k]
		if v == true then
			table.insert(out, ("\t\t[%q] = true,"):format(k))
		elseif type(v) == "table" then
			local ranks = {}
			for r in pairs(v) do if type(r) == "number" then table.insert(ranks, r) end end
			table.sort(ranks)
			local parts = {}
			for _, r in ipairs(ranks) do table.insert(parts, ("[%d] = true"):format(r)) end
			table.insert(out, ("\t\t[%q] = { %s },"):format(k, table.concat(parts, ", ")))
		end
	end
	table.insert(out, "\t},")
	table.insert(out, "")
	table.insert(out, "\t-- spells hidden from the training planner")
	table.insert(out, "\tplanHidden = {")
	local hidden = {}
	for k, v in pairs(db.planHidden or {}) do if v then table.insert(hidden, k) end end
	table.sort(hidden)
	for _, k in ipairs(hidden) do table.insert(out, ("\t\t[%q] = true,"):format(k)) end
	table.insert(out, "\t},")
	table.insert(out, "}")
	return table.concat(out, "\n")
end

-------------------------------------------------
-- Events
-------------------------------------------------
-- This client refuses some registrations outright, so each one is guarded;
-- a refusal costs that feature, not the whole addon.

local frame = CreateFrame("Frame", "RankleEventFrame")
local handlers = {}

local function on(event, fn)
	handlers[event] = fn
	local ok = pcall(frame.RegisterEvent, frame, event)
	if not ok then
		R.refused = R.refused or {}
		table.insert(R.refused, event)
	end
end

frame:SetScript("OnEvent", function(_, event, ...)
	local fn = handlers[event]
	if not fn then return end
	local ok, err = pcall(fn, ...)
	if not ok and not R.errorShown then
		R.errorShown = true
		R:Print("|cffff6060error|r in " .. event .. ": " .. tostring(err))
	end
end)

local function after(seconds, fn)
	if C_Timer and C_Timer.After then C_Timer.After(seconds, fn) else fn() end
end

on("ADDON_LOADED", function(loaded)
	if loaded ~= ADDON_NAME then return end
	if type(_G.RankleDB) ~= "table" then _G.RankleDB = {} end
	R.db = _G.RankleDB
	-- Precedence: SavedVariables, then Settings.lua, then defaults.
	if type(_G.RankleSettings) == "table" then copyDefaults(R.db, _G.RankleSettings) end
	copyDefaults(R.db, DEFAULTS)
	-- Counts up only if the client really loads what it saved last time.
	R.db.logins = (tonumber(R.db.logins) or 0) + 1
end)

on("PLAYER_LOGIN", function()
	R.active = true
	R:ScanSpellbook()
	if not R.db.quietLogin then
		if R.hasRanks then
			R:Print(("v%s watching for downranks. %s/rankle|r shows what you can train."):format(R.VERSION, COLOR.cmd))
		else
			R:Print("no spell ranks in your spellbook yet -- will check again when it changes.")
		end
	end

	-- Bars finish loading a moment after login.
	if R.db.checkBars then
		after(4, function()
			if InCombatLockdown() then return end
			local found = R:ScanBars()
			if #found > 0 then R:ReportBars(found) end
		end)
	end
end)

on("UNIT_SPELLCAST_SUCCEEDED", onCast)

-- Training a new rank changes what counts as highest. SPELLS_CHANGED fires
-- in bursts, so flag it and rescan once things settle.
local function rescan()
	local had = R.hasRanks
	R:ScanSpellbook()
	local upgraded = R.upgraded
	R.upgraded = {}
	R:Changed()

	if R.hasRanks and not had then
		R:Print("spell ranks found -- downrank warnings are now active.")
	end
	if next(upgraded) == nil then return end
	wipe(lastWarned)

	if R.db.autoFix then
		R:AutoFix(upgraded)
	elseif R.db.checkBars then
		local found = R:ScanBars(upgraded)
		if #found > 0 then
			R:ReportBars(found, "new rank learned -- the old one is still on your bars:")
		end
	end
end

-------------------------------------------------
-- Automatic update after training
-------------------------------------------------
-- Spells that just went up a rank get their old ranks swapped out on your
-- bars and in your macros. Ranks on the ignore list are left alone. Waits
-- for combat to end, and for your cursor to be empty so nothing you're
-- dragging gets dropped.

R.pendingFix = {}
local fixRetries = 0

local function cursorBusy()
	if type(_G.GetCursorInfo) ~= "function" then return false end
	local ok, kind = pcall(_G.GetCursorInfo)
	return ok and kind ~= nil
end

function R:AutoFix(keys)
	for k in pairs(keys or {}) do R.pendingFix[k] = true end
	if next(R.pendingFix) == nil then return end
	if InCombatLockdown() then return end          -- PLAYER_REGEN_ENABLED retries
	if cursorBusy() then
		fixRetries = fixRetries + 1
		if fixRetries <= 30 then
			after(1, function() R:AutoFix() end)
		else
			fixRetries = 0
			R.pendingFix = {}
			R:Print(("new rank learned, but your cursor was busy -- %s/rankle fix|r updates your bars."):format(COLOR.cmd))
		end
		return
	end
	fixRetries = 0

	local only = R.pendingFix
	R.pendingFix = {}
	local res = R:FixOldRanks(only)
	if res.blocked == "you're in combat" then
		for k in pairs(only) do R.pendingFix[k] = true end
		return
	end

	local fixed = res.barsFixed + res.macrosFixed
	if fixed > 0 and R.db.announceFix then
		for _, line in ipairs(R:SummarizeChanges(res.changes)) do R:Print(line) end
	end
	if res.barsFailed + res.macrosFailed > 0 then
		R:Print(("|cffff6060couldn't update %d|r%s."):format(res.barsFailed + res.macrosFailed,
			res.blocked and (" -- " .. res.blocked) or ""))
		local left = R:ScanBars(only)
		if #left > 0 then R:ReportBars(left, "still on your bars:") end
	end
end

local function queueRescan()
	if not R.active then return end
	R.bookDirty = true
	if InCombatLockdown() or R.rescanPending then return end
	R.rescanPending = true
	after(1, function()
		R.rescanPending = false
		if not InCombatLockdown() then rescan() end
	end)
end
on("SPELLS_CHANGED", queueRescan)

on("SPELL_DATA_LOAD_RESULT", function(id, success)
	if not id or not R.awaiting[id] then return end
	R.awaiting[id] = nil
	if success then queueRescan() end
end)

on("PLAYER_REGEN_ENABLED", function()
	if R.active and (R.bookDirty or next(R.upgraded)) then rescan() end
	if R.active and next(R.pendingFix) then R:AutoFix() end
end)

-------------------------------------------------
-- Slash commands
-------------------------------------------------

SLASH_RANKLE1 = "/rankle"
SlashCmdList["RANKLE"] = function(msg)
	if not R.db then return end
	msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local cmd, rest = msg:match("^(%S*)%s*(.*)$")
	cmd = (cmd or ""):lower()

	if cmd == "" or cmd == "menu" or cmd == "plan" or cmd == "train" or cmd == "planner" then
		R:ToggleWindow("train")

	elseif cmd == "bars" or cmd == "ignored" then
		R:ToggleWindow("bars")

	elseif cmd == "skills" or cmd == "weapons" or cmd == "professions" then
		R:ToggleWindow("skills")

	elseif cmd == "pet" then
		R:ToggleWindow("pet")

	elseif cmd == "where" or cmd == "trainer" then
		if not R:Pin(R:ClassTrainers()[1]) and #R:ClassTrainers() == 0 then R:Print("no trainers known for your class yet.") end

	elseif cmd == "options" or cmd == "settings" or cmd == "config" then
		R:ToggleWindow("settings")

	elseif cmd == "export" then
		R.UI.showText("Settings.lua", "Ctrl+C, then paste over the whole of Rankle's Settings.lua.", R:ExportSettings())

	elseif cmd == "on" or cmd == "off" or cmd == "toggle" then
		if cmd == "toggle" then R.db.enabled = not R.db.enabled else R.db.enabled = (cmd == "on") end
		R:Print("downrank warnings: " .. (R.db.enabled and COLOR.good .. "on|r" or "off"))
		R:Changed()

	elseif cmd == "sound" then
		R.db.sound = not R.db.sound
		R:Print("warning sound: " .. (R.db.sound and COLOR.good .. "on|r" or "off"))
		R:Changed()

	elseif cmd == "fix" or cmd == "update" then
		R:ReportFix(R:FixOldRanks())

	elseif cmd == "trainerdebug" or cmd == "debugtrainer" then
		if R.TrainerDebug then R:TrainerDebug() end

	elseif cmd == "trainall" or cmd == "learnall" then
		if R.TrainAll then R:TrainAll() end

	elseif cmd == "scan" then
		if not R.hasRanks then
			R:Print("no spell ranks on this client, so nothing to check.")
		else
			R:ReportBars(R:ScanBars())
		end

	elseif cmd == "ignore" and rest ~= "" then
		-- "/rankle ignore Healing Wave 3" ignores only Rank 3.
		local name, rank = rest:match("^(.-)%s+(%d+)$")
		name = name or rest
		local label, note = R:AddIgnore(name, tonumber(rank))
		if label then R:Print("ignoring " .. COLOR.gold .. label .. "|r.") end
		if note then R:Print(note) end

	elseif cmd == "unignore" and rest ~= "" then
		local name, rank = rest:match("^(.-)%s+(%d+)$")
		name = name or rest
		R:RemoveIgnore(name:lower(), tonumber(rank))
		R:Print(("watching %s%s%s|r again."):format(COLOR.gold, R:DisplayName(name:lower()),
			rank and (" Rank " .. rank) or ""))

	elseif cmd == "test" then
		local ok, how = R:PlayAlert()
		R:Print(("test -- sound: %s   (sound checkbox %s)"):format(
			ok and "ok" or ("|cffff6060failed|r " .. how), R.db.sound and "on" or "OFF"))

	elseif cmd == "status" then
		local count = 0
		for _ in pairs(R.book or {}) do count = count + 1 end
		R:Print(("v%s  active: %s  ranks on this client: %s  spells tracked: %d"):format(
			R.VERSION, tostring(R.active), tostring(R.hasRanks), count))
		R:Print((R.db.logins or 1) > 1
			and ("saved settings load correctly (login or reload #%d)."):format(R.db.logins)
			or "saved settings: first login, or this client isn't loading them. /reload and check again.")
		if R.refused then
			R:Print("events the client refused: " .. table.concat(R.refused, ", "))
		end

	else
		local c = COLOR.cmd
		R:Print(c .. "/rankle|r training   " .. c .. "skills|r   " .. c .. "where|r is my trainer   " .. c .. "bars|r   " .. c .. "settings|r   " .. c .. "scan|r / " .. c .. "fix|r your bars   " .. c .. "trainall|r")
		R:Print(c .. "ignore|r / " .. c .. "unignore|r <spell> [rank]   " .. c .. "on|r / " .. c .. "off|r   " .. c .. "sound|r   " .. c .. "status|r")
	end
end

-- Addon compartment (the addons button by the minimap).
function Rankle_OnAddonCompartmentClick(_, button)
	R:ToggleWindow(button == "RightButton" and "settings" or "train")
end
