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
	local o = {
		c = r.c, gain = r.gain, base = r.base, at = r.at, note = r.note, slot = r.slot,
		vs2h = r.vs2h, pairWith = r.pairWith, setDelta = r.setDelta, setParts = r.setParts,
		compareSlot = r.compareSlot, partnerInst = r.partnerInst,
		setTag = r.setTag, setName = r.setName, setBonus = r.setBonus, setId = r.setId,
		bundlePick = r.bundlePick, hitCapAdj = r.hitCapAdj, hitCapNote = r.hitCapNote,
	}
	for k, v in pairs(t) do o[k] = v end
	return o
end

local function weightsOf(model, st)
	if st and st.w then return st.w end
	if model and model.w then return model.w end
	if ns.Context and ns.Context.View then
		local ctx = ns.Context.View()
		if ctx and ctx.w then return ctx.w end
	end
	return nil
end

local function numAhead(a)
	return type(a) == "number" and a or 0
end

-- Effective level for Plan.Resolve's near-quest rule: active only when preferQuest is enabled while
-- leveling in "questing" mode below level 60 (never at level 60+, in endgame preview, or in
-- Dungeon/Raid weight modes).
function View.PreferQuestLevel(model, st)
	if not (st and st.preferQuest and model) then return nil end
	local lvl = model.level
	local aheadEndgame = ns.Options and ns.Options.AHEAD_ENDGAME or "endgame"
	local preview = st.preview
	if preview == nil then preview = model.preview end
	if not preview and st.ahead == aheadEndgame then preview = true end
	local ctx = ns.Context and ns.Context.View and ns.Context.View()
	if preview == nil then
		preview = (ns.Context and ns.Context.IsEndgamePreview and ns.Context.IsEndgamePreview())
			or (ns.Options and ns.Options.IsEndgamePreview and ns.Options.IsEndgamePreview())
			or (ctx and ctx.preview) or false
	end
	local mode = st.mode or model.mode
	if not mode and type(st.spec) == "string" then
		local _, sm = st.spec:match("^([^:]+):(.+)$")
		mode = sm
	end
	if not mode and ctx then mode = ctx.mode end
	if ns.Plan and ns.Plan.PreferQuestAllowed then
		return ns.Plan.PreferQuestAllowed(lvl, mode, preview) and lvl or nil
	end
	local endLvl = ns.Bands and ns.Bands.ENDGAME_LEVEL or 60
	if preview or type(lvl) ~= "number" or lvl >= endLvl or (mode or "questing") ~= "questing" then return nil end
	return lvl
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
	local allRows = rawRows or B.SlotRows(model, baseKey, numAhead(ahead), st.filters)
	local pick1 = ns.Plan.Get(st.spec, def1.key)
	local pick2 = ns.Plan.Get(st.spec, def2.key)
	local level = View.PreferQuestLevel(model, st)
	local w = weightsOf(model, st)
	local wornCounts = w and ns.Score and ns.Score.WornSetCounts and ns.Score.WornSetCounts(worn) or nil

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
				local sd, sparts = 0, nil
				if w and wornCounts and ns.Score and ns.Score.SetBonusDelta then
					local rep = myWorn and myWorn.inst and { myWorn.inst } or {}
					sd, sparts = ns.Score.SetBonusDelta(inst, rep, wornCounts, w)
				end
				local gain = (r.c.score - myBase) + sd
				if gain > 1e-6 or isPick then
					out[#out + 1] = copy(r, {
						slot = def, compareSlot = def.slot, base = myBase, gain = gain,
						setDelta = sd ~= 0 and sd or nil,
						setParts = (sparts and #sparts > 0) and sparts or nil,
					})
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
	if e1.missing then out1.why = ns.Plan.Why(model, def1.key, pick1, numAhead(ahead), st.filters) end
	if e2.missing then out2.why = ns.Plan.Why(model, def2.key, pick2, numAhead(ahead), st.filters) end
	return out1, out2
end

-- Option B: From-scratch bounded set-bundle BiS optimizer (armory.py _optimize_set_bundles parity).
-- Operates strictly on filtered candidate pools (respecting all st.filters, st.ahead, unique items,
-- paired slots, weapon styles, and manual Plan.Get picks). Accepts a bundle whenever
-- sum(item_scores) + unlocked_set_bonuses > baseline_total.
local SINGLE_SLOTS = { "head", "neck", "shoulder", "back", "chest", "wrist", "hands", "waist", "legs", "feet", "ranged" }
local PAIRED_GROUPS = {
	{ key = "finger", s1 = "finger", s2 = "finger2" },
	{ key = "trinket", s1 = "trinket", s2 = "trinket2" },
}
local ALL_PLAN_KEYS = {}
for _, def in ipairs(B.PLAN_SLOTS or B.SLOTS) do ALL_PLAN_KEYS[#ALL_PLAN_KEYS + 1] = def.key end

function View.ActiveSetsText(activeSets)
	if not activeSets or #activeSets == 0 then return nil end
	local parts = {}
	for _, s in ipairs(activeSets) do
		parts[#parts + 1] = string.format("%dpc %s (%+.1f)", s.count, s.name, s.bonus or 0)
	end
	return "Active sets: " .. table.concat(parts, ", ")
end

function View.OptimizeSetBundles(slotEntries, model, worn, st, w)
	local S = ns.Score
	if not (w and S and S.SetOf and S.WornSetCounts and S.ActiveSetBonuses and S.SetThresholdScore and ns.DATA and ns.DATA.sets) then
		return {}, 0
	end

	local lockedSlots, lockedSetCounts = {}, {}
	local baseline, baseScore = {}, {}
	for _, k in ipairs(ALL_PLAN_KEYS) do
		local e = slotEntries[k]
		if e then
			if e.entry and (e.entry.isPick or e.entry.near) then
				lockedSlots[k] = true
				local linst = (e.entry.plan and e.entry.plan.c and e.entry.plan.c.inst) or (e.worn and e.worn.inst)
				local lsid = linst and S.SetOf(linst)
				if lsid then lockedSetCounts[lsid] = (lockedSetCounts[lsid] or 0) + 1 end
			end
			if e.entry and e.entry.plan then
				baseline[k] = { score = e.entry.plan.c.score or 0, inst = e.entry.plan.c.inst, row = e.entry.plan, isWorn = false }
			elseif e.entry and e.entry.twoHander then
				baseline[k] = nil
			elseif e.worn and e.worn.inst then
				baseline[k] = { score = e.worn.score or 0, inst = e.worn.inst, row = nil, isWorn = true }
			end
		end
		baseScore[k] = baseline[k] and baseline[k].score or 0
	end
	local bestIs2h = baseline.mainhand and baseline.mainhand.inst and baseline.mainhand.inst.inv == 17 or false
	if bestIs2h then
		baseline.offhand = nil
		baseScore.offhand = 0
	end

	local function loadoutTotal(loadout)
		local itemSum = 0
		local instMap = {}
		local mh = loadout.mainhand
		local mh2h = mh and mh.inst and mh.inst.inv == 17 or false
		for _, k in ipairs(ALL_PLAN_KEYS) do
			local v = loadout[k]
			if v and v.inst and not (k == "offhand" and mh2h) then
				itemSum = itemSum + (v.score or 0)
				instMap[k] = v.inst
			end
		end
		local counts = S.WornSetCounts(instMap)
		local setSum = S.ActiveSetBonuses(counts, w)
		return itemSum + setSum
	end

	local baselineTotal = loadoutTotal(baseline)
	local top = (model and model.level or 0) + numAhead(st and st.ahead)
	local filters = st and st.filters

	local function poolPassing(baseKey)
		local out = {}
		local sp = model and model.setPool and model.setPool[baseKey]
		if sp then
			for _, r in ipairs(sp) do
				if (not r.at or r.at <= top) and B.Pass(r, filters) then
					out[#out + 1] = r
				end
			end
		end
		return out
	end

	-- Index eligible set items from the already-filtered candidate pools (+ worn items)
	local setSingle, setPaired, setWeap = {}, {}, {}
	local allPresent = {}

	local function recordSingle(sid, sk, cand)
		allPresent[sid] = true
		local bySlot = setSingle[sid]
		if not bySlot then bySlot = {}; setSingle[sid] = bySlot end
		local cur = bySlot[sk]
		if not cur or cand.score > cur.score + 1e-9 or (math.abs(cand.score - cur.score) <= 1e-9 and cand.isWorn and not cur.isWorn) then
			bySlot[sk] = cand
		end
	end

	for _, sk in ipairs(SINGLE_SLOTS) do
		local e = slotEntries[sk]
		if e and not lockedSlots[sk] then
			if e.worn and e.worn.inst then
				local sid = S.SetOf(e.worn.inst)
				if sid then
					recordSingle(sid, sk, { score = e.worn.score or 0, inst = e.worn.inst, row = nil, isWorn = true })
				end
			end
			for _, r in ipairs(e.rows or {}) do
				local sid = r.c and r.c.inst and S.SetOf(r.c.inst)
				if sid then
					recordSingle(sid, sk, { score = r.c.score or 0, inst = r.c.inst, row = r, isWorn = false })
				end
			end
			for _, r in ipairs(poolPassing(sk)) do
				local sid = r.c and r.c.inst and S.SetOf(r.c.inst)
				if sid then
					recordSingle(sid, sk, { score = r.c.score or 0, inst = r.c.inst, row = r, isWorn = false })
				end
			end
		end
	end

	for _, pg in ipairs(PAIRED_GROUPS) do
		local e1, e2 = slotEntries[pg.s1], slotEntries[pg.s2]
		if (e1 and not lockedSlots[pg.s1]) or (e2 and not lockedSlots[pg.s2]) then
			local bySet = {}
			local function addPairCand(cand)
				local sid = cand.inst and S.SetOf(cand.inst)
				if not sid then return end
				allPresent[sid] = true
				local lst = bySet[sid]
				if not lst then lst = {}; bySet[sid] = lst end
				lst[#lst + 1] = cand
			end
			if e1 and e1.worn and e1.worn.inst and not lockedSlots[pg.s1] then
				addPairCand({ score = e1.worn.score or 0, inst = e1.worn.inst, row = nil, isWorn = true })
			end
			if e2 and e2.worn and e2.worn.inst and not lockedSlots[pg.s2] then
				addPairCand({ score = e2.worn.score or 0, inst = e2.worn.inst, row = nil, isWorn = true })
			end
			for _, src in ipairs({ (e1 and e1.rows) or {}, (e2 and e2.rows) or {}, poolPassing(pg.key) }) do
				for _, r in ipairs(src) do
					if r.c and r.c.inst then
						addPairCand({ score = r.c.score or 0, inst = r.c.inst, row = r, isWorn = false })
					end
				end
			end
			for sid, lst in pairs(bySet) do
				table.sort(lst, function(a, b)
					if math.abs(a.score - b.score) > 1e-9 then return a.score > b.score end
					if a.isWorn ~= b.isWorn then return a.isWorn end
					return (a.inst.id or 0) < (b.inst.id or 0)
				end)
				local kept = {}
				for _, cand in ipairs(lst) do
					local dup = false
					for _, x in ipairs(kept) do
						if cand.inst.id == x.inst.id and (cand.inst.unique or cand.inst == x.inst or (cand.inst.bonus or 0) == (x.inst.bonus or 0)) then
							dup = true
							break
						end
					end
					if not dup then
						kept[#kept + 1] = cand
						if #kept == 2 then break end
					end
				end
				if #kept > 0 then
					setPaired[sid] = setPaired[sid] or {}
					setPaired[sid][pg.key] = kept
				end
			end
		end
	end

	-- Weapon candidates (MH 1H, MH 2H, OH) + fallbacks when breaking a 2H winner
	local fallback1h, fallbackOh
	local emh, eoh = slotEntries.mainhand, slotEntries.offhand
	local function addMhCand(cand)
		if cand.inst.inv ~= 17 then
			if not fallback1h or cand.score > fallback1h.score + 1e-9 then fallback1h = cand end
		end
		local sid = S.SetOf(cand.inst)
		if not sid then return end
		allPresent[sid] = true
		local wp = setWeap[sid]
		if not wp then wp = { ohAll = {} }; setWeap[sid] = wp end
		local field = cand.inst.inv == 17 and "mh2" or "mh1"
		local cur = wp[field]
		if not cur or cand.score > cur.score + 1e-9 or (math.abs(cand.score - cur.score) <= 1e-9 and cand.isWorn and not cur.isWorn) then
			wp[field] = cand
		end
	end
	local function addOhCand(cand)
		if not fallbackOh or cand.score > fallbackOh.score + 1e-9 then fallbackOh = cand end
		local sid = S.SetOf(cand.inst)
		if not sid then return end
		allPresent[sid] = true
		local wp = setWeap[sid]
		if not wp then wp = { ohAll = {} }; setWeap[sid] = wp end
		wp.ohAll[#wp.ohAll + 1] = cand
		local cur = wp.oh
		if not cur or cand.score > cur.score + 1e-9 or (math.abs(cand.score - cur.score) <= 1e-9 and cand.isWorn and not cur.isWorn) then
			wp.oh = cand
		end
	end
	if emh and not lockedSlots.mainhand then
		if emh.worn and emh.worn.inst then
			addMhCand({ score = emh.worn.score or 0, inst = emh.worn.inst, row = nil, isWorn = true })
		end
		for _, src in ipairs({ emh.rows or {}, poolPassing("mainhand") }) do
			for _, r in ipairs(src) do
				if r.c and r.c.inst then addMhCand({ score = r.c.score or 0, inst = r.c.inst, row = r, isWorn = false }) end
			end
		end
	end
	if eoh and not lockedSlots.offhand then
		local wornMh2h = emh and emh.worn and emh.worn.inst and emh.worn.inst.inv == 17
		if eoh.worn and eoh.worn.inst and not wornMh2h then
			addOhCand({ score = eoh.worn.score or 0, inst = eoh.worn.inst, row = nil, isWorn = true })
		end
		for _, src in ipairs({ eoh.rows or {}, poolPassing("offhand") }) do
			for _, r in ipairs(src) do
				if r.c and r.c.inst then addOhCand({ score = r.c.score or 0, inst = r.c.inst, row = r, isWorn = false }) end
			end
		end
	end
	for _, wp in pairs(setWeap) do
		table.sort(wp.ohAll, function(a, b)
			if math.abs(a.score - b.score) > 1e-9 then return a.score > b.score end
			return (a.inst.id or 0) < (b.inst.id or 0)
		end)
	end

	local function pickSetAssignment(sid, need, occupied)
		if need <= 0 then return {}, 0 end
		local singles, doubles = {}, {}

		for sk, cand in pairs(setSingle[sid] or {}) do
			if not occupied[sk] then
				singles[#singles + 1] = { delta = cand.score - baseScore[sk], assign = { [sk] = cand }, key = sk }
			end
		end

		for _, pg in ipairs(PAIRED_GROUPS) do
			local lst = setPaired[sid] and setPaired[sid][pg.key]
			if lst and #lst > 0 then
				local free = {}
				local occId
				for _, pk in ipairs({ pg.s1, pg.s2 }) do
					if not occupied[pk] then
						free[#free + 1] = pk
					elseif baseline[pk] and baseline[pk].inst then
						occId = baseline[pk].inst.id
					end
				end
				if #free > 0 then
					local avail = {}
					for _, cand in ipairs(lst) do
						if not (cand.inst.unique and occId and cand.inst.id == occId) then
							avail[#avail + 1] = cand
						end
					end
					table.sort(free, function(a, b)
						if baseScore[a] ~= baseScore[b] then return baseScore[a] < baseScore[b] end
						return a < b
					end)
					if #avail >= 1 then
						local k0, k1 = free[1], free[2]
						if k1 and avail[1].inst.unique and baseline[k1] and baseline[k1].inst and baseline[k1].inst.id == avail[1].inst.id then
							k0, k1 = k1, k0
						end
						singles[#singles + 1] = { delta = avail[1].score - baseScore[k0], assign = { [k0] = avail[1] }, key = k0 }
						if k1 and #avail >= 2 then
							singles[#singles + 1] = { delta = avail[2].score - baseScore[k1], assign = { [k1] = avail[2] }, key = k1 }
						end
					end
				end
			end
		end

		local wp = setWeap[sid]
		if wp then
			local mhFree, ohFree = not occupied.mainhand, not occupied.offhand
			if mhFree and ohFree then
				local mh1, mh2, oh = wp.mh1, wp.mh2, wp.oh
				local ohDistinct
				if mh1 then
					for _, x in ipairs(wp.ohAll or {}) do
						if x.inst.id ~= mh1.inst.id then ohDistinct = x; break end
					end
				end
				local curWeap = baseScore.mainhand + (bestIs2h and 0 or baseScore.offhand)
				if mh1 and ohDistinct then
					doubles[#doubles + 1] = {
						delta = (mh1.score + ohDistinct.score) - curWeap,
						assign = { mainhand = mh1, offhand = ohDistinct },
					}
				end
				local bestW
				local function tryW(delta, asgn)
					if not bestW or delta > bestW.delta + 1e-9 then
						bestW = { delta = delta, assign = asgn, key = "z_weap", isWeapon = true }
					end
				end
				if mh1 then
					if bestIs2h then
						local pairOh = (fallbackOh and fallbackOh.inst.id ~= mh1.inst.id) and fallbackOh or nil
						local ohS = pairOh and pairOh.score or 0
						tryW((mh1.score + ohS) - curWeap, { mainhand = mh1, offhand = pairOh or false })
					else
						tryW(mh1.score - baseScore.mainhand, { mainhand = mh1 })
					end
				end
				if mh2 then
					tryW(mh2.score - curWeap, { mainhand = mh2, offhand = false })
				end
				if oh then
					if bestIs2h then
						local pairMh = (fallback1h and fallback1h.inst.id ~= oh.inst.id) and fallback1h or nil
						if pairMh then
							tryW((pairMh.score + oh.score) - curWeap, { mainhand = pairMh, offhand = oh })
						end
					else
						tryW(oh.score - baseScore.offhand, { offhand = oh })
					end
				end
				if bestW then singles[#singles + 1] = bestW end
			elseif not mhFree and ohFree and not bestIs2h then
				local lockedMhId = baseline.mainhand and baseline.mainhand.inst and baseline.mainhand.inst.id
				local ohPick
				for _, x in ipairs(wp.ohAll or {}) do
					if not lockedMhId or x.inst.id ~= lockedMhId then ohPick = x; break end
				end
				if ohPick then
					singles[#singles + 1] = { delta = ohPick.score - baseScore.offhand, assign = { offhand = ohPick }, key = "offhand" }
				end
			elseif mhFree and not ohFree and wp.mh1 then
				local lockedOhId = baseline.offhand and baseline.offhand.inst and baseline.offhand.inst.id
				if not lockedOhId or wp.mh1.inst.id ~= lockedOhId then
					singles[#singles + 1] = { delta = wp.mh1.score - baseScore.mainhand, assign = { mainhand = wp.mh1 }, key = "mainhand" }
				end
			end
		end

		table.sort(singles, function(a, b)
			if math.abs(a.delta - b.delta) > 1e-9 then return a.delta > b.delta end
			return a.key < b.key
		end)

		local bestAsgn, bestDelta
		if #singles >= need then
			local asgn, d = {}, 0
			for i = 1, need do
				for k, v in pairs(singles[i].assign) do asgn[k] = v end
				d = d + singles[i].delta
			end
			bestAsgn, bestDelta = asgn, d
		end
		if #doubles > 0 and need >= 2 then
			local d2 = doubles[1]
			local rem = {}
			for _, o in ipairs(singles) do
				if not o.isWeapon then rem[#rem + 1] = o end
			end
			if #rem >= need - 2 then
				local asgn, d = {}, d2.delta
				for k, v in pairs(d2.assign) do asgn[k] = v end
				for i = 1, need - 2 do
					for k, v in pairs(rem[i].assign) do asgn[k] = v end
					d = d + rem[i].delta
				end
				if not bestAsgn or d > bestDelta + 1e-9 then
					bestAsgn, bestDelta = asgn, d
				end
			end
		end
		if not bestAsgn then return nil end
		return bestAsgn, bestDelta
	end

	-- Collect candidate sets & viable thresholds with positive net gain
	local candSets = {}
	local presentIds = {}
	for sid in pairs(allPresent) do presentIds[#presentIds + 1] = sid end
	table.sort(presentIds)

	for _, sid in ipairs(presentIds) do
		local sdef = ns.DATA.sets[sid]
		if sdef and sdef.b then
			local tkeys = {}
			for t in pairs(sdef.b) do
				if type(t) == "number" then tkeys[#tkeys + 1] = t end
			end
			table.sort(tkeys)
			local lockedC = lockedSetCounts[sid] or 0
			local viable, cum = {}, 0
			for _, t in ipairs(tkeys) do
				if t > lockedC then
					local val = S.SetThresholdScore(sdef.b[t], w)
					if val > 0 then
						cum = cum + val
						local need = t - lockedC
						local asgn, slotDelta = pickSetAssignment(sid, need, lockedSlots)
						if asgn then
							local net = slotDelta + cum
							if net > 1e-6 then
								viable[#viable + 1] = { need = need, threshold = t, cum = cum, net = net }
							end
						end
					end
				end
			end
			if #viable > 0 then
				table.sort(viable, function(a, b)
					if math.abs(a.net - b.net) > 1e-9 then return a.net > b.net end
					return a.threshold < b.threshold
				end)
				local avail = 0
				for _ in pairs(setSingle[sid] or {}) do avail = avail + 1 end
				for _, lst in pairs(setPaired[sid] or {}) do avail = avail + #lst end
				if setWeap[sid] then
					if setWeap[sid].mh1 then avail = avail + 1 end
					if setWeap[sid].mh2 then avail = avail + 1 end
					if setWeap[sid].oh then avail = avail + 1 end
				end
				candSets[#candSets + 1] = { bestNet = viable[1].net, avail = avail, sid = sid, viable = viable }
			end
		end
	end

	local bestLoadout = baseline
	local bestTotal = baselineTotal
	local bestChanged = {}

	if #candSets > 0 then
		-- Top 10 most profitable sets; tighter sets (fewer slots) first
		table.sort(candSets, function(a, b)
			if math.abs(a.bestNet - b.bestNet) > 1e-9 then return a.bestNet > b.bestNet end
			return a.sid < b.sid
		end)
		if #candSets > 10 then
			for i = #candSets, 11, -1 do candSets[i] = nil end
		end
		table.sort(candSets, function(a, b)
			if a.avail ~= b.avail then return a.avail < b.avail end
			if math.abs(a.bestNet - b.bestNet) > 1e-9 then return a.bestNet > b.bestNet end
			return a.sid < b.sid
		end)

		local nSets = #candSets
		local remUb = {}
		remUb[nSets + 1] = 0
		for i = nSets, 1, -1 do
			remUb[i] = remUb[i + 1] + math.max(0, candSets[i].bestNet)
		end

		local function search(idx, occupied, curOverrides, curGainUb, hasOverride)
			if idx > nSets then
				if not hasOverride then return end
				local cand = {}
				for _, k in ipairs(ALL_PLAN_KEYS) do cand[k] = baseline[k] end
				for k, v in pairs(curOverrides) do
					if v == false then cand[k] = nil else cand[k] = v end
				end
				local tot = loadoutTotal(cand)
				if tot > bestTotal + 1e-6 then
					bestTotal = tot
					bestLoadout = cand
					bestChanged = {}
					for k, v in pairs(curOverrides) do bestChanged[k] = v end
				end
				return
			end
			if baselineTotal + curGainUb + remUb[idx] <= bestTotal + 1e-6 then return end
			local cs = candSets[idx]
			for _, v in ipairs(cs.viable) do
				local asgn, slotDelta = pickSetAssignment(cs.sid, v.need, occupied)
				if asgn then
					local net = slotDelta + v.cum
					if net > 1e-6 then
						local nxtOcc, nxtOv = {}, {}
						for k, val in pairs(occupied) do nxtOcc[k] = val end
						for k, val in pairs(curOverrides) do nxtOv[k] = val end
						for k, val in pairs(asgn) do
							nxtOcc[k] = true
							nxtOv[k] = val
						end
						search(idx + 1, nxtOcc, nxtOv, curGainUb + net, true)
					end
				end
			end
			search(idx + 1, occupied, curOverrides, curGainUb, hasOverride)
		end

		search(1, lockedSlots, {}, 0, false)
	end

	-- Apply winning bundle overrides to slotEntries (skip slots whose item did not change from baseline)
	for k, ov in pairs(bestChanged) do
		local e = slotEntries[k]
		if e then
			if ov == false then
				if k == "offhand" and bestLoadout.mainhand and bestLoadout.mainhand.inst and bestLoadout.mainhand.inst.inv == 17 then
					e.entry = { twoHander = true, rows = e.rows }
				end
			elseif ov.isWorn then
				if not (baseline[k] and baseline[k].isWorn) then
					e.entry = { plan = nil, suggestion = nil, best = e.entry and e.entry.best, rows = e.rows, bundleKeptWorn = true }
				end
			elseif ov.row then
				local sameAsBase = baseline[k] and not baseline[k].isWorn and baseline[k].inst
					and ov.inst and B.KeyOf(baseline[k].inst) == B.KeyOf(ov.inst)
				if not sameAsBase then
					local myBase = e.worn and e.worn.score or 0
					if k == "mainhand" and ov.inst and ov.inst.inv == 17 then
						local wm = worn[16]
						local wo = worn[17]
						local wm2h = wm and wm.inst and wm.inst.inv == 17
						myBase = (wm and wm.score or 0) + ((not wm2h and wo) and wo.score or 0)
					end
					local newRow = copy(ov.row, {
						slot = e.def,
						base = myBase,
						gain = (ov.score or 0) - myBase,
						bundlePick = true,
					})
					e.entry = {
						plan = newRow,
						suggestion = newRow,
						best = (e.entry and e.entry.best) or newRow,
						rows = e.rows,
					}
				end
			end
		end
	end

	-- Compute active set bonuses on the final loadout and stamp set tags onto active-set slots
	local finalInsts = {}
	local finalMh2h = bestLoadout.mainhand and bestLoadout.mainhand.inst and bestLoadout.mainhand.inst.inv == 17 or false
	for _, k in ipairs(ALL_PLAN_KEYS) do
		local v = bestLoadout[k]
		if v and v.inst and not (k == "offhand" and finalMh2h) then
			finalInsts[k] = v.inst
		end
	end
	local finalCounts = S.WornSetCounts(finalInsts)
	local setBonusTotal, activeSets = S.ActiveSetBonuses(finalCounts, w)
	local activeById = {}
	for _, s in ipairs(activeSets) do activeById[s.id] = s end

	for _, k in ipairs(ALL_PLAN_KEYS) do
		local e = slotEntries[k]
		if e then
			local plan = e.entry and e.entry.plan
			local inst = (plan and plan.c and plan.c.inst) or (e.worn and e.worn.inst)
			local sid = inst and S.SetOf(inst)
			local as = sid and activeById[sid]
			if as then
				local tag = string.format("%dpc %s", as.count, as.name)
				e.setTag, e.setName, e.setBonus, e.setId = tag, as.name, as.bonus, sid
				if e.entry then
					e.entry.setTag, e.entry.setName, e.entry.setBonus, e.entry.setId = tag, as.name, as.bonus, sid
				end
				-- For rows newly created by the optimizer (bundlePick), attach metadata directly on plan too;
				-- for unchanged single-slot winners, keep the exact row reference intact (metadata lives on e/e.entry).
				if plan and plan.bundlePick and plan.c and plan.c.inst and S.SetOf(plan.c.inst) == sid then
					plan.setTag, plan.setName, plan.setBonus, plan.setId = tag, as.name, as.bonus, sid
				end
			end
		end
	end

	return activeSets, setBonusTotal
end

function View.PlanEntries(model, worn, st)
	if st.show == "wishlist" then return View.WishEntries(model, st) end
	local slotEntries = {}
	local ahead = numAhead(st.ahead)
	local wmh, woh = View.Weapons(model, worn, st, ahead)
	for _, def in ipairs(B.SLOTS) do
		if B.PAIRED and B.PAIRED[def.key] then
			local e1, e2 = View.PairedSlots(model, worn, st, def.key, ahead)
			if e1 then slotEntries[e1.def.key] = e1 end
			if e2 then slotEntries[e2.def.key] = e2 end
		else
			local rows, entry
			if def.key == "mainhand" or def.key == "offhand" then
				entry = def.key == "mainhand" and wmh or woh
				rows = entry.rows
			else
				rows = B.SlotRows(model, def.key, ahead, st.filters)
				entry = ns.Plan.Resolve(rows, ns.Plan.Get(st.spec, def.key), View.PreferQuestLevel(model, st))
			end
			local e = { def = def, worn = B.WornFor(def, worn), rows = rows, entry = entry }
			if entry.missing then e.why = ns.Plan.Why(model, def.key, ns.Plan.Get(st.spec, def.key), ahead, st.filters) end
			slotEntries[def.key] = e
		end
	end

	-- Option B: bounded set-bundle BiS optimizer over the already-filtered candidate pools
	local activeSets, setBonusTotal = View.OptimizeSetBundles(slotEntries, model, worn, st, weightsOf(model, st))

	local withPlan, rest = {}, {}
	for _, k in ipairs(ALL_PLAN_KEYS) do
		local e = slotEntries[k]
		if e then
			if e.entry.plan or e.entry.missing then withPlan[#withPlan + 1] = e else rest[#rest + 1] = e end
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
	if st.show == "all" then
		for _, e in ipairs(rest) do withPlan[#withPlan + 1] = e end
	end
	withPlan.activeSets = activeSets
	withPlan.setBonusTotal = setBonusTotal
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
	local level = View.PreferQuestLevel(model, st)
	local wm, wo = worn[16], worn[17]
	local W2 = wm and isTwo(wm.inst) or false
	local pickMH, pickOH = ns.Plan.Get(st.spec, "mainhand"), ns.Plan.Get(st.spec, "offhand")
	local w = weightsOf(model, st)
	local wornCounts = w and ns.Score and ns.Score.WornSetCounts and ns.Score.WornSetCounts(worn) or nil
	local numA = numAhead(ahead)
	local mhAll = B.SlotRows(model, "mainhand", numA, st.filters, { partner = pickOH, all = true, w = w, worn = worn, wornSetCounts = wornCounts })
	local ohAll = B.SlotRows(model, "offhand", numA, st.filters, { partner = pickMH, all = true, w = w, worn = worn, wornSetCounts = wornCounts })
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
		local g, own, sd, sparts, p
		if isTwo(r.c.inst) then
			if not ohFixed or k == pickMH then g, sd, sparts = r.gain, r.setDelta, r.setParts end -- against main + off hand
		else
			own = r.c.score - (r.base or 0)
			p = partnerFor(r.c.id)
			if w and wornCounts and ns.Score and ns.Score.SetBonusDelta then
				local added = p and { r.c.inst, p.c.inst } or { r.c.inst }
				local rep = {}
				if wm and wm.inst then rep[#rep + 1] = wm.inst end
				if not W2 and p and wo and wo.inst then rep[#rep + 1] = wo.inst end
				sd, sparts = ns.Score.SetBonusDelta(added, rep, wornCounts, w)
			end
			g = own + (p and ohOwn(p) or 0) + (sd or 0)
		end
		-- only sets that beat what is worn; the pick; under an off-hand pick every one-hander (it needs one)
		if g and (g > 1e-6 or k == pickMH or (ohFixed and W2 and own)) then
			set[#set + 1] = copy(r, {
				gain = g, own = own, pairWith = p or false,
				setDelta = (sd and sd ~= 0) and sd or nil,
				setParts = (sparts and #sparts > 0) and sparts or nil,
			})
		end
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
			local setBase = (wm and wm.score or 0) + ((not W2 and wo) and wo.score or 0)
			d = copy(mp, { gain = mp.own, setGain = mp.gain, setBase = setBase, setText = text, partnerInst = p.c.inst,
				note = "with " .. (p.c.inst.name or "?") .. " (also planned)" })
			local od = copy(p, { gain = ohOwn(p), base = W2 and 0 or p.base, setGain = mp.gain, setText = text,
				partnerInst = mp.c.inst, setBase = setBase,
				note = "with " .. (mp.c.inst.name or "?") .. " (also planned)" })
			if oh.best == p then oh.best = od end
			if oh.suggestion == p then oh.suggestion = od end
			oh.plan = od
		else
			d = copy(mp, { gain = mp.own, note = W2 and "leaves the off hand empty" or mp.note })
			d.partnerInst, d.pairWith = nil, nil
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
