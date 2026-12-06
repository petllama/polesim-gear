-- What the window's tables show, from the model (pure): Gear Plan entries in three show modes, the
-- header's progress, the Weights tab's rows. Nothing here scores items or keeps state.
local ADDON, ns = ...
local View = {}
ns.View = View

local B = ns.Browser

-- The display data of an item that is not in the model (a missing pick or wish): name, icon, quality.
function View.Inst(id, bonus)
	local it = ns.Items.Peek(id)
	if not it then return { id = id, bonus = bonus, name = "item " .. id } end
	return ns.Score.Instance(it, bonus)
end

-- model, worn (Context), st = { spec, filters, ahead, show, preferQuest } -> entries (preferQuest: a
-- slot's suggestion is its best upgrade from an upcoming guide quest within 2 levels of model.level):
--  upgrades/all: { def, worn, rows, entry (Plan.Resolve), why (missing pick), priority (1..) }
--  wishlist:     { def|nil, row|nil, missing|nil, why|nil, key }
-- Main and off hand come from View.Weapons (one weapon set); an off hand that "uses the two-hander"
-- (entry.twoHander) is listed only under All gear, with no priority.
local function copy(r, t)
	local o = { c = r.c, gain = r.gain, base = r.base, at = r.at, note = r.note, slot = r.slot, vs2h = r.vs2h, pairWith = r.pairWith }
	for k, v in pairs(t) do o[k] = v end
	return o
end

-- Paired slots (Ring 1 & Ring 2, Trinket 1 & Trinket 2): split the single scanned candidate list
-- ("finger" / "trinket") into two independent slot entries backed by the two physical inventory slots.
-- Respects Unique items already worn in the other slot, avoids recommending the exact same item for
-- both slots, honors explicit player picks first, and gives the weaker worn slot first dibs otherwise.
function View.PairedSlots(model, worn, st, baseKey, ahead, rawRows)
	local p = B.PAIRED and B.PAIRED[baseKey]
	if not p then return nil, nil end
	local def1, def2 = p.def1, p.def2
	local w1, w2 = worn[def1.slot], worn[def2.slot]
	local s1, s2 = w1 and w1.score or 0, w2 and w2.score or 0
	local allRows = rawRows or B.SlotRows(model, baseKey, ahead, st.filters)
	local pick1 = ns.Plan.Get(st.spec, def1.key)
	local pick2 = ns.Plan.Get(st.spec, def2.key)
	local level = st.preferQuest and model.level or nil

	local function rowsFor(def, myWorn, otherWorn, excludeId, pick)
		local myBase = myWorn and myWorn.score or 0
		local myId = myWorn and myWorn.inst and myWorn.inst.id
		local otherId = otherWorn and otherWorn.inst and otherWorn.inst.id
		local out = {}
		for _, r in ipairs(allRows) do
			local inst = r.c.inst
			local k = B.KeyOf(inst)
			local isPick = pick ~= nil and k == pick
			local blockedUnique = inst.unique and otherId and otherId == r.c.id and (not myId or myId ~= r.c.id)
			local blockedDup = excludeId ~= nil and r.c.id == excludeId and not isPick
			if not blockedUnique and not blockedDup then
				local gain = r.c.score - myBase
				if gain > 1e-6 or isPick then
					out[#out + 1] = copy(r, { slot = def, base = myBase, gain = gain })
				end
			end
		end
		table.sort(out, B.ByGain)
		return out
	end

	-- Picked slot gets first dibs; otherwise the weaker worn slot gets first dibs on the #1 upgrade.
	local firstIs2 = (pick2 and not pick1) or (not (pick1 and not pick2) and s2 < s1)
	local rows1, rows2, e1, e2
	if firstIs2 then
		rows2 = rowsFor(def2, w2, w1, nil, pick2)
		e2 = ns.Plan.Resolve(rows2, pick2, level)
		local ex = e2.plan and e2.plan.c.id or nil
		rows1 = rowsFor(def1, w1, w2, ex, pick1)
		e1 = ns.Plan.Resolve(rows1, pick1, level)
	else
		rows1 = rowsFor(def1, w1, w2, nil, pick1)
		e1 = ns.Plan.Resolve(rows1, pick1, level)
		local ex = e1.plan and e1.plan.c.id or nil
		rows2 = rowsFor(def2, w2, w1, ex, pick2)
		e2 = ns.Plan.Resolve(rows2, pick2, level)
	end
	local out1 = { def = def1, worn = w1, rows = rows1, entry = e1 }
	local out2 = { def = def2, worn = w2, rows = rows2, entry = e2 }
	if e1.missing then out1.why = ns.Plan.Why(model, def1.key, pick1, ahead, st.filters) end
	if e2.missing then out2.why = ns.Plan.Why(model, def2.key, pick2, ahead, st.filters) end
	return out1, out2
end

function View.PlanEntries(model, worn, st)
	if st.show == "wishlist" then return View.WishEntries(model, st) end
	local withPlan, rest = {}, {}
	local wmh, woh = View.Weapons(model, worn, st, st.ahead)
	local function add(e)
		if e.entry.plan or e.entry.missing then withPlan[#withPlan + 1] = e else rest[#rest + 1] = e end
	end
	for _, def in ipairs(B.SLOTS) do
		if B.PAIRED and B.PAIRED[def.key] then
			local e1, e2 = View.PairedSlots(model, worn, st, def.key, st.ahead)
			if e1 then add(e1) end
			if e2 then add(e2) end
		else
			local rows, entry
			if def.key == "mainhand" or def.key == "offhand" then
				entry = def.key == "mainhand" and wmh or woh
				rows = entry.rows
			else
				rows = B.SlotRows(model, def.key, st.ahead, st.filters)
				entry = ns.Plan.Resolve(rows, ns.Plan.Get(st.spec, def.key), st.preferQuest and model.level or nil)
			end
			local e = { def = def, worn = B.WornFor(def, worn), rows = rows, entry = entry }
			if entry.missing then e.why = ns.Plan.Why(model, def.key, ns.Plan.Get(st.spec, def.key), st.ahead, st.filters) end
			add(e)
		end
	end
	-- the weapon rows rank by their set's gain (they are one decision; a one-hander replacing a staff
	-- may gain less than the staff alone)
	local function rank(e) return e.entry.plan and (e.entry.plan.setGain or e.entry.plan.gain) or -math.huge end
	table.sort(withPlan, function(a, b)
		local ga, gb = rank(a), rank(b)
		if ga ~= gb then return ga > gb end
		return a.def.slot < b.def.slot
	end)
	local n = 0
	for _, e in ipairs(withPlan) do
		if e.entry.plan then
			n = n + 1
			e.priority = n
		end
	end
	if st.show ~= "all" then return withPlan end
	for _, e in ipairs(rest) do withPlan[#withPlan + 1] = e end
	return withPlan
end

-- Starred items: found in any slot's rows (now + coming up to the model's last level, every kind:
-- the wishlist ignores the source filters), else missing.
function View.WishEntries(model, st)
	local out = {}
	for _, k in ipairs(ns.Wishlist.Keys()) do
		local found
		for _, def in ipairs(B.SLOTS) do
			for _, r in ipairs(B.SlotRows(model, def.key, ns.Options and ns.Options.AHEAD_MAX or 5, nil)) do
				if B.KeyOf(r.c.inst) == k then found = { def = def, row = r, key = k } break end
			end
			if found then break end
		end
		if not found then
			local id, bonus = ns.Plan.Parse(k)
			found = { key = k, missing = { id = id, bonus = bonus }, why = "not an upgrade now" }
		end
		out[#out + 1] = found
	end
	return out
end

-- Header progress: slots done / slots. Done = the plan item is worn (its pick was cleared, Plan.ClearWorn)
-- or no upgrade is available NOW under the source filters (look ahead not counted). Main and off hand
-- count once: the weapon set is done when View.Weapons plans neither hand. With the weapon swap option
-- (worn = the owned base, Context.BaseAt) "no upgrade" is measured against the best weapons owned, so a
-- weapon swapper whose best weapon is in the bags is done; a picked weapon still counts only once worn
-- (ClearWorn reads ctx.equipped).
function View.Progress(model, worn, st)
	local done, total = 0, 1
	local function countPaired(e)
		total = total + 1
		local pick = ns.Plan.Get(st.spec, e.def.key)
		local wornPick = false
		if pick then
			for _, slot in ipairs(e.def.pair == "finger" and { 11, 12 } or { 13, 14 }) do
				local w = worn[slot]
				if w and w.inst and B.KeyOf(w.inst) == pick then wornPick = true break end
			end
		end
		if wornPick or #e.rows == 0 then done = done + 1 end
	end
	for _, def in ipairs(B.SLOTS) do
		if B.PAIRED and B.PAIRED[def.key] then
			local e1, e2 = View.PairedSlots(model, worn, st, def.key, 0)
			if e1 then countPaired(e1) end
			if e2 then countPaired(e2) end
		elseif def.key ~= "mainhand" and def.key ~= "offhand" then
			total = total + 1
			local rows = B.SlotRows(model, def.key, 0, st.filters)
			local pick = ns.Plan.Get(st.spec, def.key)
			local wornPick = false
			if pick then
				local w = B.WornFor(def, worn)
				wornPick = w and w.inst and B.KeyOf(w.inst) == pick or false
			end
			if wornPick or #rows == 0 then done = done + 1 end
		end
	end
	local mh, oh = View.Weapons(model, worn, { spec = st.spec, filters = st.filters }, 0)
	-- a picked weapon that is the owned base in the bags is not worn yet: not done
	local inBags = false
	for _, slot in ipairs({ 16, 17 }) do
		local e = worn[slot]
		local k = e and e.bag and B.KeyOf(e.inst)
		if k and (k == ns.Plan.Get(st.spec, "mainhand") or k == ns.Plan.Get(st.spec, "offhand")) then inBags = true end
	end
	if not (mh.plan or oh.plan or inBags) then done = done + 1 end
	return done, total
end

local isTwo = function(inst) return inst ~= nil and inst.inv == 17 end
local function rowsWith(all, pick)
	local out = {}
	for _, r in ipairs(all) do
		if r.gain > 1e-6 or (pick and B.KeyOf(r.c.inst) == pick) then out[#out + 1] = r end
	end
	return out
end

-- The weapons as ONE decision, the weapon set: a two-hander alone, or a one-hander + an off hand (a
-- one-hander alone when no off hand passes). The set with the biggest gain over what is worn wins,
-- after the player's picks (an off-hand pick fixes the set to one-hander + it; a two-hander pick leaves
-- the off hand to it) and the near-quest rule per item (st.preferQuest). An off hand is planned only
-- with the main hand of the set; when the set is a two-hander the off hand "uses the two-hander".
-- Row gains split so they add up to the set's gain: a one-hander replacing a worn two-hander gains its
-- score minus the staff's, its off hand its own score; setGain/setText carry the whole set.
-- -> main-hand entry, off-hand entry (Plan.Resolve's shape + rows; the off hand's twoHander = true)
function View.Weapons(model, worn, st, ahead)
	local level = st.preferQuest and model.level or nil
	local wm, wo = worn[16], worn[17]
	local W2 = wm and isTwo(wm.inst) or false
	local pickMH, pickOH = ns.Plan.Get(st.spec, "mainhand"), ns.Plan.Get(st.spec, "offhand")
	local mhAll = B.SlotRows(model, "mainhand", ahead, st.filters, { partner = pickOH, all = true })
	local ohAll = B.SlotRows(model, "offhand", ahead, st.filters, { partner = pickMH, all = true })
	-- the off hand: the pick, else the near quest or the best (what a one-hander pairs with)
	local ohRows = rowsWith(ohAll, pickOH)
	local oh = ns.Plan.Resolve(ohRows, pickOH, level)
	oh.rows = ohRows
	local partner = oh.plan
	local ohFixed = oh.isPick and partner ~= nil
	-- what an off hand adds to the set: all of its score in an empty off hand (under a two-hander)
	local function ohOwn(r) return W2 and r.c.score or (r.c.score - (r.base or 0)) end
	-- dual wield: a one-hander never pairs with another copy of itself in the off hand (a quest choice
	-- gives one; the website's set_oh rule): the next off hand of another item instead
	local wornIds = { [wm and wm.inst.id or -1] = true, [wo and wo.inst.id or -1] = true }
	local function partnerFor(id)
		if not partner or partner.c.id ~= id or ohFixed or wornIds[id] then return partner end
		for _, o in ipairs(ohRows) do
			if o.c.id ~= id then return o end
		end
		return nil
	end
	local set = {}
	for _, r in ipairs(mhAll) do
		local k = B.KeyOf(r.c.inst)
		local g, own
		if isTwo(r.c.inst) then
			if not ohFixed or k == pickMH then g = r.gain end -- against main + off hand
		else
			own = r.c.score - (r.base or 0)
			local p = partnerFor(r.c.id)
			g = own + (p and ohOwn(p) or 0)
		end
		-- only sets that beat what is worn; the pick; under an off-hand pick every one-hander (it needs one)
		if g and (g > 1e-6 or k == pickMH or (ohFixed and W2 and own)) then set[#set + 1] = copy(r, { gain = g, own = own }) end
	end
	table.sort(set, B.ByGain)
	local mh = ns.Plan.Resolve(set, pickMH, level)
	mh.rows = set
	local mp = mh.plan
	if (mp and isTwo(mp.c.inst)) or (not mp and W2 and not ohFixed) then
		-- the set is a two-hander (planned, or the one worn): nothing to plan for the off hand
		oh = { twoHander = true, rows = ohRows }
	end
	if mp and not isTwo(mp.c.inst) and oh.plan and oh.plan == partner then
		local alt = partnerFor(mp.c.id)
		if alt ~= partner then
			if oh.suggestion == oh.plan then oh.suggestion = alt end
			oh.plan = alt
		end
	end
	if mp and not isTwo(mp.c.inst) then
		local p = oh.plan
		local d
		if p then
			-- (weapon swap: an owned weapon from the bags says so)
			local function nm(x) return (x.inst.name or "?") .. (x.bag and " (in bags)" or "") end
			local names = W2 and nm(wm)
				or (wm and wo and (nm(wm) .. " + " .. nm(wo)))
				or (wm and nm(wm)) or (wo and nm(wo)) or "empty hands"
			local text = string.format("Weapon set: %s over %s", ns.Style and ns.Style.Signed(mp.gain) or string.format("%+.1f", mp.gain), names)
			d = copy(mp, { gain = mp.own, setGain = mp.gain, setText = text, note = "with " .. (p.c.inst.name or "?") .. " (also planned)" })
			local od = copy(p, { gain = ohOwn(p), base = W2 and 0 or p.base, setGain = mp.gain, setText = text,
				note = "with " .. (mp.c.inst.name or "?") .. " (also planned)" })
			if oh.best == p then oh.best = od end
			if oh.suggestion == p then oh.suggestion = od end
			oh.plan = od
		else
			d = copy(mp, { gain = mp.own, note = W2 and "leaves the off hand empty" or mp.note })
		end
		if mh.best == mp then mh.best = d end
		if mh.suggestion == mp then mh.suggestion = d end
		mh.plan = d
	end
	return mh, oh
end

-- A band's weights, biggest first (ties by key), zero weights left out; n (optional) = top n.
function View.WeightRows(w, n)
	local out = {}
	for k, v in pairs(w) do
		-- underscore keys are the reference weapon speeds (anchors of the speed weights), not weights
		if type(v) == "number" and v ~= 0 and k:sub(1, 1) ~= "_" then out[#out + 1] = { key = k, value = v, label = ns.DATA.statLabels[k] or k } end
	end
	table.sort(out, function(a, b)
		if a.value ~= b.value then return a.value > b.value end
		return a.key < b.key
	end)
	if n then for i = #out, n + 1, -1 do out[i] = nil end end
	return out
end

-- The spec's bands (for an optional weight type/mode): { { lo, upTo, w, band }, ... } in level order.
function View.Bands(cls, spec, mode)
	local sd = ns.Bands and ns.Bands.SpecData and ns.Bands.SpecData(cls, spec, mode)
		or (ns.DATA.specs[cls] and ns.DATA.specs[cls][spec])
	local out, lo = {}, 1
	for _, b in ipairs(sd and sd.bands or {}) do
		out[#out + 1] = { lo = lo, upTo = b.upTo, w = b.w, band = b }
		lo = b.upTo + 1
	end
	return out
end

-- The index of the band a level falls in (the last band past its end).
function View.BandIndex(bands, level)
	for i, b in ipairs(bands) do
		if level <= b.upTo then return i end
	end
	return #bands
end

-- Inventory slots that get a plan badge: { [invSlot] = "pick" | "suggestion" }. Rings and trinkets
-- badge the slot the plan replaces (the weaker or the empty one, Browser.WornFor's choice).
-- -> slot -> "pick" | "suggestion", and slot -> the entry ({ def, entry, ... }) the dot is for
function View.BadgeSlots(entries, worn)
	local out, of = {}, {}
	for _, e in ipairs(entries) do
		if e.entry and (e.entry.plan or e.entry.missing) then
			local def, slot = e.def, e.def.slot
			-- Legacy single-def entries (without def.pair) still badge the weaker ring/trinket slot.
			if not def.pair and (def.key == "finger" or def.key == "trinket") then
				local a, b = worn[def.slot], worn[def.slot + 1]
				if a and (not b or b.score < a.score) then slot = def.slot + 1 end
			end
			out[slot] = e.entry.isPick and "pick" or "suggestion"
			of[slot] = e
		end
	end
	return out, of
end
