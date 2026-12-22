-- Equip Best from Bags: finds the best owned gear set (Equip.BestOwned) for main spec (any weight
-- mode) or off-spec, equips already-bound upgrades cleanly out of combat, and asks before binding
-- any unbound Bind-on-Equip (BoE) upgrades. Used by Window's Equipped gear bar and Minimap's menu.
local ADDON, ns = ...
local BE = {}
ns.BestEquip = BE

local format = string.format

local SLOT_ORDER = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local SLOT_NAME = {
	[1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs",
	[8] = "Feet", [9] = "Wrist", [10] = "Hands", [11] = "Ring 1", [12] = "Ring 2",
	[13] = "Trinket 1", [14] = "Trinket 2", [15] = "Back", [16] = "Main hand",
	[17] = "Off hand", [18] = "Ranged",
}
BE.SLOT_NAME = SLOT_NAME
BE.STEP_DELAY = 0.12 -- seconds between consecutive bag equips so 2H -> 1H+OH settles cleanly

local function numBags()
	return NUM_BAG_SLOTS or (Constants and Constants.InventoryConstants and Constants.InventoryConstants.NumBagSlots) or 4
end

local function itemBindType(link, id)
	if C_Item and C_Item.GetItemInfo then
		local ok, _, _, _, _, _, _, _, _, _, _, _, _, _, bindType = pcall(C_Item.GetItemInfo, link)
		if ok and type(bindType) == "number" then return bindType end
	end
	local it = id and ns.Items and ns.Items.Get and ns.Items.Get(id)
	return it and it.bd or nil
end

local function isBagItemBound(bag, slot, info)
	if type(info) == "table" and info.isBound ~= nil then
		return info.isBound == true
	end
	if C_Item and C_Item.IsBound and ItemLocation and ItemLocation.CreateFromBagAndSlot then
		local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
		if loc then
			local ok, bound = pcall(C_Item.IsBound, loc)
			if ok then return bound == true end
		end
	end
	return false
end

-- Scan all gear items currently in the player's bags, preserving bag/slot coordinates and BoE state.
-- -> { { inst, bag, slot, link, isBound, boe }, ... }
function BE.ScanBags()
	local out = {}
	local C = C_Container
	if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return out end
	local instant = C_Item and C_Item.GetItemInfoInstant
	for bag = 0, numBags() do
		for slot = 1, C.GetContainerNumSlots(bag) or 0 do
			local info = C.GetContainerItemInfo(bag, slot)
			local link = type(info) == "table" and info.hyperlink
			if type(link) == "string" then
				local maybe = true
				if instant then
					local ok, _, _, _, loc = pcall(instant, link)
					maybe = not ok or type(loc) ~= "string" or ns.Live.EQUIP_LOC[loc] ~= nil
				end
				if maybe then
					local inst = ns.Live and ns.Live.Instance and ns.Live.Instance(link)
					if inst then
						local bound = isBagItemBound(bag, slot, info)
						local bt = itemBindType(link, inst.id)
						local boe = (not bound) and (bt == 2)
						out[#out + 1] = {
							inst = inst,
							bag = bag,
							slot = slot,
							link = link,
							isBound = bound,
							boe = boe,
						}
					end
				end
			end
		end
	end
	return out
end

-- Build a scoring context for a target spec/mode:
--   nil / "view" -> Context.View() (active spec or off-spec currently viewed in window)
--   "main"       -> Context.Get()
--   "off"        -> Context.Other()
--   { mode = m } -> active spec scored with mode m (for quick-equip from Minimap/menu)
function BE.ContextFor(target)
	local Ctx = ns.Context
	if not Ctx then return nil end
	if target == nil or target == "view" then
		return Ctx.View and Ctx.View() or (Ctx.Get and Ctx.Get())
	end
	if target == "main" then
		return Ctx.Get and Ctx.Get()
	end
	if target == "off" then
		return Ctx.Other and Ctx.Other()
	end
	if type(target) == "table" and target.mode then
		local base = Ctx.Get and Ctx.Get()
		if not base then return nil end
		if target.mode == base.mode then return base end
		if not (ns.Bands and ns.Bands.For) then return nil end
		local band, lo, sd = ns.Bands.For(base.cls, base.spec, base.level, target.mode)
		if not (band and sd) then return nil end
		local canDw = Ctx.CanDw and Ctx.CanDw(base.cls, base.level, band) or false
		local worn = (Ctx.WornAt and Ctx.WornAt(base.cls, band)) or base.equipped or {}
		return {
			cls = base.cls, spec = base.spec, group = base.group, mode = target.mode,
			modeLabel = ns.Bands and ns.Bands.ModeLabel and ns.Bands.ModeLabel(target.mode) or target.mode,
			level = base.level, band = band, lo = lo, ref = sd.ref, w = band.w,
			canDw = canDw, rules = sd.rules, worn = worn, equipped = worn,
		}
	end
	return nil
end

local function dispSpec(ctx)
	if not ctx then return "" end
	local s = (ns.Spec and ns.Spec.Display and ns.Spec.Display(ctx.cls, ctx.spec, ctx.mode))
		or (ns.Spec and ns.Spec.Title and ns.Spec.Title(ctx.cls, ctx.spec))
		or ctx.spec or ""
	if ctx.other then return s .. " (off-spec)" end
	return s
end
BE.Label = dispSpec

local function sameInst(a, b)
	return a and b and a.id == b.id and (a.bonus or 0) == (b.bonus or 0)
end

-- Resolve a paired slot (rings 11/12 or trinkets 13/14) so already-worn items stay in their current
-- slot instead of shuffling Ring 1 <-> Ring 2, and unique-equipped upgrades replace their same-id twin.
local function alignPairs(worn, best, s1, s2)
	local w1, w2 = worn[s1], worn[s2]
	local b1, b2 = best[s1], best[s2]
	if not (b1 or b2) then return end
	local list = {}
	if b1 then list[#list + 1] = b1 end
	if b2 then list[#list + 1] = b2 end
	local out = {}
	local used = {}
	-- 1. Keep any entry that is already worn in its exact current slot
	for _, slot in ipairs({ s1, s2 }) do
		local w = worn[slot]
		if w then
			for i, e in ipairs(list) do
				if not used[i] and (e == w or (not e.bag and sameInst(e.inst, w.inst))) then
					out[slot] = e
					used[i] = true
					break
				end
			end
		end
	end
	-- 2. Place remaining entries; if an entry is unique and matches a worn item's id in an open slot, match it
	for i, e in ipairs(list) do
		if not used[i] and e.inst and e.inst.unique then
			for _, slot in ipairs({ s1, s2 }) do
				if not out[slot] and worn[slot] and worn[slot].inst and worn[slot].inst.id == e.inst.id then
					out[slot] = e
					used[i] = true
					break
				end
			end
		end
	end
	-- 3. Fill any remaining open slot(s)
	for i, e in ipairs(list) do
		if not used[i] then
			if not out[s1] then out[s1] = e
			elseif not out[s2] then out[s2] = e end
			used[i] = true
		end
	end
	best[s1], best[s2] = out[s1], out[s2]
end

-- Compute the swap plan for ctx using bag entries (optional: defaults to ScanBags()).
-- -> { ctx, label, all = {...}, bound = {...}, boe = {...}, totalGain } | nil
function BE.Plan(ctx, entries)
	if not (ctx and ctx.cls and ctx.band and ctx.w and ns.Equip and ns.Equip.BestOwned and ns.Browser) then return nil end
	if ctx.preview then return nil end
	entries = entries or BE.ScanBags()
	-- Actual currently equipped items scored with ctx.band weights (never Context.BaseAt's bag overlay)
	local worn
	if ns.Context and ns.Context.WornAt then
		worn = ns.Context.WornAt(ctx.cls, ctx.band)
	else
		worn = {}
		for slot, e in pairs(ctx.equipped or {}) do
			if e and e.inst and not e.bag then
				local role = ns.Equip.ROLE_OF_SLOT[slot] or "gear"
				local sc = (e.inst.stats ~= nil) and ns.Score.Score(e.inst, ctx.w, ctx.cls, role) or (e.score or 0)
				worn[slot] = { inst = e.inst, score = sc }
			end
		end
	end
	local bagInsts, metaByInst = {}, {}
	for _, e in ipairs(entries) do
		bagInsts[#bagInsts + 1] = e.inst
		metaByInst[e.inst] = e
	end
	local B = ns.Browser
	local opts = {
		w = ctx.w, cls = ctx.cls, level = ctx.level, rules = ctx.rules,
		mhInvs = B.Invs({ key = "mainhand" }, ctx.band.style, ctx.canDw),
		ohInvs = B.Invs({ key = "offhand" }, ctx.band.style, ctx.canDw),
	}
	local best = ns.Equip.BestOwned(worn, bagInsts, opts)
	local aligned = {}
	for k, v in pairs(best) do aligned[k] = v end
	alignPairs(worn, aligned, 11, 12)
	alignPairs(worn, aligned, 13, 14)

	local all, bound, boe = {}, {}, {}
	local totalGain = 0
	for _, invSlot in ipairs(SLOT_ORDER) do
		local pick = aligned[invSlot]
		if pick and pick.bag then
			local meta = metaByInst[pick.inst]
			local cur = worn[invSlot]
			-- Compute real slot gain (for 2H replacing 1H+OH, subtract both hands)
			local oldScore = cur and cur.score or 0
			if invSlot == 16 and pick.inst.inv == 17 and cur and cur.inst.inv ~= 17 and worn[17] then
				oldScore = oldScore + (worn[17].score or 0)
			elseif invSlot == 17 and worn[16] and worn[16].inst.inv == 17 and aligned[16] and aligned[16].bag then
				-- 2H -> 1H+OH: 16's swap already carries the 2H oldScore, so 17 starts from 0
				oldScore = 0
			end
			local gain = (pick.score or 0) - oldScore
			local swap = {
				invSlot = invSlot,
				slotName = SLOT_NAME[invSlot] or ("Slot " .. invSlot),
				inst = pick.inst,
				bag = meta and meta.bag,
				bagSlot = meta and meta.slot,
				link = (meta and meta.link) or pick.inst.link,
				oldInst = cur and cur.inst or nil,
				score = pick.score or 0,
				oldScore = oldScore,
				gain = gain,
				boe = meta and meta.boe == true or false,
			}
			all[#all + 1] = swap
			if swap.boe then
				boe[#boe + 1] = swap
			else
				bound[#bound + 1] = swap
			end
			totalGain = totalGain + gain
		end
	end
	return {
		ctx = ctx,
		label = dispSpec(ctx),
		all = all,
		bound = bound,
		boe = boe,
		totalGain = totalGain,
	}
end

local function inCombat()
	return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
end

local function equipSwap(swap)
	if not (swap and swap.link and swap.invSlot) then return false end
	if inCombat() then return false end
	if C_Item and C_Item.EquipItemByName then
		C_Item.EquipItemByName(swap.link, swap.invSlot)
		return true
	end
	return false
end

local function runSequence(swaps, onDone)
	if #swaps == 0 then
		if onDone then onDone(0) end
		return
	end
	local done = 0
	local function step(i)
		if i > #swaps or inCombat() then
			if onDone then onDone(done) end
			return
		end
		if equipSwap(swaps[i]) then done = done + 1 end
		if i < #swaps and C_Timer and C_Timer.After and BE.STEP_DELAY > 0 then
			C_Timer.After(BE.STEP_DELAY, function() step(i + 1) end)
		else
			step(i + 1)
		end
	end
	step(1)
end

-- BoE confirmation dialog ----------------------------------------------------------------------------
local boeDialog

local function qualityColour(q)
	local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
	if qc and qc.r then return qc.r, qc.g, qc.b end
	return 1, 1, 1
end

local function refreshBoeDialog()
	local d = boeDialog
	if not (d and d.swaps) then return end
	if #d.swaps == 0 then
		d:Hide()
		return
	end
	local S = ns.Style
	local C = S.C
	local rowH = 34
	local topY = -58
	local h = 104 + #d.swaps * rowH
	d:SetSize(420, h)
	d.title:SetText(#d.swaps == 1 and "Equip Bind-on-Equip Upgrade?" or format("Equip %d Bind-on-Equip Upgrades?", #d.swaps))
	d.sub:SetText(format("Best for %s, but equipping will bind to you:", d.planLabel or ""))
	for i, r in ipairs(d.rows) do r:Hide() end
	for i, s in ipairs(d.swaps) do
		local r = d.rows[i]
		if not r then
			r = CreateFrame("Frame", nil, d)
			r:SetHeight(rowH - 2)
			r.bg = S.Fill(r, C.rowA)
			r.icon = r:CreateTexture(nil, "ARTWORK")
			r.icon:SetSize(22, 22)
			r.icon:SetPoint("LEFT", 6, 0)
			if r.icon.SetTexCoord then r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
			r.name = S.Text(r, 12, C.white)
			r.name:SetPoint("TOPLEFT", 34, -3)
			r.name:SetWidth(235)
			r.slot = S.Text(r, 10, C.label)
			r.slot:SetPoint("TOPLEFT", 34, -18)
			r.slot:SetWidth(235)
			r.btnEquip = S.Button(r, "Equip", 56, 20, function() end, S.CTA)
			r.btnEquip:SetPoint("RIGHT", -60, 0)
			r.btnSkip = S.Button(r, "Skip", 48, 20, function() end, S.ACTION)
			r.btnSkip:SetPoint("RIGHT", -6, 0)
			r:EnableMouse(true)
			r:SetScript("OnEnter", function(self)
				if self.swap and self.swap.link then
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:SetHyperlink(self.swap.link)
					GameTooltip:Show()
				end
			end)
			r:SetScript("OnLeave", GameTooltip_Hide)
			d.rows[i] = r
		end
		r.swap = s
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 12, topY - (i - 1) * rowH)
		r:SetPoint("TOPRIGHT", -12, topY - (i - 1) * rowH)
		local tex = s.inst.icon and ("Interface\\Icons\\" .. s.inst.icon)
			or (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(s.inst.id))
			or "Interface\\Icons\\INV_Misc_QuestionMark"
		r.icon:SetTexture(tex)
		local qr, qg, qb = qualityColour(s.inst.quality)
		r.name:SetTextColor(qr, qg, qb)
		r.name:SetText(s.inst.name or ("Item " .. tostring(s.inst.id)))
		local oldTxt = s.oldInst and ("replaces " .. (s.oldInst.name or "?")) or "empty slot"
		r.slot:SetText(format("%s  (%s, %s)", s.slotName, S.Signed(s.gain), oldTxt))
		r.btnEquip:SetScript("OnClick", function()
			if inCombat() then
				if ns.Print then ns.Print("Cannot swap gear in combat.") end
				return
			end
			equipSwap(s)
			for idx, x in ipairs(d.swaps) do
				if x == s then table.remove(d.swaps, idx) break end
			end
			refreshBoeDialog()
		end)
		r.btnSkip:SetScript("OnClick", function()
			for idx, x in ipairs(d.swaps) do
				if x == s then table.remove(d.swaps, idx) break end
			end
			refreshBoeDialog()
		end)
		r:Show()
	end
	d.btnAll:SetShown(#d.swaps > 1)
	d:Show()
end

function BE.ShowBoeDialog(plan)
	if not (plan and plan.boe and #plan.boe > 0) then return nil end
	local S = ns.Style
	if not S then return nil end
	local C = S.C
	if not boeDialog then
		local d = CreateFrame("Frame", "PoleSimGearBoeDialog", UIParent)
		d:SetFrameStrata("FULLSCREEN_DIALOG")
		d:SetFrameLevel(200)
		d:SetPoint("CENTER", 0, 60)
		d:EnableMouse(true)
		d:SetMovable(true)
		d:RegisterForDrag("LeftButton")
		d:SetScript("OnDragStart", d.StartMoving)
		d:SetScript("OnDragStop", d.StopMovingOrSizing)
		d.bg = S.Fill(d, C.body)
		d.border = S.Border(d, C.gold)
		d.title = S.Text(d, 14, C.title)
		d.title:SetPoint("TOPLEFT", 14, -12)
		d.title:SetWidth(365)
		d.sub = S.Text(d, 11, C.sub)
		d.sub:SetPoint("TOPLEFT", 14, -32)
		d.sub:SetWidth(392)
		d.close = S.Button(d, "X", 20, 20, function() d:Hide() end, S.CLOSE)
		d.close:SetPoint("TOPRIGHT", -10, -10)
		d.rows = {}
		d.btnAll = S.Button(d, "Equip All BoE", 110, 22, function()
			if inCombat() then
				if ns.Print then ns.Print("Cannot swap gear in combat.") end
				return
			end
			local list = {}
			for i, s in ipairs(d.swaps or {}) do list[i] = s end
			d.swaps = {}
			d:Hide()
			runSequence(list)
		end, S.CTA)
		d.btnAll:SetPoint("BOTTOMLEFT", 12, 10)
		d.btnSkipAll = S.Button(d, "Skip BoE", 90, 22, function()
			d.swaps = {}
			d:Hide()
		end, S.ACTION)
		d.btnSkipAll:SetPoint("BOTTOMRIGHT", -12, 10)
		boeDialog = d
	end
	boeDialog.planLabel = plan.label
	boeDialog.swaps = {}
	for i, s in ipairs(plan.boe) do boeDialog.swaps[i] = s end
	refreshBoeDialog()
	return boeDialog
end

function BE.BoeDialog() return boeDialog end

-- Apply a swap plan: equips bound upgrades immediately, asks before binding any BoE upgrades.
function BE.Apply(plan)
	if not plan then return false end
	if inCombat() then
		if ns.Print then ns.Print("Cannot swap gear in combat.") end
		return false
	end
	if #plan.all == 0 then
		if ns.Print then ns.Print(format("Already wearing your best owned gear for %s.", plan.label)) end
		return false
	end
	if #plan.bound > 0 then
		local boundGain = 0
		for _, s in ipairs(plan.bound) do boundGain = boundGain + (s.gain or 0) end
		runSequence(plan.bound, function(n)
			if n > 0 and ns.Print then
				ns.Print(format("Equipped %d best item%s for %s (%s).", n, n == 1 and "" or "s",
					plan.label, ns.Style and ns.Style.Signed and ns.Style.Signed(boundGain) or format("%+.1f", boundGain)))
			end
		end)
	end
	if #plan.boe > 0 then
		BE.ShowBoeDialog(plan)
		if #plan.bound == 0 and ns.Print then
			ns.Print(format("%d Bind-on-Equip upgrade%s found for %s — confirm in dialog.",
				#plan.boe, #plan.boe == 1 and "" or "s", plan.label))
		end
	end
	return true
end

-- Equip best items for target ("view" | "main" | "off" | { mode = m, switchMode = true }).
function BE.Equip(target)
	if type(target) == "table" and target.mode and target.switchMode then
		local cur = ns.Context and ns.Context.Get and ns.Context.Get()
		if cur and cur.mode ~= target.mode and ns.Spec and ns.Spec.SetMode then
			local group = cur.group or (ns.Spec.ActiveGroup and ns.Spec.ActiveGroup()) or 1
			ns.Spec.SetMode(group, target.mode)
			ns.Fire("STATE", "MODE")
			if ns.Window and ns.Window.Refresh then ns.Window.Refresh() end
		end
	end
	local ctx = BE.ContextFor(target)
	if not ctx then return false end
	local plan = BE.Plan(ctx)
	return BE.Apply(plan)
end

local function countTag(plan)
	if not plan or #plan.all == 0 then return " (equipped)" end
	if #plan.boe > 0 and #plan.bound == 0 then
		return format(" (%d BoE)", #plan.boe)
	elseif #plan.boe > 0 then
		return format(" (%d, %d BoE)", #plan.all, #plan.boe)
	end
	return format(" (%d)", #plan.all)
end

-- Build popup menu items for equipping best gear across main-spec modes and off-spec.
function BE.AddMenuItems(items, ctx)
	if not (ctx and ctx.cls and ctx.spec) then return items end
	local entries = BE.ScanBags()
	items[#items + 1] = { text = "Equip Best from Bags", isTitle = true }
	local modes = (ns.Bands and ns.Bands.Modes and ns.Bands.Modes(ctx.cls, ctx.spec, ctx.level)) or { ctx.mode or "questing" }
	for _, m in ipairs(modes) do
		local mCtx = BE.ContextFor({ mode = m })
		if mCtx then
			local plan = BE.Plan(mCtx, entries)
			local label = (#modes > 1) and (ns.Bands.ModeLabel(m)) or dispSpec(mCtx)
			items[#items + 1] = {
				text = "Main: " .. label .. countTag(plan),
				onClick = function() BE.Equip({ mode = m, switchMode = true }) end,
			}
		end
	end
	local other = ns.Context and ns.Context.Other and ns.Context.Other()
	if other then
		local oPlan = BE.Plan(other, entries)
		items[#items + 1] = {
			text = "Off-spec: " .. dispSpec(other):gsub(" %(off%-spec%)$", "") .. countTag(oPlan),
			onClick = function() BE.Equip("off") end,
		}
	end
	return items
end

-- Open a standalone popup menu anchored to owner (used on right-click of Window's Equip Best button).
function BE.OpenMenu(owner)
	local S = ns.Style
	if not (S and S.OpenPopup) then return nil end
	local existing = S.PopupFrame and S.PopupFrame()
	if existing and existing:IsShown() and existing.owner == owner then
		S.ClosePopup()
		return nil
	end
	local ctx = ns.Context and ns.Context.Get and ns.Context.Get()
	if not ctx then return nil end
	local items = {}
	BE.AddMenuItems(items, ctx)
	return S.OpenPopup(owner, items, { "BOTTOMRIGHT", owner, "TOPRIGHT", 0, 2 }, 230)
end

-- Hover tooltip for Window's Equip Best button: previews bound swaps and BoE upgrades.
function BE.Tooltip(owner, ctx)
	if not (owner and ctx) then return end
	local S = ns.Style
	local C = S and S.C
	GameTooltip:SetOwner(owner, "ANCHOR_TOP")
	if ctx.preview then
		GameTooltip:AddLine("Equip Best", 1, 1, 1)
		GameTooltip:AddLine("Unavailable during Level 60 preview.", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
		return
	end
	local plan = BE.Plan(ctx)
	GameTooltip:AddLine("Equip Best — " .. dispSpec(ctx), 1, 0.82, 0)
	if not plan or #plan.all == 0 then
		GameTooltip:AddLine("Already wearing your best owned gear.", 0.6, 0.9, 0.6)
	else
		if #plan.bound > 0 then
			GameTooltip:AddLine("Ready to equip from bags:", 0.85, 0.9, 0.95)
			for _, s in ipairs(plan.bound) do
				local qr, qg, qb = qualityColour(s.inst.quality)
				GameTooltip:AddDoubleLine(
					format("  %s: %s", s.slotName, s.inst.name or "?"),
					S and S.Signed and S.Signed(s.gain) or format("%+.1f", s.gain),
					qr, qg, qb, 0.2, 0.9, 0.45)
			end
		end
		if #plan.boe > 0 then
			GameTooltip:AddLine("Bind on Equip (will ask before binding):", 1, 0.65, 0.25)
			for _, s in ipairs(plan.boe) do
				local qr, qg, qb = qualityColour(s.inst.quality)
				GameTooltip:AddDoubleLine(
					format("  %s: %s (BoE)", s.slotName, s.inst.name or "?"),
					S and S.Signed and S.Signed(s.gain) or format("%+.1f", s.gain),
					qr, qg, qb, 1, 0.75, 0.3)
			end
		end
	end
	if inCombat() then
		GameTooltip:AddLine("Cannot swap gear while in combat.", 0.95, 0.35, 0.35)
	else
		GameTooltip:AddLine("Left-click: equip for this view  |  Right-click: pick spec / mode", 0.65, 0.68, 0.75)
	end
	GameTooltip:Show()
end

-- Keep the window's Equip Best count live when bag contents change while the window is open.
local bagQueued = false
ns.RegisterEvent("BAG_UPDATE_DELAYED", function()
	if bagQueued or not (ns.Window and ns.Window.RefreshEquipBest) then return end
	if C_Timer and C_Timer.After then
		bagQueued = true
		C_Timer.After(0.2, function()
			bagQueued = false
			ns.Window.RefreshEquipBest()
		end)
	else
		ns.Window.RefreshEquipBest()
	end
end)

-- /psg equip [main|off|quest|dps|heal|tank]
local SLASH_MODES = {
	quest = "questing", questing = "questing",
	dps = "dungeon_dps", dungeon_dps = "dungeon_dps",
	heal = "dungeon_heal", healing = "dungeon_heal", dungeon_heal = "dungeon_heal",
	tank = "dungeon_tank", dungeon_tank = "dungeon_tank",
	raid_dps = "raid_dps", raid_heal = "raid_heal", raid_tank = "raid_tank",
}
if ns.Slash then
	ns.Slash("equip", function(arg)
		arg = (arg or ""):lower():match("^%s*(.-)%s*$")
		if arg == "" or arg == "main" then return BE.Equip("main") end
		if arg == "off" or arg == "offspec" then return BE.Equip("off") end
		local m = SLASH_MODES[arg]
		if m then return BE.Equip({ mode = m, switchMode = true }) end
		if ns.Print then ns.Print("usage: /psg equip [main | off | quest | dps | heal | tank]") end
	end)
end
