-- Rankle - Pages.lua
-- The Skills and Pet tabs, and the strip that points at your nearest
-- trainer. Each is a function that fills a page and gives it .Refresh().

local ADDON_NAME, R = ...
local U, C = R.UI, R.UI.C
local paint = U.paint

R.PAGES = {}

local UNKNOWN = "Interface\\Icons\\INV_Misc_QuestionMark"

-------------------------------------------------
-- Nearest trainer strip
-------------------------------------------------

-- "Nearest  Einris Brightspear, Stormwind City   [<] [>] [Show on map]"
function R:BuildTrainerStrip(parent, width)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width, 24)
	U.fill(f, C.bar):SetAllPoints()
	local text = U.text(f, 12, C.text, width - 168)
	text:SetPoint("LEFT", 8, 0)
	local list, at = {}, 1

	local pin = U.button(f, "Show on map", 96, function() R:Pin(list[at]) end)
	pin:SetPoint("RIGHT")
	local nextOne, prev
	local function step(d) return function() at = (at - 1 + d) % #list + 1; f.Draw() end end
	nextOne = U.button(f, ">", 24, step(1))
	nextOne:SetPoint("RIGHT", pin, "LEFT", -4, 0)
	prev = U.button(f, "<", 24, step(-1))
	prev:SetPoint("RIGHT", nextOne, "LEFT", -2, 0)
	nextOne.tip = { "Next trainer", "Your class trainers, nearest first." }
	prev.tip = { "Previous trainer" }

	function f.Draw()
		local p = list[at]
		if not p then
			text:SetText(paint(C.dim, "No trainers known for your class yet."))
		else
			local d = R:DistanceText(p)
			text:SetText(paint(C.dim, at == 1 and p.yards and "Nearest  " or "Trainer  ") .. p.name
				.. paint(C.dim, ", " .. R:ZoneName(p) .. (d ~= "" and ("  " .. d) or "")))
		end
		pin:SetActive(p ~= nil)
		nextOne:SetActive(#list > 1)
		prev:SetActive(#list > 1)
	end
	function f.Refresh()
		local current = list[at] and list[at].name
		list = R:ClassTrainers()
		-- Keep showing the one you stepped to, even if the order has moved.
		local found = 1
		if at > 1 then for i, p in ipairs(list) do if p.name == current then found = i end end end
		at = found
		f.Draw()
	end
	return f
end

-------------------------------------------------
-- Skills: weapons and professions
-------------------------------------------------

local TALL = 42

local function twoLineRow(parent, width)
	return function()
		local r = CreateFrame("Frame", nil, parent)
		r:SetSize(width, TALL)
		U.fill(r, { 1, 1, 1, 0.025 }):SetAllPoints()
		r.edge = U.fill(r, C.gold, "ARTWORK")
		r.edge:SetWidth(2)
		r.edge:SetPoint("TOPLEFT")
		r.edge:SetPoint("BOTTOMLEFT")
		r.icon = U.icon(r, 26)
		r.icon:SetPoint("LEFT", 10, 0)
		r.name = U.text(r, 13, C.text, 330)
		r.name:SetPoint("TOPLEFT", 46, -6)
		r.note = U.text(r, 11, C.dim, 330)
		r.note:SetPoint("TOPLEFT", 46, -23)
		r.right = U.text(r, 12, C.dim)
		r.right:SetJustifyH("RIGHT")
		r.act = U.button(r, "Show on map", 96, function() if r.onAct then r.onAct() end end)
		r.act:SetPoint("RIGHT", -8, 0)
		function r.Fill(item)
			r.edge:SetColorTexture(unpack(item.color))
			r.icon:SetTexture(item.icon or UNKNOWN)
			pcall(r.icon.SetDesaturated, r.icon, item.muted or false)
			r.icon:SetAlpha(item.muted and 0.7 or 1)
			local room = item.act and width - 220 or width - 130   -- the button and price need more than a number does
			r.name:SetWidth(room)
			r.note:SetWidth(room)
			r.name:SetText(item.name)
			r.name:SetTextColor(unpack(item.muted and C.dim or C.text))
			r.note:SetText(item.note or "")
			if item.extra then   -- nice to have: only if there's room for it
				r.note:SetText((item.note or "") .. item.extra)
				if (tonumber(r.note:GetStringWidth()) or 0) > room - 4 then r.note:SetText(item.note or "") end
			end
			r.right:SetText(item.right or "")
			r.right:ClearAllPoints()
			r.right:SetPoint("RIGHT", item.act and -114 or -12, 0)
			r.act:SetShown(item.act and true or false)
			r.onAct = item.act
		end
		return r
	end
end

local function section(c, width)
	local h = CreateFrame("Frame", nil, c)
	h:SetSize(width, 40)
	h.name = U.text(h, 14, C.text)
	h.name:SetPoint("TOPLEFT", 0, 0)
	h.note = U.text(h, 11, C.dim, width)
	h.note:SetPoint("TOPLEFT", 0, -20)
	return h
end

local function buildSkills(page, width)
	local s = U.scroll(page, width)
	s:SetPoint("TOPLEFT", 16, -12)
	s:SetPoint("BOTTOMRIGHT", -30, 12)
	local c = s.child
	local weapons, profs = section(c, width), section(c, width)
	weapons.name:SetText("Weapon skills")
	profs.name:SetText("Professions")
	local rows = U.pool(twoLineRow(c, width))

	function page.Refresh()
		rows.start()
		local y = 0
		local function put(f, h) f:ClearAllPoints(); f:SetPoint("TOPLEFT", 0, -y); y = y + h end
		local function row(item) local r = rows.next(); r.Fill(item); put(r, TALL + 3) end

		local mine = R:Professions()
		profs.note:SetText(#mine == 0 and "You haven't learned any yet." or "When one stops going up, this is who teaches the next tier.")
		put(profs, 42)
		for _, p in ipairs(mine) do
			local note, at = nil, p.place
			local where = at and (("%s, %s"):format(at.name, R:ZoneName(at))) or p.text or "find a trainer"
			local what = p.next and (p.next .. (p.how and " " .. p.how or ""))
			if p.capped then note = what .. ": " .. where
			elseif p.ready then note = paint(C.gold, what .. ": ") .. where
			elseif p.next then note = ("%s opens at %d"):format(p.next, p.opens)
			else note = "Top tier" end
			local go = p.ready and at ~= nil
			local skill = ("%d / %d"):format(p.rank, p.max)
			row({ name = p.name .. (p.capped and paint(C.bad, "  stopped at " .. p.max) or paint(C.dim, "  " .. (go and skill or p.tier))),
				icon = p.icon, note = note,
				extra = go and (p.tooLow and paint(C.bad, "  needs level " .. p.level) or "  " .. R:DistanceText(at)) or nil,
				color = p.capped and C.bad or p.ready and C.gold or C.faint,
				right = go and (R:FormatMoney(p.cost) or "") or skill,
				act = go and function() R:Pin(at) end or nil })
		end

		y = y + 18
		local list, missing = R:WeaponSkills(), 0
		for _, w in ipairs(list) do if not w.known then missing = missing + 1 end end
		weapons.note:SetText(missing == 0 and paint(C.good, "You know every weapon your class can use.")
			or ("%d of %d still to learn. Different masters teach different weapons."):format(missing, #list))
		put(weapons, 42)
		for _, w in ipairs(list) do
			local p = w.places and w.places[1]
			local d = p and R:DistanceText(p) or ""
			row({ name = w.name, icon = R:SpellIcon(w.id), muted = w.known or w.tooLow,
				color = w.known and C.good or w.tooLow and C.faint or C.gold,
				note = w.known and "Learned"
					or p and (("%s, %s"):format(p.name, R:ZoneName(p)) .. (d ~= "" and ("  " .. d) or "")
						.. (w.tooLow and paint(C.bad, "  needs level " .. w.level) or ""))
					or "No master known on your side",
				right = w.known and (w.rank and w.max and ("%d / %d"):format(w.rank, w.max) or "")
					or R:FormatMoney(w.cost) or "",
				act = p and function() R:Pin(p) end or nil })
		end
		rows.stop()
		s.Resize(y + 6)
	end
end
table.insert(R.PAGES, { "skills", "Skills", buildSkills })

-------------------------------------------------
-- Pet (hunters only)
-------------------------------------------------

local function buildPet(page, width)
	local top = U.text(page, 12, C.dim, width, true)
	top:SetPoint("TOPLEFT", 16, -14)
	local s = U.scroll(page, width)
	s:SetPoint("TOPLEFT", 16, -52)
	s:SetPoint("BOTTOMRIGHT", -30, 12)
	local c = s.child
	local heads = U.pool(function()
		local h = CreateFrame("Frame", nil, c)
		h:SetSize(width, 32)
		h.name = U.text(h, 13, C.text)
		h.name:SetPoint("BOTTOMLEFT", 2, 7)
		local line = U.fill(h, C.line, "ARTWORK")
		line:SetHeight(1)
		line:SetPoint("BOTTOMLEFT")
		line:SetPoint("BOTTOMRIGHT")
		return h
	end)
	local rows = U.pool(function()
		local r = CreateFrame("Button", nil, c)
		r:SetSize(width, 28)
		r.edge = U.fill(r, C.gold, "ARTWORK")
		r.edge:SetWidth(2)
		r.edge:SetPoint("TOPLEFT", 0, -4)
		r.edge:SetPoint("BOTTOMLEFT", 0, 4)
		r.icon = U.icon(r, 20)
		r.icon:SetPoint("LEFT", 10, 0)
		r.name = U.text(r, 13, C.text)
		r.name:SetPoint("LEFT", 40, 0)
		r.rank = U.text(r, 12, C.dim, 70)
		r.rank:SetPoint("RIGHT", -146, 0)
		r.rank:SetJustifyH("RIGHT")
		r.cost = U.text(r, 12, C.dim, 134)
		r.cost:SetPoint("RIGHT", -8, 0)
		r.cost:SetJustifyH("RIGHT")
		r:SetScript("OnEnter", function(self)
			if not GameTooltip or not GameTooltip.SetSpellByID then return end
			R.drawingTooltip = true
			pcall(function()
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetSpellByID(self.id)
				GameTooltip:Show()
			end)
			R.drawingTooltip = false
		end)
		r:SetScript("OnLeave", U.hideTip)
		return r
	end)

	function page.Refresh()
		local list, seen = R:PetSkills()
		heads.start(); rows.start()
		top:SetText(seen and "From a pet trainer. You learn these, then teach them to a pet with Beast Training."
			or paint(C.gold, "Open Beast Training once") .. " so Rankle can see which of these you already know. Until then they all show as not learned.")
		local y, group = 0, nil
		for _, it in ipairs(list or {}) do
			local g = it.status == "future" and "Level " .. it.level or it.status == "ready" and "Ready to learn" or "Learned"
			if g ~= group then
				group = g
				local h = heads.next()
				h:ClearAllPoints()
				h:SetPoint("TOPLEFT", 0, -y)
				h.name:SetText(g)
				y = y + 32
			end
			local r = rows.next()
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, -y)
			r.id = it.id
			r.edge:SetColorTexture(unpack(it.status == "ready" and C.gold or it.status == "trained" and C.good or C.faint))
			r.icon:SetTexture(R:SpellIcon(it.id) or UNKNOWN)
			pcall(r.icon.SetDesaturated, r.icon, it.status ~= "ready")
			r.name:SetText(it.name)
			r.name:SetTextColor(unpack(it.status == "trained" and C.dim or C.text))
			r.rank:SetText("Rank " .. it.rank)
			r.cost:SetText(it.status == "trained" and paint(C.good, "learned") or R:FormatPrice(it.cost, true) or "")
			y = y + 28
		end
		heads.stop(); rows.stop()
		s.Resize(y + 6)
	end
end
table.insert(R.PAGES, { "pet", "Pet", buildPet, function() return R:PlayerClass() == "HUNTER" end })
