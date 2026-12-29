-- Rankle - UI.lua
-- The building blocks every Rankle window is made from, so they all look and
-- behave the same: colours, text, buttons, checkboxes, scrolling lists.

local ADDON_NAME, R = ...

local FONT = _G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

local C = {
	bg     = { 0.055, 0.060, 0.075, 0.97 },
	bar    = { 0.085, 0.092, 0.112, 1 },
	well   = { 0.035, 0.038, 0.050, 1 },
	raised = { 0.135, 0.145, 0.175, 1 },
	hover  = { 0.185, 0.198, 0.235, 1 },
	line   = { 1, 1, 1, 0.09 },
	text   = { 0.93, 0.92, 0.89 },
	dim    = { 0.62, 0.64, 0.68 },
	faint  = { 0.42, 0.44, 0.48 },
	gold   = { 0.95, 0.77, 0.36 },
	good   = { 0.48, 0.80, 0.47 },
	bad    = { 0.93, 0.42, 0.38 },
	quest  = { 0.42, 0.72, 0.95 },
	talent = { 0.72, 0.60, 0.92 },
}

local U = { C = C, FONT = FONT }
R.UI = U

-------------------------------------------------
-- Drawing
-------------------------------------------------

function U.fill(parent, color, layer, sub)
	local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
	t:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
	return t
end

function U.border(parent, color)
	color = color or C.line
	local e = {}
	for i = 1, 4 do e[i] = U.fill(parent, color, "BORDER") end
	e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(1)
	e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(1)
	e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(1)
	e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(1)
	return e
end

-- Single line unless width is given with wrap.
function U.text(parent, size, color, width, wrap)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFont(FONT, size, "")
	fs:SetTextColor(unpack(color or C.text))
	fs:SetShadowColor(0, 0, 0, 0.8)
	fs:SetShadowOffset(1, -1)
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(wrap and true or false)
	if width then fs:SetWidth(width) end
	return fs
end

function U.hideTip() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end

-- lines: first is the title. A line can be a string or { left, right }.
function U.showTip(owner, lines, anchor)
	if not GameTooltip or not lines or #lines == 0 then return end
	pcall(function()
		GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
		GameTooltip:ClearLines()
		for i, l in ipairs(lines) do
			local col = i == 1 and C.text or C.dim
			if type(l) == "table" then
				GameTooltip:AddDoubleLine(l[1], l[2], col[1], col[2], col[3], 1, 1, 1)
			else
				GameTooltip:AddLine(l, col[1], col[2], col[3], true)
			end
		end
		GameTooltip:Show()
	end)
end

-- Colour codes for text that mixes colours.
function U.hex(c) return ("ff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255) end
function U.paint(c, s) return "|c" .. U.hex(c) .. s .. "|r" end

-- Reuses rows instead of making new ones on every refresh.
function U.pool(make)
	local p, used = {}, 0
	return {
		start = function() used = 0 end,
		next = function() used = used + 1; p[used] = p[used] or make(used); p[used]:Show(); return p[used] end,
		stop = function() for i = used + 1, #p do p[i]:Hide() end end,
	}
end

function U.icon(parent, size)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetSize(size, size)
	t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	return t
end

-------------------------------------------------
-- Buttons
-------------------------------------------------

-- style: "primary" (gold), or nil for a quiet one.
function U.button(parent, label, width, onClick, style)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width, 24)
	local primary = style == "primary"
	local base = primary and { C.gold[1] * 0.92, C.gold[2] * 0.92, C.gold[3] * 0.92, 1 } or C.raised
	local over = primary and C.gold or C.hover
	local bg = U.fill(b, base)
	bg:SetAllPoints()
	if not primary then U.border(b) end
	local fs = U.text(b, 12, primary and { 0.10, 0.08, 0.03 } or C.text)
	if primary then fs:SetShadowColor(0, 0, 0, 0) end
	fs:SetPoint("CENTER")
	fs:SetText(label)
	b.label, b.bg = fs, bg

	local enabled = true
	local function paint(hot)
		local col = not enabled and C.raised or (hot and over or base)
		bg:SetColorTexture(col[1], col[2], col[3], col[4] or 1)
		fs:SetTextColor(unpack(not enabled and C.faint or (primary and { 0.10, 0.08, 0.03 } or C.text)))
	end
	function b.SetLabel(_, s) fs:SetText(s) end
	function b.SetActive(_, on)
		enabled = on and true or false
		b:SetEnabled(enabled)
		paint(false)
	end
	b:SetScript("OnEnter", function(self)
		paint(true)
		if self.tip then U.showTip(self, type(self.tip) == "function" and self.tip() or self.tip) end
	end)
	b:SetScript("OnLeave", function() paint(false); U.hideTip() end)
	b:SetScript("OnClick", function() if onClick then onClick(b) end end)
	return b
end

-- A small x. Used to close windows and remove list rows.
function U.closeButton(parent, onClick, size)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size or 22, size or 22)
	local fs = U.text(b, 16, C.dim)
	fs:SetPoint("CENTER", 0, 1)
	fs:SetText("\195\151")
	b:SetScript("OnEnter", function() fs:SetTextColor(unpack(C.bad)) end)
	b:SetScript("OnLeave", function() fs:SetTextColor(unpack(C.dim)) end)
	b:SetScript("OnClick", function() onClick() end)
	return b
end

-- Text you can click. Used for tabs and school filters.
function U.textButton(parent, size, onClick)
	local b = CreateFrame("Button", nil, parent)
	b.label = U.text(b, size, C.dim)
	b.label:SetPoint("CENTER")
	b.line = U.fill(b, C.gold, "ARTWORK")
	b.line:SetHeight(2)
	b.line:SetPoint("BOTTOMLEFT")
	b.line:SetPoint("BOTTOMRIGHT")
	b.line:Hide()
	function b.SetLabel(_, s, pad)
		b.label:SetText(s)
		local w = tonumber(b.label:GetStringWidth()) or 0
		if w < 1 then w = #s * size * 0.55 end   -- font not measured yet
		b:SetWidth(math.ceil(w) + (pad or 16))
	end
	function b.SetOn(_, on)
		b.on = on
		b.line:SetShown(on)
		b.label:SetTextColor(unpack(on and C.text or C.dim))
	end
	b:SetScript("OnEnter", function() if not b.on then b.label:SetTextColor(unpack(C.text)) end end)
	b:SetScript("OnLeave", function() if not b.on then b.label:SetTextColor(unpack(C.dim)) end end)
	b:SetScript("OnClick", function() onClick(b) end)
	return b
end

-- Checkbox. The whole row is the click target: box, label and description.
-- With a width it's a settings row; without, it hugs its label.
function U.check(parent, label, desc, width, get, set)
	local b = CreateFrame("Button", nil, parent)
	local box = CreateFrame("Frame", nil, b)
	box:SetSize(14, 14)
	box:EnableMouse(false)
	local boxBg = U.fill(box, C.well)
	boxBg:SetAllPoints()
	U.border(box, { 1, 1, 1, 0.28 })
	local on = U.fill(box, C.gold, "ARTWORK")
	on:SetPoint("TOPLEFT", 3, -3)
	on:SetPoint("BOTTOMRIGHT", -3, 3)
	local fs = U.text(b, 12, C.text)
	fs:SetText(label)
	fs:SetPoint("TOPLEFT", 22, -4)
	b.label = fs
	if width then
		box:SetPoint("TOPLEFT", 0, -3)
		local h = 22
		if desc then
			local d = U.text(b, 11, C.dim, width - 22, true)
			d:SetPoint("TOPLEFT", 22, -20)
			d:SetText(desc)
			b.desc = d
			local dh = tonumber(d:GetStringHeight()) or 0
			h = 26 + math.max(dh, 12)
		end
		b:SetSize(width, h)
	else
		box:SetPoint("TOPLEFT", 0, -3)
		function b.Fit()
			local w = tonumber(fs:GetStringWidth()) or 0
			if w < 1 then w = #(fs:GetText() or "") * 6.5 end
			b:SetSize(22 + math.ceil(w) + 4, 20)
		end
		b.Fit()
	end
	function b.Refresh() on:SetShown(get() and true or false) end
	b:SetScript("OnEnter", function() boxBg:SetColorTexture(unpack(C.hover)) end)
	b:SetScript("OnLeave", function() boxBg:SetColorTexture(unpack(C.well)) end)
	b:SetScript("OnClick", function() set(not get()); b.Refresh() end)
	b.Refresh()
	return b
end

-- "Label   [-] value [+]"
function U.stepper(parent, label, width, values, format, get, set)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width, 26)
	local fs = U.text(f, 12, C.text)
	fs:SetPoint("LEFT", 0, 0)
	fs:SetText(label)
	local plus, minus
	local value = U.text(f, 12, C.gold, 70)
	value:SetJustifyH("CENTER")
	local function at()
		local v, best = get(), 1
		for i, x in ipairs(values) do if x <= v then best = i end end
		return best
	end
	function f.Refresh()
		value:SetText(format(get()))
		minus:SetActive(at() > 1)
		plus:SetActive(at() < #values)
	end
	plus = U.button(f, "+", 24, function() set(values[math.min(#values, at() + 1)]); f.Refresh() end)
	minus = U.button(f, "-", 24, function() set(values[math.max(1, at() - 1)]); f.Refresh() end)
	plus:SetPoint("RIGHT")
	value:SetPoint("RIGHT", plus, "LEFT", -2, 0)
	minus:SetPoint("RIGHT", value, "LEFT", -2, 0)
	f.Refresh()
	return f
end

function U.input(parent, width, hint, onChange, onEnter)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetSize(width, 24)
	e:SetAutoFocus(false)
	e:SetFont(FONT, 12, "")
	e:SetTextColor(unpack(C.text))
	e:SetTextInsets(8, 8, 0, 0)
	U.fill(e, C.well):SetAllPoints()
	U.border(e)
	local h = U.text(e, 12, C.faint)
	h:SetPoint("LEFT", 8, 0)
	h:SetText(hint)
	e:SetScript("OnTextChanged", function(self)
		h:SetShown((self:GetText() or "") == "")
		if onChange then onChange(self:GetText() or "") end
	end)
	e:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
	e:SetScript("OnEnterPressed", function(self) if onEnter then onEnter() end; self:ClearFocus() end)
	return e
end

-------------------------------------------------
-- Scrolling
-------------------------------------------------

-- Returns the scroll area; put things in .child and call .Resize(height).
-- Wheel or drag the bar.
function U.scroll(parent, width)
	local s = CreateFrame("ScrollFrame", nil, parent)
	local child = CreateFrame("Frame", nil, s)
	child:SetSize(width, 10)
	s:SetScrollChild(child)
	s.child = child

	local track = CreateFrame("Frame", nil, parent)
	track:SetWidth(6)
	track:SetPoint("TOPLEFT", s, "TOPRIGHT", 3, 0)
	track:SetPoint("BOTTOMLEFT", s, "BOTTOMRIGHT", 3, 0)
	local thumb = CreateFrame("Button", nil, track)
	thumb:SetWidth(6)
	local tex = U.fill(thumb, { 1, 1, 1, 0.18 }, "ARTWORK")
	tex:SetAllPoints()

	local function range() return math.max(0, (child:GetHeight() or 0) - (s:GetHeight() or 0)) end
	function s.Update()
		local view, r = s:GetHeight() or 1, range()
		if r < 1 or view < 1 then
			track:Hide()
			if (s:GetVerticalScroll() or 0) ~= 0 then s:SetVerticalScroll(0) end
			return
		end
		track:Show()
		local h = math.max(24, view * view / (view + r))
		local pos = math.min(1, (s:GetVerticalScroll() or 0) / r)
		s.travel = view - h
		thumb:SetHeight(h)
		thumb:ClearAllPoints()
		thumb:SetPoint("TOP", 0, -s.travel * pos)
	end
	function s.ScrollTo(v)
		s:SetVerticalScroll(math.max(0, math.min(range(), v)))
		s.Update()
	end
	function s.Resize(h)
		child:SetHeight(math.max(h, 1))
		s.ScrollTo(s:GetVerticalScroll() or 0)
	end
	s:EnableMouseWheel(true)
	s:SetScript("OnMouseWheel", function(_, d) s.ScrollTo((s:GetVerticalScroll() or 0) - d * 84) end)
	s:SetScript("OnSizeChanged", function() s.Update() end)

	local function cursorY()
		local _, y = GetCursorPosition()
		return y / (s:GetEffectiveScale() or 1)
	end
	thumb:SetScript("OnMouseDown", function()
		local y0, v0 = cursorY(), s:GetVerticalScroll() or 0
		thumb:SetScript("OnUpdate", function()
			if (s.travel or 0) > 0 then s.ScrollTo(v0 + (y0 - cursorY()) / s.travel * range()) end
		end)
	end)
	local function stop() thumb:SetScript("OnUpdate", nil) end
	thumb:SetScript("OnMouseUp", stop)
	thumb:SetScript("OnHide", stop)
	thumb:SetScript("OnEnter", function() tex:SetColorTexture(1, 1, 1, 0.35) end)
	thumb:SetScript("OnLeave", function() tex:SetColorTexture(1, 1, 1, 0.18) end)
	return s
end

-------------------------------------------------
-- Windows
-------------------------------------------------

-- A movable window that comes to the front when you touch it, closes on Esc,
-- and reopens where you left it.
function U.window(name, w, h, key)
	local f = CreateFrame("Frame", name, UIParent)
	f:SetSize(w, h)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	U.fill(f, C.bg):SetAllPoints()
	U.border(f, { 1, 1, 1, 0.16 })
	f:Hide()
	pcall(table.insert, UISpecialFrames, name)

	local function save()
		if not key or not R.db then return end
		local point, _, rel, x, y = f:GetPoint(1)
		R.db.windows = R.db.windows or {}
		R.db.windows[key] = { point = point, rel = rel, x = x, y = y, h = f:GetHeight() }
	end
	f.SavePlace = save
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function() f:StopMovingOrSizing(); save() end)
	local p = key and R.db and R.db.windows and R.db.windows[key]
	if type(p) == "table" and type(p.point) == "string" then
		f:SetPoint(p.point, UIParent, p.rel or p.point, tonumber(p.x) or 0, tonumber(p.y) or 0)
		if tonumber(p.h) then f:SetHeight(p.h) end
	else
		f:SetPoint("CENTER", 0, 20)
	end
	return f
end

-- Read-only text in a box, selected and ready to copy.
local copyBox
function U.showText(title, note, body)
	if not copyBox then
		local f = U.window("RankleCopy", 520, 380)
		f:SetFrameStrata("DIALOG")
		f.title = U.text(f, 15, C.text)
		f.title:SetPoint("TOPLEFT", 16, -14)
		f.note = U.text(f, 11, C.dim, 470, true)
		f.note:SetPoint("TOPLEFT", 16, -36)
		U.closeButton(f, function() f:Hide() end):SetPoint("TOPRIGHT", -8, -8)
		local well = CreateFrame("Frame", nil, f)
		well:SetPoint("TOPLEFT", 16, -62)
		well:SetPoint("BOTTOMRIGHT", -16, 16)
		U.fill(well, C.well):SetAllPoints()
		local s = U.scroll(well, 460)
		s:SetPoint("TOPLEFT", 8, -8)
		s:SetPoint("BOTTOMRIGHT", -14, 8)
		local e = CreateFrame("EditBox", nil, s.child)
		e:SetMultiLine(true)
		e:SetAutoFocus(false)
		e:SetFont(FONT, 11, "")
		e:SetTextColor(unpack(C.text))
		e:SetWidth(460)
		e:SetPoint("TOPLEFT")
		e:SetScript("OnEscapePressed", function() f:Hide() end)
		-- Typing puts the text back: this window is for copying only.
		e:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.body); self:HighlightText() end end)
		f.edit, f.scroll = e, s
		copyBox = f
	end
	local f = copyBox
	f.body = body
	f.title:SetText(title)
	f.note:SetText(note)
	f:Show()
	f.edit:SetText(body)
	local _, lines = body:gsub("\n", "\n")
	f.scroll.Resize((lines + 1) * 13 + 10)
	f.edit:SetFocus()
	f.edit:HighlightText()
end
