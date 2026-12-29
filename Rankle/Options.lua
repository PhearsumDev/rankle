-- Rankle - Options.lua
-- The settings themselves, built once and shown in two places: the Settings
-- tab of Rankle's window, and Options > AddOns > Rankle. Also the one-time
-- notice about bars being changed.

local ADDON_NAME, R = ...
local U, C = R.UI, R.UI.C

-- Returns a frame with .Refresh(), and its height.
function R:BuildSettings(parent, width)
	local f = CreateFrame("Frame", nil, parent)
	f:SetPoint("TOPLEFT")
	local y, all = 0, {}

	local function group(name)
		if y > 0 then y = y + 14 end
		local h = U.text(f, 14, C.gold)
		h:SetPoint("TOPLEFT", 0, -y)
		h:SetText(name)
		y = y + 26
	end
	local function put(w)
		w:SetPoint("TOPLEFT", 0, -y)
		y = y + w:GetHeight() + 6
		table.insert(all, w)
		return w
	end
	local function check(key, name, desc, invert)
		return put(U.check(f, name, desc, width,
			function() if invert then return not R.db[key] end return R.db[key] end,
			function(v)
				if invert then v = not v end
				R.db[key] = v
				R:Changed()
			end))
	end
	local function step(key, name, values, format)
		put(U.stepper(f, name, math.min(width, 420), values, format,
			function() return tonumber(R.db[key]) or values[1] end,
			function(v) R.db[key] = v; R:Changed() end))
	end

	group("When you learn a rank")
	check("autoFix", "Put new ranks on my bars", "Swaps the old rank for the new one, in the same slot and in your macros. Ignored ranks are left alone.")
	check("announceFix", "Tell me what was replaced")

	group("At your class trainer")
	check("trainAllButton", "Show the Train all button")
	check("trainConfirm", "Ask for a second click before buying")
	step("reserve", "Always keep this much gold", { 0, 1, 2, 5, 10, 20, 50, 100, 200, 500 },
		function(v) return v == 0 and "nothing" or v .. " gold" end)

	group("When you cast an old rank")
	check("enabled", "Warn me in chat")
	check("sound", "Play a sound too")
	step("throttle", "Repeat a warning after", { 5, 10, 20, 30, 60, 120, 300 }, function(v) return v .. " sec" end)
	check("checkBars", "Check my bars for old ranks at login")

	group("Reminders")
	check("planAlerts", "Tell me what's new when I level")
	check("cityReminder", "Remind me at inns and cities", "One chat line if ranks are waiting. It won't repeat until something changes.")
	check("profCap", "Tell me when a profession stops going up", "When you're at 75, 150 or 225 and need to learn the next tier.")
	check("tooltipLine", "Add the next rank to spell tooltips", "Shows its level and price, or warns that a button holds an old rank.")
	check("quietLogin", "Say hello at login", nil, true)

	y = y + 14
	local about = U.text(f, 11, C.dim, width, true)
	about:SetPoint("TOPLEFT", 0, -y)
	about:SetText(("Rankle %s by PhearsumDev. Spell levels from client build %s, prices from your own trainer, and from Wowhead until you visit one.\nCommands: /rankle, /rankle skills, /rankle where, /rankle bars, /rankle fix. Reporting a bug? /rankle trainerdebug and /rankle status help a lot.")
		:format(R.VERSION, R.DATA_BUILD))
	y = y + 48

	f:SetSize(width, y)
	function f.Refresh() for _, w in ipairs(all) do w.Refresh() end end
	return f, y
end

-------------------------------------------------
-- Options > AddOns > Rankle
-------------------------------------------------

local function register()
	if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
	local page = CreateFrame("Frame", "RankleOptions")
	page:Hide()
	local panel
	page:SetScript("OnShow", function()
		if not panel then
			local open = U.button(page, "Open Rankle", 130, function() R:ToggleWindow("train") end, "primary")
			open:SetPoint("TOPLEFT", 16, -16)
			local s = U.scroll(page, 560)
			s:SetPoint("TOPLEFT", 16, -56)
			s:SetPoint("BOTTOMRIGHT", -30, 12)
			local height
			panel, height = R:BuildSettings(s.child, 560)
			page.fit = function() s.Resize(height) end
		end
		panel.Refresh()
		page.fit()
	end)
	R:OnChange(function() if panel and page:IsVisible() then panel.Refresh() end end)
	local category = Settings.RegisterCanvasLayoutCategory(page, "Rankle")
	Settings.RegisterAddOnCategory(category)
end

-------------------------------------------------
-- First run
-------------------------------------------------
-- Rankle changes your action bars without being asked, so it says so once,
-- up front, with the off switch right there.

local function intro()
	if R.db.introSeen or not R.hasRanks then return end
	local f = U.window("RankleIntro", 400, 190)
	f:SetFrameStrata("DIALOG")
	local logo = f:CreateTexture(nil, "ARTWORK")
	logo:SetSize(28, 28)
	logo:SetPoint("TOPLEFT", 18, -18)
	logo:SetTexture("Interface\\AddOns\\" .. ADDON_NAME .. "\\icon")
	local title = U.text(f, 16, C.text)
	title:SetPoint("LEFT", logo, "RIGHT", 10, 0)
	title:SetText("Rankle keeps your bars up to date")
	local body = U.text(f, 12, C.dim, 364, true)
	body:SetPoint("TOPLEFT", 18, -58)
	body:SetText("When you learn a new rank, Rankle puts it where the old one was on your action bars and in your macros. If you use lower ranks on purpose, ignore them under |cffecebe3/rankle bars|r and they'll stay put.")
	local keep = U.button(f, "Sounds good", 130, function() f:Hide() end, "primary")
	keep:SetPoint("BOTTOMRIGHT", -16, 16)
	local off = U.button(f, "Leave my bars alone", 160, function()
		R.db.autoFix = false
		R:Changed()
		f:Hide()
	end)
	off:SetPoint("RIGHT", keep, "LEFT", -8, 0)
	f:SetScript("OnHide", function() R.db.introSeen = true end)   -- Esc counts too
	f:Show()
end

local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
	pcall(register)
	R:After(6, function() if not InCombatLockdown() then pcall(intro) end end)
end)
