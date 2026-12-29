-- Rankle - Trainer.lua
-- The panel beside your class trainer. One button buys every rank you can
-- learn right now. When gold is short it buys the spells on your bars
-- first, and it never goes below the amount you chose to keep.
--
-- Purchases go one at a time, each waiting for the trainer to confirm, so a
-- rank unlocked by the one before it is picked up too.

local ADDON_NAME, R = ...
local U, C = R.UI, R.UI.C

local open = false     -- is a trainer window up?
local buyer            -- a running Train all, or nil
local panel

-------------------------------------------------
-- What the trainer will sell
-------------------------------------------------

-- Second return: true if the trainer listed things and none could be read.
local function available()
	local out, listed, understood, hidden = {}, 0, 0, 0
	if type(_G.GetNumTrainerServices) ~= "function" then return out, true, 0 end
	local okN, n = pcall(_G.GetNumTrainerServices)
	for i = 1, (okN and tonumber(n) or 0) do
		listed = listed + 1
		local name, sub, kind = R:ReadTrainerService(i)
		if name and kind then understood = understood + 1 end
		if name and kind == "available" then
			local okC, cost, isProfession = pcall(_G.GetTrainerServiceCost, i)
			if okC and isProfession then
				-- Professions have a limit of two and their own prompt. Leave them alone.
			elseif R:IsPlanHidden(name) then
				hidden = hidden + 1
			else
				table.insert(out, { index = i, name = name, key = name:lower(), sub = sub,
					rank = R:RankNumber(sub) or 1, cost = okC and tonumber(cost) or 0, id = name .. "|" .. sub })
			end
		end
	end
	return out, listed > 0 and understood == 0, hidden
end

-- "Available" has to be ticked in the trainer's filter for any of this to
-- work. Tick it if it isn't, and put it back afterwards.
local function showAvailable()
	local v = R:GetTrainerFilter("available")
	local was = { on = v and v ~= 0 or false, like = v, known = v ~= nil or type(_G.GetTrainerServiceTypeFilter) == "function" }
	if was.known and not was.on then R:SetTrainerFilter("available", true, v) end
	return was
end
local function restoreAvailable(was)
	if was and was.known and not was.on then R:SetTrainerFilter("available", false, was.like) end
end

local function label(it) return it.sub ~= "" and (it.name .. "  |cff9a8f80" .. it.sub .. "|r") or it.name end

-------------------------------------------------
-- Panel
-------------------------------------------------

local armed   -- "click again" is showing

local function refresh()
	if not panel or not panel:IsShown() then return end
	armed = nil
	panel.list = nil
	if buyer then
		panel.button:SetLabel(("Training... %d"):format(buyer.count))
		panel.button:SetActive(false)
		panel.info:SetText("")
		panel.cost:SetText("")
		return
	end
	local was = showAvailable()
	local list, unreadable, hidden = available()
	restoreAvailable(was)
	panel.unreadable = unreadable

	if unreadable then
		panel.button:SetLabel("Can't read this trainer")
		panel.button:SetActive(false)
		panel.cost:SetText("")
		panel.info:SetText("Type /rankle trainerdebug and send the text with your bug report.")
		return
	end
	if #list == 0 then
		panel.button:SetLabel("Nothing to train")
		panel.button:SetActive(false)
		panel.cost:SetText("")
		panel.info:SetText(hidden > 0 and (R:Plural(hidden, "hidden rank") .. " left alone.")
			or "|cff7acc78You have everything for your level.|r")
		return
	end

	local buy, spent, skip = R:SpendingOrder(list, R:Spendable())
	local total = 0
	for _, it in ipairs(list) do total = total + it.cost end
	panel.list = { buy = buy, skip = skip, hidden = hidden, spent = spent }
	panel.button:SetActive(#buy > 0)
	panel.button:SetLabel(#skip == 0 and ("Train all %d"):format(#list) or ("Train %d of %d"):format(#buy, #list))
	panel.cost:SetText(R:FormatMoney(total) or "free")
	local keep = tonumber(R.db.reserve) or 0
	if #skip > 0 then
		panel.info:SetText(#buy == 0 and (keep > 0 and ("Not without dipping into the %dg you're keeping."):format(keep) or "You can't afford any yet.")
			or "Not enough gold for all. Spells on your bars go first.")
	else
		panel.info:SetText(hidden > 0 and (R:Plural(hidden, "hidden rank") .. " left alone.") or "")
	end
end

local function tip()
	local l = panel.list
	if not l then return nil end
	local lines = { #l.buy > 0 and "Will train, in this order" or "Out of reach for now" }
	local function add(from, max)
		for i = 1, math.min(#from, max) do
			table.insert(lines, { label(from[i]), R:FormatMoney(from[i].cost) or "free" })
		end
		if #from > max then table.insert(lines, ("and %d more"):format(#from - max)) end
	end
	add(l.buy, 16)
	if #l.buy > 0 and #l.skip > 0 then
		table.insert(lines, " ")
		table.insert(lines, "|cffed6b61Can't afford yet|r")
	end
	add(l.skip, 8)
	return lines
end

-------------------------------------------------
-- Buying
-------------------------------------------------

local step

local function finish(reason)
	local b = buyer
	buyer = nil
	if not b then return end
	local left = open and select(3, R:SpendingOrder((available()), R:Spendable())) or {}
	restoreAvailable(b.filter)
	if b.count > 0 then
		R:Print(("%strained %s|r for %s."):format(R.COLOR.good, R:Plural(b.count, "rank"), R:FormatMoney(b.spent) or "nothing"))
	end
	if reason then
		R:Print("|cffff6060stopped|r -- " .. reason)
	elseif #left > 0 then
		local names = {}
		for i = 1, math.min(#left, 6) do table.insert(names, ("%s (%s)"):format(label(left[i]), R:FormatMoney(left[i].cost) or "?")) end
		local keep = tonumber(R.db.reserve) or 0
		R:Print(("not enough gold%s for: %s%s."):format(keep > 0 and (" (keeping %dg)"):format(keep) or "",
			table.concat(names, ", "), #left > 6 and (" and %d more"):format(#left - 6) or ""))
	elseif b.count == 0 then
		R:Print("nothing to train here.")
	end
	refresh()
	-- Learned ranks change what the planner should say.
	if open and b.count > 0 then R:After(0.6, function() if open and not buyer then R:ScanTrainer() end end) end
end

-- Up to about three seconds for the trainer to confirm.
local function waitFor(target, tries)
	if not buyer then return end
	local still = false
	for _, s in ipairs((available())) do if s.id == target.id then still = true break end end
	if not open then
		finish("the trainer window closed.")
	elseif not still then
		buyer.count, buyer.spent = buyer.count + 1, buyer.spent + target.cost
		refresh()
		step()
	elseif tries >= 12 then
		finish("the trainer didn't accept the purchase. Train by hand, and please report it.")
	else
		R:After(0.25, function() waitFor(target, tries + 1) end)
	end
end

step = function()
	if not buyer then return end
	if not open then finish("the trainer window closed."); return end
	local target = R:SpendingOrder((available()), R:Spendable())[1]
	if not target or buyer.count >= 100 then finish(); return end
	local ok = pcall(_G.BuyTrainerService, target.index)
	if not buyer then return end
	if not ok then finish("the client refused the purchase. Train by hand."); return end
	R:After(0.25, function() waitFor(target, 1) end)
end

function R:TrainAll()
	if buyer then return end
	if not open or not R:IsMyClassTrainer() then
		R:Print("open your class trainer first.")
	elseif type(_G.BuyTrainerService) ~= "function" then
		R:Print("this client doesn't let addons buy from trainers.")
	elseif panel and panel.unreadable then
		R:Print("Rankle can't read this trainer. Run |cfff2e6c8/rankle trainerdebug|r here and send the text with your bug report.")
	else
		buyer = { count = 0, spent = 0, filter = showAvailable() }
		refresh()
		step()
	end
end

local function clicked()
	if R.db.trainConfirm and not armed then
		local mine = {}
		armed = mine
		panel.button:SetLabel("Click again to buy")
		R:After(4, function() if armed == mine then refresh() end end)
		return
	end
	U.hideTip()
	R:TrainAll()
end

-------------------------------------------------
-- Showing the panel
-------------------------------------------------

local function build()
	local f = CreateFrame("Frame", "RankleTrainAll", UIParent)
	f:SetSize(224, 104)
	f:EnableMouse(true)
	U.fill(f, C.bg):SetAllPoints()
	U.border(f, { 1, 1, 1, 0.16 })
	f:Hide()
	pcall(table.insert, UISpecialFrames, "RankleTrainAll")

	local title = U.text(f, 12, C.gold)
	title:SetPoint("TOPLEFT", 12, -10)
	title:SetText("Rankle")
	f.cost = U.text(f, 12, C.text)
	f.cost:SetPoint("TOPRIGHT", -32, -10)
	f.cost:SetJustifyH("RIGHT")
	U.closeButton(f, function() f:Hide() end, 20):SetPoint("TOPRIGHT", -6, -6)

	f.button = U.button(f, "Train all", 200, clicked, "primary")
	f.button:SetPoint("TOPLEFT", 12, -32)
	f.button.tip = tip
	f.info = U.text(f, 11, C.dim, 200, true)
	f.info:SetPoint("TOPLEFT", 12, -64)
	return f
end

-- Attached to the trainer window so it closes with it. Hunter pet training
-- borrows that window without ever announcing it has closed.
local hooked
local function place()
	panel:ClearAllPoints()
	local tf = _G.ClassTrainerFrame
	if tf and tf.IsShown and tf:IsShown() then
		panel:SetParent(tf)
		panel:SetPoint("TOPLEFT", tf, "TOPRIGHT", 6, -24)
		if hooked ~= tf and tf.HookScript then
			hooked = tf
			tf:HookScript("OnHide", function()
				open = false
				if panel then panel:Hide() end
			end)
		end
	else
		panel:SetParent(UIParent)
		panel:SetPoint("LEFT", UIParent, "LEFT", 420, 120)
	end
	panel:SetFrameStrata("HIGH")
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "TRAINER_SHOW", "TRAINER_CLOSED", "TRAINER_UPDATE", "PLAYER_MONEY" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event)
	if event == "TRAINER_SHOW" then
		open = true
		if panel then panel:Hide() end
		-- The trainer window finishes building a moment after the event.
		R:After(0.35, function()
			if not open or not R.db or buyer then return end
			local ok, mine = pcall(R.IsMyClassTrainer, R)
			if not ok or not mine then return end
			R:ScanTrainer()
			if not R.db.trainAllButton then return end
			panel = panel or build()
			place()
			panel:Show()
			pcall(refresh)
		end)
	elseif event == "TRAINER_CLOSED" then
		open = false
		if panel then panel:Hide() end
	elseif open and not buyer then
		-- Rankle's own filter changes fire an update too. Ignore those.
		if event == "TRAINER_UPDATE" and GetTime() - (R.filterTouched or 0) < 0.5 then return end
		pcall(refresh)
	end
end)

-------------------------------------------------
-- /rankle trainerdebug
-------------------------------------------------

local function describe(...)
	local parts = {}
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if type(v) == "string" then table.insert(parts, ("%q"):format(v))
		elseif type(v) == "table" then
			local keys = {}
			for k, val in pairs(v) do if #keys < 12 then table.insert(keys, tostring(k) .. "=" .. tostring(val)) end end
			table.insert(parts, "{" .. table.concat(keys, ", ") .. "}")
		else table.insert(parts, tostring(v)) end
	end
	return table.concat(parts, ", ")
end

function R:TrainerDebug()
	local L = {}
	local function add(...) table.insert(L, (...)) end
	local function call(name, fn, ...)
		if type(fn) ~= "function" then add(name .. ": missing") else add(name .. ": " .. describe(pcall(fn, ...))) end
	end
	add(("Rankle %s trainer debug"):format(R.VERSION))
	call("GetBuildInfo", _G.GetBuildInfo)
	call("GetLocale", _G.GetLocale)
	add("trainer open: " .. tostring(open))
	call("IsTradeskillTrainer", _G.IsTradeskillTrainer)
	call("C_Trainer.GetTrainerType", C_Trainer and C_Trainer.GetTrainerType)
	if Enum and Enum.TrainerType then add("Enum.TrainerType: " .. describe(Enum.TrainerType)) end
	add("Rankle thinks it's yours: " .. describe(pcall(R.IsMyClassTrainer, R)))
	for _, t in ipairs({ "available", "unavailable", "used" }) do call("filter " .. t, _G.GetTrainerServiceTypeFilter, t) end
	call("GetNumTrainerServices", _G.GetNumTrainerServices)
	local ok, n = pcall(_G.GetNumTrainerServices or error)
	for i = 1, math.min(ok and tonumber(n) or 0, 25) do
		call(("[%d] info"):format(i), _G.GetTrainerServiceInfo, i)
		call("    level", _G.GetTrainerServiceLevelReq, i)
		call("    cost", _G.GetTrainerServiceCost, i)
		call("    tooltip", C_TooltipInfo and C_TooltipInfo.GetTrainerService, i)
	end
	local text = table.concat(L, "\n")
	U.showText("Trainer debug", "Ctrl+C to copy, then send it with your bug report.", text)
	return text
end
