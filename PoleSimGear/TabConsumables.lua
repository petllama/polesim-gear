-- Consumables tab: simulated consumable weights + "Best by Slot" raid/dungeon/leveling prep checklist.
-- Left: ranked consumable list with icon, name, slot/tags, bag/buff status, stat equivalent, and % gain.
-- Right: elevated "Best by Slot" card showing #1 pick per stacking slot (click any slot to filter).
local ADDON, ns = ...
local Tab = {}
ns.TabConsumables = Tab
local S = ns.Style
local C = S.C
local format = string.format

local view = { cat = nil, eng = true, events = false, bandIdx = nil }
Tab.view = view

local listW = 400

local function fmtCd(cd)
	if not cd or cd < 30 then return nil end
	if cd >= 3600 and cd % 3600 == 0 then return (cd / 3600) .. "h CD" end
	if cd >= 60 and cd % 60 == 0 then return (cd / 60) .. "m CD" end
	return cd .. "s CD"
end

local function modeLabel(m)
	return (ns.Bands and ns.Bands.ModeLabel and ns.Bands.ModeLabel(m)) or m or "Questing"
end

local function itemTip(row, r)
	if not (GameTooltip and r and r.meta) then return end
	row.psgItemTip = true
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	if GameTooltip.SetItemByID then
		GameTooltip:SetItemByID(r.id)
	else
		GameTooltip:SetText(r.meta.name, 1, 0.82, 0)
	end
	local ctx = ns.Context.View()
	local lines = ctx and ns.Consumables and ns.Consumables.TooltipLines(r.id, ctx, true)
	if lines then
		GameTooltip:AddLine(" ")
		for _, l in ipairs(lines) do
			local a, b = l[3] or C.sub, l[4] or C.sub
			if l[2] then
				GameTooltip:AddDoubleLine(l[1], l[2], a[1], a[2], a[3], b[1], b[2], b[3])
			else
				GameTooltip:AddLine(l[1], a[1], a[2], a[3], true)
			end
		end
	end
	GameTooltip:Show()
end

local function initRow(row, d)
	row.d = d
	if not row.made then
		row.made = true
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(22, 22)
		row.icon:SetPoint("LEFT", 8, 0)
		if row.icon.SetTexCoord then row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
		row.name = S.Text(row, 12, C.text)
		row.name:SetPoint("TOPLEFT", 36, -3)
		row.name:SetWidth(180)
		row.sub = S.Text(row, 10, C.label)
		row.sub:SetPoint("BOTTOMLEFT", 36, 3)
		row.sub:SetWidth(180)
		row.status = S.Text(row, 10, C.gold)
		row.status:SetJustifyH("RIGHT")
		row.eq = S.Text(row, 12, C.green)
		row.eq:SetJustifyH("RIGHT")
		row.oh = S.Text(row, 9, C.blue)
		row.oh:SetJustifyH("RIGHT")
		row:SetScript("OnEnter", function(self)
			S.Hover(self, true)
			if self.d and self.d.entry then itemTip(self, self.d.entry) end
		end)
		row:SetScript("OnLeave", function(self)
			S.Hover(self, false)
			if GameTooltip then GameTooltip:Hide() end
		end)
		row:SetScript("OnMouseUp", function(self)
			if IsShiftKeyDown and IsShiftKeyDown() and self.d and self.d.entry then
				local _, link = C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(self.d.entry.id)
				if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
			end
		end)
	end
	S.RowBg(row, d.index)
	local r = d.entry
	local m = r.meta
	local tex = (_G.C_Item and _G.C_Item.GetItemIconByID and _G.C_Item.GetItemIconByID(r.id))
		or (_G.GetItemIcon and _G.GetItemIcon(r.id))
		or (S.IconPath and m.icon and S.IconPath(m.icon))
		or "Interface\\Icons\\INV_Potion_97"
	row.icon:SetTexture(tex)
	local rw = row:GetWidth()
	if not rw or rw <= 0 then rw = listW end
	local eqW = 64
	local stW = 64
	local nameW = math.max(140, rw - 44 - stW - eqW - 18)
	row.name:SetWidth(nameW)
	row.sub:SetWidth(nameW)
	local tag = d.isBest and (S.Colour(C.gold) .. "#1 |r") or ""
	S.SetFitText(row.name, tag .. m.name, nameW)
	local bits = { m.catLabel }
	if m.lvl > 0 then bits[#bits + 1] = "L" .. m.lvl end
	if m.zone then bits[#bits + 1] = S.Colour(C.orange) .. m.zone .. "|r" end
	if m.reqProf then bits[#bits + 1] = S.Colour(C.orange) .. m.reqProf .. "|r" end
	local cdTxt = fmtCd(m.cd)
	if cdTxt then bits[#bits + 1] = cdTxt end
	S.SetFitText(row.sub, table.concat(bits, " · "), nameW)

	-- Live status: Active buff (green) > In bags count (gold) > empty
	local active = ns.Consumables.IsActive(r.id)
	local bags = ns.Consumables.BagCount(r.id)
	if active then
		row.status:SetText("active" .. (bags > 0 and (" · x" .. bags) or ""))
		row.status:SetTextColor(C.green[1], C.green[2], C.green[3])
	elseif bags > 0 then
		row.status:SetText("x" .. bags)
		row.status:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
	else
		row.status:SetText("")
	end

	S.Place(row.status, "RIGHT", -(eqW + 16), 0, stW)
	local eqText = r.eq >= 10 and format("+%.1f", r.eq) or format("+%.2f", r.eq)
	row.eq:SetText(eqText)
	if r.ohEq and r.ohEq > 0.05 then
		S.Place(row.eq, "RIGHT", -10, 6, eqW)
		row.oh:SetText(format("OH +%.1f", r.ohEq))
		S.Place(row.oh, "RIGHT", -10, -6, eqW)
		row.oh:Show()
	else
		S.Place(row.eq, "RIGHT", -10, 0, eqW)
		row.oh:Hide()
	end
end

function Tab.CatList()
	local out = { { value = "", text = "All slots" } }
	for _, cdef in ipairs(ns.Consumables.Categories()) do
		out[#out + 1] = { value = cdef.key, text = cdef.label }
	end
	return out
end

function Tab.SetCat(v)
	view.cat = (v ~= nil and v ~= "") and v or nil
	ns.Window.Refresh()
end

function Tab.StepBand(delta)
	local ctx = ns.Context.View()
	if not ctx then return end
	local _, _, upTo, ups = ns.Consumables.Resolve(ctx)
	if not (ups and #ups > 1) then return end
	local cur = view.bandIdx
	if not cur then
		for i, u in ipairs(ups) do if u == upTo then cur = i break end end
		cur = cur or #ups
	end
	local nxt = math.max(1, math.min(#ups, cur + delta))
	view.bandIdx = nxt
	ns.Window.Refresh()
end

function Tab.Create(parent)
	local p = CreateFrame("Frame", nil, parent)
	local bar = CreateFrame("Frame", nil, p)
	bar:SetPoint("TOPLEFT")
	bar:SetSize(410, 34)
	S.Fill(bar, C.head)
	local barLine = bar:CreateTexture(nil, "BORDER")
	barLine:SetPoint("BOTTOMLEFT")
	barLine:SetPoint("BOTTOMRIGHT")
	barLine:SetHeight(1)
	barLine:SetColorTexture(C.titleLine[1], C.titleLine[2], C.titleLine[3], 1)
	p.bar = bar

	p.catDrop = S.Dropdown(bar, 114, 22, Tab.CatList, function(v)
		return (view.cat or "") == v
	end, Tab.SetCat)
	p.catDrop:SetPoint("LEFT", 6, 0)

	p.engBtn = S.Button(bar, "Eng: On", 58, 22, function()
		view.eng = not view.eng
		ns.Window.Refresh()
	end, S.SORT_ON)
	p.engBtn:SetPoint("LEFT", 124, 0)
	p.engBtn.tip = "Show or hide Engineering-only explosives"

	p.evBtn = S.Button(bar, "Event: Off", 68, 22, function()
		view.events = not view.events
		ns.Window.Refresh()
	end, S.SORT)
	p.evBtn:SetPoint("LEFT", 186, 0)
	p.evBtn.tip = "Show or hide seasonal / holiday buffs (Love is in the Air, Midsummer)"

	p.prev = S.Button(bar, "<", 22, 22, function() Tab.StepBand(-1) end, S.ACTION)
	p.bandTxt = S.Text(bar, 11, C.gold)
	p.bandTxt:SetJustifyH("CENTER")
	p.next = S.Button(bar, ">", 22, 22, function() Tab.StepBand(1) end, S.ACTION)

	p.sub = S.Text(p, 11, C.label)
	p.sub:SetPoint("TOPLEFT", 10, -40)
	p.sub:SetWidth(390)
	p.list = S.List(p, 0, -58, 410, S.CONTENT.h - 58, 32, initRow)

	-- Right "Best by Slot" prep checklist card
	p.prepCard = S.Panel(p, 420, -6, 214, S.CONTENT.h - 12, C.card, C.cardBorder)
	p.prepTitle = S.Text(p.prepCard, 11, C.gold)
	p.prepTitle:SetPoint("TOPLEFT", 10, -8)
	p.prepTitle:SetText("Best by Slot (click to filter)")
	p.prepRows = {}

	Tab.Layout(p, S.CONTENT.w, S.CONTENT.h)
	return p
end

function Tab.Layout(p, w, h)
	local cardW = 224
	local lw = math.max(360, w - cardW - 14)
	listW = lw - 10
	if p.bar then
		p.bar:SetSize(lw, 34)
		S.Place(p.next, "RIGHT", -6, 0)
		S.Place(p.bandTxt, "RIGHT", -30, 0, 44)
		S.Place(p.prev, "RIGHT", -78, 0)
	end
	p.sub:SetWidth(lw - 20)
	S.PlaceList(p.list, 0, -58, lw, h - 58)
	if p.prepCard then
		S.Place(p.prepCard, "TOPLEFT", lw + 8, -6)
		p.prepCard:SetSize(cardW, math.max(120, h - 12))
	end
	S.EachRow(p.list, function(row, d) if d then initRow(row, d) end end)
end

local function ensurePrepRow(p, i)
	local r = p.prepRows[i]
	if r then return r end
	r = CreateFrame("Button", nil, p.prepCard)
	r:SetSize(208, 26)
	r:SetPoint("TOPLEFT", 8, -26 - (i - 1) * 28)
	r.bg = S.Fill(r, C.rowA)
	r.slot = S.Text(r, 9, C.label)
	r.slot:SetPoint("TOPLEFT", 6, -2)
	r.slot:SetWidth(110)
	r.stat = S.Text(r, 10, C.green)
	r.stat:SetPoint("TOPRIGHT", -6, -2)
	r.stat:SetJustifyH("RIGHT")
	r.name = S.Text(r, 10, C.text)
	r.name:SetPoint("BOTTOMLEFT", 6, 2)
	r.name:SetWidth(148)
	r.bag = S.Text(r, 9, C.gold)
	r.bag:SetPoint("BOTTOMRIGHT", -6, 2)
	r.bag:SetJustifyH("RIGHT")
	r:SetScript("OnClick", function(self)
		if self.catKey then
			view.cat = (view.cat == self.catKey) and nil or self.catKey
			ns.Window.Refresh()
		end
	end)
	r:SetScript("OnEnter", function(self)
		if self.entry then itemTip(self, self.entry) end
	end)
	r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	p.prepRows[i] = r
	return r
end

function Tab.Refresh(p)
	local ctx = ns.Context.View()
	if not (ctx and ns.Consumables) then
		p.sub:SetText("No consumable weights available for this spec.")
		S.SetList(p.list, {})
		return
	end
	local mode, _, upTo, ups = ns.Consumables.Resolve(ctx)
	local levelOverride = nil
	local stepped = false
	if ups and #ups > 1 then
		if not view.bandIdx or view.bandIdx > #ups then
			for i, u in ipairs(ups) do if u == upTo then view.bandIdx = i break end end
			view.bandIdx = view.bandIdx or #ups
		end
		levelOverride = ups[view.bandIdx]
		stepped = (levelOverride ~= upTo)
		p.prev:Show()
		p.next:Show()
		p.bandTxt:Show()
		p.bandTxt:SetText("L" .. tostring(levelOverride))
	else
		view.bandIdx = nil
		p.prev:Hide()
		p.next:Hide()
		p.bandTxt:Hide()
	end

	-- Respect the top-bar Look Ahead setting (player level + ahead), unless the user stepped
	-- to a different Questing band to preview future levels.
	local ahead = (ns.Window and ns.Window.AheadNum and ns.Window.AheadNum())
		or (ns.Options and ns.Options.NumericAhead and ns.Options.NumericAhead()) or 0
	local maxLevel = stepped and levelOverride or math.min(60, (ctx.level or 60) + ahead)

	p.engBtn.label:SetText(view.eng and "Eng: On" or "Eng: Off")
	S.SetColours(p.engBtn, view.eng and S.SORT_ON or S.SORT)
	if p.evBtn then
		p.evBtn.label:SetText(view.events and "Event: On" or "Event: Off")
		S.SetColours(p.evBtn, view.events and S.SORT_ON or S.SORT)
	end
	if p.catDrop and p.catDrop.Update then p.catDrop:Update() end

	local list, info = ns.Consumables.List(ctx, { cat = view.cat, eng = view.eng, events = view.events, maxLevel = maxLevel, level = levelOverride })
	local refL = (ns.DATA and ns.DATA.statLabels and ns.DATA.statLabels[ctx.ref]) or ctx.ref or "main stat"
	local lvlNote = maxLevel < 60 and format(" (<= L%d)", maxLevel) or ""
	S.SetFitText(p.sub, format("%s · %d items%s · points of %s",
		modeLabel(info and info.mode or mode), #list, lvlNote, refL), p.sub:GetWidth() or (listW - 10))

	local best = ns.Consumables.BestBySlot(ctx, { eng = view.eng, events = view.events, maxLevel = maxLevel, level = levelOverride })
	local bestIds = {}
	for _, b in ipairs(best) do bestIds[b.id] = true end
	local rows = {}
	for i, entry in ipairs(list) do
		rows[i] = { index = i, entry = entry, isBest = bestIds[entry.id] == true }
	end
	S.SetList(p.list, rows)

	-- Populate right-hand "Best by Slot" prep checklist
	local maxH = (p.prepCard and p.prepCard:GetHeight() or 340) - 6
	local shown = 0
	for i, entry in ipairs(best) do
		if 26 + (i - 1) * 28 + 26 > maxH then break end
		shown = i
		local pr = ensurePrepRow(p, i)
		pr.catKey = entry.meta.cat
		pr.entry = entry
		local selected = (view.cat == entry.meta.cat)
		local bgc = selected and C.tabOn or (i % 2 == 1 and C.rowA or C.rowB)
		pr.bg:SetColorTexture(bgc[1], bgc[2], bgc[3], 1)
		pr.slot:SetText(entry.meta.catLabel)
		pr.stat:SetText(entry.eq >= 10 and format("+%.1f", entry.eq) or format("+%.2f", entry.eq))
		S.SetFitText(pr.name, entry.meta.name, 148)
		local active = ns.Consumables.IsActive(entry.id)
		local bags = ns.Consumables.BagCount(entry.id)
		if active then
			pr.bag:SetText("active")
			pr.bag:SetTextColor(C.green[1], C.green[2], C.green[3])
		elseif bags > 0 then
			pr.bag:SetText("x" .. bags)
			pr.bag:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
		else
			pr.bag:SetText("—")
			pr.bag:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
		end
		pr:Show()
	end
	for i = shown + 1, #p.prepRows do
		p.prepRows[i]:Hide()
	end
end

function Tab.Release(p)
	view.bandIdx = nil
	S.SetList(p.list, {})
end

ns.Window.RegisterTab("consumables", { create = Tab.Create, refresh = Tab.Refresh, release = Tab.Release, layout = Tab.Layout })
