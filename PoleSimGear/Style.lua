-- The window's look (the "Upgrade Command" template, see the v2 plan's "visual template"): colours,
-- sizes, column positions, and the small widget factories every tab uses. No game logic here.
local ADDON, ns = ...
local Style = {}
ns.Style = Style
local format = string.format

local function hex(h) return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 } end
Style.hex = hex
local C = {
	body = hex("0c0f15"), border = hex("8a6d32"), inner = hex("151b26"),
	titleBg = hex("111620"), titleLine = hex("332a18"), title = hex("f3c969"), gold = hex("e5b84b"),
	railBg = hex("0e121a"), railLine = hex("222a38"),
	tab = hex("0e121a"), tabBorder = hex("0e121a"), tabText = hex("a8b3c6"), tabHover = hex("18202e"),
	tabOn = hex("231d12"), tabOnBorder = hex("8a6d32"), tabOnText = hex("f7d77e"),
	sort = hex("151b26"), sortBorder = hex("273042"), sortText = hex("a8b3c6"), sortHover = hex("1d2636"),
	sortOn = hex("262014"), sortOnBorder = hex("b58c38"), sortOnText = hex("f7d77e"),
	cta = hex("1b7a44"), ctaBorder = hex("34d374"), ctaText = hex("ffffff"), ctaHover = hex("239453"),
	ctaStale = hex("a65312"), ctaStaleBorder = hex("ff9a3c"), ctaStaleHover = hex("c46418"),
	ctaCancel = hex("7d1e1e"), ctaCancelBorder = hex("d94848"), ctaCancelHover = hex("9c2626"),
	staleBg = hex("2a1a0c"), staleBorder = hex("d97724"),
	close = hex("161c26"), closeBorder = hex("2b3446"), closeHover = hex("9e2424"), white = hex("f2f5fa"),
	card = hex("131823"), cardBorder = hex("252e3f"), label = hex("8c98ad"), text = hex("dde3ee"), sub = hex("b9c3d4"),
	dim = hex("98a4b8"), green = hex("34d374"), red = hex("f05656"), orange = hex("ff9a3c"), blue = hex("4da6ff"), pick = hex("f5c842"),
	barTrack = hex("1a2230"), barFill = hex("28c76f"), barEnd = hex("eab849"),
	dd = hex("161d29"), ddBorder = hex("313c50"),
	check = hex("131924"), checkBorder = hex("364257"), checkOn = hex("1f8a4c"), checkOnBorder = hex("38d977"), radioRow = hex("1d2636"),
	table = hex("11161f"), head = hex("181f2c"), headText = hex("9aa6ba"), rowA = hex("121722"), rowB = hex("151b27"),
	emptyRow = hex("1c1a13"),
	sep = hex("1e2636"), rowHover = hex("1e293b"),
	badgeGold = hex("5e4312"), badgeGoldBorder = hex("d4a843"), badgeGoldText = hex("ffebb3"),
	badgeGrey = hex("1d2432"), badgeGreyBorder = hex("343f54"), badgeGreyText = hex("c6cfde"),
}
Style.C = C
-- The window: default and least size (resizable, the size saved per account); the content area
-- (the tabs' table) and the Gear Plan columns follow the size.
Style.W, Style.H, Style.ROW_H = 980, 600, 30
Style.MIN_W, Style.MIN_H = 780, 500
Style.LOGO = "Interface\\AddOns\\PoleSimGear\\Media\\polestar"
Style.FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
-- Where the tabs draw (TOPLEFT offsets in the window) for a window size; shared by every tab.
-- Left nav rail = 156 px; compact integrated top bar = 48 px; bottom equipped dock = 82 px.
function Style.Content(W, H) return { x = 164, y = -56, w = W - 174, h = H - 148 } end
Style.CONTENT = Style.Content(Style.W, Style.H)
-- An item name column's least width ("Magician's Mantle", "Abomination Skirt" at 12 px).
Style.NAME_MIN = 120
-- Gear Plan columns for a row w px wide (x from the row's left edge). Numbers and words get the
-- width of their longest text ("+139.5", "+1177%", "130.4", "Dungeon", "Main hand"); the two item
-- names share the rest. Narrower than two names: the current item shows its icon and score only
-- (its name is in the slot's tooltip).
function Style.PlanCols(w)
	local kindW = w >= 740 and math.min(140, math.max(116, math.floor((w - 796) * 0.25) + 116)) or 64
	local c = { star = 4, prio = 22, prioW = 22, slot = 50, slotW = 70, curIcon = 124, curScoreW = 36,
		deltaW = 48, pctW = 54, kindW = kindW, actionW = 52 }
	c.action = w - 4 - c.actionW
	c.kind = c.action - 4 - c.kindW
	c.srcIcon = c.kind - 18
	c.pct = c.srcIcon - 6 - c.pctW
	c.delta = c.pct - 4 - c.deltaW
	local flex = c.delta - 4 - (c.curIcon + 26) - 4 - c.curScoreW - 6 - 26
	if flex >= 2 * Style.NAME_MIN then
		c.curNameW = math.floor(flex / 2)
		c.curScore = c.curIcon + 26 + c.curNameW + 4
	else
		c.curNameW = 0
		c.curScore = c.curIcon + 26
	end
	c.planIcon = c.curScore + c.curScoreW + 6
	c.planNameW = c.delta - 4 - (c.planIcon + 26)
	return c
end
-- Slot Upgrades columns for a row w px wide.
function Style.SlotCols(w)
	local kindW = w >= 660 and math.min(160, math.max(118, math.floor((w - 596) * 0.20) + 118)) or 104
	local c = { star = 4, item = 24, levelW = 40, deltaW = 48, pctW = 54, kindW = kindW, actionW = 72 }
	c.action = w - 4 - c.actionW
	c.kind = c.action - 4 - c.kindW
	c.srcIcon = c.kind - 18
	c.pct = c.srcIcon - 6 - c.pctW
	c.delta = c.pct - 4 - c.deltaW
	c.level = c.delta - 4 - c.levelW
	c.nameW = c.level - 4 - (c.item + 26)
	return c
end
-- Short stat names for the weights card (two values a line); the Weights tab has the long ones.
Style.STAT_SHORT = { sp = "Spell damage", spShadow = "Shadow damage", spHoly = "Holy damage", spFrost = "Frost damage",
	spArcane = "Arcane damage", spFire = "Fire damage", spNature = "Nature damage", rdps = "Wand DPS", rap = "Ranged AP",
	apFeral = "Feral AP", mcrit = "Phys. crit %", mhit = "Phys. hit %", hit = "Hit %", crit = "Crit %", other = "Other",
	resFrost = "Frost res.", resNature = "Nature res.", resArcane = "Arcane res.", resShadow = "Shadow res.",
	resFire = "Fire res.", resHoly = "Holy res.", spellPen = "Spell pen." }
Style.KIND_ICON = {
	quest = "Interface\\GossipFrame\\AvailableQuestIcon", dungeon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
	crafted = "Interface\\Icons\\Trade_BlackSmithing", vendor = "Interface\\Icons\\INV_Misc_Coin_01",
	world = "Interface\\Icons\\INV_Misc_Bag_10", raid = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
}
Style.KIND_LABEL = { quest = "Quest", dungeon = "Dungeon", crafted = "Crafting", vendor = "Vendor", world = "BoE / World", raid = "Raid" }
-- the Source columns (Gear Plan, Slot Upgrades): fallback short words when a dungeon/raid name or profession is absent
Style.KIND_SHORT = { quest = "Quest", dungeon = "Dungeon", crafted = "Craft", vendor = "Vendor", world = "World", raid = "Raid" }
-- Display label for a source in Gear Plan / Slot Upgrades: dungeon/raid name for dungeons/raids, profession for crafts, else KIND_SHORT.
function Style.SourceLabel(s)
	if not s then return "" end
	if (s.kind == "dungeon" or s.kind == "raid") and type(s.where) == "string" and s.where ~= "" then return s.where end
	if s.kind == "crafted" and type(s.profession) == "string" and s.profession ~= "" then return s.profession end
	return Style.KIND_SHORT[s.kind] or ""
end
-- Fit text inside maxW px on a FontString, truncating cleanly with "..." when wider than maxW.
function Style.SetFitText(fs, text, maxW)
	text = text or ""
	fs:SetText(text)
	if not (maxW and maxW > 12 and fs.GetStringWidth) then return text end
	local sw = fs:GetStringWidth()
	if type(sw) ~= "number" or (issecretvalue and issecretvalue(sw)) or sw <= maxW then return text end
	local cut = #text
	while cut > 3 do
		cut = cut - 1
		local t = text:sub(1, cut):gsub("%s+$", "") .. "..."
		fs:SetText(t)
		sw = fs:GetStringWidth()
		if type(sw) ~= "number" or (issecretvalue and issecretvalue(sw)) or sw <= maxW then return t end
	end
	return fs.GetText and fs:GetText() or text
end
Style.TAB = { C.tab, C.tabBorder, C.tabText, C.tabHover }
Style.TAB_ON = { C.tabOn, C.tabOnBorder, C.tabOnText, C.tabOn }
Style.SORT = { C.sort, C.sortBorder, C.sortText, C.sortHover }
Style.SORT_ON = { C.sortOn, C.sortOnBorder, C.sortOnText, C.sortOn }
Style.CTA = { C.cta, C.ctaBorder, C.ctaText, C.ctaHover }
Style.CTA_STALE = { C.ctaStale, C.ctaStaleBorder, C.ctaText, C.ctaStaleHover }
Style.CTA_CANCEL = { C.ctaCancel, C.ctaCancelBorder, C.ctaText, C.ctaCancelHover }
Style.CLOSE = { C.close, C.closeBorder, C.text, C.closeHover }
Style.ACTION = { C.dd, C.ddBorder, C.text, C.sortHover }

-- numbers -------------------------------------------------------------------------------------------
function Style.Signed(x, suffix) return format(math.abs(x) >= 999.95 and "%+.0f" or "%+.1f", x) .. (suffix or "") end
function Style.Pct(gain, base)
	if not base or base <= 0.01 then return "" end
	local pct = 100 * gain / base
	if pct >= 99.95 or pct <= -99.95 then return format("%+.0f%%", pct) end -- fits the 54 px column
	return format("%+.1f%%", pct)
end
function Style.Thousands(x)
	local s = format("%.1f", x)
	local sign, int, dec = s:match("^(-?)(%d+)(%.%d)$")
	int = int:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if int:sub(1, 1) == "," then int = int:sub(2) end
	return sign .. int .. dec
end
function Style.Money(c)
	if type(GetMoneyString) == "function" then return GetMoneyString(c) end
	c = c or 0
	return format("%dg %ds %dc", math.floor(c / 10000), math.floor(c / 100) % 100, c % 100)
end
function Style.Colour(c) return format("|cff%02x%02x%02x", c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5) end
function Style.ItemText(inst)
	local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[inst.quality or 1]
	return (q and q.hex or "|cffffffff") .. (inst.name or "?") .. "|r"
end
-- an item's icon: a client fileID as is, a shipped file name under Interface\Icons, else the question mark
function Style.IconPath(icon)
	if type(icon) == "number" then return icon end
	if type(icon) == "string" and icon ~= "" then return "Interface\\Icons\\" .. icon end
	return "Interface\\Icons\\INV_Misc_QuestionMark"
end
function Style.Title(s) return ((s or ""):gsub("^%l", string.upper)) end

-- widgets -------------------------------------------------------------------------------------------
-- (re)anchor a region by one point: Place(region, point, x, y[, w])
function Style.Place(r, point, x, y, w)
	r:ClearAllPoints()
	r:SetPoint(point, x, y)
	if w then r:SetWidth(w) end
end
function Style.Fill(f, c, a, layer)
	local t = f:CreateTexture(nil, layer or "BACKGROUND")
	t:SetAllPoints()
	t:SetColorTexture(c[1], c[2], c[3], a or 1)
	return t
end
function Style.Border(f, c)
	local lines = {}
	local function line(p1, p2, horiz)
		local t = f:CreateTexture(nil, "BORDER")
		t:SetColorTexture(c[1], c[2], c[3], 1)
		t:SetPoint(p1)
		t:SetPoint(p2)
		if horiz then t:SetHeight(1) else t:SetWidth(1) end
		lines[#lines + 1] = t
	end
	line("TOPLEFT", "TOPRIGHT", true)
	line("BOTTOMLEFT", "BOTTOMRIGHT", true)
	line("TOPLEFT", "BOTTOMLEFT", false)
	line("TOPRIGHT", "BOTTOMRIGHT", false)
	return lines
end
function Style.SetBorder(lines, c) for _, t in ipairs(lines) do t:SetColorTexture(c[1], c[2], c[3], 1) end end
function Style.Text(parent, size, c, layer)
	local t = parent:CreateFontString(nil, layer or "OVERLAY")
	t:SetFont(Style.FONT, size or 12, "")
	c = c or C.text
	t:SetTextColor(c[1], c[2], c[3])
	t:SetJustifyH("LEFT")
	t:SetWordWrap(false)
	return t
end
-- A 1 px frame (colour c) just outside a texture: -> the frame (fr.border = its lines)
function Style.Frame(parent, tex, c)
	local fr = CreateFrame("Frame", nil, parent)
	fr:SetPoint("TOPLEFT", tex, "TOPLEFT", -1, 1)
	fr:SetPoint("BOTTOMRIGHT", tex, "BOTTOMRIGHT", 1, -1)
	fr.border = Style.Border(fr, c)
	return fr
end
-- A round dot (size px, a circle mask over a plain texture): dot:SetVertexColor colours it.
Style.DOT_MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
function Style.Dot(parent, size, c)
	local t = parent:CreateTexture(nil, "OVERLAY")
	t:SetTexture("Interface\\Buttons\\WHITE8X8")
	t:SetSize(size, size)
	local m = parent:CreateMaskTexture()
	m:SetTexture(Style.DOT_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	m:SetAllPoints(t)
	t:AddMaskTexture(m)
	if c then t:SetVertexColor(c[1], c[2], c[3], 1) end
	return t
end
function Style.Panel(parent, x, y, w, h, bg, border)
	local f = CreateFrame("Frame", nil, parent)
	f:SetPoint("TOPLEFT", x, y)
	f:SetSize(w, h)
	f.bg = Style.Fill(f, bg or C.card)
	f.border = Style.Border(f, border or C.cardBorder)
	return f
end
-- A flat button. colours = { fill, border, text, hover } (default: an inactive tab). b.tip: hover text.
function Style.Button(parent, text, w, h, onClick, colours)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h)
	b.bg = Style.Fill(b, C.tab)
	b.border = Style.Border(b, C.tabBorder)
	b.label = Style.Text(b, 12)
	b.label:SetPoint("CENTER")
	b.label:SetJustifyH("CENTER")
	b.label:SetText(text)
	Style.SetColours(b, colours or Style.TAB)
	b:SetScript("OnEnter", function(self)
		local hv = self.colours[4]
		if self:IsEnabled() then self.bg:SetColorTexture(hv[1], hv[2], hv[3], 1) end
		if self.tip then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(self.tip, 1, 1, 1, true)
			GameTooltip:Show()
		end
	end)
	b:SetScript("OnLeave", function(self)
		local f = self.colours[1]
		self.bg:SetColorTexture(f[1], f[2], f[3], 1)
		GameTooltip_Hide()
	end)
	b:SetScript("OnClick", onClick)
	return b
end
function Style.SetColours(b, colours)
	b.colours = colours
	b.bg:SetColorTexture(colours[1][1], colours[1][2], colours[1][3], 1)
	Style.SetBorder(b.border, colours[2])
	local t = b:IsEnabled() and colours[3] or C.label
	b.label:SetTextColor(t[1], t[2], t[3])
	if b.accent then b.accent:SetShown(colours == Style.TAB_ON) end
end
-- Left-rail navigation button: icon + left-aligned label + 3 px gold left indicator bar when active.
function Style.NavButton(parent, iconPath, text, w, h, onClick)
	local b = Style.Button(parent, text, w, h, onClick, Style.TAB)
	b.accent = b:CreateTexture(nil, "OVERLAY")
	b.accent:SetPoint("TOPLEFT", 0, -2)
	b.accent:SetPoint("BOTTOMLEFT", 0, 2)
	b.accent:SetWidth(3)
	b.accent:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 1)
	b.accent:Hide()
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(16, 16)
	b.icon:SetPoint("LEFT", 10, 0)
	b.icon:SetTexture(iconPath)
	if b.icon.SetTexCoord and iconPath ~= Style.LOGO then b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
	b.label:ClearAllPoints()
	b.label:SetPoint("LEFT", 32, 0)
	b.label:SetJustifyH("LEFT")
	return b
end
-- Smooth horizontal gradient fill on a bar texture (falls back to solid c1 in headless tests or older clients).
function Style.ApplyGradient(tex, c1, c2)
	if tex.SetGradient and type(CreateColor) == "function" then
		tex:SetColorTexture(1, 1, 1, 1)
		local ok = pcall(tex.SetGradient, tex, "HORIZONTAL", CreateColor(c1[1], c1[2], c1[3], 1), CreateColor(c2[1], c2[2], c2[3], 1))
		if ok then return end
	end
	tex:SetColorTexture(c1[1], c1[2], c1[3], 1)
end
-- A Style.Button on or off, with the look: off is faded with a grey label and no hover colour.
function Style.SetEnabled(b, on)
	b:SetEnabled(on)
	b:SetAlpha(on and 1 or 0.4)
	Style.SetColours(b, b.colours)
end
-- Checkbox row (box, tick, label): b:Set(on); a click calls onToggle(not on).
function Style.Check(parent, label, onToggle)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(110, 20)
	b.box = CreateFrame("Frame", nil, b)
	b.box:SetSize(14, 14)
	b.box:SetPoint("LEFT", 0, 0)
	b.box.bg = Style.Fill(b.box, C.check)
	b.box.border = Style.Border(b.box, C.checkBorder)
	b.tick = b.box:CreateTexture(nil, "OVERLAY")
	b.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	b.tick:SetAllPoints()
	b.label = Style.Text(b, 12)
	b.label:SetPoint("LEFT", 20, 0)
	b.label:SetText(label)
	function b:Set(on)
		self.on = on and true or false
		local f = self.on and C.checkOn or C.check
		self.box.bg:SetColorTexture(f[1], f[2], f[3], 1)
		Style.SetBorder(self.box.border, self.on and C.checkOnBorder or C.checkBorder)
		self.tick:SetShown(self.on)
	end
	b:SetScript("OnClick", function(self) onToggle(not self.on) end)
	-- b.tip (optional): what the switch does, on hover
	b:SetScript("OnEnter", function(self)
		if not self.tip then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(self.label:GetText() or "", 1, 1, 1, true)
		GameTooltip:AddLine(self.tip, 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip_Hide() end)
	b:Set(false)
	return b
end
-- Radio row: highlight bar + circle; b:Set(on); a click calls onSelect().
function Style.Radio(parent, label, onSelect)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(110, 20)
	b.hl = Style.Fill(b, C.radioRow)
	b.dot = b:CreateTexture(nil, "ARTWORK")
	b.dot:SetTexture("Interface\\Buttons\\UI-RadioButton")
	b.dot:SetSize(12, 12)
	b.dot:SetPoint("LEFT", 4, 0)
	b.label = Style.Text(b, 12)
	b.label:SetPoint("LEFT", 22, 0)
	b.label:SetText(label)
	function b:Set(on)
		self.on = on and true or false
		self.hl:SetShown(self.on)
		self.dot:SetTexCoord(self.on and 0.25 or 0, self.on and 0.5 or 0.25, 0, 1)
	end
	b:SetScript("OnClick", function() onSelect() end)
	b:Set(false)
	return b
end
-- Priority badge: b:Set(n) (1-3 gold, others grey; nil hides).
function Style.Badge(parent)
	local b = CreateFrame("Frame", nil, parent)
	b:SetSize(22, 18)
	b.bg = Style.Fill(b, C.badgeGrey)
	b.border = Style.Border(b, C.badgeGreyBorder)
	b.text = Style.Text(b, 11)
	b.text:SetPoint("CENTER")
	b.text:SetJustifyH("CENTER")
	function b:Set(n)
		if not n then self:Hide() return end
		self:Show()
		local gold = n <= 3
		local f, br, t = gold and C.badgeGold or C.badgeGrey, gold and C.badgeGoldBorder or C.badgeGreyBorder, gold and C.badgeGoldText or C.badgeGreyText
		self.bg:SetColorTexture(f[1], f[2], f[3], 1)
		Style.SetBorder(self.border, br)
		self.text:SetTextColor(t[1], t[2], t[3])
		self.text:SetText(tostring(n))
	end
	return b
end
-- Wishlist star: b:Set(on); click -> onClick().
function Style.Star(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(14, 14)
	b.tex = b:CreateTexture(nil, "ARTWORK")
	b.tex:SetAllPoints()
	function b:Set(on)
		self.on = on and true or false
		self.tex:SetAtlas(self.on and "auctionhouse-icon-favorite" or "auctionhouse-icon-favorite-off")
	end
	b:SetScript("OnClick", function() onClick() end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(self.on and "Remove from your wishlist" or "Add to your wishlist", 1, 1, 1)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:Set(false)
	return b
end
-- Item cell: icon (quality border), name (quality colour), a small second line. cell:Set(inst|nil, sub, subColour)
function Style.ItemCell(parent, iconSize, nameW)
	local c = CreateFrame("Frame", nil, parent)
	c:SetSize(iconSize + 4 + nameW, iconSize)
	c.icon = c:CreateTexture(nil, "ARTWORK")
	c.icon:SetSize(iconSize, iconSize)
	c.icon:SetPoint("LEFT", 0, 0)
	if c.icon.SetTexCoord then c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
	-- a 1 px quality-coloured frame around the icon
	c.iconFrame = CreateFrame("Frame", nil, c)
	c.iconFrame:SetPoint("TOPLEFT", c.icon, "TOPLEFT", -1, 1)
	c.iconFrame:SetPoint("BOTTOMRIGHT", c.icon, "BOTTOMRIGHT", 1, -1)
	c.frame = Style.Border(c.iconFrame, C.cardBorder)
	c.name = Style.Text(c, 12)
	c.name:SetPoint("TOPLEFT", iconSize + 4, -1)
	c.name:SetWidth(nameW)
	c.sub = Style.Text(c, 10, C.label)
	c.sub:SetPoint("TOPLEFT", iconSize + 4, -14)
	c.sub:SetWidth(nameW)
	-- the name's width (0: icon only, the name and second line hidden)
	function c:SetNameWidth(w)
		self:SetSize(iconSize + 4 + w, iconSize)
		self.name:SetWidth(math.max(w, 1))
		self.sub:SetWidth(math.max(w, 1))
		self.name:SetShown(w > 0)
		self.sub:SetShown(w > 0)
	end
	-- faded and grey (a pick not available now); every Set undims
	function c:SetDim(on)
		local a = on and 0.5 or 1
		self.name:SetAlpha(a)
		self.icon:SetAlpha(a)
		self.iconFrame:SetAlpha(a)
		self.icon:SetDesaturated(on and true or false)
	end
	function c:Set(inst, sub, subColour)
		self:SetDim(false)
		if not inst then
			self.icon:Hide()
			self.iconFrame:Hide()
			self.name:SetText("")
			self.sub:SetText(sub or "")
			return
		end
		self.icon:Show()
		self.iconFrame:Show()
		self.icon:SetTexture(Style.IconPath(inst.icon))
		local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[inst.quality or 1]
		Style.SetBorder(self.frame, q and q.r and { q.r, q.g, q.b } or C.cardBorder)
		self.name:SetText(Style.ItemText(inst))
		local s = subColour or C.label
		self.sub:SetTextColor(s[1], s[2], s[3])
		self.sub:SetText(sub or "")
	end
	return c
end
-- Our own popup list (dropdowns and right-click menus). Never Blizzard's Menu system (MenuUtil,
-- DropdownButton/WowStyle*DropdownTemplate, UIDropDownMenu): its menu manager, frame pool and proxies are
-- shared with the unit popup, and an addon opening a menu first taints them, so a later Target Marker
-- Icon pick on the target frame was blocked (SetRaidTarget). One popup, made on first use, unnamed (no
-- global): a full-screen catcher under it closes it on a click outside; Escape closes it (out of combat:
-- a key listener passes every other key on); it closes when its owner hides and when combat starts.
-- items: { { text, onClick, isTitle, checked } }: checked true/false draws a radio mark (nil: none).
local POP_ROW, POP_PAD = 20, 4
local popup
local function closePopup() if popup and popup:IsShown() then popup:Hide() end end
Style.ClosePopup = closePopup
local function popupRow(p, i)
	local row = p.rows[i]
	if row then return row end
	row = CreateFrame("Button", nil, p)
	row:SetHeight(POP_ROW)
	row.hl = Style.Fill(row, C.rowHover, 1, "ARTWORK")
	row.hl:Hide()
	row.mark = Style.Dot(row, 7, C.pick)
	row.mark:SetPoint("LEFT", 8, 0)
	row.label = Style.Text(row, 12, C.text)
	row.label:SetPoint("LEFT", 22, 0)
	row:SetScript("OnEnter", function(self) if not self.title then self.hl:Show() end end)
	row:SetScript("OnLeave", function(self) self.hl:Hide() end)
	row:SetScript("OnClick", function(self)
		local it = self.item
		if not it or self.title then return end
		closePopup() -- first: the choice may open another popup
		if it.onClick then it.onClick() end
	end)
	p.rows[i] = row
	return row
end
local function popupFrame()
	if popup then return popup end
	local catcher = CreateFrame("Button", nil, UIParent)
	catcher:SetPoint("TOPLEFT", UIParent, "TOPLEFT")
	catcher:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT")
	catcher:SetFrameStrata("DIALOG")
	catcher:SetFrameLevel(1)
	catcher:EnableMouse(true)
	catcher:SetScript("OnMouseDown", closePopup)
	catcher:Hide()
	local p = CreateFrame("Frame", nil, UIParent)
	p.psgPopup = true
	p:SetFrameStrata("DIALOG")
	p:SetFrameLevel(20)
	p:SetClampedToScreen(true)
	p:EnableMouse(true)
	p.bg = Style.Fill(p, C.inner, 0.98)
	p.border = Style.Border(p, C.ddBorder)
	p.rows = {}
	p.catcher = catcher
	-- Escape: a child that only listens out of combat (SetPropagateKeyboardInput is restricted in it)
	local keys = CreateFrame("Frame", nil, p)
	keys:SetScript("OnKeyDown", function(self, key)
		if InCombatLockdown() then return end
		if key == "ESCAPE" then
			self:SetPropagateKeyboardInput(false)
			closePopup()
		else
			self:SetPropagateKeyboardInput(true)
		end
	end)
	keys:Hide()
	p.keys = keys
	p:SetScript("OnUpdate", function(self)
		if not self.detach and not (self.owner and self.owner:IsVisible()) then closePopup() end
	end)
	p:SetScript("OnHide", function(self)
		self.catcher:Hide()
		self.keys:Hide()
		self.owner = nil
		self.detach = nil
		for _, row in ipairs(self.rows) do row.item = nil end
	end)
	p:Hide()
	popup = p
	ns.RegisterEvent("PLAYER_REGEN_DISABLED", closePopup)
	return p
end
Style.PopupFrame = function() return popup end
-- Open the popup for owner with items; anchor: { point, relativeTo, relativePoint, x, y }.
-- detach: stay open even if owner hides (e.g. a minimap button collector drawer like EllesmereUI)
-- and render above drawer frames at FULLSCREEN_DIALOG.
-- -> the popup (nil for no items). Replaces one already open.
function Style.OpenPopup(owner, items, anchor, minW, detach)
	closePopup()
	if not items or #items == 0 then return nil end
	local p = popupFrame()
	local strata = detach and "FULLSCREEN_DIALOG" or "DIALOG"
	p.catcher:SetFrameStrata(strata)
	p.catcher:SetFrameLevel(detach and 10 or 1)
	p:SetFrameStrata(strata)
	p:SetFrameLevel(detach and 50 or 20)
	local w = minW or 0
	for i, it in ipairs(items) do
		local row = popupRow(p, i)
		row.item, row.title, row.checked = it, it.isTitle and true or false, it.checked
		row.label:SetText(it.text or "")
		local c = it.isTitle and C.gold or C.text
		row.label:SetTextColor(c[1], c[2], c[3])
		row.label:ClearAllPoints()
		row.label:SetPoint("LEFT", it.checked ~= nil and 22 or 8, 0)
		row.mark:SetShown(it.checked ~= nil)
		row.mark:SetAlpha(it.checked and 1 or 0.2)
		row:EnableMouse(not it.isTitle)
		row.hl:Hide()
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", POP_PAD, -POP_PAD - (i - 1) * POP_ROW)
		row:SetPoint("TOPRIGHT", -POP_PAD, -POP_PAD - (i - 1) * POP_ROW)
		row:Show()
		w = math.max(w, (row.label:GetStringWidth() or 0) + (it.checked ~= nil and 22 or 8) + 12 + 2 * POP_PAD)
	end
	for i = #items + 1, #p.rows do p.rows[i]:Hide() p.rows[i].item = nil end
	p:SetSize(math.ceil(w), #items * POP_ROW + 2 * POP_PAD)
	p:ClearAllPoints()
	p:SetPoint(anchor[1], anchor[2], anchor[3], anchor[4] or 0, anchor[5] or 0)
	p.owner = owner
	p.detach = detach and true or false
	p.catcher:Show()
	p:Show()
	if not InCombatLockdown() then
		p.keys:EnableKeyboard(true)
		p.keys:SetPropagateKeyboardInput(true)
		p.keys:Show()
	end
	return p
end
-- A right-click menu at the cursor: items as Style.OpenPopup's.
function Style.ContextMenu(owner, items)
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale() or 1
	return Style.OpenPopup(owner, items, { "TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale })
end
-- A dropdown: a flat button showing the selected choice and an arrow; a click opens our popup with a
-- radio mark on the selected choice, a click on a choice selects it. list() -> { { text, value } };
-- dd:Update() redraws its text.
function Style.Dropdown(parent, w, h, list, isSelected, select)
	local b = Style.Button(parent, "", w, h, nil, Style.ACTION)
	b.label:ClearAllPoints()
	b.label:SetPoint("LEFT", 8, 0)
	b.label:SetWidth(w - 26)
	b.label:SetJustifyH("LEFT")
	b.arrow = b:CreateTexture(nil, "OVERLAY")
	b.arrow:SetAtlas("common-dropdown-c-button-hover-arrow", true)
	b.arrow:SetPoint("RIGHT", -6, 0)
	function b:Update()
		local text = ""
		for _, o in ipairs(list()) do if isSelected(o.value) then text = o.text end end
		self.label:SetText(text)
	end
	b:SetScript("OnClick", function(self)
		if popup and popup:IsShown() and popup.owner == self then return closePopup() end
		local items = {}
		for i, o in ipairs(list()) do
			local value = o.value
			items[i] = { text = o.text, checked = isSelected(value) and true or false,
				onClick = function() select(value) self:Update() end }
		end
		Style.OpenPopup(self, items, { "TOPLEFT", self, "BOTTOMLEFT", 0, -2 }, w)
	end)
	b:Update()
	return b
end
-- A scrolling list in parent at (x, y), w x h, rows `extent` px high, init(row, data).
function Style.List(parent, x, y, w, h, extent, init)
	local box = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
	box:SetPoint("TOPLEFT", x, y)
	box:SetSize(w - 10, h)
	local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", box, "TOPRIGHT", 2, 0)
	bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 2, 0)
	local view = CreateScrollBoxListLinearView()
	view:SetElementExtent(extent)
	view:SetElementInitializer("Button", init)
	-- a released row lets go of its data (ScrollBoxListViewMixin:Release calls this): a pooled row
	-- would otherwise keep the closed window's model alive
	view:SetElementResetter(function(row) row.e, row.d = nil, nil end)
	ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)
	box.bar = bar
	return box
end
-- place and size a Style.List (w includes its scroll bar)
function Style.PlaceList(box, x, y, w, h)
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", x, y)
	box:SetSize(w - 10, h)
end
-- every row frame in view (the client's ScrollBox:ForEachFrame, once its view is made) -> fn(row, data)
function Style.EachRow(box, fn)
	if box.GetView and not box:GetView() then return end
	if box.ForEachFrame then box:ForEachFrame(fn) end
end
-- top: back to the top of the list (else the scroll position stays)
function Style.SetList(box, list, top)
	if top then return box:SetDataProvider(CreateDataProvider(list)) end
	box:SetDataProvider(CreateDataProvider(list), ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition)
end
-- Row background: alternating fill and the hover colour.
function Style.RowBg(row, index)
	if not row.bg then
		row.bg = Style.Fill(row, C.rowA)
		row.sep = row:CreateTexture(nil, "BORDER")
		row.sep:SetColorTexture(C.sep[1], C.sep[2], C.sep[3], 1)
		row.sep:SetPoint("BOTTOMLEFT")
		row.sep:SetPoint("BOTTOMRIGHT")
		row.sep:SetHeight(1)
	end
	local f = (index or 1) % 2 == 1 and C.rowA or C.rowB
	row.bg:SetColorTexture(f[1], f[2], f[3], 1)
	row.baseFill = f
end
function Style.Hover(row, on)
	local f = on and C.rowHover or row.baseFill or C.rowA
	if row.bg then row.bg:SetColorTexture(f[1], f[2], f[3], 1) end
end
