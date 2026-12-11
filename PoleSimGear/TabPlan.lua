-- The Gear Plan tab: one row per slot with a plan item (the player's pick, else the best upgrade),
-- biggest planned gain first; "All gear" adds the slots without one, "Wishlist" lists starred items.
local ADDON, ns = ...
local Tab = {}
ns.TabPlan = Tab
local S = ns.Style
local C = S.C
local format = string.format
-- the columns for the list's width (Tab.Layout); rows take them when made, drawn or resized
local COL = S.PlanCols(S.CONTENT.w - 10)

local function text(parent, size, colour, justify)
	local t = S.Text(parent, size, colour)
	if justify then t:SetJustifyH(justify) end
	return t
end

-- a row's cells at the current columns
local function place(row)
	if row.cols == COL then return end
	row.cols = COL
	S.Place(row.star, "LEFT", COL.star, 0)
	S.Place(row.badge, "LEFT", COL.prio, 0)
	S.Place(row.slotText, "LEFT", COL.slot, 0, COL.slotW)
	S.Place(row.cur, "LEFT", COL.curIcon, 0)
	row.cur:SetNameWidth(COL.curNameW)
	S.Place(row.curScore, "LEFT", COL.curScore, 0, COL.curScoreW)
	S.Place(row.plan, "LEFT", COL.planIcon, 0)
	row.plan:SetNameWidth(COL.planNameW)
	S.Place(row.delta, "LEFT", COL.delta, 0, COL.deltaW)
	S.Place(row.pct, "LEFT", COL.pct, 0, COL.pctW)
	S.Place(row.srcIcon, "LEFT", COL.srcIcon, 0)
	S.Place(row.kind, "LEFT", COL.kind, 0, COL.kindW)
	if row.kindFull then S.SetFitText(row.kind, row.kindFull, COL.kindW) end
	S.Place(row.choose, "LEFT", COL.action, 0)
end

local function make(row)
	row.made = true
	row:SetHeight(S.ROW_H)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.star = S.Star(row, function() Tab.Star(row) end)
	row.star:SetPoint("LEFT", COL.star, 0)
	row.badge = S.Badge(row)
	row.badge:SetPoint("LEFT", COL.prio, 0)
	row.slotText = text(row, 12, C.text)
	row.cur = S.ItemCell(row, 22, COL.curNameW)
	-- the worn item's own tooltip and the slot's plan; a click is the row's
	row.cur:EnableMouse(true)
	row.cur:SetScript("OnEnter", function(self) S.Hover(row, true) Tab.CurrentTooltip(row, self) end)
	row.cur:SetScript("OnLeave", function() S.Hover(row, false) GameTooltip_Hide() end)
	row.cur:SetScript("OnMouseUp", function(_, button) Tab.Click(row, button) end)
	row.curScore = text(row, 11, C.dim, "RIGHT")
	row.plan = S.ItemCell(row, 22, COL.planNameW)
	row.delta = text(row, 12, C.green, "RIGHT")
	row.pct = text(row, 12, C.green, "RIGHT")
	row.srcIcon = row:CreateTexture(nil, "ARTWORK")
	row.srcIcon:SetSize(16, 16)
	row.route = S.Dot(row, 8, C.blue) -- on the source icon's corner: an item on the Polestar route
	row.route:SetPoint("CENTER", row.srcIcon, "TOPRIGHT", -1, -1)
	row.kind = text(row, 11, C.white)
	row.choose = S.Button(row, "Choose", COL.actionW, 18, function()
		local e = row.e
		if not e then return end
		if e.row then return ns.Window.PlanAction({ c = e.row.c, slot = e.def }) end -- a wishlist row: set as plan
		ns.Window.OpenSlot(e.def.key)
	end, S.ACTION)
	row.choose.tip = "Pick another upgrade for this slot"
	row:SetScript("OnEnter", function(self) S.Hover(self, true) Tab.Tooltip(self) end)
	row:SetScript("OnLeave", function(self) S.Hover(self, false) GameTooltip_Hide() end)
	row:SetScript("OnClick", function(self, button) Tab.Click(self, button) end)
end

-- the row's plan row (pick or suggestion) | nil
local function planRow(e) return e.row or (e.entry and e.entry.plan) end

-- The best overall upgrade when the plan row is not it (a pick that gains less, or a near quest
-- suggested over it) | nil
function Tab.BisOver(entry)
	if not (entry and entry.plan and entry.best) or entry.best == entry.plan then return nil end
	if entry.isPick then return entry.betterBy and entry.best or nil end
	return entry.near and entry.best or nil
end
Tab.PlanRow = planRow

-- one entry (View.PlanEntries) -> the row's widgets
local function fill(row, e)
	S.RowBg(row, e.index)
	local def = e.def
	row.badge:Set(e.priority)
	row.slotText:SetText(def and (def.short or def.label) or "")
	local w = e.worn
	-- weapon swap: the owned weapon in the bags the weapons are compared with
	row.cur:Set(w and w.inst, w and w.bag and (S.Colour(C.gold) .. "in bags|r") or nil)
	row.curScore:SetText(w and format("%.1f", w.score) or "")
	local r = planRow(e)
	local entry = e.entry or {}
	if r then
		local sub
		local bis = Tab.BisOver(entry)
		if entry.isPick then
			sub = S.Colour(C.pick) .. "Your pick|r"
		elseif entry.near and bis then
			-- an upgrade from an upcoming guide quest within 2 levels, suggested over the best overall
			sub = S.Colour(C.gold) .. "near quest|r"
			sub = sub .. ns.LevelText(r.at, "  level ")
		elseif r.at then
			sub = ns.LevelText(r.at, "level ")
		end
		if bis then
			-- the name would be cut here: the row tooltip says which item ("Best overall: ...")
			sub = sub .. "  BiS " .. S.Colour(C.green) .. S.Signed(bis.gain) .. "|r"
		end
		local setTag = r.setTag or e.setTag or (entry and entry.setTag)
		if setTag then
			local stag = S.Colour(C.green) .. setTag .. "|r"
			sub = sub and (sub .. "  " .. stag) or stag
		end
		local route
		for _, s in ipairs(r.c.sources) do route = route or s.route end
		if route then -- "in 12 steps": the first source on the Polestar route
			local tag = S.Colour(C.blue) .. ns.Route.Tag(route) .. "|r"
			sub = sub and (sub .. "  " .. tag) or tag
		end
		-- for sale in the auction house (the last scan while it is open)
		local price = ns.AH and ns.AH.PriceOf(r.c.inst)
		if price then
			local tag = S.Colour(C.gold) .. "AH: " .. S.Money(price) .. "|r"
			sub = sub and (sub .. "  " .. tag) or tag
		end
		row.plan:Set(r.c.inst, sub)
		local s = r.c.sources[1]
		local k = s and s.kind
		if k == "crafted" then -- a craft: its materials' cost when the width has room (Reagents.lua)
			local full, short = ns.Reagents.RowTags(r.c)
			if full then ns.Reagents.FitText(row.plan.sub, sub, ns.Reagents.Gold(full), ns.Reagents.Gold(short), "  ") end
		end
		local dc = (r.gain or 0) < -1e-6 and C.gold or C.green
		row.delta:SetTextColor(dc[1], dc[2], dc[3])
		row.pct:SetTextColor(dc[1], dc[2], dc[3])
		row.delta:SetText(S.Signed(r.gain))
		row.pct:SetText(S.Pct(r.gain, r.base)) -- over everything it replaces (main + off hand for a staff)
		row.srcIcon:SetTexture(k and S.KIND_ICON[k])
		row.srcIcon:SetShown(k ~= nil)
		row.kindFull = S.SourceLabel(s)
		S.SetFitText(row.kind, row.kindFull, COL.kindW)
		row.route:SetShown(route ~= nil)
		row.star:Show()
		row.star:Set(ns.Wishlist.Has(r.c.inst))
	elseif e.missing or entry.missing then
		local m = e.missing or entry.missing
		row.plan:Set(ns.View.Inst(m.id, m.bonus), S.Colour(C.orange) .. (e.why or "") .. "|r")
		row.plan:SetDim(true)
		row.kindFull = nil
		row.delta:SetText(""); row.pct:SetText(""); row.srcIcon:Hide(); row.route:Hide(); row.kind:SetText("")
		row.star:Show()
		row.star:Set(ns.Wishlist.Has(ns.View.Inst(m.id, m.bonus)))
	elseif entry.twoHander then
		-- the best weapon set is a two-hander (planned or worn): nothing to plan for the off hand
		row.plan:Set(nil, S.Colour(C.label) .. "nothing to plan|r")
		row.plan.name:SetText(S.Colour(C.label) .. "Uses the two-hander|r")
		row.kindFull = nil
		row.delta:SetText(""); row.pct:SetText(""); row.srcIcon:Hide(); row.route:Hide(); row.kind:SetText("")
		row.star:Hide()
	else
		row.plan:Set(nil, S.Colour(C.label) .. "nothing better now|r")
		row.kindFull = nil
		row.delta:SetText(""); row.pct:SetText(""); row.srcIcon:Hide(); row.route:Hide(); row.kind:SetText("")
		row.star:Hide()
	end
	row.choose:SetShown(def ~= nil and (e.entry ~= nil or e.row ~= nil))
	if e.row and def then
		-- wishlist rows: "Plan" sets the item as the slot's plan ("Picked" once it is)
		local ctx = ns.Context.View()
		local mine = ctx and ns.Plan.Get(ctx.spec, def.key) == ns.Browser.KeyOf(e.row.c.inst)
		row.choose.label:SetText(mine and (S.Colour(C.pick) .. "Picked|r") or "Plan")
		row.choose.tip = mine and "Your pick for this slot (click: back to the suggestion)" or "Set as plan for this slot"
	else
		row.choose.label:SetText("Choose")
		row.choose.tip = "Pick another upgrade for this slot"
	end
end

local function emptyRow(row, msg)
	S.RowBg(row, 1)
	row.badge:Set(nil); row.slotText:SetText(""); row.cur:Set(nil); row.curScore:SetText("")
	row.plan:Set(nil, ""); row.plan.name:SetText(S.Colour(C.label) .. msg .. "|r")
	row.kindFull = nil
	row.delta:SetText(""); row.pct:SetText(""); row.srcIcon:Hide(); row.route:Hide(); row.kind:SetText("")
	row.star:Hide(); row.choose:Hide()
end

local function init(row, e)
	if not row.made then make(row) end
	place(row)
	row.e = e
	if e.empty then return emptyRow(row, e.empty) end
	fill(row, e)
end

function Tab.Create(parent)
	local p = CreateFrame("Frame", nil, parent)
	p.header = CreateFrame("Frame", nil, p)
	p.header:SetPoint("TOPLEFT")
	p.header:SetPoint("TOPRIGHT")
	p.header:SetHeight(20)
	S.Fill(p.header, C.head)
	p.heads = {}
	for _, h in ipairs({ { "prio", "#", "CENTER" }, { "slot", "Slot" }, { "cur", "Current item" }, { "plan", "Plan" },
		{ "delta", "Gain", "RIGHT" }, { "pct", "Gain %", "RIGHT" }, { "src", "Source" } }) do
		local t = S.Text(p.header, 11, C.headText)
		if h[3] then t:SetJustifyH(h[3]) end
		t:SetText(h[2])
		p.heads[h[1]] = t
	end
	p.list = S.List(p, 0, -20, S.CONTENT.w, S.CONTENT.h - 20, S.ROW_H, init)
	Tab.Layout(p, S.CONTENT.w, S.CONTENT.h)
	return p
end

-- the tab at the content's size (w x h): the list stretches, the columns reflow (rows in view too)
function Tab.Layout(p, w, h)
	S.PlaceList(p.list, 0, -20, w, h - 20)
	COL = S.PlanCols(w - 10)
	local hd = p.heads
	S.Place(hd.prio, "LEFT", COL.prio, 0, COL.prioW)
	S.Place(hd.slot, "LEFT", COL.slot, 0, COL.slotW)
	-- "Current item" over the icon, name and score; "Current" when only the icon and score show
	hd.cur:SetText(COL.curNameW > 0 and "Current item" or "Current")
	S.Place(hd.cur, "LEFT", COL.curIcon, 0, COL.curScore + COL.curScoreW - COL.curIcon)
	S.Place(hd.plan, "LEFT", COL.planIcon, 0, COL.planNameW + 26)
	S.Place(hd.delta, "LEFT", COL.delta, 0, COL.deltaW)
	S.Place(hd.pct, "LEFT", COL.pct, 0, COL.pctW)
	S.Place(hd.src, "LEFT", COL.srcIcon, 0, COL.kind + COL.kindW - COL.srcIcon)
	S.EachRow(p.list, function(row) if row.made then place(row) end end)
end

function Tab.Entries()
	local st = ns.Window.state
	local ctx = ns.Context.View()
	if not st.model then
		return { { empty = st.building and "Scoring items..." or (st.why or "Nothing to show") } }
	end
	if not ctx then return { { empty = "No weights for this character." } } end
	local es = ns.Window.PlanEntries(ns.Options.View().show)
	if #es == 0 then
		local show = ns.Options.View().show
		return { { empty = show == "wishlist" and "Your wishlist is empty: star an item in any list."
			or "No upgrades from the ticked sources." } }
	end
	local wish = ns.Options.View().show == "wishlist"
	for i, e in ipairs(es) do
		e.index = i
		if wish then e.worn = e.def and ns.Browser.WornFor(e.def, ctx.worn) end
	end
	return es
end

function Tab.Refresh(p)
	local es = Tab.Entries()
	p.activeSets = es.activeSets
	p.activeSetsText = ns.View and ns.View.ActiveSetsText and ns.View.ActiveSetsText(es.activeSets) or nil
	S.SetList(p.list, es)
end
function Tab.Release(p)
	p.activeSets, p.activeSetsText = nil, nil
	S.SetList(p.list, {})
end

function Tab.Star(row)
	local e = row.e
	local r = e and planRow(e)
	local m = e and (e.missing or (e.entry and e.entry.missing))
	local inst = r and r.c.inst or (m and { id = m.id, bonus = m.bonus })
	if inst then ns.Wishlist.Toggle(inst) end -- WISHLIST_CHANGED redraws the window
end

function Tab.Tooltip(row)
	local e = row.e
	if not (e and not e.empty) then return end
	local r = planRow(e)
	if r then
		local entry = e.entry
		local bis = Tab.BisOver(entry)
		local src = bis and bis.c.sources[1]
		local better = bis and format("Best overall: %s %s%s", bis.c.inst.name or "?", S.Signed(bis.gain),
			src and src.text and (" (" .. src.text .. ")") or "") or nil
		-- a weapon of a planned set: the set's whole gain (the other hand is planned with it)
		local extra = r.setText and { r.setText } or {}
		local setTag = r.setTag or e.setTag or (entry and entry.setTag)
		local setBonus = r.setBonus or e.setBonus or (entry and entry.setBonus)
		if setTag then
			extra[#extra + 1] = format("Set bonus: %s (%+.1f)", setTag, setBonus or 0)
		end
		if better then extra[#extra + 1] = better end
		-- an upcoming guide quest that was under half of the best (Plan.NEAR_SHARE): named, not suggested
		local alt = entry and not entry.isPick and entry.nearAlt
		if alt and alt ~= r then
			extra[#extra + 1] = format("Upcoming guide quest: %s %s (less than half the gain of the best, so not suggested)",
				alt.c.inst.name or "?", S.Signed(alt.gain))
		end
		local hint = entry and "Click: this slot's upgrades. Right-click: back to suggestion, wishlist."
			or "Click: this slot's upgrades."
		return ns.Window.RowTooltip(row, r, ns.Window.Hints(hint, Tab.QuestOf(e)), extra)
	end
	if e.entry and e.entry.twoHander then
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Off hand: uses the two-hander", 1, 1, 1)
		GameTooltip:AddLine("The best weapon set is a two-hander (planned, worn or in your bags): an off hand would replace it with a weaker pair. Nothing to plan here.", 0.6, 0.6, 0.6, true)
		GameTooltip:AddLine("Click: off-hand upgrades.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
		return
	end
	local m = e.missing or (e.entry and e.entry.missing)
	if not m then return end
	local inst = ns.View.Inst(m.id, m.bonus)
	ns.Window.ItemTip(row, inst, function() GameTooltip:AddLine(e.why or "", 1, 0.6, 0.25, true) end)
end

-- The current item cell: the worn item's own tooltip (its inventory slot: for rings and trinkets the
-- one the row shows), then the slot's plan line.
function Tab.CurrentTooltip(row, cell)
	local e = row.e
	if not (e and e.def and e.worn) then return end
	local ctx = ns.Context.View()
	local slot = e.def.slot
	if ctx and ctx.worn[slot] ~= e.worn and ctx.worn[slot + 1] == e.worn then slot = slot + 1 end
	GameTooltip:SetOwner(cell, "ANCHOR_RIGHT")
	if e.worn.bag then
		-- weapon swap: an owned weapon from the bags (its own link: it may have moved since)
		GameTooltip:SetHyperlink(e.worn.inst.link or ns.Window.ItemLink(e.worn.inst))
		GameTooltip:AddLine("In your bags: better than what you wear, so upgrades for this slot are compared with it.", 1, 0.82, 0, true)
		local worn = ctx and ctx.equipped and ctx.equipped[slot]
		if worn then GameTooltip:AddLine("You wear: " .. (worn.inst.name or "?") .. format(" (%.1f)", worn.score), 0.6, 0.6, 0.6, true) end
		GameTooltip:AddLine("Settings: " .. ns.Window.OWNED_SWITCH .. " (untick to compare with what you wear)", 0.6, 0.6, 0.6, true)
	else
		GameTooltip:SetInventoryItem("player", slot)
	end
	local line, r, g, b = ns.Window.SlotPlanLine(slot)
	if line then GameTooltip:AddLine(line, r, g, b, true) end
	local ah = ns.Window.AHLine(slot)
	if ah then GameTooltip:AddLine(ah, C.gold[1], C.gold[2], C.gold[3], true) end
	GameTooltip:Show()
end

-- The row's quest to open in Polestar (Lookup.QuestSource of the plan item) | nil
function Tab.QuestOf(e)
	local r = e and planRow(e)
	return r and ns.Lookup.QuestSource(r.c.sources) or nil
end

function Tab.Click(row, button)
	local e = row.e
	if not (e and e.def) then return end
	-- Shift-click on a quest-sourced row: the quest in Polestar's Lookup (no quest: a plain click)
	local q = Tab.QuestOf(e)
	if q and ns.Lookup.Click(q.questId, button) then return end
	if button ~= "RightButton" then return ns.Window.OpenSlot(e.def.key) end
	local ctx = ns.Context.View()
	if not ctx then return end
	local r = planRow(e)
	local inst = r and r.c.inst or (e.entry and e.entry.missing and ns.View.Inst(e.entry.missing.id, e.entry.missing.bonus))
	-- our own popup (Style.ContextMenu), never Blizzard's Menu system: it taints the unit popup
	local items = {
		{ text = e.def.label, isTitle = true },
		{ text = "Choose another upgrade", onClick = function() ns.Window.OpenSlot(e.def.key) end },
	}
	if e.entry and e.entry.isPick then
		items[#items + 1] = { text = "Back to suggestion", onClick = function() ns.Plan.Clear(ctx.spec, e.def.key) end }
	end
	if q then items[#items + 1] = ns.Lookup.MenuItem(q) end
	if inst then
		items[#items + 1] = { text = ns.Wishlist.Has(inst) and "Remove from wishlist" or "Add to wishlist",
			onClick = function() ns.Wishlist.Toggle(inst) end }
	end
	S.ContextMenu(row, items)
end

ns.Window.RegisterTab("plan", { create = Tab.Create, refresh = Tab.Refresh, release = Tab.Release, layout = Tab.Layout })
