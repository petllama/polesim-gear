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
		row.stat:SetPoint("LEFT", 8, 0)
		row.stat:SetWidth(180)
		row.value = S.Text(row, 12, C.green)
		row.value:SetPoint("LEFT", 190, 0)
		row.value:SetWidth(60)
		row.value:SetJustifyH("RIGHT")
		row.bar = row:CreateTexture(nil, "ARTWORK")
		row.bar:SetPoint("LEFT", 262, 0)
		row.bar:SetHeight(10)
		row.bar:SetColorTexture(C.barFill[1], C.barFill[2], C.barFill[3], 1)
	end
	S.RowBg(row, d.index)
	row.stat:SetText(d.label)
	row.value:SetText(format("%.3f", d.value))
	row.bar:SetWidth(math.max(1, BAR * math.max(0, d.value) / d.max))
end

function Tab.Create(parent)
	local p = CreateFrame("Frame", nil, parent)
	local bar = CreateFrame("Frame", nil, p)
	bar:SetPoint("TOPLEFT")
	bar:SetSize(400, 30)
	S.Fill(bar, C.head)
	p.prev = S.Button(bar, "<", 24, 22, function() Tab.Step(-1) end, S.ACTION)
	p.prev:SetPoint("LEFT", 6, 0)
	p.band = S.Text(bar, 14, C.white)
	p.band:SetPoint("LEFT", 38, 0)
	p.band:SetWidth(320)
	p.next = S.Button(bar, ">", 24, 22, function() Tab.Step(1) end, S.ACTION)
	p.next:SetPoint("LEFT", 370, 0)
	p.how = S.Text(p, 11, C.label)
	p.how:SetPoint("TOPLEFT", 8, -36)
	p.how:SetWidth(390)
	p.how2 = S.Text(p, 11, C.label) -- the reference stat on a line of its own (it may be long)
	p.how2:SetPoint("TOPLEFT", 8, -50)
	p.how2:SetWidth(390)
	p.list = S.List(p, 0, -66, 410, S.CONTENT.h - 66, 22, initRow)
	p.specTitle = S.Text(p, 13, C.white)
	p.specTitle:SetText("Spec")
	p.radios = {}
	p.specSub = S.Text(p, 10, C.label)
	p.specSub:SetWidth(196)
	-- weight type dropdown (Open World Questing, Dungeon Healing, Dungeon DPS) above the weights list
	p.mode = S.Dropdown(p, 168, 22, Tab.ModeList, function(v)
		local c = ns.Context.View()
		return ((c and c.mode) or "questing") == v
	end, Tab.SetMode)
	-- concise weight type note + spec notes, wrapped under the spec column (full explanation on dropdown hover)
	p.note = S.Text(p, 10, C.label)
	p.note:SetWidth(196)
	p.note:SetWordWrap(true)
	p.note:SetJustifyV("TOP")
	Tab.Layout(p, S.CONTENT.w, S.CONTENT.h)
	return p
end

function Tab.ModeList()
	local c = ns.Context.View()
	local modes = (c and ns.Bands and ns.Bands.Modes(c.cls, c.spec)) or { "questing" }
	local out = {}
	for _, m in ipairs(modes) do out[#out + 1] = { value = m, text = ns.Bands.ModeLabel(m) } end
	return out
end

function Tab.SetMode(m)
	if not ns.char then return end
	local c = ns.Context.View()
	ns.Spec.SetMode((c and c.group) or ns.Spec.ActiveGroup(), m)
	view.band = nil
	ns.Fire("STATE", "MODE")
	ns.Window.Refresh()
end

-- the list stretches down and (past 410 px) right with the bars; the spec column stays at its right
function Tab.Layout(p, w, h)
	local lw = math.max(410, w - 216)
	p.lastH = h
	S.PlaceList(p.list, 0, -66, lw, h - 66)
	local mw = 168
	if p.mode then S.Place(p.mode, "TOPLEFT", lw - mw - 6, -37) end
	p.how:SetWidth(lw - mw - 20)
	p.how2:SetWidth(lw - mw - 20)
	BAR = lw - 290
	p.specX = lw + 10
	S.Place(p.specTitle, "TOPLEFT", p.specX, -8)
	for i, b in ipairs(p.radios) do S.Place(b, "TOPLEFT", p.specX - 4, -30 - (i - 1) * 22) end
	S.Place(p.specSub, "TOPLEFT", p.specX, -34 - #p.radios * 22)
	Tab.PlaceNote(p, h)
	S.EachRow(p.list, function(row, d) if row.made and d then initRow(row, d) end end)
end

-- the note sits under "Now: ..." and may use the rest of the column's height
function Tab.PlaceNote(p, h)
	local top = 34 + #p.radios * 22 + 20
	S.Place(p.note, "TOPLEFT", p.specX, -top)
	p.note:SetHeight(math.max(0, (h or S.CONTENT.h) - top - 8))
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
	if sd.uncertain then out[#out + 1] = "Tank weights are less certain (Stamina, armor, avoidance)." end
	if sd.note then out[#out + 1] = sd.note end
	return table.concat(out, "\n\n")
end

-- the radios are made on the first refresh (the class's specs are known then)
local function radios(p, ctx)
	if #p.radios > 0 then return end
	local keys = { { "auto", "Automatic (talents)" } }
	for _, k in ipairs(ns.Spec.Keys(ctx.cls)) do keys[#keys + 1] = { k, ns.Spec.Title(ctx.cls, k) } end
	for i, k in ipairs(keys) do
		local b = S.Radio(p, k[2], function()
			if not ns.char then return end
			local c = ns.Context.View() -- dual spec: the choice of the spec the window shows
			ns.Spec.SetChosen((c and c.group) or ns.Spec.ActiveGroup(), k[1])
			view.band = nil
			ns.Fire("STATE", "SPEC") -- as /psg spec: read the spec again, rescore, rebuild
			ns.Window.Refresh()
		end)
		b:SetSize(190, 20)
		b:SetPoint("TOPLEFT", p.specX - 4, -30 - (i - 1) * 22)
		b.spec = k[1]
		p.radios[i] = b
	end
	S.Place(p.specSub, "TOPLEFT", p.specX, -34 - #keys * 22)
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
	local modes = ns.Bands and ns.Bands.Modes(ctx.cls, ctx.spec) or { "questing" }
	if p.mode then
		p.mode:Update()
		S.SetEnabled(p.mode, #modes > 1)
		local prof = ns.Bands and ns.Bands.Profile(ctx.cls, ctx.spec, curMode)
		p.mode.tip = prof and (prof.summary .. (prof.warning and ("\n" .. prof.warning) or "")) or nil
	end
	Tab.PlaceNote(p, p.lastH)
	local i = math.min(view.band or mine, #bands)
	local b = bands[i]
	local mshort = ns.Spec.ModeShort and ns.Spec.ModeShort(curMode)
	p.band:SetText(format("Levels %d-%d", b.lo, b.upTo) .. (i == mine and " (your band)" or "") .. (mshort and (" - " .. mshort) or ""))
	S.SetEnabled(p.prev, i > 1)
	S.SetEnabled(p.next, i < #bands)
	p.how:SetText("Score = stats x these weights,")
	local sd = ns.Bands and ns.Bands.SpecData(ctx.cls, ctx.spec, curMode) or (ns.DATA.specs[ctx.cls] and ns.DATA.specs[ctx.cls][ctx.spec])
	p.how2:SetText(format("in points of %s.", ns.DATA.statLabels[ctx.ref] or ctx.ref))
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
