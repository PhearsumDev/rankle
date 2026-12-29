-- Rankle - Window.lua
-- The Rankle window, and its Training and Bars tabs. Skills and Pet are in
-- Pages.lua, Settings in Options.lua.

local ADDON_NAME, R = ...
local U, C = R.UI, R.UI.C

local W, H = 580, 670
local INNER = W - 32          -- content width
local LIST = INNER - 14       -- list width, leaving room for the scrollbar

local win, filterTab, search

local hex, paint = U.hex, U.paint

local function classColor(class)
	local rc = _G.RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if rc then return { rc.r, rc.g, rc.b } end
	return C.gold
end

local pool, icon = U.pool, U.icon

-------------------------------------------------
-- Training
-------------------------------------------------

local ROW, HEAD = 28, 34

local LOOK = {
	ready     = { C.gold, C.text },
	elsewhere = { C.quest, C.text },
	future    = { { 0.30, 0.32, 0.37 }, C.text },
	trained   = { C.good, C.dim },
	talent    = { C.talent, C.dim },
}
local SOURCE = {
	quest = "from a quest", book = "from a book", absent = "not sold here",
}

local schoolIcons
local function iconFor(it)
	if it.icon then return it.icon end
	local tex = R:SpellIcon(it.spellID) or R:SpellIcon(it.knownID)
	if tex then return tex end
	if not schoolIcons then
		schoolIcons = {}
		if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookSkillLineInfo then
			local ok, n = pcall(C_SpellBook.GetNumSpellBookSkillLines)
			for i = 1, ok and tonumber(n) or 0 do
				local okI, info = pcall(C_SpellBook.GetSpellBookSkillLineInfo, i)
				if okI and info and info.name then schoolIcons[info.name] = info.iconID end
			end
		end
	end
	return schoolIcons[it.tab] or "Interface\\Icons\\INV_Misc_Book_09"
end

local function rowTip(row)
	local it = row.item
	if not GameTooltip then return end
	R.drawingTooltip = true      -- keeps Rankle's own tooltip line out of this one
	pcall(function()
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:ClearLines()
		-- The game's tooltip for this exact rank, when its ID is known: from
		-- your spellbook, or from your trainer once Rankle has read it.
		local real = false
		if it.spellID and GameTooltip.SetSpellByID then
			local ok = pcall(GameTooltip.SetSpellByID, GameTooltip, it.spellID)
			local okN, n = pcall(GameTooltip.NumLines, GameTooltip)
			real = ok and okN and (tonumber(n) or 0) > 0
		end
		if real then
			GameTooltip:AddLine(" ")
		else
			GameTooltip:ClearLines()
			GameTooltip:AddLine(it.name, unpack(C.text))
		end
		local function add(s, c) GameTooltip:AddLine(s, c[1], c[2], c[3], true) end
		add((it.single and "" or ("Rank %d, "):format(it.rank)) .. ("level %d, %s"):format(it.level, it.tab), C.dim)
		if it.status == "trained" then add("You know this", C.good)
		elseif it.status == "talent" then add("Needs its talent first", C.talent)
		elseif it.source == "quest" then add("Taught by a class quest, not sold. Your class trainer can point you to it.", C.quest)
		elseif it.source == "book" then add("Taught by a book that drops in a dungeon or raid. No trainer sells it.", C.quest)
		elseif it.source == "absent" then add("Your trainer doesn't list this one.", C.quest)
		else
			local money = R:FormatPrice(it.cost, it.estimate)
			add((it.status == "ready" and "Ready to train" or ("%d levels away"):format(it.level - R:PlayerLevel()))
				.. (money and ("   " .. money) or ""), it.status == "ready" and C.gold or C.dim)
			if it.onBars then add("On your action bars", C.dim) end
			if it.estimate then add("Price is approximate until you visit your class trainer", C.faint) end
		end
		add(it.hidden and "Right-click to show it again" or "Right-click to hide this spell", C.faint)
		GameTooltip:Show()
	end)
	R.drawingTooltip = false
end

local function buildTraining(page)
	-- Headline: how many, how much, what's next.
	local big = U.text(page, 34, C.gold)
	big:SetPoint("TOPLEFT", 16, -10)
	local line1 = U.text(page, 14, C.text)
	local line2 = U.text(page, 12, C.dim)
	local next1 = U.text(page, 14, C.text)
	next1:SetPoint("TOPRIGHT", -16, -12)
	next1:SetJustifyH("RIGHT")
	local next2 = U.text(page, 12, C.dim)
	next2:SetPoint("TOPRIGHT", -16, -32)
	next2:SetJustifyH("RIGHT")

	-- Your gold against what's ready.
	local meter = CreateFrame("Frame", nil, page)
	meter:SetSize(INNER, 4)
	meter:SetPoint("TOPLEFT", 16, -56)
	U.fill(meter, C.raised):SetAllPoints()
	local meterFill = U.fill(meter, C.gold, "ARTWORK")
	meterFill:SetPoint("TOPLEFT")
	meterFill:SetPoint("BOTTOMLEFT")

	-- One column per level: how much there is to learn, what you've got.
	local strip = CreateFrame("Frame", nil, page)
	strip:SetSize(INNER, 62)
	strip:SetPoint("TOPLEFT", 16, -70)
	local colW, BARS = INNER / R.MAX_LEVEL, 46
	local cols = {}
	local base = U.fill(strip, C.line, "ARTWORK")
	base:SetHeight(1)
	base:SetPoint("TOPLEFT", 0, -BARS)
	base:SetPoint("TOPRIGHT", 0, -BARS)
	local marker = U.fill(strip, { 1, 1, 1, 0.10 }, "BACKGROUND")
	marker:SetSize(colW, BARS)
	for lvl = 1, R.MAX_LEVEL do
		local col = CreateFrame("Button", nil, strip)
		col:SetSize(colW, BARS + 14)
		col:SetPoint("TOPLEFT", (lvl - 1) * colW, 0)
		local hot = U.fill(col, { 1, 1, 1, 0.08 })
		hot:SetAllPoints()
		hot:Hide()
		col.rest = U.fill(col, { 0.30, 0.32, 0.37 }, "ARTWORK")
		col.have = U.fill(col, C.gold, "ARTWORK", 1)
		for _, t in ipairs({ col.rest, col.have }) do t:SetWidth(math.floor(colW) - 2) end
		col.have:SetPoint("BOTTOMLEFT", 1, 14)
		col.rest:SetPoint("BOTTOMLEFT", col.have, "TOPLEFT")
		if lvl % 10 == 0 then
			local n = U.text(strip, 10, C.faint, 24)
			n:SetJustifyH("CENTER")
			n:SetPoint("TOP", strip, "TOPLEFT", (lvl - 0.5) * colW, -BARS - 4)
			n:SetText(lvl)
		end
		col:SetScript("OnEnter", function(self)
			hot:Show()
			local b = page.sum and page.sum.byLevel[lvl]
			if not b then return end
			local lines = { "Level " .. lvl }
			local function add(n, s, c) if n > 0 then table.insert(lines, paint(c, n .. " " .. s)) end end
			add(b.trained, "learned", C.good)
			add(b.ready, "ready to train", C.gold)
			add(b.elsewhere, "from quests or books", C.quest)
			add(b.future, "to come", C.text)
			if #lines == 1 then table.insert(lines, "Nothing new at this level") end
			local money = R:FormatPrice(b.cost, b.estimate)
			if money then table.insert(lines, "Costs " .. money .. ((b.unpriced or 0) > 0 and " so far" or "")) end
			U.showTip(self, lines, "ANCHOR_TOP")
		end)
		col:SetScript("OnLeave", function() hot:Hide(); U.hideTip() end)
		col:SetScript("OnClick", function() if page.jump then page.jump(lvl) end end)
		cols[lvl] = col
	end

	-- Where to go for it
	local strip = R:BuildTrainerStrip(page, INNER)
	strip:SetPoint("TOPLEFT", 16, -140)

	-- Search and school filter
	local box = U.input(page, 150, "Search", function(t)
		search = t
		if page.sum then page.Refresh(); page.list.ScrollTo(0) end
	end)
	box:SetPoint("TOPLEFT", 16, -174)
	local schools = {}

	-- The list
	local list = U.scroll(page, LIST)
	list:SetPoint("TOPLEFT", 16, -208)
	list:SetPoint("BOTTOMRIGHT", -30, 38)
	page.list = list
	local empty = U.text(page, 13, C.dim, 380, true)
	empty:SetPoint("TOP", list, "TOP", 0, -60)
	empty:SetJustifyH("CENTER")

	local heads = pool(function()
		local h = CreateFrame("Frame", nil, list.child)
		h:SetSize(LIST, HEAD)
		h.name = U.text(h, 13, C.text)
		h.name:SetPoint("BOTTOMLEFT", 2, 7)
		h.note = U.text(h, 11, C.dim)
		h.note:SetPoint("LEFT", h.name, "RIGHT", 8, 0)
		h.cost = U.text(h, 11, C.dim)
		h.cost:SetPoint("BOTTOMRIGHT", -8, 7)
		h.cost:SetJustifyH("RIGHT")
		local r = U.fill(h, C.line, "ARTWORK")
		r:SetHeight(1)
		r:SetPoint("BOTTOMLEFT")
		r:SetPoint("BOTTOMRIGHT")
		return h
	end)
	local rows = pool(function()
		local r = CreateFrame("Button", nil, list.child)
		r:SetSize(LIST, ROW)
		r.hot = U.fill(r, { 1, 1, 1, 0.05 })
		r.hot:SetAllPoints()
		r.hot:Hide()
		r.edge = U.fill(r, C.gold, "ARTWORK")
		r.edge:SetWidth(2)
		r.edge:SetPoint("TOPLEFT", 0, -4)
		r.edge:SetPoint("BOTTOMLEFT", 0, 4)
		r.icon = icon(r, 20)
		r.icon:SetPoint("LEFT", 10, 0)
		r.name = U.text(r, 13, C.text)
		r.name:SetPoint("LEFT", 40, 0)
		r.note = U.text(r, 11, C.dim)
		r.note:SetPoint("LEFT", r.name, "RIGHT", 8, 0)
		r.rank = U.text(r, 12, C.dim, 60)
		r.rank:SetPoint("RIGHT", -146, 0)
		r.rank:SetJustifyH("RIGHT")
		r.cost = U.text(r, 12, C.dim, 134)
		r.cost:SetPoint("RIGHT", -8, 0)
		r.cost:SetJustifyH("RIGHT")
		pcall(r.RegisterForClicks, r, "RightButtonUp")
		r:SetScript("OnEnter", function(self) self.hot:Show(); rowTip(self) end)
		r:SetScript("OnLeave", function(self) self.hot:Hide(); U.hideTip() end)
		r:SetScript("OnClick", function(self, button)
			if button ~= "RightButton" then return end
			U.hideTip()
			local it = self.item
			R:SetPlanHidden(it.name, not it.hidden)
			if not it.hidden then
				R:Print(("hid %s. Rankle won't suggest or buy it. Tick |cfff2e6c8Hidden|r to bring it back."):format(it.name))
			end
		end)
		return r
	end)

	-- Footer: what to show, and how good the prices are.
	local shows = {}
	local function show(name, key)
		local c = U.check(page, name, nil, nil, function() return R.db[key] end,
			function(v) R.db[key] = v; page.Refresh() end)
		c.base = name
		table.insert(shows, c)
		return c
	end
	show("Learned", "planShowTrained")
	show("Talents", "planShowTalents")
	local hiddenBox = show("Hidden", "planShowHidden")
	local foot = U.text(page, 11, C.dim)
	foot:SetPoint("BOTTOMRIGHT", -16, 14)
	foot:SetJustifyH("RIGHT")

	local offsets = {}
	page.jump = function(lvl)
		-- The next level down the list that has something in it.
		for l = lvl, R.MAX_LEVEL do if offsets[l] then list.ScrollTo(offsets[l]); return end end
		list.ScrollTo(0)
	end

	function page.Refresh()
		local class, className = R:PlayerClass()
		local level = R:PlayerLevel()
		local _, tabs = R:ClassAbilities()
		local items, sum = R:BuildPlan({ tab = filterTab, search = search, showTrained = R.db.planShowTrained,
			showTalents = R.db.planShowTalents, showHidden = R.db.planShowHidden })
		page.sum = sum
		strip.Refresh()
		local cc = classColor(class)
		local nReady, spend = #sum.ready, R:Spendable()

		-- Headline
		big:SetText(nReady)
		big:SetTextColor(unpack(nReady > 0 and C.gold or C.faint))
		local bw = tonumber(big:GetStringWidth()) or 0
		if bw < 1 then bw = #tostring(nReady) * 20 end
		line1:ClearAllPoints()
		line1:SetPoint("TOPLEFT", 16 + bw + 10, -12)
		line2:ClearAllPoints()
		line2:SetPoint("TOPLEFT", 16 + bw + 10, -32)
		line1:SetText(nReady == 1 and "rank ready to train" or "ranks ready to train")
		local short = sum.readyCost - spend
		if nReady == 0 then
			line2:SetText("You're up to date for level " .. level .. ".")
		elseif sum.readyCost == 0 then
			line2:SetText("Open your class trainer once to see prices.")
		else
			line2:SetText((R:FormatPrice(sum.readyCost, sum.readyEstimate) or "") .. (sum.readyUnpriced > 0 and " so far" or " in all")
				.. (short > 0 and (paint(C.bad, "   short by ") .. R:FormatPrice(short, sum.readyEstimate)) or paint(C.good, sum.readyEstimate and "   you should have enough" or "   you can afford it")))
		end
		if sum.nextLevel then
			next1:SetText("Next at level " .. sum.nextLevel)
			local m = R:FormatPrice(sum.nextCost, sum.nextEstimate)
			next2:SetText(R:Plural(sum.nextCount, "rank") .. (m and ("   " .. m) or ""))
		else
			next1:SetText("Nothing further to train")
			next2:SetText("")
		end
		local frac = sum.readyCost > 0 and math.min(1, spend / sum.readyCost) or 0
		meter:SetShown(sum.readyCost > 0)
		meterFill:SetShown(frac > 0)
		meterFill:SetWidth(math.max(1, INNER * frac))
		meterFill:SetColorTexture(unpack(frac >= 1 and C.good or C.gold))

		-- Level strip
		local most = 1
		for l = 1, R.MAX_LEVEL do
			local b = sum.byLevel[l]
			most = math.max(most, b.trained + b.ready + b.future + b.elsewhere)
		end
		for l, col in ipairs(cols) do
			local b = sum.byLevel[l]
			local unit = (BARS - 4) / most
			local waiting, todo = b.ready + b.elsewhere, b.future
			-- Bottom part: learned, or gold if something here is waiting for you.
			local low, high = b.trained * unit, (waiting + todo) * unit
			col.have:SetShown(low > 0)
			col.have:SetHeight(math.max(low, 0.01))
			col.have:SetColorTexture(cc[1], cc[2], cc[3], 0.55)
			col.rest:SetShown(high > 0)
			col.rest:SetHeight(math.max(high, 0.01))
			if b.ready > 0 then col.rest:SetColorTexture(unpack(C.gold))
			elseif b.elsewhere > 0 then col.rest:SetColorTexture(unpack(C.quest))
			else col.rest:SetColorTexture(0.30, 0.32, 0.37, 1) end
		end
		marker:ClearAllPoints()
		marker:SetPoint("TOPLEFT", (math.min(level, R.MAX_LEVEL) - 1) * colW, 0)

		-- Schools
		local x = 16 + 150 + 10
		for i, tab in ipairs({ false, unpack(tabs) }) do
			local b = schools[i]
			if not b then
				b = U.textButton(page, 12, function(self)
					filterTab = self.tab
					page.Refresh()
					list.ScrollTo(0)
				end)
				b:SetHeight(24)
				schools[i] = b
			end
			b.tab = tab or nil
			b:SetLabel(tab or "All", 14)
			b:SetOn(filterTab == b.tab)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", x, -174)
			b:Show()
			x = x + b:GetWidth() + 2
		end
		for i = #tabs + 2, #schools do schools[i]:Hide() end

		-- List
		offsets = {}
		heads.start(); rows.start()
		local y, group = 0, nil
		local function header(name, note, cost)
			local h = heads.next()
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", 0, -y)
			h.name:SetText(name)
			h.note:SetText(note or "")
			h.cost:SetText(cost or "")
			y = y + HEAD
		end
		for _, it in ipairs(items) do
			local g = it.hidden and "level" .. it.level or it.status == "ready" and "ready"
				or it.status == "elsewhere" and "elsewhere" or "level" .. it.level
			if g ~= group then
				group = g
				if g == "ready" then header("Ready to train", "at your class trainer")
				elseif g == "elsewhere" then header("Not from a trainer", "quests and books you're high enough for")
				else
					offsets[it.level] = offsets[it.level] or y
					local gap, b = it.level - level, sum.byLevel[it.level]
					header("Level " .. it.level, gap > 0 and ("in " .. R:Plural(gap, "level")) or gap == 0 and "your level" or "",
						gap > 0 and b and R:FormatPrice(b.cost, b.estimate) or "")
				end
			end
			local r, look = rows.next(), LOOK[it.status]
			local muted = it.hidden or it.status == "trained" or it.status == "talent"
			r.item = it
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, -y)
			r.edge:SetColorTexture(unpack(it.hidden and C.faint or look[1]))
			r.icon:SetTexture(iconFor(it))
			pcall(r.icon.SetDesaturated, r.icon, muted or it.status == "future")
			r.icon:SetAlpha(it.status == "ready" and 1 or 0.7)
			r.name:SetText(it.name)
			r.name:SetTextColor(unpack(it.hidden and C.dim or look[2]))
			r.rank:SetText(it.single and "" or "Rank " .. it.rank)
			local note = it.hidden and paint(C.faint, "hidden")
				or it.status == "talent" and paint(C.talent, "talent")
				or it.status == "ready" and it.onBars and paint(C.gold, "on your bars")
				or it.status ~= "trained" and it.isNew and paint(C.good, "new") or ""
			r.note:SetText(note)
			r.cost:SetText(it.status == "trained" and paint(C.good, "learned")
				or it.source and paint(C.quest, SOURCE[it.source])
				or R:FormatPrice(it.cost, it.estimate, it.status == "ready" and "ffffffff" or hex(C.dim)) or "")
			y = y + ROW
		end
		heads.stop(); rows.stop()
		list.Resize(y + 6)

		empty:SetShown(#items == 0)
		if #items == 0 then
			empty:SetText(search and search ~= "" and ("Nothing to learn matches \"" .. search .. "\".")
				or #tabs == 0 and "Open your class trainer once. Rankle reads the full list, prices included, and remembers it."
				or filterTab and ("Nothing left to learn in " .. filterTab .. ".")
				or "Nothing left to learn. Every rank is yours.")
		end

		-- Footer
		local fx, n = 16, R:PlanHiddenCount()
		hiddenBox.label:SetText(n > 0 and ("Hidden (%d)"):format(n) or "Hidden")
		for _, c in ipairs(shows) do
			c.Fit()
			c.Refresh()
			c:ClearAllPoints()
			c:SetPoint("BOTTOMLEFT", fx, 9)
			fx = fx + c:GetWidth() + 14
		end
		foot:SetText(R:TrainerReading() and paint(C.good, "Prices from your trainer")
			or "~ Approximate until you visit your class trainer")
	end
end

-------------------------------------------------
-- Bars
-------------------------------------------------

local function buildBars(page)
	local s = U.scroll(page, LIST)
	s:SetPoint("TOPLEFT", 16, -10)
	s:SetPoint("BOTTOMRIGHT", -30, 12)
	local c = s.child

	local function heading(text)
		local h = U.text(c, 14, C.text)
		h:SetText(text)
		return h
	end
	local h1, h2, h3 = heading("Old ranks on your bars"), heading("Recent downranks"), heading("Ignored")
	local sub1, sub2, sub3 = U.text(c, 11, C.dim, LIST - 130, true), U.text(c, 11, C.dim, LIST, true), U.text(c, 11, C.dim, LIST, true)
	sub2:SetText("Lower ranks you've cast since logging in.")
	sub3:SetText("Rankle never warns about these or replaces them. Leave the rank empty to ignore every rank.")

	local fix = U.button(c, "Replace all", 110, function()
		R:ReportFix(R:FixOldRanks())
		page.Refresh()
	end, "primary")

	-- One row layout serves all three lists.
	local rows = pool(function()
		local r = CreateFrame("Frame", nil, c)
		r:SetSize(LIST, ROW)
		U.fill(r, { 1, 1, 1, 0.025 }):SetAllPoints()
		r.icon = icon(r, 20)
		r.icon:SetPoint("LEFT", 6, 0)
		r.name = U.text(r, 13, C.text, 300)
		r.name:SetPoint("LEFT", 36, 0)
		r.right = U.text(r, 11, C.dim)
		r.right:SetPoint("RIGHT", -10, 0)
		r.right:SetJustifyH("RIGHT")
		r.act = U.button(r, "Ignore rank", 92, function() if r.onAct then r.onAct() end end)
		r.act:SetHeight(20)
		r.act:SetPoint("RIGHT", -4, 0)
		r.del = U.closeButton(r, function() if r.onAct then r.onAct() end end, 20)
		r.del:SetPoint("RIGHT", -6, 0)
		return r
	end)

	local add
	local name = U.input(c, 220, "Spell name", nil, function() add() end)
	local rank = U.input(c, 70, "Rank", nil, function() add() end)
	pcall(rank.SetNumeric, rank, true)
	local said = U.text(c, 11, C.dim, LIST, true)
	add = function()
		local label, note = R:AddIgnore(name:GetText(), tonumber(rank:GetText()))
		if label then name:SetText(""); rank:SetText("") end
		said:SetText((label and ("Ignoring " .. label .. ". ") or "") .. (note or ""))
	end
	local addBtn = U.button(c, "Ignore", 80, function() add() end)
	-- Tab finishes a spell name from your spellbook.
	name:SetScript("OnTabPressed", function(self)
		local typed = (self:GetText() or ""):lower()
		local best
		for key, e in pairs(R.book or {}) do
			if typed ~= "" and key:sub(1, #typed) == typed and (not best or e.name < best) then best = e.name end
		end
		if best then self:SetText(best) end
		rank:SetFocus()
	end)

	function page.Refresh()
		local y = 0
		local function at(f, x, dy) f:ClearAllPoints(); f:SetPoint("TOPLEFT", x or 0, -(y + (dy or 0))) end
		local function row(item)
			local r = rows.next()
			at(r)
			r.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			r.name:SetText(item.text)
			r.right:SetText(item.right or "")
			r.act:SetShown(item.button and true or false)
			r.del:SetShown(item.remove and true or false)
			r.onAct = item.button or item.remove
			y = y + ROW + 2
		end
		rows.start()

		local combat = InCombatLockdown()
		local found = page.found or {}
		if not combat then
			found = R:ScanBars(nil, true)
			page.found = found
		end
		local macros = combat and {} or R:ScanMacros()
		local total = #macros
		for _, f in ipairs(found) do if not f.macro then total = total + 1 end end

		at(h1); at(sub1, 0, 21); at(fix, LIST - 112, 4)
		sub1:SetText(combat and "Bars can't be changed in combat."
			or total == 0 and paint(C.good, "All your bars and macros use your highest ranks.")
			or "Replacing puts your highest rank in the same slot.")
		fix:SetActive(total > 0 and not combat)
		fix:SetShown(total > 0)
		y = y + 44
		for _, f in ipairs(found) do
			if not f.macro then
				row({ icon = R:SpellIcon(f.id), text = ("%s  %s"):format(f.name, paint(C.bad, f.rank or "old rank"))
					.. paint(C.dim, "   you know ") .. paint(C.good, f.knownRank or "a higher one"), right = R:SlotLabel(f.slot) })
			end
		end
		for _, m in ipairs(macros) do
			row({ text = "Macro " .. tostring(m.name) .. paint(C.dim, "   " .. table.concat(m.changes, ", ")) })
		end

		y = y + 18
		at(h2); at(sub2, 0, 21)
		sub2:SetText(#R.recent == 0 and "None since you logged in." or "Lower ranks you've cast since logging in.")
		y = y + 44
		for _, e in ipairs(R.recent) do
			local ignored = R:IsIgnored(e.name, e.castNum)
			row({ icon = R:SpellIcon(e.spellID), text = ("%s  %s"):format(e.name, paint(C.bad, e.castRank or "lower rank"))
				.. (e.count > 1 and paint(C.dim, ("   %d times"):format(e.count)) or ""),
				right = ignored and "ignored" or "",
				button = not ignored and function() R:AddIgnore(e.name, e.castNum) end or nil })
		end

		y = y + 18
		at(h3); at(sub3, 0, 21)
		y = y + 44
		at(name); at(rank, 226); at(addBtn, 302)
		y = y + 30
		at(said)
		y = y + ((said:GetText() or "") ~= "" and 20 or 2)
		for _, e in ipairs(R:IgnoreRows()) do
			local known = R.book and R.book[e.key]
			row({ icon = known and R:SpellIcon(known.id), text = e.name .. paint(C.dim, "   " .. (e.rank and "Rank " .. e.rank or "every rank")),
				remove = function() R:RemoveIgnore(e.key, e.rank) end })
		end
		rows.stop()
		s.Resize(y + 8)
	end
end

-------------------------------------------------
-- Settings (contents in Options.lua)
-------------------------------------------------

local function buildSettings(page)
	local s = U.scroll(page, LIST)
	s:SetPoint("TOPLEFT", 16, -10)
	s:SetPoint("BOTTOMRIGHT", -30, 12)
	local panel, height = R:BuildSettings(s.child, LIST)
	function page.Refresh()
		panel.Refresh()
		s.Resize(height)
	end
end

-------------------------------------------------
-- The window
-------------------------------------------------

-- Key, title, builder, and optionally whether this character gets it.
local PAGES
local function pages()
	if PAGES then return PAGES end
	PAGES = { { "train", "Training", buildTraining } }
	for _, p in ipairs(R.PAGES) do if not p[4] or p[4]() then table.insert(PAGES, p) end end
	table.insert(PAGES, { "bars", "Bars", buildBars })
	table.insert(PAGES, { "settings", "Settings", buildSettings })
	return PAGES
end

local function build()
	local f = U.window("RankleWindow", W, H, "main")
	local bar = CreateFrame("Frame", nil, f)
	bar:SetPoint("TOPLEFT", 1, -1)
	bar:SetPoint("TOPRIGHT", -1, -1)
	bar:SetHeight(42)
	U.fill(bar, C.bar):SetAllPoints()
	local accent = U.fill(bar, classColor((R:PlayerClass())), "ARTWORK")
	accent:SetHeight(2)
	accent:SetPoint("TOPLEFT")
	accent:SetPoint("TOPRIGHT")

	local logo = bar:CreateTexture(nil, "ARTWORK")
	logo:SetSize(22, 22)
	logo:SetPoint("LEFT", 14, -1)
	logo:SetTexture("Interface\\AddOns\\" .. ADDON_NAME .. "\\icon")
	local title = U.text(bar, 16, C.text)
	title:SetPoint("LEFT", 44, -1)
	title:SetText("Rankle")
	U.closeButton(bar, function() f:Hide() end):SetPoint("RIGHT", -10, -1)

	f.pages, f.tabs = {}, {}
	local x = 120
	for _, p in ipairs(pages()) do
		local key = p[1]
		local b = U.textButton(bar, 13, function() f.Select(key) end)
		b:SetHeight(40)
		b:SetLabel(p[2], 22)
		b:SetPoint("TOPLEFT", x, -2)
		x = x + b:GetWidth() + 2
		f.tabs[key] = b
	end

	function f.Select(key)
		if not f.tabs[key] then key = "train" end
		f.current = key
		for _, p in ipairs(pages()) do
			local k = p[1]
			if k == key and not f.pages[k] then
				local page = CreateFrame("Frame", nil, f)
				page:SetPoint("TOPLEFT", 0, -43)
				page:SetPoint("BOTTOMRIGHT")
				f.pages[k] = page
				p[3](page, LIST)
			end
			if f.pages[k] then f.pages[k]:SetShown(k == key) end
			f.tabs[k]:SetOn(k == key)
		end
		f.pages[key].Refresh()
	end

	-- Taller or shorter, from the bottom-right corner.
	pcall(f.SetResizable, f, true)
	pcall(f.SetResizeBounds, f, W, 460, W, 1100)
	local grip = CreateFrame("Button", nil, f)
	grip:SetSize(14, 14)
	grip:SetPoint("BOTTOMRIGHT", -2, 2)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetScript("OnMouseDown", function() pcall(f.StartSizing, f, "BOTTOM") end)
	grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); f.SavePlace() end)

	f:SetScript("OnShow", function()
		if R.bookDirty and not InCombatLockdown() then R:ScanSpellbook() end
		if f.current then f.pages[f.current].Refresh() end
	end)
	return f
end

-- Opens on a tab; the same command again closes it.
function R:ToggleWindow(key)
	if not R.db then return end
	win = win or build()
	if win:IsShown() and win.current == key then
		win:Hide()
	else
		win.Select(key or "train")
		win:Show()
		win:Raise()
	end
end

-- Hide while the world map is up, and come back when it closes. Only when
-- Rankle opened the map: opening it yourself changes nothing.
local aside, hookedMap
function R:StepAside(map)
	if not hookedMap and map.HookScript then
		hookedMap = true
		map:HookScript("OnHide", function()
			if aside then
				aside = nil
				if win and not InCombatLockdown() then win:Show() end
			end
		end)
	end
	if win and win:IsShown() then aside = true; win:Hide() end
end

-- Several changes often land together (a scan, a purchase, a level): redraw
-- once, on the next frame.
local queued
local function redraw()
	queued = false
	if win and win:IsShown() then win.pages[win.current].Refresh() end
end
local function queue()
	if queued or not win or not win:IsShown() then return end
	queued = true
	R:After(0, redraw)
end
R:OnChange(queue)

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_MONEY", "PLAYER_REGEN_ENABLED", "ACTIONBAR_SLOT_CHANGED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", queue)
