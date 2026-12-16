-- The "PoleSim upgrades" panel docked to the right of the auction house (Blizzard_AuctionHouseUI, load
-- on demand: made when it loads). A small button on the AH frame shows and hides it (kept: the
-- ahPanel setting). Scan for upgrades (AH.lua) and the upgrades it found: icon, name with suffix, slot,
-- "lvl N" (look ahead), gain, cheapest price, gain per gold; sorts Gain / Value / Price; hover: the
-- game's item tooltip with PoleSim's lines; click: the item's listings in the AH (buying is yours).
-- Weapon-set rows (one-hander + off hand under a worn two-hander): right-click opens the PARTNER's
-- listings, and after a set row's listings a "Next: <partner>" button does (then hides). They read as a
-- pair at a glance: the partner's small icon on the row's icon, "Main hand + <partner>" in the set
-- colour, and the Price cell shows both items' price ("set of 2"), the price Gain/g uses.
-- A Slot dropdown (our own Style.Dropdown, never Blizzard's Menu: it taints the unit popup) filters the
-- list: "All slots", then the slots in the results with their counts; kept while the AH is open (a
-- re-scan keeps it, All again when that slot has nothing left), back to All when the AH closes.
-- Saved scans (AH.Restore) list the same way with "Last scan 3 h ago" in the status; a row whose price
-- is unusually low for that item (AH.Deal: <= 60% of the median of 3+ earlier days) gets an orange
-- "deal" tag and a tooltip line; the Deals sort lists deals first.
local ADDON, ns = ...
local P = {}
ns.AHPanel = P
local S = ns.Style
local C = S.C
local format = string.format

P.W = 500
P.SPEC_W = 224 -- the Spec dropdown: "Marksmanship (other spec)" fits with room for the popup's radio dot
P.SORT_X, P.SORT_W = 10, 54 -- Deals toggle pill (column headers sort Item / Gain / Price / Gain/g)
P.SLOT_W = 140 -- the Slot dropdown: "Main hand (999)" fits
P.SLOT_X = P.SORT_X + P.SORT_W + 6
P.NEXT_X = P.SLOT_X + P.SLOT_W + 6
P.NEXT_W = P.W - 8 - P.NEXT_X -- the "Next: <partner>" button, right of the Slot dropdown
P.ROW_H = 34
-- row columns (x from the row's left; the row is P.W - 20 wide)
local COL = { star = 4, item = 22, nameW = 208, gain = 264, gainW = 48, price = 316, priceW = 98, value = 418, valueW = 56 }
P.COL = COL
P.DEAL = C.orange
local DEFAULT_ASC = { name = true, gain = false, price = true, value = false }
local sortBy, sortAsc = "gain", false
local slotFilter -- a Browser.SLOTS key, nil = all slots
local minGain = 0 -- minimum row gain to display (0 = show all)
local topNext = false -- scroll back to the top once a spec switch finishes scoring

local function ctxNow() return ns.AH.Context() end

-- the weapon-set row whose listings were opened last: the "Next: <partner>" button opens its partner's
P.nextFor = nil
local function partnerName(r) return r.partner and r.partner.c and r.partner.c.inst and r.partner.c.inst.name or "?" end

-- The Gear Plan's item for the row's slot (your pick, else the suggestion): "plan" on the row.
local function isPlan(r)
	local ctx = ctxNow()
	if not (ctx and r.slot) then return false end
	local pick = ns.Plan.Get(ctx.spec, r.slot.key)
	if pick then return pick == r.key end
	local v = ns.Context.View and ns.Context.View()
	if not (v and not v.preview and v.spec == ctx.spec) then return false end
	local ok, sk = pcall(ns.Window.SuggestedKey, r.slot.key)
	return ok and sk == r.key or false
end

-- the weapon-set colour (partner name, "set of 2", the partner icon's frame)
P.SET = S.hex("6fd6c4")

-- The slot line: slot, "+ <partner>" (set rows; the name cut with "..." to fit the column), tags.
local function slotLine(row, r)
	local slot = r.slot and (r.slot.short or r.slot.label) or ""
	local tags = ""
	if r.consumable and r.consumable.slotRank == 1 then tags = tags .. "  " .. S.Colour(C.gold) .. "#1|r" end
	if r.consumable and r.consumable.meta and r.consumable.meta.reqProf then
		tags = tags .. "  " .. S.Colour(C.orange) .. r.consumable.meta.reqProf .. "|r"
	end
	if r.empty then tags = tags .. "  " .. S.Colour(C.pick) .. "empty slot|r" end
	if r.deal then tags = tags .. "  " .. S.Colour(P.DEAL) .. "deal|r" end
	if (r.at or 0) > 0 then tags = tags .. "  " .. S.Colour(C.gold) .. "lvl " .. r.at .. "|r" end
	if r.anySuffix then tags = tags .. "  " .. S.Colour(C.label) .. "any suffix|r" end
	if isPlan(r) then tags = tags .. "  " .. S.Colour(C.pick) .. "plan|r" end
	if not r.partner then return slot .. tags end
	local name = partnerName(r)
	local function line(n) return slot .. " " .. S.Colour(P.SET) .. "+ " .. n .. "|r" .. tags end
	local fs, text = row.item.sub, line(name)
	fs:SetText(text)
	local cut = #name
	while cut > 4 and (fs:GetStringWidth() or 0) > COL.nameW do
		cut = cut - 1
		text = line(name:sub(1, cut):gsub("%s+$", "") .. "...")
		fs:SetText(text)
	end
	return text
end

local function fill(row, r)
	S.RowBg(row, row.index)
	if r.empty then
		row.baseFill = C.emptyRow
		row.bg:SetColorTexture(C.emptyRow[1], C.emptyRow[2], C.emptyRow[3], 1)
	end
	if row.emptyBar then row.emptyBar:SetShown(r.empty == true) end
	local sub = slotLine(row, r)
	row.item:Set(r.c.inst, sub)
	row.gain:SetText(S.Signed(r.gain))
	local pct = r.consumable and "" or S.Pct(r.gain, r.base)
	local subGain = pct ~= "" and pct or (r.empty and "empty" or "")
	local hasSub = subGain ~= ""
	S.Place(row.gain, "LEFT", COL.gain, hasSub and 6 or 0, COL.gainW)
	row.gainPct:SetText(subGain)
	local gc = (pct == "" and r.empty) and C.pick or C.green
	row.gainPct:SetTextColor(gc[1], gc[2], gc[3])
	row.gainPct:SetAlpha((pct == "" and r.empty) and 1 or 0.82)
	row.gainPct:SetShown(hasSub)
	local p = r.partner
	local stale = ns.AH.IsStale()
	row.price:SetText(S.Money(ns.AH.RowPrice(r)))
	row.price:SetAlpha(stale and 0.68 or 1)
	S.Place(row.price, "LEFT", COL.price, p and 6 or 0, COL.priceW)
	row.priceSub:SetShown(p ~= nil)
	if p then
		row.partnerIcon.icon:SetTexture(S.IconPath(p.c and p.c.inst and p.c.inst.icon))
	end
	row.partnerIcon:SetShown(p ~= nil)
	row.value:SetText(format("%+.1f", r.value))
	row.value:SetAlpha(stale and 0.68 or 1)
	row.star:Set(ns.Wishlist.Has(r.c.inst))
end
P._fill = fill

-- Structured auction details for the docked Obsidian & Gold PoleSim Gear tooltip card.
function P.CardDetails(r, ctx)
	local out = {}
	local at = ns.AH.IsStale() and ns.AH.Restored() or nil
	local qTxt = r.quantity and r.quantity > 1 and format(" (%d listed)", r.quantity) or ""
	out[#out + 1] = { left = (at and "Auction (old)" or "Auction") .. qTxt, right = S.Money(r.price),
		lc = at and C.orange or C.label, rc = at and C.orange or C.white }
	out[#out + 1] = { left = "Gain per gold", right = format("%+.2f", r.value), lc = C.label, rc = C.green }
	if r.partner then
		out[#out + 1] = { left = "Weapon set", right = S.Money(r.setPrice or r.price) .. " total", lc = P.SET, rc = P.SET }
		out[#out + 1] = { text = format("+ %s (%s)", partnerName(r), S.Money(r.partner.price)),
			c = { 0.62, 0.88, 0.84 }, size = 10 }
	end
	if r.alt and r.alt.slot then
		out[#out + 1] = { left = "Also upgrades " .. r.alt.slot.label, right = S.Signed(r.alt.gain),
			lc = C.label, rc = C.green, size = 10 }
	end
	local h = r.history
	if h and h.deal then
		out[#out + 1] = { left = format("Deal: %d%% below usual", math.floor(h.pct * 100 + 0.5)),
			right = format("med %s (%dd)", S.Money(math.floor(h.median + 0.5)), h.days), lc = P.DEAL, rc = C.sub }
	elseif h then
		out[#out + 1] = { left = format("Usual (%dd median)", h.days),
			right = S.Money(math.floor(h.median + 0.5)), lc = C.label, rc = C.sub }
	end
	if h and h.lowest then
		out[#out + 1] = { text = format("Lowest price seen in %d days of scans", h.days), c = C.pick, size = 10 }
	end
	if r.empty then
		out[#out + 1] = { text = "Fills an empty equipment slot", c = C.pick, size = 10 }
	end
	local eff, edef = 0, nil
	if ns.Score and ns.Score.EffectBonus then eff, edef = ns.Score.EffectBonus(r.c.inst, ctx.w) end
	if eff ~= 0 and edef then
		out[#out + 1] = { left = edef.label or "Modeled effect", right = S.Signed(eff), lc = { 0.62, 0.88, 0.84 }, rc = C.green, size = 10 }
		if edef.note then out[#out + 1] = { text = edef.note, c = C.gold, size = 10 } end
	elseif eff == 0 and ns.Score and ns.Score.UnscoredEffect and ns.Score.UnscoredEffect(r.c.inst, ctx.w) then
		out[#out + 1] = { text = "Has equip/use effect (not scored)", c = C.orange, size = 10 }
	end
	local pick = r.slot and ns.Plan and ns.Plan.Get(ctx.spec, r.slot.key)
	if pick and pick == ns.Browser.KeyOf(r.c.inst) then
		out[#out + 1] = { text = "Your pick for " .. r.slot.label, c = C.gold, size = 10 }
	end
	if ns.Wishlist and ns.Wishlist.Has(r.c.inst) then
		out[#out + 1] = { text = "|A:auctionhouse-icon-favorite:12:12|a On your wishlist", c = C.gold, size = 10 }
	end
	if ctx.other then
		out[#out + 1] = { text = format("Scored for %s (vs best owned, bags included)", ns.Spec.Title(ctx.cls, ctx.spec)),
			c = C.blue, size = 10 }
	end
	if at then
		out[#out + 1] = { text = "Last scan " .. ns.AH.Age(at) .. " ago: listings may have changed", c = C.orange, size = 10 }
	end
	if r.anySuffix then
		out[#out + 1] = { text = format("All suffixes grouped: scored with %s; weakest (%s) is %s",
			r.anySuffix.best or "?", r.anySuffix.worstName or "?", S.Signed(r.anySuffix.worst or 0)), c = C.label, size = 10 }
	end
	out[#out + 1] = { divider = true }
	out[#out + 1] = { text = "Click: open listings, cheapest first (buying is yours)", c = C.label, size = 10 }
	if r.partner then
		out[#out + 1] = { text = "Right-click: " .. partnerName(r) .. "'s listings", c = P.SET, size = 10 }
	end
	return out
end

-- The row tooltip: the game's item tooltip (with the row's suffix), plus PoleSim's docked Obsidian & Gold
-- card containing score, gain, price, gain per gold, weapon set, deal info, and click hints.
function P.Tooltip(row)
	local r = row.d
	local ctx = ctxNow()
	if not (r and ctx) then return end
	if r.consumable and GameTooltip then
		local m = r.consumable.meta
		row.psgItemTip = true
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		if GameTooltip.SetItemByID then
			GameTooltip:SetItemByID(r.c.inst.id)
		else
			GameTooltip:SetText(m.name, 1, 0.82, 0)
		end
		local clines = ns.Consumables and ns.Consumables.TooltipLines(r.c.inst.id, ctx, true)
		if clines then
			GameTooltip:AddLine(" ")
			for _, l in ipairs(clines) do
				local a, b = l[3] or C.sub, l[4] or C.sub
				if l[2] then
					GameTooltip:AddDoubleLine(l[1], l[2], a[1], a[2], a[3], b[1], b[2], b[3])
				else
					GameTooltip:AddLine(l[1], a[1], a[2], a[3], true)
				end
			end
		end
		GameTooltip:AddDoubleLine("Auction (cheapest)", S.Money(r.price), C.label[1], C.label[2], C.label[3], 1, 1, 1)
		GameTooltip:AddDoubleLine("Gain per gold", format("%+.2f", r.value or 0), C.label[1], C.label[2], C.label[3], C.green[1], C.green[2], C.green[3])
		if m.dur and m.dur > 0 and r.price > 0 then
			local perHr = math.floor(r.price * (60 / m.dur) + 0.5)
			GameTooltip:AddDoubleLine("Cost per hour (" .. m.dur .. "m buff)", S.Money(perHr), C.label[1], C.label[2], C.label[3], C.gold[1], C.gold[2], C.gold[3])
		end
		GameTooltip:AddLine("Click: open listings in the auction house", C.label[1], C.label[2], C.label[3], true)
		GameTooltip:Show()
		return
	end
	local band = r.at and ns.Context.At(r.at, ctx) or ctx
	local extra = { "Auction house: " .. S.Money(r.price) .. (r.quantity and r.quantity > 1 and format(" (cheapest of %d)", r.quantity) or " (cheapest)") }
	if r.empty then extra[#extra + 1] = "Fills an empty equipment slot" end
	if ctx.other then
		extra[#extra + 1] = format("Scored for %s: compared with the best items you own for it, bags included", ns.Spec.Title(ctx.cls, ctx.spec))
	end
	if r.partner then
		extra[#extra + 1] = format("Weapon set with %s (%s): %s together", r.partner.c.inst.name or "?", S.Money(r.partner.price), S.Money(r.setPrice or r.price))
	end
	if r.alt and r.alt.slot then
		extra[#extra + 1] = format("Also upgrades %s (%s)", r.alt.slot.label, S.Signed(r.alt.gain))
	end
	extra[#extra + 1] = format("Gain per gold: %+.2f", r.value)
	local h = r.history
	if h and h.deal then
		extra[#extra + 1] = S.Colour(P.DEAL) .. format("Deal: %d%% below usual (median %s over %d days)|r",
			math.floor(h.pct * 100 + 0.5), S.Money(math.floor(h.median + 0.5)), h.days)
	elseif h then
		extra[#extra + 1] = format("Usual price: %s (median over %d days)", S.Money(math.floor(h.median + 0.5)), h.days)
	end
	if h and h.lowest then extra[#extra + 1] = format("Lowest price seen in %d days of scans", h.days) end
	local at = ns.AH.IsStale() and ns.AH.Restored() or nil
	if at then
		extra[#extra + 1] = "Price from the last scan, " .. ns.AH.Age(at) .. " ago: the listings may have changed"
	end
	if r.anySuffix then
		extra[#extra + 1] = format("The browse list shows every suffix of this item as one row: scored with the best (%s); the weakest (%s) gains %s. Its listings show each one's suffix.",
			r.anySuffix.best or "?", r.anySuffix.worstName or "?", S.Signed(r.anySuffix.worst or 0))
	end
	local daylight = ns.AH.DaylightFrame()
	local hint = daylight and "Click: search by name on DaylightUI's Buy tab"
		or "Click: its listings in the auction house, cheapest first (buying is yours)"
	if r.partner then
		hint = hint .. "\nRight-click: " .. (daylight and "search for " .. partnerName(r) or partnerName(r) .. "'s listings")
	end
	local details = P.CardDetails(r, ctx)
	ns.Window.ItemTip(row, r.c.inst, function()
		ns.Window.RowLines(r, ctx, band, hint, extra, details)
	end)
end

-- Left: the row's listings (a set row then offers "Next: <partner>"); right: a set row's partner's.
function P.Open(r)
	local ok, why = ns.AH.Select(r)
	if not ok and why then ns.Print(why) end
	P.SetNext(ok and r and r.partner and r or nil)
end
function P.OpenPartner(r)
	if not (r and r.partner) then return end
	local ok, why = ns.AH.SelectPartner(r)
	if why then ns.Print(why) end
	if ok then P.SetNext(nil) end
end
function P.SetNext(r)
	P.nextFor = r
	local b = P.frame and P.frame.next
	if not b then return end
	if r then
		-- the partner's name cut with "..." to fit the button (the tooltip has it whole)
		local name = partnerName(r)
		local text, cut = "Next: " .. name, #name
		b.label:SetText(text)
		while cut > 4 and (b.label:GetStringWidth() or 0) > P.NEXT_W - 12 do
			cut = cut - 1
			text = "Next: " .. name:sub(1, cut):gsub("%s+$", "") .. "..."
			b.label:SetText(text)
		end
		b.tip = "The other half of the weapon set: " .. name .. "'s listings"
	end
	b:SetShown(r ~= nil)
	if P.frame and P.frame.minGainBox then P.frame.minGainBox:SetShown(r == nil) end
end

local function make(row)
	row.made = true
	row:SetHeight(P.ROW_H)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.emptyBar = row:CreateTexture(nil, "OVERLAY")
	row.emptyBar:SetPoint("TOPLEFT", 0, -1)
	row.emptyBar:SetPoint("BOTTOMLEFT", 0, 1)
	row.emptyBar:SetWidth(3)
	row.emptyBar:SetColorTexture(C.pick[1], C.pick[2], C.pick[3], 1)
	row.emptyBar:Hide()
	row.gain = S.Text(row, 12, C.green)
	row.gain:SetJustifyH("RIGHT")
	S.Place(row.gain, "LEFT", COL.gain, 0, COL.gainW)
	row.gainPct = S.Text(row, 10, C.green)
	row.gainPct:SetAlpha(0.82)
	row.gainPct:SetJustifyH("RIGHT")
	S.Place(row.gainPct, "LEFT", COL.gain, -7, COL.gainW)
	row.gainPct:Hide()
	row.star = S.Star(row, function() if row.d then ns.Wishlist.Toggle(row.d.c.inst) end end)
	row.star:SetPoint("LEFT", COL.star, 0)
	row.item = S.ItemCell(row, 26, COL.nameW)
	row.item:SetPoint("LEFT", COL.item, 0)
	-- a weapon set's partner: its small icon over the row icon's bottom-right corner, framed in the set colour
	local pi = CreateFrame("Frame", nil, row.item)
	pi:SetSize(14, 14)
	pi:SetPoint("CENTER", row.item.icon, "BOTTOMRIGHT", -3, 3)
	if pi.SetFrameLevel and row.item.GetFrameLevel then pi:SetFrameLevel((row.item:GetFrameLevel() or 0) + 2) end
	pi.bg = S.Fill(pi, C.body)
	pi.icon = pi:CreateTexture(nil, "ARTWORK")
	pi.icon:SetPoint("TOPLEFT", 1, -1)
	pi.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	if pi.icon.SetTexCoord then pi.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
	pi.border = S.Border(pi, P.SET)
	pi:Hide()
	row.partnerIcon = pi
	row.price = S.Text(row, 11, C.text)
	row.price:SetJustifyH("RIGHT")
	S.Place(row.price, "LEFT", COL.price, 0, COL.priceW)
	row.priceSub = S.Text(row, 9, P.SET)
	row.priceSub:SetJustifyH("RIGHT")
	S.Place(row.priceSub, "LEFT", COL.price, -8, COL.priceW)
	row.priceSub:SetText("set of 2")
	row.priceSub:Hide()
	row.value = S.Text(row, 11, C.dim)
	row.value:SetJustifyH("RIGHT")
	S.Place(row.value, "LEFT", COL.value, 0, COL.valueW)
	row:SetScript("OnEnter", function(self) S.Hover(self, true) P.Tooltip(self) end)
	row:SetScript("OnLeave", function(self) S.Hover(self, false) GameTooltip_Hide() end)
	row:SetScript("OnClick", function(self, button)
		if button == "RightButton" then return P.OpenPartner(self.d) end
		P.Open(self.d)
	end)
end

local function init(row, d)
	if not row.made then make(row) end
	row.d = d
	row.index = d.index
	fill(row, d)
end

-- The panel's status line: the scan's, else what to do.
function P.StatusText()
	local s = ns.AH.Status()
	if s then return s end
	local ctx = ctxNow()
	if not ctx then return "No weights for this character." end
	local ahead = ns.Options.NumericAhead and ns.Options.NumericAhead() or (type(ns.Options.View().ahead) == "number" and ns.Options.View().ahead or 0)
	return format("Gear you can wear up to level %d (look ahead %d)", math.min(60, ctx.level + ahead), ahead)
end

-- The Spec dropdown's choices: the active spec+mode first, then the dual-spec other spec (when there
-- is one), then the class's remaining supported specs, then the active spec's alternate weight types
-- (e.g. Dungeon Heal / Dungeon DPS) for 1-click dungeon shopping. Picking another spec/mode scores only
-- this panel (non-active choices compare against the best items owned, bags included) and resets on close.
local function ctxKey(ctx)
	if not (ctx and ctx.spec) then return nil end
	return ns.Spec.MakeKey and ns.Spec.MakeKey(ctx.spec, ctx.mode) or ctx.spec
end
local function dispName(cls, sp, md)
	return ns.Spec.Display and ns.Spec.Display(cls, sp, md) or ns.Spec.Title(cls, sp)
end
function P.SpecList()
	local cls = ns.Context.ClassKey()
	if not cls then return {} end
	local active = ns.Context.Get()
	local other = ns.Context.Other and ns.Context.Other()
	local aVal = ctxKey(active)
	local oVal = ctxKey(other)
	local out, added = {}, {}
	if aVal then
		out[#out + 1] = { value = aVal, text = dispName(cls, active.spec, active.mode) .. " (active)" }
		added[aVal] = true
	end
	if oVal and not added[oVal] then
		local tag = other.group == "off" and " (off-spec)" or " (other spec)"
		out[#out + 1] = { value = oVal, text = dispName(cls, other.spec, other.mode) .. tag }
		added[oVal] = true
	end
	local lvl = (active and active.level) or (ns.Context.Level and ns.Context.Level()) or nil
	for _, k in ipairs(ns.Spec.Keys(cls)) do
		local defM = (ns.Bands and ns.Bands.DefaultMode and ns.Bands.DefaultMode(cls, k, lvl)) or "questing"
		local v = ns.Spec.MakeKey(k, defM)
		if v and not added[v] then
			out[#out + 1] = { value = v, text = dispName(cls, k, defM) }
			added[v] = true
		end
	end
	if active and active.spec and ns.Bands and ns.Bands.Modes then
		for _, m in ipairs(ns.Bands.Modes(cls, active.spec, lvl)) do
			local v = ns.Spec.MakeKey(active.spec, m)
			if v and not added[v] then
				out[#out + 1] = { value = v, text = dispName(cls, active.spec, m) }
				added[v] = true
			end
		end
	end
	return out
end
function P.SpecTip()
	local ctx = ctxNow()
	if not (ctx and ctx.spec) then
		return "Pick a spec or weight type to score this auction house view for it (only affects this panel; resets when the auction house closes)"
	end
	local title = dispName(ctx.cls, ctx.spec, ctx.mode)
	local prof = ctx.profile or (ns.Bands and ns.Bands.Profile and ns.Bands.Profile(ctx.cls, ctx.spec, ctx.mode))
	local extra = prof and prof.summary and ("\n" .. prof.summary .. (prof.warning and (" " .. prof.warning) or "")) or ""
	if ctx.other then
		local other = ns.Context.Other and ns.Context.Other()
		local who = (other and ctxKey(other) == ctxKey(ctx)) and (title .. " (your other spec)") or title
		return format("Scoring for %s: compared with the best items you own for it, bags included. Only affects this panel; resets when the auction house closes.%s", who, extra)
	end
	local src = ctx.specSource == "chosen" and "chosen in Settings"
		or (ctx.specSource == "default" and "default" or "from your talents")
	return format("Scoring for %s (your active spec, %s). Pick another spec or dungeon weight type to browse upgrades for it here (only affects this panel; resets when the auction house closes).%s", title, src, extra)
end
function P.SetSpec(key)
	P.SetNext(nil)
	ns.Window.ReleaseItemTip()
	topNext = true
	ns.AH.SetSpec(key)
	P.Refresh(true)
end

-- Rows per slot key in the results -> counts (dual-wield one-handers that upgrade both hands count
-- under both Main hand and Off hand so either slot can be filtered cleanly).
local function passesMinGain(r)
	return minGain <= 0 or ((r.gain or 0) >= minGain - 1e-6)
end
local function slotCounts()
	local n = {}
	for _, r in ipairs(ns.AH.Rows()) do
		if passesMinGain(r) then
			local k = r.slot and r.slot.key
			if k then n[k] = (n[k] or 0) + 1 end
		end
		if r.alt and passesMinGain(r.alt) then
			local k = r.slot and r.slot.key
			local ak = r.alt.slot and r.alt.slot.key
			if ak and ak ~= k then n[ak] = (n[ak] or 0) + 1 end
		end
	end
	return n
end
-- The Slot dropdown's choices: "All slots", then the slots in the results (and the chosen one, while a
-- re-scan runs) in paper-doll order, with their counts.
function P.SlotList()
	local n = slotCounts()
	local out = { { text = "All slots", value = "all" } }
	if ns.AH.ScanKind and ns.AH.ScanKind() == "consumables" and ns.Consumables then
		for _, cdef in ipairs(ns.Consumables.Categories()) do
			if n[cdef.key] or cdef.key == slotFilter then
				out[#out + 1] = { text = format("%s (%d)", cdef.label, n[cdef.key] or 0), value = cdef.key }
			end
		end
		return out
	end
	for _, def in ipairs(ns.Browser.SLOTS) do
		if n[def.key] or def.key == slotFilter then
			out[#out + 1] = { text = format("%s (%d)", def.short or def.label, n[def.key] or 0), value = def.key }
		end
	end
	return out
end
function P.SlotFilter() return slotFilter end
function P.SetSlot(key)
	slotFilter = key ~= "all" and key or nil
	P.Refresh(true)
end

local function syncMinGainUI(skipText)
	local f = P.frame
	if not (f and f.minGain) then return end
	if not skipText then
		local txt = minGain > 0 and format("%g", minGain) or ""
		if f.minGain:GetText() ~= txt then f.minGain:SetText(txt) end
	end
	local active = minGain > 0
	local focused = f.minGain.HasFocus and f.minGain:HasFocus()
	S.SetBorder(f.minGain.border, (focused or active) and C.gold or C.ddBorder)
	if f.minGainPlaceholder then
		local t = f.minGain:GetText() or ""
		f.minGainPlaceholder:SetShown(t == "" and not focused)
	end
	if f.minGainClear then f.minGainClear:SetShown(active) end
end
function P.MinGain() return minGain end
function P.SetMinGain(v, skipText)
	local n = tonumber(v)
	minGain = (n and n > 0) and n or 0
	syncMinGainUI(skipText)
	P.Refresh(true)
end

-- top: back to the top of the list (a new slot filter); else the scroll position stays
function P.Refresh(top)
	local f = P.frame
	if not (f and f:IsShown()) then return end
	local scanning = ns.AH.Scanning()
	local isCons = ns.AH.ScanKind and ns.AH.ScanKind() == "consumables"
	local stale = not scanning and ns.AH.IsStale()
	-- the chosen slot has nothing left after a scan: all slots again (keep when filtering by min gain)
	if slotFilter and not scanning and minGain <= 0 and not slotCounts()[slotFilter] then slotFilter = nil end
	local idleLabel = isCons and "Scan consumables" or "Scan for upgrades"
	f.scan.label:SetText(scanning and "Cancel" or (stale and "Refresh scan" or idleLabel))
	S.SetColours(f.scan, scanning and S.CTA_CANCEL or (stale and S.CTA_STALE or S.CTA))
	if f.consBtn then S.SetColours(f.consBtn, isCons and S.SORT_ON or S.SORT) end
	f.scan.tip = scanning and "Stop the scan (what it found so far stays)"
		or (stale and "These prices are from an earlier scan — click to run a fresh auction house scan"
			or "Search the auction house for gear you can wear (a few searches, one at a time); upgrades are listed here")
	f.status:SetText(P.StatusText())
	local sc = stale and C.orange or C.sub
	f.status:SetTextColor(sc[1], sc[2], sc[3])
	if f.statusBox then f.statusBox:SetStale(stale) end
	if f.headBg then
		local hc = stale and C.staleBg or C.head
		f.headBg:SetColorTexture(hc[1], hc[2], hc[3], 1)
	end
	if f.headLine then f.headLine:SetShown(stale) end
	if f.colHeads then
		for _, b in ipairs(f.colHeads) do
			local active = b.key == sortBy
			local isOldPrice = b.key == "price" and stale
			b.label:SetText(isOldPrice and "Price (old)" or b.baseLabel)
			local tc = isOldPrice and C.orange or (active and C.gold or C.headText)
			b.textColor = tc
			b.label:SetTextColor(tc[1], tc[2], tc[3])
			b.bar:SetShown(active)
			b.arrow:SetShown(active)
			if active and b.arrow.SetRotation then b.arrow:SetRotation(sortAsc and math.pi or 0) end
			if b.align == "RIGHT" then
				b.label:ClearAllPoints()
				b.label:SetPoint("RIGHT", active and -12 or 0, 0)
			end
		end
	end
	f.spec:Update()
	f.spec.tip = P.SpecTip()
	if f.deals then S.SetColours(f.deals, sortBy == "deal" and S.SORT_ON or S.SORT) end
	local src = ns.AH.ForSlot and ns.AH.ForSlot(slotFilter) or ns.AH.Rows()
	local list = {}
	for _, r in ipairs(ns.AH.Sort(src, sortBy, sortAsc)) do
		if (not slotFilter or (r.slot and r.slot.key == slotFilter)) and passesMinGain(r) then
			list[#list + 1] = r
			r.index = #list
		end
	end
	S.SetList(P.list, list, top == true)
	f.slot:Update()
	-- off (faded) until a finished scan has listed something, and while a scan runs: an empty
	-- dropdown before the first scan only confuses
	local ready = not scanning and #ns.AH.Rows() > 0
	if f.slot:IsEnabled() ~= ready then S.SetEnabled(f.slot, ready) end
	f.slot.tip = ready and "Show the upgrades for one slot (the sort still applies)"
		or "Scan first: then pick a slot to show"
	if minGain > 0 and #ns.AH.Rows() > 0 then
		f.empty:SetText(format("No items with gain >= %g.", minGain))
	else
		f.empty:SetText("No upgrades for sale right now.")
	end
	f.empty:SetShown(#list == 0 and not scanning and ns.AH.Status() ~= nil)
end

function P.SortState() return sortBy, sortAsc end
function P.SetSort(by, asc)
	sortBy = by or "gain"
	if asc ~= nil then
		sortAsc = asc == true
	else
		sortAsc = DEFAULT_ASC[sortBy] == true
	end
	P.Refresh()
end
function P.ClickSort(by)
	if sortBy == by then
		sortAsc = not sortAsc
		P.Refresh()
	else
		P.SetSort(by)
	end
end

local function create(ahf)
	local f = CreateFrame("Frame", "PoleSimGearAHPanel", ahf)
	P.frame = f
	f:SetWidth(P.W)
	f:EnableMouse(true)
	f.bg = S.Fill(f, C.body, 0.98)
	f.border = S.Border(f, C.border)

	-- Unified Obsidian & Gold header bar (no duplicate title)
	local hdr = S.Panel(f, 0, 0, P.W, 34, C.titleBg, C.titleLine)
	local hIcon = hdr:CreateTexture(nil, "ARTWORK")
	hIcon:SetSize(20, 20)
	hIcon:SetPoint("LEFT", 10, 0)
	hIcon:SetTexture(S.LOGO)
	S.Frame(hdr, hIcon, C.gold)
	f.title = S.Text(hdr, 14, C.title)
	f.title:SetPoint("LEFT", 36, 0)
	f.title:SetText("Auction Upgrades")
	f.spec = S.Dropdown(hdr, P.SPEC_W, 22, P.SpecList, function(v)
		local ctx = ctxNow()
		return ctx ~= nil and ctxKey(ctx) == v
	end, P.SetSpec)
	f.spec:SetPoint("RIGHT", -8, 0)
	f.specLabel = S.Text(hdr, 10, C.label)
	f.specLabel:SetPoint("RIGHT", f.spec, "LEFT", -6, 0)
	f.specLabel:SetText("Scored for")

	-- Prominent CTA Scan button (emerald live / amber Refresh when showing old scan / crimson Cancel) + status pill
	f.scan = S.Button(f, "Scan for upgrades", 142, 26, function()
		if ns.AH.Scanning() then return ns.AH.Cancel() end
		P.SetNext(nil)
		local ok, why = ns.AH.Scan()
		if not ok and why then ns.Print(why) end
		P.Refresh()
	end, S.CTA)
	f.scan:SetPoint("TOPLEFT", 10, -42)
	f.statusBox = S.Panel(f, 158, -42, P.W - 168, 26, C.staleBg, C.staleBorder)
	local staleBar = f.statusBox:CreateTexture(nil, "ARTWORK")
	staleBar:SetPoint("TOPLEFT", 1, -1)
	staleBar:SetPoint("BOTTOMLEFT", 1, 1)
	staleBar:SetWidth(3)
	staleBar:SetColorTexture(C.orange[1], C.orange[2], C.orange[3], 1)
	f.statusBox.bar = staleBar
	function f.statusBox:SetStale(on)
		self.stale = on == true
		self.bg:SetShown(self.stale)
		self.bar:SetShown(self.stale)
		for _, t in ipairs(self.border) do t:SetShown(self.stale) end
	end
	f.statusBox:SetStale(false)
	f.status = S.Text(f.statusBox, 11, C.sub)
	f.status:SetPoint("LEFT", 8, 0)
	f.status:SetWidth(P.W - 180)

	-- Deals pill + Slot dropdown + Next partner button (column headers handle Item / Gain / Price / Gain/g sorts)
	f.deals = S.Button(f, "Deals", P.SORT_W, 22, function()
		if sortBy == "deal" then P.SetSort("gain", false) else P.SetSort("deal") end
	end, S.SORT)
	f.deals.key = "deal"
	f.deals.tip = "Unusually cheap first (price at most 60% of its usual, from 3+ earlier days of scans), then gain. Click again to return to default sort."
	f.deals:SetPoint("TOPLEFT", P.SORT_X, -76)
	f.sorts = { f.deals }
	f.slot = S.Dropdown(f, P.SLOT_W, 22, P.SlotList, function(v) return (slotFilter or "all") == v end, P.SetSlot)
	f.slot:SetPoint("TOPLEFT", P.SLOT_X, -76)
	f.slot.tip = "Show the upgrades for one slot (the sort still applies)"
	f.next = S.Button(f, "", P.NEXT_W - 96, 22, function() if P.nextFor then P.OpenPartner(P.nextFor) end end, S.ACTION)
	f.next:SetPoint("TOPLEFT", P.NEXT_X, -76)
	f.next:Hide()

	-- Min gain filter tucked neatly between Slot dropdown and Consumables toggle (swaps out when Next partner shows)
	local mgBox = CreateFrame("Frame", nil, f)
	mgBox:SetPoint("TOPLEFT", P.NEXT_X, -76)
	mgBox:SetSize(178, 22)
	f.minGainBox = mgBox
	local mgLbl = S.Text(mgBox, 11, C.label)
	mgLbl:SetPoint("LEFT", 4, 0)
	mgLbl:SetText("Min gain")
	local mg = CreateFrame("EditBox", nil, mgBox)
	mg:SetPoint("LEFT", 58, 0)
	mg:SetSize(64, 22)
	if mg.SetAutoFocus then mg:SetAutoFocus(false) end
	if mg.SetMaxLetters then mg:SetMaxLetters(6) end
	if mg.SetTextInsets then mg:SetTextInsets(6, 6, 0, 0) end
	if mg.SetFont then mg:SetFont(S.FONT, 11, "") end
	if mg.SetTextColor then mg:SetTextColor(C.text[1], C.text[2], C.text[3]) end
	if mg.SetJustifyH then mg:SetJustifyH("CENTER") end
	mg.bg = S.Fill(mg, C.dd, 1)
	mg.border = S.Border(mg, C.ddBorder)
	local mgPh = S.Text(mg, 11, C.dim)
	mgPh:SetPoint("CENTER", 0, 0)
	mgPh:SetText("0")
	f.minGainPlaceholder = mgPh
	mg:SetScript("OnTextChanged", function(self, user)
		if not user then return end
		local raw = self:GetText() or ""
		local clean = raw:gsub("[^%d%.]", "")
		-- allow at most one decimal point
		local dot = clean:find(".", 1, true)
		if dot then clean = clean:sub(1, dot) .. clean:sub(dot + 1):gsub("%.", "") end
		if clean ~= raw then self:SetText(clean) end
		P.SetMinGain(clean, true)
	end)
	mg:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	mg:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	mg:SetScript("OnEditFocusGained", function(self)
		self:HighlightText()
		syncMinGainUI(true)
	end)
	mg:SetScript("OnEditFocusLost", function() syncMinGainUI(true) end)
	mg:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("Minimum upgrade gain to show (points of your spec's main stat, e.g. 5 or 10). Helpful when sorting by Gain/g or Price.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	mg:SetScript("OnLeave", GameTooltip_Hide)
	f.minGain = mg
	f.minGainClear = S.Button(mgBox, "X", 20, 22, function()
		if f.minGain.ClearFocus then f.minGain:ClearFocus() end
		P.SetMinGain(0)
	end, S.CLOSE)
	f.minGainClear:SetPoint("LEFT", 126, 0)
	f.minGainClear.tip = "Clear minimum gain filter"
	f.minGainClear:Hide()

	f.consBtn = S.Button(f, "Consumables", 90, 22, function()
		if not (ns.AH and ns.AH.SetScanKind) then return end
		P.SetNext(nil)
		slotFilter = nil
		ns.AH.SetScanKind(ns.AH.ScanKind() == "consumables" and "gear" or "consumables")
		P.Refresh(true)
	end, S.SORT)
	f.consBtn:SetPoint("TOPRIGHT", -8, -76)
	f.consBtn.tip = "Switch between Gear upgrades and simulated Consumable deals (Gain per gold)"

	local head = CreateFrame("Frame", nil, f)
	head:SetPoint("TOPLEFT", 4, -104)
	head:SetSize(P.W - 18, 22)
	f.headBg = S.Fill(head, C.head)
	f.headLine = head:CreateTexture(nil, "OVERLAY")
	f.headLine:SetPoint("BOTTOMLEFT")
	f.headLine:SetPoint("BOTTOMRIGHT")
	f.headLine:SetHeight(1)
	f.headLine:SetColorTexture(C.staleBorder[1], C.staleBorder[2], C.staleBorder[3], 1)
	f.headLine:Hide()
	f.colHeads = {}
	for _, h in ipairs({
		{ key = "name", label = "Item", x = COL.item - 4, w = COL.gain - 6 - (COL.item - 4), align = "LEFT",
			tip = "Click to sort by item name (A-Z; click again to reverse)" },
		{ key = "gain", label = "Gain", x = COL.gain - 6, w = COL.gainW + 6, align = "RIGHT",
			tip = "Click to sort by upgrade gain (biggest first; click again to reverse)" },
		{ key = "price", label = "Price", x = COL.price, w = COL.priceW, align = "RIGHT", ref = "priceHead",
			tip = "Click to sort by price (cheapest first; click again to reverse)" },
		{ key = "value", label = "Gain/g", x = COL.value - 2, w = COL.valueW + 2, align = "RIGHT",
			tip = "Click to sort by gain per gold (best value first; click again to reverse)" },
	}) do
		local b = CreateFrame("Button", nil, head)
		b:SetPoint("TOPLEFT", h.x, 0)
		b:SetSize(h.w, 22)
		b.key, b.align, b.baseLabel, b.tip = h.key, h.align, h.label, h.tip
		b.hl = S.Fill(b, C.sortHover, 0.75)
		b.hl:Hide()
		b.bar = b:CreateTexture(nil, "OVERLAY")
		b.bar:SetPoint("BOTTOMLEFT", 0, 0)
		b.bar:SetPoint("BOTTOMRIGHT", 0, 0)
		b.bar:SetHeight(2)
		b.bar:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 1)
		b.bar:Hide()
		b.label = S.Text(b, 11, C.headText)
		b.label:SetJustifyH(h.align)
		b.label:SetText(h.label)
		b.textColor = C.headText
		b.arrow = b:CreateTexture(nil, "OVERLAY")
		b.arrow:SetSize(9, 6)
		b.arrow:SetAtlas("common-dropdown-c-button-hover-arrow")
		b.arrow:Hide()
		if h.align == "LEFT" then
			b.label:SetPoint("LEFT", 4, 0)
			b.arrow:SetPoint("LEFT", b.label, "RIGHT", 4, 0)
		else
			b.label:SetPoint("RIGHT", 0, 0)
			b.arrow:SetPoint("RIGHT", 0, 0)
		end
		b:SetScript("OnEnter", function(self)
			self.hl:Show()
			if self.key ~= sortBy then
				self.label:SetTextColor(C.white[1], C.white[2], C.white[3])
			end
			if self.tip then
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:AddLine(self.tip, 1, 1, 1, true)
				GameTooltip:Show()
			end
		end)
		b:SetScript("OnLeave", function(self)
			self.hl:Hide()
			local tc = self.textColor or C.headText
			self.label:SetTextColor(tc[1], tc[2], tc[3])
			GameTooltip_Hide()
		end)
		b:SetScript("OnClick", function() P.ClickSort(h.key) end)
		f.colHeads[#f.colHeads + 1] = b
		if h.ref then f[h.ref] = b.label end
	end
	P.list = S.List(f, 4, -126, P.W - 8, 400, P.ROW_H, init)
	f.empty = S.Text(f, 12, C.label)
	f.empty:SetPoint("TOPLEFT", 12, -136)
	f.empty:SetWidth(P.W - 24)
	f.empty:SetText("No upgrades for sale right now.")
	f:SetScript("OnShow", P.Refresh)
	f:SetScript("OnHide", function() ns.Window.ReleaseItemTip() P.SetNext(nil) end)
	-- the list fills the panel's height (the AH frame's)
	f:SetScript("OnSizeChanged", function(self, w, h) S.PlaceList(P.list, 4, -126, P.W - 8, math.max(60, (h or 0) - 132)) end)
	local h = ahf.GetHeight and ahf:GetHeight() or 0
	if h and h > 0 then S.PlaceList(P.list, 4, -126, P.W - 8, math.max(60, h - 24 - 132)) end
	f:SetShown(ns.Options.Get("ahPanel") ~= false)
	return f
end

-- Keep one panel (including its scan, filters and toggle) across live window swaps.
local watched, host, watchingParent
function P.Attach()
	local game = _G.AuctionHouseFrame
	if not (game and ns.Context.ClassKey()) then return end
	local d = _G.DaylightUIAuctionHouse
	if d and d ~= watched then
		if not watched then
			game:HookScript("OnShow", P.Attach)
			game:HookScript("OnHide", P.Attach)
		end
		watched = d
		d:HookScript("OnShow", P.Attach)
		d:HookScript("OnHide", P.Attach)
	elseif not d and _G.DaylightUI and not watchingParent then
		-- Picking DaylightUI for the first time builds its window just before
		-- it reparents the game's frame to its invisible holder.
		watchingParent = true
		hooksecurefunc(game, "SetParent", P.Attach)
	end
	local ahf = ns.AH.DaylightFrame() or game
	if host == ahf then return end
	if not P.button then
		P.button = S.Button(ahf, "PoleSim upgrades", 124, 22, function()
			local on = not P.frame:IsShown()
			ns.Options.Set("ahPanel", on)
			P.frame:SetShown(on)
		end, S.SORT_ON)
		P.button.tip = "PoleSim Gear: show or hide the Auction Upgrades panel"
		create(ahf)
	else
		P.button:ClearAllPoints()
		P.frame:ClearAllPoints()
		P.button:SetParent(ahf)
		P.frame:SetParent(ahf)
	end
	host = ahf
	P.button:SetClampedToScreen(ahf == d)
	P.frame:SetClampedToScreen(ahf == d)
	P.button:SetPoint("TOPLEFT", ahf, "TOPRIGHT", 2, 0)
	P.frame:SetPoint("TOPLEFT", ahf, "TOPRIGHT", 2, -24)
	P.frame:SetPoint("BOTTOMLEFT", ahf, "BOTTOMRIGHT", 2, 0)
	P.Refresh()
end

ns.RegisterEvent("ADDON_LOADED", function(name)
	if name == "Blizzard_AuctionHouseUI" or name == "DaylightUI_AuctionHouse" then P.Attach() end
end)
ns.RegisterEvent("PLAYER_LOGIN", P.Attach)
ns.RegisterEvent("AUCTION_HOUSE_SHOW", P.Attach)

-- Redraw on the scan's changes and what the rows show (stars, plan, scores); the AH closing empties the
-- list (AH.Clear fires AH_CHANGED): released rows let go of their data (Style.List's resetter).
local function redraw() if P.frame then P.Refresh() end end
ns.On("AH_CHANGED", function()
	if not P.frame then return end
	if not ns.AH.Status() then
		ns.Window.ReleaseItemTip()
		P.SetNext(nil)
		slotFilter = nil -- the AH closed: all slots on the next visit
		minGain = 0
		syncMinGainUI()
		topNext = false
		S.SetList(P.list, {})
	end
	local top = topNext and not ns.AH.Scanning()
	if top then topNext = false end
	P.Refresh(top)
end)
ns.On("WISHLIST_CHANGED", redraw)
ns.On("PLAN_CHANGED", redraw)
ns.On("SCORES_CHANGED", redraw) -- the spec label (a spec change rescores)
ns.On("OPTIONS", function(k) if k == "ahead" then redraw() end end)
