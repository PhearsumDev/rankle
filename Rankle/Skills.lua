-- Rankle - Skills.lua
-- Everything a trainer teaches that isn't a class spell: weapon skills,
-- profession tiers and hunter pet skills. Also where the trainers are, and
-- pins on your map. No windows here; Pages.lua draws it.

local ADDON_NAME, R = ...

-------------------------------------------------
-- Where things are
-------------------------------------------------

local function mySide()
	local ok, faction = pcall(UnitFactionGroup, "player")
	return ok and (faction == "Horde" and "H" or faction == "Alliance" and "A") or nil
end

-- Continent and position in yards, so two places on different maps compare.
local function worldPos(map, x, y)
	if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
	local ok, continent, pos = pcall(function() return C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x, y)) end)
	if not ok or not continent or not pos then return nil end
	local okXY, wx, wy = pcall(pos.GetXY, pos)
	if okXY and wx then return continent, wx, wy end
end

local function playerPos()
	if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
	local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
	map = ok and R:Readable(map)
	if not map then return nil end
	local okP, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
	if not okP or not pos then return nil end   -- dungeons and raids don't say
	local okXY, x, y = pcall(pos.GetXY, pos)
	x, y = okXY and R:Readable(x), okXY and R:Readable(y)
	if not x or not y then return nil end
	return worldPos(map, x, y)
end

function R:ZoneName(place)
	if C_Map and C_Map.GetMapInfo then
		local ok, info = pcall(C_Map.GetMapInfo, place.map)
		if ok and info and info.name then return info.name end
	end
	return R.MAPS[place.map] or "?"
end

-- Your side's places, nearest first. Ones on another continent come after,
-- in the order they're listed. Each gains .yards when that's known.
-- citiesFirst: a trainer in a capital beats a closer one out in the wild,
-- who may be standing in a zone twice your level.
local CITY = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }
function R:Nearest(places, citiesFirst)
	local side, out = mySide(), {}
	local continent, px, py = playerPos()
	for i, p in ipairs(places or {}) do
		if p.side == "N" or not side or p.side == side then
			local c, wx, wy = worldPos(p.map, p.x / 100, p.y / 100)
			local yards = continent and c == continent and math.sqrt((wx - px) ^ 2 + (wy - py) ^ 2) or nil
			table.insert(out, { name = p.name, map = p.map, x = p.x, y = p.y, side = p.side, yards = yards, order = i })
		end
	end
	table.sort(out, function(a, b)
		if citiesFirst and (CITY[a.map] or false) ~= (CITY[b.map] or false) then return CITY[a.map] or false end
		if (a.yards ~= nil) ~= (b.yards ~= nil) then return a.yards ~= nil end
		if a.yards and a.yards ~= b.yards then return a.yards < b.yards end
		return a.order < b.order
	end)
	return out
end

function R:ClassTrainers()
	return R:Nearest(R.CLASS_TRAINERS[(R:PlayerClass())])
end

function R:DistanceText(place)
	if not place.yards then return "" end
	if place.yards < 40 then return "right here" end
	return ("%d yards"):format(math.floor(place.yards / 10 + 0.5) * 10)
end

-- Opens the world map on a zone. The game won't let an addon do that in
-- combat. Rankle's own window steps aside while the map is up, since both
-- like the middle of the screen, and comes back when you close it.
function R:OpenMap(map)
	if InCombatLockdown() then return false end
	local frame = _G.WorldMapFrame
	if not frame then return false end
	if R.StepAside then R:StepAside(frame) end
	if not frame:IsShown() then
		if type(_G.OpenWorldMap) == "function" then pcall(_G.OpenWorldMap, map)
		elseif type(_G.ToggleWorldMap) == "function" then pcall(_G.ToggleWorldMap) end
	end
	local function aim() if frame.SetMapID and frame:IsShown() then pcall(frame.SetMapID, frame, map) end end
	aim()
	R:After(0, aim)   -- once more, in case the map picked its own zone as it opened
	return frame:IsShown() and true or false
end

-- Puts a pin on the map, points at it, and opens the map there. TomTom if
-- you run it, otherwise the game's own map pin.
function R:Pin(place)
	if not place then return false end
	local x, y, done = place.x / 100, place.y / 100, false
	local where = ("%s, %s (%.1f, %.1f)"):format(place.name, R:ZoneName(place), place.x, place.y)
	if type(_G.TomTom) == "table" and _G.TomTom.AddWaypoint then
		done = pcall(_G.TomTom.AddWaypoint, _G.TomTom, place.map, x, y, { title = place.name, from = "Rankle", persistent = false })
	end
	if not done and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
		local allowed = true
		if C_Map.CanSetUserWaypointOnMap then
			local ok, can = pcall(C_Map.CanSetUserWaypointOnMap, place.map)
			allowed = not ok or can
		end
		if allowed then
			done = pcall(function() C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(place.map, x, y)) end)
			if done and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
				pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
			end
		end
	end
	R:Print((done and "pinned " or "find ") .. R.COLOR.gold .. where .. "|r" .. (done and " on your map." or "."))
	if not R:OpenMap(place.map) and InCombatLockdown() then R:Print("open your map when you're out of combat to see it.") end
	return done
end

-------------------------------------------------
-- Weapon skills
-------------------------------------------------

-- Current and highest level of a skill, if this client says.
local function skillLevel(line, spellName)
	if C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID then
		local ok, info = pcall(C_SkillInfo.GetSkillLineInfoByID, line)
		if ok and type(info) == "table" then
			local rank = tonumber(R:Readable(info.rank or info.skillLevel))
			local max = tonumber(R:Readable(info.maxRank or info.maxSkillLevel or info.max))
			if rank and rank > 0 then return rank, max end
		end
	end
	return nil
end

-- known first, then what you could go and learn.
function R:WeaponSkills()
	local class, level = R:PlayerClass(), R:PlayerLevel()
	local out = {}
	for i, w in ipairs(R.WEAPONS) do
		if w.classes:find(class, 1, true) then
			local rank, max = skillLevel(w.line)
			local known = rank ~= nil or R:GameSaysKnown(w.id)
			local places = {}
			for _, key in ipairs(w.masters) do table.insert(places, R.WEAPON_MASTERS[key]) end
			table.insert(out, {
				name = R:SpellName(w.id) or w.name, id = w.id, known = known, rank = rank,
				max = known and (max or level * 5) or nil, cost = w.cost, level = w.level,
				tooLow = not known and w.level and level < w.level, places = not known and R:Nearest(places) or nil, order = i,
			})
		end
	end
	table.sort(out, function(a, b)
		if a.known ~= b.known then return not a.known end
		if (a.tooLow or false) ~= (b.tooLow or false) then return b.tooLow or false end
		return a.order < b.order
	end)
	return out
end

-------------------------------------------------
-- Professions
-------------------------------------------------
-- Not recipes. Just the thing that's easy to miss: your skill has stopped
-- going up because you haven't learned the next tier.

local CAPS = { 75, 150, 225, 300 }
local TIERS = { "Apprentice", "Journeyman", "Expert", "Artisan" }
local LEARN_AT = { 50, 125, 200 }   -- skill at which the next tier opens up

function R:Professions()
	local out = {}
	if type(_G.GetProfessions) ~= "function" or type(_G.GetProfessionInfo) ~= "function" then return out end
	local found = { pcall(_G.GetProfessions) }
	if not found[1] then return out end
	for i = 2, 8 do
		if found[i] then
			local ok, name, icon, rank, max, _, _, line = pcall(_G.GetProfessionInfo, found[i])
			rank, max = ok and tonumber(R:Readable(rank)), ok and tonumber(R:Readable(max))
			if ok and name and rank and max and max > 0 then
				local tier = 4
				for t = 4, 1, -1 do if max < CAPS[t] + 25 then tier = t end end
				local t = R.PROFESSION_TIERS[line] and R.PROFESSION_TIERS[line][tier + 1] or {}
				local opens = t.at or LEARN_AT[tier]
				local p = { name = name, icon = icon, rank = rank, max = max, line = line, tier = TIERS[tier],
					next = TIERS[tier + 1], opens = opens, how = t.how, cost = t.cost, level = t.level, text = t.text }
				p.capped = p.next ~= nil and rank >= max
				p.ready = p.next ~= nil and rank >= opens
				p.tooLow = p.level and R:PlayerLevel() < p.level or false
				p.place = p.next and R:Nearest(t, true)[1] or nil
				table.insert(out, p)
			end
		end
	end
	table.sort(out, function(a, b)
		if a.capped ~= b.capped then return a.capped end
		if a.ready ~= b.ready then return a.ready end
		return a.name < b.name
	end)
	return out
end

local function capLine(p)
	local who = p.place and (" from %s in %s"):format(p.place.name, R:ZoneName(p.place)) or ""
	return ("%s%s has stopped at %d|r. %s %s%s%s to keep gaining skill.%s"):format(R.COLOR.gold, p.name, p.max,
		p.how == "book" and "Buy the book for" or p.how == "quest" and "Do the quest for" or "Learn", p.next, who,
		p.tooLow and (" at level %d"):format(p.level) or "",
		p.place and ("  " .. R:ChatLink("show on map", function() R:Pin(p.place) end)) or "")
end

-- Says so once when you hit the cap, and remembers it's been said.
function R:CheckCaps(repeatIt)
	if not (R.db and R.db.profCap) then return end
	R.db.capSaid = R.db.capSaid or {}
	local who = R:CharacterKey()
	R.db.capSaid[who] = R.db.capSaid[who] or {}
	local said = R.db.capSaid[who]
	for _, p in ipairs(R:Professions()) do
		local key = p.line or p.name
		if p.capped and (repeatIt or said[key] ~= p.max) then
			said[key] = p.max
			R:Print(capLine(p))
		end
	end
end

-------------------------------------------------
-- Hunter pet skills
-------------------------------------------------

-- What you can teach isn't in the spellbook. Beast Training lists it, so
-- it's noted whenever you open that, and whenever you learn a new one.
local function petKnown()
	R.db.pet = R.db.pet or {}
	local who = R:CharacterKey()
	R.db.pet[who] = R.db.pet[who] or {}
	return R.db.pet[who]
end

local petIDs
local function isPetSkill(id)
	if not petIDs then
		petIDs = {}
		for _, s in ipairs(R.PET_SKILLS) do
			for tok in s[2]:gmatch("%S+") do petIDs[tonumber(tok:match(":(%d+)$"))] = true end
		end
	end
	return petIDs[id]
end

function R:PetSkills()
	if R:PlayerClass() ~= "HUNTER" then return nil end
	local level, mine, out = R:PlayerLevel(), petKnown(), {}
	for _, s in ipairs(R.PET_SKILLS) do
		for tok in s[2]:gmatch("%S+") do
			local rank, lvl, cost, id = tok:match("^(%d+):(%d+):(%d+):(%d+)$")
			rank, lvl, cost, id = tonumber(rank), tonumber(lvl), tonumber(cost), tonumber(id)
			local known = mine[id] or R:GameSaysKnown(id) or false
			table.insert(out, { name = R:SpellName(id) or s[1], rank = rank, level = lvl, cost = cost, id = id,
				status = known and "trained" or lvl <= level and "ready" or "future" })
		end
	end
	local order = { ready = 1, future = 2, trained = 3 }
	table.sort(out, function(a, b)
		if a.status ~= b.status then return order[a.status] < order[b.status] end
		if a.level ~= b.level then return a.level < b.level end
		if a.name ~= b.name then return a.name < b.name end
		return a.rank < b.rank
	end)
	return out, mine.seen and true or false
end

-- Beast Training borrows the trainer window, but no trainer is standing
-- there: that's how it's told apart from a pet trainer selling you skills.
local function readBeastTraining()
	if R:PlayerClass() ~= "HUNTER" then return end
	if not (C_Trainer and C_Trainer.GetTrainerType and Enum and Enum.TrainerType and Enum.TrainerType.Pet ~= nil) then return end
	local ok, kind = pcall(C_Trainer.GetTrainerType)
	if not ok or kind ~= Enum.TrainerType.Pet then return end
	if type(_G.UnitExists) == "function" then
		local okU, npc = pcall(_G.UnitExists, "npc")
		if okU and R:Readable(npc) then return end
	end
	local mine, any = petKnown(), false
	local okN, n = pcall(_G.GetNumTrainerServices)
	for i = 1, okN and tonumber(n) or 0 do
		local id = R:TrainerServiceID(i)
		if id and isPetSkill(id) then mine[id] = true; any = true end
	end
	if any then mine.seen = true; R:Changed() end
end

-------------------------------------------------
-- Events
-------------------------------------------------

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "SKILL_LINES_CHANGED", "TRAINER_SHOW", "CHAT_MSG_SYSTEM", "ZONE_CHANGED_NEW_AREA" }) do
	pcall(ev.RegisterEvent, ev, e)
end
local waiting
ev:SetScript("OnEvent", function(_, event, msg)
	if not R.db then return end
	if event == "PLAYER_LOGIN" then
		R:After(8, function() pcall(R.CheckCaps, R) end)
	elseif event == "SKILL_LINES_CHANGED" then
		-- Fires for every point of every skill. One look per burst is plenty.
		if waiting then return end
		waiting = true
		R:After(2, function()
			waiting = nil
			if InCombatLockdown() then return end
			pcall(R.CheckCaps, R)
			R:Changed()
		end)
	elseif event == "TRAINER_SHOW" then
		R:After(0.4, function() pcall(readBeastTraining) end)
	elseif event == "CHAT_MSG_SYSTEM" then
		msg = R:Readable(msg)
		local id = type(msg) == "string" and tonumber(msg:match("|Hspell:(%d+)"))
		if id and isPetSkill(id) and R:PlayerClass() == "HUNTER" then petKnown()[id] = true; R:Changed() end
	else
		R:Changed()   -- a new zone changes who's nearest
	end
end)
