-- Rankle - Planner.lua
-- What your class can learn, what you're missing, and what it costs. No
-- windows here: Window.lua and Trainer.lua draw what this file works out.
--
-- Three sources, most trusted first: your class trainer (read whenever you
-- open one, and remembered), your spellbook, and Data.lua.

local ADDON_NAME, R = ...

R.MAX_LEVEL = 60

-------------------------------------------------
-- Helpers
-------------------------------------------------

local function after(seconds, fn)
	if C_Timer and C_Timer.After then C_Timer.After(seconds, fn) else fn() end
end
R.After = function(_, seconds, fn) after(seconds, fn) end

function R:PlayerClass()
	local name, class = UnitClass("player")
	return class, name
end

function R:PlayerLevel()
	local ok, lvl = pcall(UnitLevel, "player")
	return (ok and tonumber(lvl)) or 1
end

function R:Money()
	local ok, m = pcall(GetMoney)
	return ok and tonumber(m) or 0
end

-- What you're willing to spend: your gold, less the amount you chose to keep.
function R:Spendable()
	return math.max(0, R:Money() - (tonumber(R.db and R.db.reserve) or 0) * 10000)
end

local function plural(n, word) return ("%d %s%s"):format(n, word, n == 1 and "" or "s") end
R.Plural = function(_, n, word) return plural(n, word) end

-- Blizzard's own coin icons, inline.
local COIN = {
	gold   = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t",
	silver = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t",
	copper = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t",
}
-- nil when there's nothing to show. color: optional "ffrrggbb".
function R:FormatMoney(copper, color)
	copper = tonumber(copper)
	if not copper or copper <= 0 then return nil end
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local parts = {}
	if g > 0 then table.insert(parts, g .. COIN.gold) end
	if s > 0 then table.insert(parts, s .. COIN.silver) end
	if c > 0 then table.insert(parts, c .. COIN.copper) end
	return "|c" .. (color or "ffffffff") .. table.concat(parts, " ") .. "|r"
end

-- A price that hasn't been confirmed by a trainer: "~", to the nearest silver.
function R:FormatPrice(copper, estimate, color)
	if not estimate then return R:FormatMoney(copper, color) end
	copper = tonumber(copper) or 0
	if copper >= 100 then copper = math.floor(copper / 100 + 0.5) * 100 end
	local m = R:FormatMoney(copper, color)
	return m and ("|c" .. (color or "ffffffff") .. "~|r" .. m)
end

-- Mages: hide the other faction's teleports. Neutral cities pass through.
local CITIES = {
	Alliance = { ["Stormwind"] = true, ["Ironforge"] = true, ["Darnassus"] = true },
	Horde = { ["Orgrimmar"] = true, ["Undercity"] = true, ["Thunder Bluff"] = true },
}
local function notForMe(name)
	local race = R.RACE_SPELLS[name]
	if race then
		local ok, _, mine = pcall(UnitRace, "player")
		if ok and mine and mine ~= race then return true end
	end
	local city = name:match("^Teleport: (.+)$") or name:match("^Portal: (.+)$")
	if city then
		local ok, faction = pcall(UnitFactionGroup, "player")
		local other = ok and ((faction == "Alliance" and "Horde") or (faction == "Horde" and "Alliance"))
		if other and CITIES[other][city] then return true end
	end
	return false
end

-- Data.lua's names are English. On any other client, ask the game what each
-- spell is called, by its ID. nil if it can't say yet: the plan is rebuilt
-- when the client finishes loading the spell.
local function english()
	if type(_G.GetLocale) ~= "function" then return true end
	local ok, loc = pcall(_G.GetLocale)
	return not ok or type(loc) ~= "string" or loc:sub(1, 2) == "en"
end
local function localName(name, ranks)
	if english() then return name end
	for _, r in ipairs(ranks) do
		if r.id then
			local found = R:SpellName(r.id)
			if found then return found end
			if C_Spell and C_Spell.RequestLoadSpellData then
				R.awaiting[r.id] = true
				pcall(C_Spell.RequestLoadSpellData, r.id)
			end
			return nil
		end
	end
	return nil
end

local function characterKey()
	local ok, guid = pcall(UnitGUID, "player")
	guid = ok and R:Readable(guid)
	return guid or (tostring(UnitName and UnitName("player")) .. "-" .. tostring(GetRealmName and GetRealmName()))
end

R.CharacterKey = function() return characterKey() end

-------------------------------------------------
-- What you know
-------------------------------------------------

-- Highest rank you've learned, 0 if none, plus the spellbook entry.
function R:RankKnown(name)
	local key = name:lower()
	local e = R.learned and R.learned[key]
	if not e then
		local _, _, byKey, byEnglish = R:ClassAbilities()
		local en = byKey[key] and byKey[key].english or key
		for _, alt in ipairs(R.COVERED_BY[en] or {}) do
			local a = byEnglish[alt]
			e = R.learned and R.learned[a and a.name:lower() or alt]
			if e then return 99, e end
		end
	end
	local have = e and (R:RankNumber(e.rank) or 1) or 0
	-- Some things a trainer teaches never show in the spellbook (armour and
	-- weapon skills). For those, the trainer's "already known" is remembered.
	local mine = R.db and R.db.known and R.db.known[characterKey()]
	return math.max(have, mine and mine[key] or 0), e
end

-- Asks the game directly, when Rankle has the exact spell ID.
local function gameSaysKnown(id)
	if not id then return false end
	for _, fn in ipairs({ C_SpellBook and C_SpellBook.IsSpellKnown or false, _G.IsPlayerSpell or false }) do
		if fn then
			local ok, known = pcall(fn, id)
			if ok and R:Readable(known) then return true end
		end
	end
	return false
end

R.GameSaysKnown = function(_, id) return gameSaysKnown(id) end

-------------------------------------------------
-- Hidden spells
-------------------------------------------------

function R:IsPlanHidden(name)
	return R.db and R.db.planHidden and R.db.planHidden[(name or ""):lower()] and true or false
end

function R:SetPlanHidden(name, hidden)
	R.db.planHidden = R.db.planHidden or {}
	R.db.planHidden[name:lower()] = hidden and true or nil
	R:Changed()
end

function R:PlanHiddenCount()
	local n = 0
	for _ in pairs((R.db and R.db.planHidden) or {}) do n = n + 1 end
	return n
end

-------------------------------------------------
-- Every ability your class has
-------------------------------------------------

local TRAINER_DATA_VERSION = 3   -- older readings are ignored
local cache                      -- cleared whenever anything changes

function R:TrainerReading()
	local t = R.db and R.db.trainer and R.db.trainer[(R:PlayerClass())]
	return t and t.v == TRAINER_DATA_VERSION and t or nil
end

function R:ClassAbilities()
	if cache then return cache.list, cache.tabs, cache.byKey, cache.byEnglish end
	local class = R:PlayerClass()
	local list, byKey, byEnglish, tabs, seenTab = {}, {}, {}, {}, {}

	local function ability(name, tab)
		local a = { name = name, tab = tab, ranks = {} }
		table.insert(list, a)
		byKey[name:lower()] = a
		if not seenTab[tab] then seenTab[tab] = true; table.insert(tabs, tab) end
		return a
	end

	for _, row in ipairs((R.TRAINING and R.TRAINING[class]) or {}) do
		if not notForMe(row[1]) then
			local ranks = {}
			for tok in row[3]:gmatch("%S+") do
				local rank, level, cost, id = tok:match("^(%d+):(%d+):?(%d*):?(%d*)$")
				table.insert(ranks, { rank = tonumber(rank), level = tonumber(level),
					cost = tonumber(cost), estimate = cost ~= "", id = tonumber(id) })
			end
			local name = localName(row[1], ranks)
			if name then
				local a = ability(name, row[2])
				a.ranks, a.english = ranks, row[1]:lower()
				byEnglish[a.english] = a
			end
		end
	end
	for _, name in ipairs(R.QUEST_SPELLS[class] or {}) do
		local a = byEnglish[name:lower()]
		if a and a.ranks[1] then a.ranks[1].source = "quest" end
	end
	for name, ranks in pairs(R.BOOK_RANKS[class] or {}) do
		local a = byEnglish[name:lower()]
		for _, r in ipairs(a and a.ranks or {}) do
			for _, n in ipairs(ranks) do if r.rank == n then r.source = "book" end end
		end
	end

	-- Your trainer's word beats the table's, on level, price and whether
	-- it's sold at all.
	local reading = R:TrainerReading()
	if reading then
		for key, t in pairs(reading.spells) do
			local a = byKey[key] or ability(t.name, t.tab or "Other")
			a.icon = t.icon
			for rank, info in pairs(t.ranks) do
				local r
				for _, have in ipairs(a.ranks) do if have.rank == rank then r = have end end
				if not r then
					r = { rank = rank }
					table.insert(a.ranks, r)
				end
				-- The trainer reports no level for some ranks you already know,
				-- so a 1 only counts when the table has nothing better.
				if (info.level or 0) > 1 or not r.level then r.level = info.level or 1 end
				r.id, r.confirmed, r.source = info.id or r.id, true, nil
				if info.cost then r.cost, r.estimate = info.cost, nil end
			end
			table.sort(a.ranks, function(x, y) return x.rank < y.rank end)
		end
		-- In the table but missing from a list that goes past its level:
		-- nobody's selling it.
		for _, a in ipairs(list) do
			for i, r in ipairs(a.ranks) do
				local talentRank = a.ranks[1].rank > 1
				if not r.confirmed and not r.source and not talentRank and r.level <= (reading.maxLevel or 0) then
					r.source = "absent"
				end
			end
		end
	end
	for _, a in ipairs(list) do a.firstRank = a.ranks[1] and a.ranks[1].rank or 1 end

	cache = { list = list, tabs = tabs, byKey = byKey, byEnglish = byEnglish }
	return list, tabs, byKey, byEnglish
end

-------------------------------------------------
-- The plan
-------------------------------------------------
-- Status of a rank:
--   trained    you have it
--   ready      your trainer will sell it to you now
--   future     your trainer sells it at a later level
--   elsewhere  you're high enough, but it comes from a quest or a book
--   talent     needs a talent you haven't taken
--
-- opts: level, tab, search, showTrained, showTalents, showHidden
-- Returns items in display order, and a summary of the whole class that
-- ignores every filter.

local function visibleTo(opts, it, rowHidden)
	if rowHidden and not opts.showHidden then return false end
	if opts.tab and it.tab ~= opts.tab then return false end
	if it.status == "trained" and not opts.showTrained then return false end
	if it.status == "talent" and not opts.showTalents then return false end
	if opts.search and opts.search ~= "" and not it.name:lower():find(opts.search:lower(), 1, true) then return false end
	return true
end

function R:BuildPlan(opts)
	opts = opts or {}
	local level = opts.level or R:PlayerLevel()
	local onBars = R:SpellsOnBars()
	local items = {}
	local sum = { level = level, ready = {}, readyCost = 0, readyUnpriced = 0, left = 0,
		nextLevel = nil, nextCount = 0, nextCost = 0, nextUnpriced = 0, byLevel = {} }
	for i = 1, R.MAX_LEVEL do sum.byLevel[i] = { trained = 0, ready = 0, future = 0, elsewhere = 0, cost = 0 } end

	for _, a in ipairs((R:ClassAbilities())) do
		local hidden = R:IsPlanHidden(a.name)
		local have, entry = R:RankKnown(a.name)
		local talentLocked = a.firstRank > 1 and have == 0
		local ids = R.spellIDs and R.spellIDs[a.name:lower()]

		for _, r in ipairs(a.ranks) do
			local id = r.id or (ids and ids[r.rank])
			local status
			if have >= r.rank or gameSaysKnown(id) then status = "trained"
			elseif talentLocked then status = "talent"
			elseif r.level > level then status = "future"
			elseif r.source then status = "elsewhere"
			else status = "ready" end

			local it = {
				name = a.name, key = a.name:lower(), tab = a.tab, rank = r.rank, level = r.level, cost = r.cost, estimate = r.estimate,
				confirmed = r.confirmed, status = status, source = r.source,
				single = #a.ranks == 1, isNew = have == 0 and r.rank == a.firstRank,
				have = have, spellID = id, knownID = entry and entry.id, icon = a.icon,
				hidden = hidden, onBars = onBars[a.name:lower()] or false,
			}

			if not hidden and status ~= "talent" then
				local b = sum.byLevel[math.min(math.max(r.level, 1), R.MAX_LEVEL)]
				b[status] = b[status] + 1
				if status == "ready" then
					table.insert(sum.ready, it)
					if r.cost then sum.readyCost = sum.readyCost + r.cost else sum.readyUnpriced = sum.readyUnpriced + 1 end
					sum.readyEstimate = sum.readyEstimate or r.estimate
				end
				if status == "future" and not r.source then
					b.cost = b.cost + (r.cost or 0)
					b.unpriced = (b.unpriced or 0) + (r.cost and 0 or 1)
					b.estimate = b.estimate or r.estimate
					b.sold = (b.sold or 0) + 1
					if not sum.nextLevel or r.level < sum.nextLevel then sum.nextLevel = r.level end
				end
				if (status == "ready" or status == "future") and not r.source then sum.left = sum.left + 1 end
			end

			if visibleTo(opts, it, hidden) then table.insert(items, it) end
		end
	end

	if sum.nextLevel then
		local b = sum.byLevel[sum.nextLevel]
		sum.nextCount, sum.nextCost, sum.nextUnpriced, sum.nextEstimate = b.sold or 0, b.cost, b.unpriced or 0, b.estimate
	end

	local order = { ready = 1, elsewhere = 2 }
	table.sort(items, function(x, y)
		local ox = x.hidden and 3 or order[x.status] or 3
		local oy = y.hidden and 3 or order[y.status] or 3
		if ox ~= oy then return ox < oy end
		if ox == 1 and x.onBars ~= y.onBars then return x.onBars end
		if x.level ~= y.level then return x.level < y.level end
		if x.name ~= y.name then return x.name < y.name end
		return x.rank < y.rank
	end)
	return items, sum
end

-------------------------------------------------
-- What to buy first
-------------------------------------------------
-- Spells on your bars, then everything else, cheapest first within each.
-- Works on anything with key/name, cost and rank. Returns the ones the
-- budget covers, what they cost, and the ones it doesn't.

function R:SpendingOrder(list, budget)
	local onBars = R:SpellsOnBars()
	local sorted = {}
	for _, it in ipairs(list) do table.insert(sorted, it) end
	local function key(it) return it.key or it.name:lower() end
	table.sort(sorted, function(x, y)
		local bx, by = onBars[key(x)] or false, onBars[key(y)] or false
		if bx ~= by then return bx end
		if key(x) == key(y) then return (x.rank or 0) < (y.rank or 0) end   -- Rank 3 before Rank 4
		if (x.cost or 0) ~= (y.cost or 0) then return (x.cost or 0) < (y.cost or 0) end
		return key(x) < key(y)
	end)
	local buy, skip, spent, stuck = {}, {}, 0, {}
	for _, it in ipairs(sorted) do
		local cost = it.cost or 0
		-- Can't buy Rank 4 if Rank 3 was out of reach.
		if not stuck[key(it)] and spent + cost <= budget then
			spent = spent + cost
			table.insert(buy, it)
		else
			stuck[key(it)] = true
			table.insert(skip, it)
		end
	end
	return buy, spent, skip
end

-------------------------------------------------
-- Reading the class trainer
-------------------------------------------------

-- GetTrainerServiceInfo returns its values in a different order on Classic
-- (name, rank, status) and Forever (name, status, icon, level, rank), so
-- pick them out by what they look like.
local STATUSES = { available = true, unavailable = true, used = true, header = true }
local function pack(...) return { n = select("#", ...), ... } end

function R:ReadTrainerService(i)
	local r = pack(pcall(_G.GetTrainerServiceInfo, i))
	local name = r[1] and r[2]
	if type(name) ~= "string" or name == "" then return nil end
	local kind, sub
	for j = 3, r.n do
		local v = r[j]
		if type(v) == "string" then
			if STATUSES[v] and not kind then kind = v
			elseif not sub and v:match("%d") then sub = v end
		end
	end
	return name, sub or "", kind
end

function R:TrainerServiceID(i)
	if not (C_TooltipInfo and C_TooltipInfo.GetTrainerService) then return nil end
	local ok, data = pcall(C_TooltipInfo.GetTrainerService, i)
	local id = ok and type(data) == "table" and R:Readable(data.id)
	return type(id) == "number" and id or nil
end

-- Filters: Forever uses true/false, Classic 1/nil. Put a filter back with
-- the same kind of value it was read as.
function R:GetTrainerFilter(t)
	if type(_G.GetTrainerServiceTypeFilter) ~= "function" then return nil end
	local ok, v = pcall(_G.GetTrainerServiceTypeFilter, t)
	if ok then return v end
end
function R:SetTrainerFilter(t, on, like)
	if type(_G.SetTrainerServiceTypeFilter) ~= "function" then return end
	R.filterTouched = GetTime()   -- the trainer fires an update for this; see Trainer.lua
	local value
	if type(like) == "boolean" then value = on and true or false else value = on and 1 or 0 end
	pcall(_G.SetTrainerServiceTypeFilter, t, value)
end

-- Your class trainer, and nothing that borrows its window: professions,
-- hunter pet training, weapon masters, riding.
function R:IsMyClassTrainer()
	if type(_G.GetNumTrainerServices) ~= "function" or type(_G.GetTrainerServiceInfo) ~= "function" then return false end
	if type(_G.IsTradeskillTrainer) == "function" then
		local ok, trade = pcall(_G.IsTradeskillTrainer)
		if ok and trade then return false end
	end
	if C_Trainer and C_Trainer.GetTrainerType and Enum and Enum.TrainerType and Enum.TrainerType.General ~= nil then
		local ok, kind = pcall(C_Trainer.GetTrainerType)
		if ok and kind ~= nil and kind ~= Enum.TrainerType.General then return false end
	end
	-- "General" covers weapon and riding trainers too, so it has to list at
	-- least one of your own spells. An empty list gets the benefit of the
	-- doubt, so "All trained" still shows.
	local okN, n = pcall(_G.GetNumTrainerServices)
	n = okN and tonumber(n) or 0
	local _, _, byKey = R:ClassAbilities()
	local read = 0
	for i = 1, n do
		local name, _, kind = R:ReadTrainerService(i)
		if name and kind and kind ~= "header" then
			read = read + 1
			local key = name:lower()
			if byKey[key] or (R.learned and R.learned[key]) then return true end
		end
	end
	return read == 0
end

local scanning = false
function R:ScanTrainer()
	if scanning or not R:IsMyClassTrainer() then return end
	scanning = true

	-- The list only holds what the filter shows. Show everything for the
	-- read, then put your filter back.
	local saved = {}
	for _, t in ipairs({ "available", "unavailable", "used" }) do
		local v = R:GetTrainerFilter(t)
		saved[t] = { on = v and v ~= 0 or false, like = v }
		if not saved[t].on then R:SetTrainerFilter(t, true, v) end
	end

	local ok, err = pcall(function()
		-- Added to what's remembered, never replacing it: a starting-area
		-- trainer knows only the first few levels.
		local reading = R:TrainerReading() or { v = TRAINER_DATA_VERSION, spells = {}, maxLevel = 0 }
		local count, header = 0, nil
		R.db.known = R.db.known or {}
		local who = characterKey()
		local mine = R.db.known[who] or {}

		local okN, n = pcall(_G.GetNumTrainerServices)
		for i = 1, (okN and tonumber(n) or 0) do
			local name, sub, kind = R:ReadTrainerService(i)
			if name and kind == "header" then
				header = name
			elseif name and kind then
				local okL, lvl = pcall(_G.GetTrainerServiceLevelReq, i)
				lvl = okL and tonumber(lvl) or 0
				local okC, cost, isProfession = pcall(_G.GetTrainerServiceCost, i)
				if not (okC and isProfession) then
					local key, rank = name:lower(), R:RankNumber(sub) or 1
					local s = reading.spells[key] or { name = name, ranks = {} }
					reading.spells[key] = s
					s.tab = s.tab or header
					local okI, icon = pcall(_G.GetTrainerServiceIcon, i)
					if okI and icon then s.icon = icon end
					local old = s.ranks[rank] or {}
					cost = okC and tonumber(cost) or nil
					s.ranks[rank] = {
						level = lvl > 0 and lvl or old.level or 1,
						-- A rank you already know can report no price; keep the last real one.
						cost = (cost and cost > 0 and cost) or old.cost or cost,
						id = R:TrainerServiceID(i) or old.id,
					}
					if kind == "used" then mine[key] = math.max(mine[key] or 0, rank) end
					reading.maxLevel = math.max(reading.maxLevel or 0, lvl)
					count = count + 1
				end
			end
		end
		if count > 0 then
			R.db.known[who] = mine
			R.db.trainer = R.db.trainer or {}
			R.db.trainer[(R:PlayerClass())] = reading
			R.trainerRead = count
		end
	end)

	for t, s in pairs(saved) do
		if not s.on then R:SetTrainerFilter(t, false, s.like) end
	end
	scanning = false
	if not ok and not R.trainerErrorShown then
		R.trainerErrorShown = true
		R:Print("|cffff6060couldn't read the trainer|r: " .. tostring(err))
	end
	R:Changed()
end

-------------------------------------------------
-- Chat notices
-------------------------------------------------

local function listNames(items, max)
	local parts = {}
	for i = 1, math.min(#items, max) do
		local it = items[i]
		local note = (it.source == "quest" and " |cff6cb8f2(quest)|r")
			or (it.isNew and " |cff7acc78(new)|r")
			or (not it.single and (" |cff9a8f80(Rank %d)|r"):format(it.rank)) or ""
		table.insert(parts, it.name .. note)
	end
	local more = #items - max
	return table.concat(parts, ", ") .. (more > 0 and (" |cff9a8f80+%d more|r"):format(more) or "")
end

local function levelUpNotice(newLevel)
	if not (R.db and R.db.planAlerts) then return end
	local fresh, total, estimate = {}, 0, nil
	for _, it in ipairs((R:BuildPlan({ level = newLevel }))) do
		if it.level == newLevel and not it.hidden
			and (it.status == "ready" or (it.status == "elsewhere" and it.source == "quest")) then
			table.insert(fresh, it)
			if it.status == "ready" then total, estimate = total + (it.cost or 0), estimate or it.estimate end
		end
	end
	if #fresh == 0 then return end
	local money = R:FormatPrice(total, estimate)
	R:Print(("level %d -- %s%d new|r%s: %s."):format(
		newLevel, R.COLOR.gold, #fresh, money and (" (" .. money .. ")") or "", listNames(fresh, 5)))
end

-- "3 ranks ready to train (1g 20s), 2 on your bars." nil if nothing's waiting.
local function readyLine()
	local _, sum = R:BuildPlan()
	local n = #sum.ready
	if n == 0 then return nil end
	local bars = 0
	for _, it in ipairs(sum.ready) do if it.onBars then bars = bars + 1 end end
	local money = R:FormatPrice(sum.readyCost, sum.readyEstimate)
	return ("%s%s|r ready to train%s%s. %s/rankle|r"):format(R.COLOR.gold, plural(n, "rank"),
		money and (" (" .. money .. (sum.readyUnpriced > 0 and "+" or "") .. ")") or "",
		bars > 0 and (", %d on your bars"):format(bars) or "", R.COLOR.cmd), n
end

-- Once per set of waiting ranks, so walking in and out of an inn is quiet.
local remindedFor, capsRepeated
local function cityReminder()
	if not (R.db and R.db.cityReminder) or not R.active or InCombatLockdown() then return end
	if type(_G.IsResting) ~= "function" or not IsResting() then return end
	local line, n = readyLine()
	local stamp = line and (n .. "@" .. R:PlayerLevel())
	if not capsRepeated then capsRepeated = true; pcall(R.CheckCaps, R, true) end
	if not line or stamp == remindedFor then return end
	remindedFor = stamp
	local near = R:ClassTrainers()[1]
	R:Print(line .. (near and near.yards and ("  " .. R:ChatLink("show trainer", function() R:Pin(near) end)) or ""))
end

-------------------------------------------------
-- Spell tooltips
-------------------------------------------------
-- One line on any spell tooltip in the game: the next rank and when you can
-- have it, or a warning that this button holds an old rank.

local function tooltipText(id)
	local name = R:SpellName(id)
	if not name then return nil end
	local _, _, byKey = R:ClassAbilities()
	local a = byKey[name:lower()]
	if not a or #a.ranks == 0 then return nil end
	local have, entry = R:RankKnown(name)
	if have == 0 then return nil end

	-- This exact spell is a rank below the one you know.
	if entry and entry.id ~= id and R.IsDownrank(id, entry) then
		return ("Old rank -- you know Rank %d"):format(have), 0.93, 0.42, 0.38
	end
	local level = R:PlayerLevel()
	for _, r in ipairs(a.ranks) do
		if r.rank > have then
			local label = "Rank " .. r.rank
			if r.source == "book" then return label .. " comes from a book, not a trainer", 0.42, 0.72, 0.95 end
			if r.source then return nil end
			local money = R:FormatPrice(r.cost, r.estimate)
			money = money and ("  " .. money) or ""
			if r.level <= level then return label .. " ready to train" .. money, 0.95, 0.77, 0.36 end
			return ("%s at level %d%s"):format(label, r.level, money), 0.62, 0.64, 0.68
		end
	end
	return a.ranks[#a.ranks].rank > 1 and "Highest rank" or nil, 0.48, 0.80, 0.47
end
R.TooltipText = tooltipText

local function addTooltipLine(tooltip, data)
	if not (R.active and R.db and R.db.tooltipLine) or R.drawingTooltip then return end
	if tooltip ~= GameTooltip then return end
	local id = type(data) == "table" and R:Readable(data.id)
	if type(id) ~= "number" then return end
	local ok, line, r, g, b = pcall(tooltipText, id)
	if ok and line then tooltip:AddLine(line, r, g, b) end
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Spell, addTooltipLine)
end

-------------------------------------------------
-- Events
-------------------------------------------------

R:OnChange(function() cache = nil end)   -- first listener, so later ones see fresh data

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LEVEL_UP", "PLAYER_UPDATE_RESTING", "ZONE_CHANGED_NEW_AREA" }) do
	pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, arg1)
	if event == "PLAYER_LOGIN" then
		after(5, function()
			if not R.db or R.db.quietLogin or not R.db.planAlerts then return end
			local ok, line, n = pcall(readyLine)
			if ok and line then
				remindedFor = n .. "@" .. R:PlayerLevel()
				R:Print(line)
			end
		end)
	elseif event == "PLAYER_LEVEL_UP" then
		local lvl = tonumber(arg1)
		after(1.5, function()
			pcall(levelUpNotice, lvl or R:PlayerLevel())
			R:Changed()
		end)
	else
		after(2, function() pcall(cityReminder) end)
	end
end)
