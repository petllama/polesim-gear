-- Weights: the spec's weights for a band (the character's band first, "<" ">" step through the
-- others) and the spec switch (the same as /psg spec). No weight editing.
local ADDON, ns = ...
local Tab = {}
ns.TabWeights = Tab
local S = ns.Style
local C = S.C
local format = string.format

local view = { band = nil } -- shown band index; nil = the character's
Tab.view = view
local BAR = 120 -- the longest bar (the top weight), Tab.Layout's
local MODE_HELP = {
	questing = "Questing: solo pace and recovery, not group healing.",
	dungeon_dps = "Dungeon DPS: group damage, not healing or solo pace.",
	dungeon_heal = "Dungeon Healing: healing and mana, not damage.",
	dungeon_tank = "Dungeon Tank: surviving pulls, not maximum damage.",
}

local function bandsNow()
	local ctx = ns.Context.View()
	if not ctx then return nil end
	local bands = ns.View.Bands(ctx.cls, ctx.spec, ctx.mode)
	return ctx, bands, ns.View.BandIndex(bands, ctx.level)
end

local function initRow(row, d)
	row.d = d
	if not row.made then
		row.made = true
		row.stat = S.Text(row, 12, C.text)
		row.stat:SetPoint("LEFT", 10, 0)
		row.stat:SetWidth(176)
		row.value = S.Text(row, 12, C.green)
		row.value:SetPoint("LEFT", 188, 0)
		row.value:SetWidth(58)
		row.value:SetJustifyH("RIGHT")
		row.track = row:CreateTexture(nil, "BORDER")
		row.track:SetPoint("LEFT", 258, 0)
		row.track:SetHeight(8)
		row.track:SetColorTexture(C.barTrack[1], C.barTrack[2], C.barTrack[3], 1)
		row.bar = row:CreateTexture(nil, "ARTWORK")
		row.bar:SetPoint("LEFT", 258, 0)
		row.bar:SetHeight(8)
		S.ApplyGradient(row.bar, C.barFill, C.barEnd)
		row:SetScript("OnEnter", function(self) S.Hover(self, true) end)
		row:SetScript("OnLeave", function(self) S.Hover(self, false) end)
	end
	S.RowBg(row, d.index)
	row.stat:SetText(d.label)
	row.value:SetText(format("%.3f", d.value))
	row.track:SetWidth(math.max(10, BAR))
	row.bar:SetWidth(math.max(2, BAR * math.max(0, d.value) / d.max))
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
	p.prev = S.Button(bar, "<", 24, 22, function() Tab.Step(-1) end, S.ACTION)
	p.prev:SetPoint("LEFT", 8, 0)
	p.band = S.Text(bar, 13, C.gold)
	p.band:SetPoint("LEFT", 40, 0)
	p.band:SetWidth(300)
	p.next = S.Button(bar, ">", 24, 22, function() Tab.Step(1) end, S.ACTION)
	p.next:SetPoint("RIGHT", -8, 0)

	p.how = S.Text(p, 11, C.label)
	p.how:SetPoint("TOPLEFT", 10, -40)
	p.how:SetWidth(390)
	p.how2 = S.Text(p, 11, C.dim) -- the reference stat on a line of its own (it may be long)
	p.how2:SetPoint("TOPLEFT", 10, -53)
	p.how2:SetWidth(390)
	p.list = S.List(p, 0, -66, 410, S.CONTENT.h - 66, 24, initRow)

	-- Right Spec + Weight Type + Profile Note elevated card
	p.specCard = S.Panel(p, 420, -6, 214, S.CONTENT.h - 12, C.card, C.cardBorder)
	p.specTitle = S.Text(p.specCard, 11, C.gold)
	p.specTitle:SetPoint("TOPLEFT", 10, -8)
	p.specTitle:SetText("Spec")
	p.radios = {}
	p.specSub = S.Text(p.specCard, 10, C.label)
	p.specSub:SetWidth(196)
	p.modeLabel = S.Text(p.specCard, 11, C.gold)
	p.modeLabel:SetText("Weight type")
	-- weight type dropdown (Open World Questing, Dungeon Healing, Dungeon DPS) inside the spec card
	p.mode = S.Dropdown(p.specCard, 194, 22, Tab.ModeList, function(v)
		local c = ns.Context.View()
		return ((c and c.mode) or "questing") == v
	end, Tab.SetMode)
	-- concise weight type note + spec notes, wrapped inside the spec card
	p.note = S.Text(p.specCard, 10, C.sub)
	p.note:SetWidth(196)
	p.note:SetWordWrap(true)
	p.note:SetJustifyV("TOP")
	Tab.Layout(p, S.CONTENT.w, S.CONTENT.h)
	return p
end

function Tab.ModeList()
	local c = ns.Context.View()
	local modes = (c and ns.Bands and ns.Bands.Modes(c.cls, c.spec, c.level)) or { "questing" }
	local out = {}
	for _, m in ipairs(modes) do out[#out + 1] = { value = m, text = ns.Bands.ModeLabel(m) } end
	return out
end

function Tab.SetMode(m)
	local c = ns.Context.View()
	if c and c.preview then
		view.band = nil
		if ns.TabConsumables and ns.TabConsumables.view then ns.TabConsumables.view.bandIdx = nil end
		ns.Context.SetPreviewMode(m)
		ns.Window.Refresh()
		return
	end
	if not ns.char then return end
	ns.Spec.SetMode((c and c.group) or ns.Spec.ActiveGroup(), m)
	view.band = nil
	ns.Fire("STATE", "MODE")
	ns.Window.Refresh()
end

-- the list stretches down and (past 380 px) right with the bars; the spec card stays cleanly on the right
function Tab.Layout(p, w, h)
	local cardW = 214
	local lw = math.max(380, w - cardW - 14)
	p.lastH = h
	if p.bar then
		p.bar:SetSize(lw, 34)
		local bandW = math.max(200, lw - 78)
		p.band:SetWidth(bandW)
		S.Place(p.next, "RIGHT", -8, 0)
	end
	S.PlaceList(p.list, 0, -66, lw, h - 66)
	p.how:SetWidth(lw - 20)
	p.how2:SetWidth(lw - 20)
	BAR = math.max(60, lw - 290)
	p.specX = lw + 8
	if p.specCard then
		S.Place(p.specCard, "TOPLEFT", p.specX, -6)
		p.specCard:SetSize(cardW, math.max(120, h - 12))
	end
	for i, b in ipairs(p.radios) do S.Place(b, "TOPLEFT", 6, -26 - (i - 1) * 21) end
	S.Place(p.specSub, "TOPLEFT", 10, -30 - #p.radios * 21)
	Tab.PlaceNote(p, h)
	S.EachRow(p.list, function(row, d) if row.made and d then initRow(row, d) end end)
end

-- weight type dropdown + note sit under "Now: ..." and share the rest of the spec card's height
function Tab.PlaceNote(p, h)
	local y = 30 + #p.radios * 21 + 18
	if p.modeLabel then S.Place(p.modeLabel, "TOPLEFT", 10, -y) end
	if p.mode then S.Place(p.mode, "TOPLEFT", 10, -(y + 16)) end
	local top = y + 44
	S.Place(p.note, "TOPLEFT", 10, -top)
	p.note:SetHeight(math.max(0, (h or S.CONTENT.h) - 12 - top - 8))
end

-- the spec & weight type notes for the Weights tab: "" | text (compact so it never overflows;
-- full summary + warning is on the Weight type dropdown's hover tooltip and in Settings)
function Tab.NoteText(sd, ctx)
	if not sd then return "" end
	local out = {}
	local prof = (ctx and ctx.profile) or sd.profile
	if not (sd.uncertain or sd.note) and prof and prof.warning then
		out[#out + 1] = prof.warning
	end
	if ctx and ns.Bands and ns.Bands.TransitionNote then
		local tr = ns.Bands.TransitionNote(ctx.cls, ctx.spec, ctx.mode, ctx.level)
		if tr then out[#out + 1] = tr end
	end
	if sd.uncertain then out[#out + 1] = "Tank weights are less certain (Stamina, armor, avoidance)." end
	if sd.note then out[#out + 1] = sd.note end
	return table.concat(out, "\n\n")
end

-- the radios are made on the first refresh (the class's specs are known then)
local function radios(p, ctx)
	if #p.radios > 0 then return end
	local host = p.specCard or p
	local keys = { { "auto", "Automatic (talents)" } }
	for _, k in ipairs(ns.Spec.Keys(ctx.cls)) do keys[#keys + 1] = { k, ns.Spec.Title(ctx.cls, k) } end
	for i, k in ipairs(keys) do
		local b = S.Radio(host, k[2], function()
			if not ns.char then return end
			local c = ns.Context.View() -- dual spec: the choice of the spec the window shows
			ns.Spec.SetChosen((c and c.group) or ns.Spec.ActiveGroup(), k[1])
			view.band = nil
			ns.Fire("STATE", "SPEC") -- as /psg spec: read the spec again, rescore, rebuild
			ns.Window.Refresh()
		end)
		b:SetSize(200, 20)
		b:SetPoint("TOPLEFT", 6, -26 - (i - 1) * 21)
		b.spec = k[1]
		p.radios[i] = b
	end
	S.Place(p.specSub, "TOPLEFT", 10, -30 - #keys * 21)
	Tab.PlaceNote(p, p.lastH)
end

function Tab.Step(d)
	local _, bands, mine = bandsNow()
	if not bands then return end
	view.band = math.max(1, math.min(#bands, (view.band or mine) + d))
	ns.Window.Refresh()
end

function Tab.Refresh(p)
	local ctx, bands, mine = bandsNow()
	if not (ctx and bands and #bands > 0) then
		p.band:SetText("")
		p.how:SetText("")
		p.how2:SetText("")
		p.note:SetText("")
		return S.SetList(p.list, {})
	end
	radios(p, ctx)
	local chosen = ns.Spec.Chosen(ctx.group or ns.Spec.ActiveGroup()) or "auto"
	for _, b in ipairs(p.radios) do b:Set(b.spec == chosen) end
	p.specSub:SetText(format("Now: %s, %s", ns.Spec.Title(ctx.cls, ctx.spec),
		ctx.specSource == "chosen" and "your choice" or (ctx.specSource == "talents" and "from your talents" or "the default (talents not read yet)")))
	local curMode = ctx.mode or "questing"
	local modes = ns.Bands and ns.Bands.Modes(ctx.cls, ctx.spec, ctx.level) or { "questing" }
	if p.mode then
		p.mode:Update()
		S.SetEnabled(p.mode, #modes > 1)
		local prof = ns.Bands and ns.Bands.Profile(ctx.cls, ctx.spec, curMode, ctx.level)
		p.mode.tip = prof and (prof.summary .. (prof.warning and ("\n" .. prof.warning) or "")) or nil
	end
	Tab.PlaceNote(p, p.lastH)
	local i = math.min(view.band or mine, #bands)
	local b = bands[i]
	local mshort = ns.Spec.ModeShort and ns.Spec.ModeShort(curMode)
	p.band:SetText(format("Levels %d-%d", b.lo, b.upTo) .. (i == mine and " (your band)" or "") .. (mshort and (" - " .. mshort) or ""))
	S.SetEnabled(p.prev, i > 1)
	S.SetEnabled(p.next, i < #bands)
	local help = not ns.Bands.IsEndgame(ctx.level) and MODE_HELP[curMode]
	local ref = ns.DATA.statLabels[ctx.ref] or ctx.ref
	if help then
		p.how:SetText(format("Score = stats x these weights (in %s).", ref))
		p.how2:SetText(help)
	else
		p.how:SetText("Score = stats x these weights,")
		p.how2:SetText(format("in points of %s.", ref))
	end
	local sd = ns.Bands and ns.Bands.SpecData(ctx.cls, ctx.spec, curMode) or (ns.DATA.specs[ctx.cls] and ns.DATA.specs[ctx.cls][ctx.spec])
	p.note:SetText(Tab.NoteText(sd, ctx))
	local rows = ns.View.WeightRows(b.w)
	local max = rows[1] and rows[1].value or 1
	for k, r in ipairs(rows) do
		r.index, r.max = k, max
	end
	S.SetList(p.list, rows)
end

function Tab.Release(p)
	view.band = nil
	S.SetList(p.list, {})
end

ns.Window.RegisterTab("weights", { create = Tab.Create, refresh = Tab.Refresh, release = Tab.Release, layout = Tab.Layout })
