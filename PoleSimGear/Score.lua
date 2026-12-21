-- Scoring, a port of forever/web/armory.py (score, score_parts, suffix_stats, instance, best_suffix):
-- score = sum of an item's stats x the band's weights, in points of the spec's reference stat.
-- The website and the addon must give the same number for the same item, spec and level
-- (tests/test_parity.lua checks it against armory.py's own output).
local ADDON, ns = ...
local Score = {}
ns.Score = Score

Score.TWO_HAND, Score.ONE_HAND, Score.MAIN_HAND_ONLY, Score.OFF_HAND_ONLY = 17, 13, 21, 22
Score.SHIELD, Score.HELD, Score.RELIC = 14, 23, 28
local ONE_HAND, OFF_HAND_ONLY = 13, 22

-- Item stat keys that feed several weight keys (armory.EXPAND): Forever's hit/crit count for melee
-- and spells, its attack power for melee and ranged.
local EXPAND = { hit = { "hit", "spellHit" }, crit = { "crit", "spellCrit" }, mhit = { "hit" }, mcrit = { "crit" },
	spDmg = { "sp" }, ap = { "ap", "rap" } }
Score.EXPAND = EXPAND

-- armory.expand: the weight keys an item stat counts with. Spell damage alone (spDmg) takes the band's
-- spDmg weight when it has one (paladins: Holy spell damage; their healing power has its own `heal`
-- weight = sp - spHoly, both set by armory.split_spell_power), else the generic spell power weight.
local SPDMG = { "spDmg" }
function Score.Expand(k, w)
	if k == "spDmg" and w.spDmg ~= nil then return SPDMG end
	return EXPAND[k] or { k }
end
local expand = Score.Expand

local function sortedKeys(t)
	local out = {}
	for k in pairs(t) do out[#out + 1] = k end
	table.sort(out)
	return out
end
Score.SortedKeys = sortedKeys

local function round(x, n)
	local m = 10 ^ n
	return math.floor(x * m + 0.5) / m
end
Score.Round = round

function Score.StatScore(stats, w, cls)
	local total = 0
	for _, k in ipairs(sortedKeys(stats)) do
		local v = stats[k]
		if k == "apFeral" then
			if cls == "druid" then total = total + v * (w.ap or 0) end
		else
			for _, wk in ipairs(expand(k, w)) do total = total + v * (w[wk] or 0) end
		end
	end
	return total
end

-- Weapon terms (armory._weapon_terms; PoleSim design 2026-11-22-melee-weapon-weights): per role the DPS
-- weight, the speed weight and its anchor, the band's reference weapon speed (shipped in the weights as
-- _mhSpeed/_ohSpeed/_rSpeed). A weapon's speed term is (its speed - the anchor) x the weight, so a
-- reference-speed weapon scores its DPS alone; an off hand without ohDps scores half the DPS weight.
local TERMS = { mh = { "dps", "speed", "_mhSpeed" }, oh = { "ohDps", "ohSpeed", "_ohSpeed" }, ranged = { "rdps", "rspeed", "_rSpeed" } }
Score.TERMS = TERMS
-- armory.SPEED_RANGE: the speed weights hold within +-0.6 s of the reference weapon (PoleSim's linearity
-- check), so a weapon's speed difference counts at most that far either way.
local SPEED_RANGE = 0.6
Score.SPEED_RANGE = SPEED_RANGE
-- -> { { item key, amount, weight key, weight }, ... } of a weapon in a role
function Score.WeaponTerms(inst, w, role)
	local t = TERMS[role]
	if not t or (role == "oh" and inst.inv ~= ONE_HAND and inst.inv ~= OFF_HAND_ONLY) then return {} end
	if role == "oh" and w.ohDps == nil then return { { "dps", inst.dps, "dps", 0.5 * (w.dps or 0) } } end
	local out = { { t[1], inst.dps, t[1], w[t[1]] or 0 } }
	local sw, anchor, speed = w[t[2]], w[t[3]], inst.speed
	if sw and sw ~= 0 and anchor and speed and speed ~= 0 then
		out[2] = { t[2], math.max(-SPEED_RANGE, math.min(SPEED_RANGE, speed - anchor)), t[2], sw }
	end
	return out
end

-- Sim-derived bonus points for modeled trinket proc/on-use effects (Data/Weights.lua ns.DATA.effects).
-- Keyed by w._effectKey (stamped by Bands.For); returns 0, nil when no modeled effect applies.
function Score.EffectBonus(inst, w)
	if not (inst and inst.id and w and w._effectKey) then return 0, nil end
	local e = ns.DATA and ns.DATA.effects and ns.DATA.effects[inst.id]
	if not e then return 0, nil end
	local v = e.s and e.s[w._effectKey]
	if not v or v <= 0 then return 0, nil end
	return v, e
end

-- True when the item has a combat equip/use effect that is not modeled in ns.DATA.effects for `w`.
function Score.UnscoredEffect(inst, w)
	if not (inst and inst.id) then return false end
	if w and Score.EffectBonus(inst, w) ~= 0 then return false end
	return ns.DATA and ns.DATA.unscoredEffects and ns.DATA.unscoredEffects[inst.id] == true or false
end

-- Set bonuses (Option A: worn-aware marginal set delta; armory.py parity) ------------------------------
local function setThresholdScore(bentry, w)
	if not (bentry and bentry.s and w) then return 0 end
	local smap = bentry.s
	local sk, ek = w._setKey, w._effectKey
	if sk then
		local v = smap[sk]
		if v and v > 0 then return v end
		-- Fallback for callers/mocks keyed only by _effectKey (no explicit :dungeon_dps / :raid_dps keys)
		if ek and ek ~= sk and smap[ek] then
			local hasDpsKey = false
			for k in pairs(smap) do
				if k:sub(-12) == ":dungeon_dps" or k:sub(-9) == ":raid_dps" then
					hasDpsKey = true
					break
				end
			end
			if not hasDpsKey and smap[ek] > 0 then return smap[ek] end
		end
		return 0
	end
	if ek then
		local v = smap[ek]
		if v and v > 0 then return v end
	end
	return 0
end
Score.SetThresholdScore = setThresholdScore

-- instOrId (numeric itemId, item inst, or { inst = inst }) -> setId, setDef | nil
function Score.SetOf(instOrId)
	if not (instOrId and ns.DATA and ns.DATA.itemSet and ns.DATA.sets) then return nil end
	local id
	if type(instOrId) == "number" then
		id = instOrId
	elseif type(instOrId) == "table" then
		id = instOrId.id or (type(instOrId.inst) == "table" and instOrId.inst.id)
	end
	if not id then return nil end
	local setId = ns.DATA.itemSet[id]
	if not setId then return nil end
	local setDef = ns.DATA.sets[setId]
	if not setDef then return nil end
	return setId, setDef
end

-- Count equipped set pieces from either `{ [slotId] = { inst = inst, score = ... } }` or `{ [slotId] = inst }`
-- (also supports string slot keys like "mainhand"/"offhand"). -> `{ [setId] = count }`
function Score.WornSetCounts(worn)
	local counts = {}
	if not (worn and ns.DATA and ns.DATA.itemSet) then return counts end
	local w16 = worn[16] or worn.mainhand
	local mhInst = type(w16) == "table" and (w16.inst or w16) or nil
	local mh2h = mhInst and mhInst.inv == Score.TWO_HAND or false
	for slot, e in pairs(worn) do
		if e and not ((slot == 17 or slot == "offhand") and mh2h) then
			local setId = Score.SetOf(e)
			if setId then
				counts[setId] = (counts[setId] or 0) + 1
			end
		end
	end
	return counts
end

-- Active unlocked set bonuses for `{ [setId] = count }` under weights `w`.
-- -> totalBonus, activeList (sorted by -bonus, name; each entry = { id, name, count, bonus, thresholds })
function Score.ActiveSetBonuses(wornCounts, w)
	if not (wornCounts and w and ns.DATA and ns.DATA.sets) then return 0, {} end
	local totalBonus = 0
	local active = {}
	for setId, cnt in pairs(wornCounts) do
		if type(cnt) == "number" and cnt > 0 then
			local setDef = ns.DATA.sets[setId]
			if setDef and setDef.b then
				local threshKeys = {}
				for t in pairs(setDef.b) do
					if type(t) == "number" then threshKeys[#threshKeys + 1] = t end
				end
				table.sort(threshKeys)
				local setTotal = 0
				local threshRows = {}
				for _, t in ipairs(threshKeys) do
					if t <= cnt then
						local val = setThresholdScore(setDef.b[t], w)
						if val > 0 then
							setTotal = setTotal + val
							threshRows[#threshRows + 1] = {
								n = t,
								bonus = round(val, 2),
								desc = setDef.b[t].desc or "",
							}
						end
					end
				end
				if #threshRows > 0 then
					totalBonus = totalBonus + setTotal
					active[#active + 1] = {
						id = setId,
						name = setDef.name or tostring(setId),
						count = cnt,
						bonus = round(setTotal, 2),
						thresholds = threshRows,
					}
				end
			end
		end
	end
	table.sort(active, function(a, b)
		if a.bonus ~= b.bonus then return a.bonus > b.bonus end
		return a.name < b.name
	end)
	return totalBonus, active
end

local function normalizeInstList(x)
	if not x then return {} end
	if type(x) == "number" then return { { id = x } } end
	if type(x) ~= "table" then return {} end
	if x.id ~= nil or (type(x.inst) == "table" and x.inst.id ~= nil) then
		return { x.inst or x }
	end
	local out = {}
	for _, v in ipairs(x) do
		if v then out[#out + 1] = type(v) == "table" and (v.inst or v) or v end
	end
	return out
end

-- Marginal set-bonus delta and breakdown parts for equipping `inst` (single inst or list of insts)
-- while removing `replacedInsts` (0, 1, or 2 worn insts) given `wornCounts` and weights `w`.
-- -> delta, parts (each part: { "set", +/-T, "+Tpc <SetName>" | "-breaks Tpc <SetName>", round(+/-b, 4), round(+/-b, 3) })
function Score.SetBonusDelta(inst, replacedInsts, wornCounts, w)
	if not (w and ns.DATA and ns.DATA.itemSet and ns.DATA.sets) then return 0, {} end
	local added = normalizeInstList(inst)
	local removed = normalizeInstList(replacedInsts)
	local dcounts = {}
	for _, a in ipairs(added) do
		local sid = Score.SetOf(a)
		if sid then dcounts[sid] = (dcounts[sid] or 0) + 1 end
	end
	for _, r in ipairs(removed) do
		local sid = Score.SetOf(r)
		if sid then dcounts[sid] = (dcounts[sid] or 0) - 1 end
	end
	local setIds = {}
	for sid, dc in pairs(dcounts) do
		if dc ~= 0 then setIds[#setIds + 1] = sid end
	end
	if #setIds == 0 then return 0, {} end
	table.sort(setIds, function(a, b)
		local na = (ns.DATA.sets[a] and ns.DATA.sets[a].name) or tostring(a)
		local nb = (ns.DATA.sets[b] and ns.DATA.sets[b].name) or tostring(b)
		if na ~= nb then return na < nb end
		return a < b
	end)
	local totalDelta = 0
	local parts = {}
	for _, sid in ipairs(setIds) do
		local dc = dcounts[sid]
		local setDef = ns.DATA.sets[sid]
		if setDef and setDef.b then
			local oldC = (wornCounts and wornCounts[sid]) or 0
			local newC = math.max(0, oldC + dc)
			local threshKeys = {}
			for t in pairs(setDef.b) do
				if type(t) == "number" then threshKeys[#threshKeys + 1] = t end
			end
			table.sort(threshKeys)
			local name = setDef.name or tostring(sid)
			if newC > oldC then
				for _, t in ipairs(threshKeys) do
					if oldC < t and t <= newC then
						local val = setThresholdScore(setDef.b[t], w)
						if val > 0 then
							totalDelta = totalDelta + val
							parts[#parts + 1] = {
								"set", t, string.format("+%dpc %s", t, name), round(val, 4), round(val, 3),
								setId = sid, setName = name, desc = setDef.b[t].desc,
							}
						end
					end
				end
			elseif newC < oldC then
				for _, t in ipairs(threshKeys) do
					if newC < t and t <= oldC then
						local val = setThresholdScore(setDef.b[t], w)
						if val > 0 then
							totalDelta = totalDelta - val
							parts[#parts + 1] = {
								"set", -t, string.format("-breaks %dpc %s", t, name), round(-val, 4), round(-val, 3),
								setId = sid, setName = name, desc = setDef.b[t].desc,
							}
						end
					end
				end
			end
		end
	end
	if math.abs(totalDelta) < 1e-6 then totalDelta = 0 end
	return totalDelta, parts
end

-- Live Hit-cap awareness -------------------------------------------------------------------------------
-- Forever's unified `hit` applies to both physical and spell; `mhit` is physical only; `spellHit` is spell only.
function Score.ItemHit(inst)
	local st = inst and inst.stats
	if not st then return 0, 0 end
	local h = st.hit or 0
	return h + (st.mhit or 0), h + (st.spellHit or 0)
end

-- Total equipped (physHit%, spellHit%) across worn slots + the band's talent hit bonuses.
function Score.WornHit(worn, band)
	local p = (band and band.hitTal) or 0
	local s = (band and band.spellHitTal) or 0
	local mh2h = worn and worn[16] and worn[16].inst and worn[16].inst.inv == Score.TWO_HAND
	for slot, e in pairs(worn or {}) do
		if e and e.inst and not (slot == 17 and mh2h) then
			local ip, is = Score.ItemHit(e.inst)
			p = p + ip
			s = s + is
		end
	end
	return p, s
end

local function usefulHit(h, cap, overFrac)
	if h <= cap then return h end
	return cap + (h - cap) * overFrac
end

-- Dual-wield melee retains ~35% of Hit weight past yellow cap (white auto-attacks still benefit);
-- 2H/ranged/shield/tank and spell Hit drop to 0% above target cap.
Score.DW_OVER_CAP_SHARE = 0.35

-- Marginal Hit-cap gain adjustment for replacing `replacedInsts` with `inst` under `w` and `hitCtx`
-- ({ mode, canDw, wornHit, wornSpellHit }). -> gainAdj, note | 0, nil
-- A paired weapon swap crosses the cap once, with both incoming items.
function Score.HitCapAdjust(inst, replacedInsts, w, hitCtx, partner)
	if not (inst and w and hitCtx and ns.Bands and ns.Bands.HitCap) then return 0, nil end
	local physCap, spellCap = ns.Bands.HitCap(hitCtx.mode)
	if not physCap and not spellCap then return 0, nil end
	local instP, instS = Score.ItemHit(inst)
	if partner then
		local p, s = Score.ItemHit(partner)
		instP, instS = instP + p, instS + s
	end
	local repP, repS = 0, 0
	for _, r in ipairs(replacedInsts or {}) do
		local rp, rs = Score.ItemHit(r)
		repP, repS = repP + rp, repS + rs
	end
	local adj, note = 0, nil
	local wHit = w.hit or 0
	if physCap and wHit > 0 and (hitCtx.wornHit ~= nil) then
		local prevP = hitCtx.wornHit
		local afterP = math.max(0, prevP - repP + instP)
		local over = hitCtx.canDw and Score.DW_OVER_CAP_SHARE or 0
		local raw = (afterP - prevP) * wHit
		local eff = (usefulHit(afterP, physCap, over) - usefulHit(prevP, physCap, over)) * wHit
		local dp = eff - raw
		adj = adj + dp
		if math.abs(dp) > 0.05 or (instP > 0 and prevP >= physCap - 1e-6) then
			local shown = math.max(prevP, afterP)
			local prefix = hitCtx.canDw and "Special Hit capped" or "Hit capped"
			note = string.format("%s (%.1f%% / %d%%)", prefix, shown, physCap)
		end
	end
	local wSpell = w.spellHit or 0
	if spellCap and wSpell > 0 and (hitCtx.wornSpellHit ~= nil) then
		local prevS = hitCtx.wornSpellHit
		local afterS = math.max(0, prevS - repS + instS)
		local raw = (afterS - prevS) * wSpell
		local eff = (usefulHit(afterS, spellCap, 0) - usefulHit(prevS, spellCap, 0)) * wSpell
		local ds = eff - raw
		adj = adj + ds
		if not note and (math.abs(ds) > 0.05 or (instS > 0 and prevS >= spellCap - 1e-6)) then
			local shown = math.max(prevS, afterS)
			note = string.format("Spell Hit capped (%.1f%% / %d%%)", shown, spellCap)
		end
	end
	if math.abs(adj) < 1e-6 then adj = 0 end
	return adj, note
end

-- role: "mh" (main hand or two-hander), "oh" (off-hand weapon: ohDps/ohSpeed, else half its DPS),
-- "ranged" (wands, bows: rdps, rspeed), else "gear".
function Score.Score(inst, w, cls, role)
	if not inst then return 0 end
	local s = Score.StatScore(inst.stats, w, cls) + (inst.armor or 0) * (w.armor or 0)
	if (inst.dps or 0) ~= 0 and inst.weapon then
		for _, x in ipairs(Score.WeaponTerms(inst, w, role)) do s = s + x[2] * x[4] end
	end
	local eff = Score.EffectBonus(inst, w)
	if eff ~= 0 then s = s + eff end
	return s
end

-- Score() term by term: { item stat key, amount, weight key, weight, points } (rounded like
-- armory.score_parts: amount 3, weight 4, points 3 decimals). One item stat can count with two weights.
function Score.Parts(inst, w, cls, role)
	local out = {}
	local function add(k, amount, wk, mult)
		local wt = (w[wk] or 0) * (mult or 1)
		if amount ~= 0 and wt ~= 0 then out[#out + 1] = { k, round(amount, 3), wk, round(wt, 4), round(amount * wt, 3) } end
	end
	local stats = inst.stats or {}
	for _, k in ipairs(sortedKeys(stats)) do
		if k == "apFeral" then
			if cls == "druid" then add(k, stats[k], "ap") end
		else
			for _, wk in ipairs(expand(k, w)) do add(k, stats[k], wk) end
		end
	end
	add("armor", inst.armor or 0, "armor")
	if (inst.dps or 0) ~= 0 and inst.weapon then
		for _, x in ipairs(Score.WeaponTerms(inst, w, role)) do
			if x[2] ~= 0 and x[4] ~= 0 then out[#out + 1] = { x[1], round(x[2], 3), x[3], round(x[4], 4), round(x[2] * x[4], 3) } end
		end
	end
	local eff, edef = Score.EffectBonus(inst, w)
	if eff ~= 0 then
		out[#out + 1] = { "effect", 1, (edef and edef.label) or "Effect (sim)", round(eff, 4), round(eff, 3) }
	end
	return out
end

-- (suffix name, stats it adds) for an item's random suffix bonus list (its budget, rounded like the
-- client), or (nil, {}) when the item has no such suffix.
function Score.SuffixStats(it, bonus)
	local sfx = ns.DATA.suffixes[bonus]
	if not sfx then return nil, {} end
	local has = false
	for _, b in ipairs(it.sfx) do
		if b == bonus then has = true break end
	end
	if not has then return nil, {} end
	local out, rating = {}, ns.DATA.rating
	for k, alloc in pairs(sfx.a) do
		local v = math.floor(alloc * (it.b or 0) / 10000 + 0.5)
		if rating[k] then v = round(v / rating[k], 2) end
		if v ~= 0 then out[k] = v end
	end
	return sfx.n, out
end

-- A shipped item as worn (with the suffix's stats): the shape Score/Parts/Equip read.
function Score.Instance(it, bonus)
	if not it then return nil end
	local stats = {}
	for k, v in pairs(it.s) do stats[k] = v end
	local sname
	local dps = it.dps
	if bonus then
		local extra
		sname, extra = Score.SuffixStats(it, bonus)
		for k, v in pairs(extra) do stats[k] = (stats[k] or 0) + v end
		-- a caster suffix (of Healing, of the Sorcerer, ...) cuts the weapon's damage to its caster share
		-- (one-hand 2/3, two-hand 29/39 of its table): the shipped dc is that DPS from the rounded damage
		if sname and it.dc and ns.DATA.suffixes[bonus].cd then dps = it.dc end
	end
	return {
		id = it.id, bonus = sname and bonus or nil, suffix = sname, name = it.name .. (sname and (" " .. sname) or ""),
		quality = it.q, icon = it.icon, rl = it.rl, inv = it.inv, c = it.c, sc = it.sc, cm = it.cm, rm = it.rm,
		unique = it.u, stats = stats, armor = it.ar, dps = dps, weapon = it.dps > 0, speed = it.speed,
	}
end

-- (instance, score) of an item with its best random suffix for these weights, kept per weights table
-- (a band), class, role and item until ClearCache (Context clears it whenever scores change). The
-- instance is shared: read it, do not change it. keep == false (the browser, which scores each item
-- once per build) uses a kept answer but keeps nothing new.
local bestCache = setmetatable({}, { __mode = "k" })
function Score.ClearCache()
	bestCache = setmetatable({}, { __mode = "k" })
end

function Score.BestSuffix(it, w, cls, role, keep)
	if not it then return nil end
	local byW = bestCache[w]
	local key = (cls or "") .. ":" .. (role or "") .. ":" .. it.id
	local hit = byW and byW[key]
	if hit then return hit[1], hit[2] end
	local best, bestScore
	local list = #it.sfx > 0 and it.sfx or { false }
	for _, bl in ipairs(list) do
		local inst = Score.Instance(it, bl or nil)
		local s = Score.Score(inst, w, cls, role)
		if not best or s > bestScore + 1e-9 then best, bestScore = inst, s end
	end
	if keep ~= false then
		if not byW then
			byW = {}
			bestCache[w] = byW
		end
		byW[key] = { best, bestScore }
	end
	return best, bestScore
end
