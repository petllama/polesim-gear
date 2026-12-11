-- What the character can wear, and how an item compares with what is worn (the website's rules:
-- rings and trinkets against the weaker of the two, a two-hander against main + off hand, the off
-- hand's weapon DPS at half).
local ADDON, ns = ...
local Equip = {}
ns.Equip = Equip

function Equip.CanUse(it, cls, level)
	local p = ns.DATA.proficiency[cls]
	if not p then return false end
	if (it.cm or 0) ~= 0 and bit.band(it.cm, p.bit) == 0 then return false end
	if it.c == 4 then
		if it.inv == 16 then return true end -- every class wears a cloak
		local need = p.armor[it.sc]
		return need ~= nil and level >= need
	end
	if it.c == 2 then return p.weapons[it.sc] == true end
	return false
end

local SLOT_OF_INV = { [1] = 1, [2] = 2, [3] = 3, [5] = 5, [20] = 5, [6] = 6, [7] = 7, [8] = 8, [9] = 9, [10] = 10,
	[16] = 15, [15] = 18, [25] = 18, [26] = 18, [28] = 18 }
Equip.SLOT_OF_INV = SLOT_OF_INV
local RANGED = { [15] = true, [25] = true, [26] = true, [28] = true }
local MAIN = { [13] = true, [21] = true }
local ONE_HAND_INV = 13
local OFF = { [14] = true, [22] = true, [23] = true }
Equip.ROLE_OF_SLOT = { [16] = "mh", [17] = "oh", [18] = "ranged" }

local function same(a, b) return a and b and a.id == b.id and (a.bonus or 0) == (b.bonus or 0) end

-- The spec's weapon-type rules (Data: specs[cls][spec].rules, armory.WEAPON_RULES): why a weapon of this
-- subclass is no option in this role (Assassination/Subtlety main hand = dagger; hunters' ranged = bow,
-- gun or crossbow), else nil.
function Equip.RuleWhy(rules, role, it)
	local allowed = rules and rules[role]
	if allowed and it and it.c == 2 and not allowed[it.sc] then return rules.why end
	return nil
end
local function blocked(s, base, slot, why) return { score = s, gain = 0, base = base, slot = slot, blocked = why } end

-- canDw: the character dual wields at this band (a one-hander may go into the off hand); rules: the
-- spec's weapon-type rules. -> { score, gain, base, slot, note, equipped, blocked (the rule's reason:
-- never an upgrade), owned (equipped = the owned weapon in the bags the weapons are compared with:
-- Equip.OwnedBase), vsOwned (a weapon compared with an owned set that has a bag item) }
local compare
local function finishCompare(r, inst, w, worn, hitCtx)
	if r and (r.slot == 16 or r.slot == 17) then
		local e = worn[r.slot]
		if r.equipped then
			r.owned = e and e.bag or nil
		elseif (worn[16] and worn[16].bag) or (worn[17] and worn[17].bag) then
			r.vsOwned = true
		end
	end
	local dwAlt = r and r._dwAlt
	if r then r._dwAlt = nil end
	if r and not r.blocked and hitCtx and ns.Score then
		local wornCounts
		if ns.Score.SetBonusDelta then
			if hitCtx.wornSetCounts and (hitCtx.worn == nil or hitCtx.worn == worn) then
				wornCounts = hitCtx.wornSetCounts
			elseif ns.Score.WornSetCounts then
				wornCounts = ns.Score.WornSetCounts(worn)
			end
		end
		if r.equipped then
			if ns.Score.HitCapAdjust then
				local _, hnote = ns.Score.HitCapAdjust(inst, { inst }, w, hitCtx)
				if hnote then r.hitCapNote = hnote end
			end
		elseif inst.inv == 11 or inst.inv == 12 then
			-- For rings/trinkets, pick whichever slot yields the better Hit-cap + set-bonus adjusted gain
			-- (so keeping a set piece or dropping redundant over-cap Hit beats replacing a stronger slot).
			local a, b = inst.inv == 11 and 11 or 13, inst.inv == 11 and 12 or 14
			local candidates = (r.note == "unique: replaces the one you wear") and { r.slot } or { a, b }
			local bestSlot, bestBase, bestGain, bestAdj, bestNote, bestSd, bestSparts
			for _, sl in ipairs(candidates) do
				local e = worn[sl]
				local base = e and e.score or 0
				local rep = e and e.inst and { e.inst } or {}
				local adj, hnote = 0, nil
				if ns.Score.HitCapAdjust then adj, hnote = ns.Score.HitCapAdjust(inst, rep, w, hitCtx) end
				local sd, sparts = 0, nil
				if wornCounts and ns.Score.SetBonusDelta then sd, sparts = ns.Score.SetBonusDelta(inst, rep, wornCounts, w) end
				local g = (r.score - base) + adj + sd
				if not bestGain or g > bestGain + 1e-6 then
					bestSlot, bestBase, bestGain, bestAdj, bestNote, bestSd, bestSparts = sl, base, g, adj, hnote, sd, sparts
				end
			end
			r.slot, r.base, r.gain = bestSlot, bestBase, bestGain
			if bestAdj and bestAdj ~= 0 then r.hitCapAdj = bestAdj end
			if bestNote then r.hitCapNote = bestNote end
			if bestSd and bestSd ~= 0 then r.setDelta = bestSd end
			if bestSparts and #bestSparts > 0 then r.setParts = bestSparts end
		elseif dwAlt then
			-- Dual-wield one-hander: re-pick MH vs OH after Hit-cap + set-bonus adjustments.
			local opts = {
				{ slot = r.slot, score = r.score, base = r.base, note = r.note },
				dwAlt,
			}
			local bestOpt, bestGain, bestAdj, bestNote, bestSd, bestSparts
			for _, o in ipairs(opts) do
				local e = worn[o.slot]
				local rep = e and e.inst and { e.inst } or {}
				local adj, hnote = 0, nil
				if ns.Score.HitCapAdjust then adj, hnote = ns.Score.HitCapAdjust(inst, rep, w, hitCtx) end
				local sd, sparts = 0, nil
				if wornCounts and ns.Score.SetBonusDelta then sd, sparts = ns.Score.SetBonusDelta(inst, rep, wornCounts, w) end
				local g = (o.score - o.base) + adj + sd
				if not bestGain or g > bestGain + 1e-6 then
					bestOpt, bestGain, bestAdj, bestNote, bestSd, bestSparts = o, g, adj, hnote, sd, sparts
				end
			end
			r.slot, r.score, r.base, r.note, r.gain = bestOpt.slot, bestOpt.score, bestOpt.base, bestOpt.note, bestGain
			if bestAdj and bestAdj ~= 0 then r.hitCapAdj = bestAdj end
			if bestNote then r.hitCapNote = bestNote end
			if bestSd and bestSd ~= 0 then r.setDelta = bestSd end
			if bestSparts and #bestSparts > 0 then r.setParts = bestSparts end
		else
			local replaced = {}
			local mh = worn[16]
			local mh2h = mh and mh.inst and mh.inst.inv == 17
			if inst.inv == 17 then
				if mh and mh.inst then replaced[#replaced + 1] = mh.inst end
				if not mh2h and worn[17] and worn[17].inst then
					replaced[#replaced + 1] = worn[17].inst
				end
			elseif r.slot == 17 and mh2h then
				replaced[1] = mh.inst
			elseif r.slot and worn[r.slot] and worn[r.slot].inst then
				replaced[1] = worn[r.slot].inst
			end
			if ns.Score.HitCapAdjust then
				local adj, hnote = ns.Score.HitCapAdjust(inst, replaced, w, hitCtx)
				if adj ~= 0 then
					r.hitCapAdj = adj
					r.gain = r.gain + adj
				end
				if hnote then r.hitCapNote = hnote end
			end
			if wornCounts and ns.Score.SetBonusDelta then
				local sd, sparts = ns.Score.SetBonusDelta(inst, replaced, wornCounts, w)
				if sd ~= 0 then
					r.setDelta = sd
					r.gain = r.gain + sd
				end
				if sparts and #sparts > 0 then r.setParts = sparts end
			end
		end
	end
	return r
end
function Equip.Compare(inst, w, cls, worn, canDw, rules, hitCtx)
	return finishCompare(compare(inst, w, cls, worn, canDw, rules), inst, w, worn, hitCtx)
end
-- Compare a one-hander (inv 13) specifically in one hand (slot 16 = main hand, 17 = off hand)
-- when dual wielding (not under a worn two-hander): returns nil if a unique copy is already worn
-- in the other hand, else the same comparison shape as Equip.Compare (including Hit-cap adjustment).
function Equip.CompareHand(inst, w, cls, worn, slot, rules, hitCtx)
	if not (inst and (slot == 16 or slot == 17)) then return nil end
	local role = slot == 17 and "oh" or "mh"
	local s = ns.Score.Score(inst, w, cls, role)
	local e = worn[slot]
	local base = e and e.score or 0
	if same(e and e.inst, inst) then
		return finishCompare({ score = s, gain = 0, base = s, slot = slot, equipped = true }, inst, w, worn, hitCtx)
	end
	local other = worn[slot == 17 and 16 or 17]
	if inst.unique and other and other.inst and other.inst.id == inst.id then
		return nil
	end
	local why = Equip.RuleWhy(rules, role, inst)
	if why then return blocked(s, base, slot, why) end
	local r = { score = s, gain = s - base, base = base, slot = slot, note = slot == 17 and "in the off hand" or nil }
	return finishCompare(r, inst, w, worn, hitCtx)
end
compare = function(inst, w, cls, worn, canDw, rules)
	if not inst then return nil end
	local S = ns.Score
	local function at(slot) local e = worn[slot] return e and e.score or 0, e end
	local inv = inst.inv
	if inv == 11 or inv == 12 then
		local a, b = inv == 11 and 11 or 13, inv == 11 and 12 or 14
		local s = S.Score(inst, w, cls, "gear")
		local sa, ea = at(a)
		local sb, eb = at(b)
		if same(ea and ea.inst, inst) then return { score = s, gain = 0, base = s, slot = a, equipped = true } end
		if same(eb and eb.inst, inst) then return { score = s, gain = 0, base = s, slot = b, equipped = true } end
		-- unique-equipped and worn with another suffix: it can only replace that one
		if inst.unique then
			for _, k in ipairs({ a, b }) do
				local sk, ek = at(k)
				if ek and ek.inst.id == inst.id then
					return { score = s, gain = s - sk, base = sk, slot = k, note = "unique: replaces the one you wear" }
				end
			end
		end
		local weak, base = a, sa
		if sb < sa then weak, base = b, sb end
		return { score = s, gain = s - base, base = base, slot = weak, note = "against your weaker one" }
	end
	local mhScore, mh = at(16)
	local mh2h = mh and mh.inst.inv == 17
	if inv == 17 then
		local s = S.Score(inst, w, cls, "mh")
		if same(mh and mh.inst, inst) then return { score = s, gain = 0, base = s, slot = 16, equipped = true } end
		local base = mhScore + (mh2h and 0 or (at(17)))
		local why = Equip.RuleWhy(rules, "mh", inst)
		if why then return blocked(s, base, 16, why) end
		return { score = s, gain = s - base, base = base, slot = 16,
			note = (worn[17] and not mh2h) and "replaces main and off hand" or nil }
	end
	local ohScore, oh = at(17)
	if MAIN[inv] then
		local s = S.Score(inst, w, cls, "mh")
		if same(mh and mh.inst, inst) then return { score = s, gain = 0, base = s, slot = 16, equipped = true } end
		local whyMh = Equip.RuleWhy(rules, "mh", inst)
		local asMh = not whyMh and { score = s, gain = s - mhScore, base = mhScore, slot = 16,
			note = mh2h and "leaves the off hand empty" or nil } or nil
		-- dual wield: a one-hander also fits the off hand (scored with the off-hand weights); the better gain wins
		if canDw and inv == ONE_HAND_INV and not mh2h then
			local so = S.Score(inst, w, cls, "oh")
			if same(oh and oh.inst, inst) then return { score = so, gain = 0, base = so, slot = 17, equipped = true } end
			if not Equip.RuleWhy(rules, "oh", inst) then
				local asOh = { score = so, gain = so - ohScore, base = ohScore, slot = 17, note = "in the off hand" }
				if not asMh or asOh.gain > asMh.gain then
					if asMh then asOh._dwAlt = { slot = 16, score = asMh.score, base = asMh.base, note = asMh.note } end
					return asOh
				elseif asMh then
					asMh._dwAlt = { slot = 17, score = asOh.score, base = asOh.base, note = asOh.note }
				end
			end
		end
		return asMh or blocked(s, mhScore, 16, whyMh)
	end
	if OFF[inv] then
		local s = S.Score(inst, w, cls, "oh")
		if same(oh and oh.inst, inst) then return { score = s, gain = 0, base = s, slot = 17, equipped = true } end
		local why = Equip.RuleWhy(rules, "oh", inst)
		if why then return blocked(s, mh2h and mhScore or ohScore, 17, why) end
		if mh2h then return { score = s, gain = s - mhScore, base = mhScore, slot = 17, note = "needs a one-hander" } end
		return { score = s, gain = s - ohScore, base = ohScore, slot = 17 }
	end
	local slot = SLOT_OF_INV[inv]
	if not slot then return nil end
	local s = S.Score(inst, w, cls, RANGED[inv] and "ranged" or "gear")
	local base, e = at(slot)
	if same(e and e.inst, inst) then return { score = s, gain = 0, base = s, slot = slot, equipped = true } end
	local why = RANGED[inv] and Equip.RuleWhy(rules, "ranged", inst)
	if why then return blocked(s, base, slot, why) end
	return { score = s, gain = s - base, base = base, slot = slot }
end

-- Weapon swap (Options ownedBase, on by default): the weapons are compared with the best weapon SET the
-- character owns, worn or in the bags, not only the one worn (a Feral druid wearing a healing staff out
-- of form with a better mace in the bags gets upgrades over the mace). Sets follow the weapon set rule:
-- a two-hander alone, a main hand / one-hander + an off hand (the off hand weapons dual wield allows),
-- a one-hander alone; worn items count as options (keep the worn one-hander, swap the off hand). An
-- owned item counts when the character can use it now (class, proficiency, required level, the spec's
-- weapon-type rules) and its equip location is one the band's weapon style plays (Browser.Invs: the
-- invs passed in). One physical item never fills both hands; a unique item not twice.
-- worn: slot -> { inst, score } with these weights (Context.WornAt); owned: Live instances from the bags
-- (inst.link); o = { w, cls, level, rules, mhInvs, ohInvs }.
-- -> worn itself when no owned set beats the worn one (ties keep what is worn), else a copy whose 16/17
-- are the best set; entries from the bags are { inst, score, bag = true }.
local function has(list, inv)
	for _, v in ipairs(list or {}) do if v == inv then return true end end
	return false
end
function Equip.OwnedBase(worn, owned, o)
	if not owned or #owned == 0 then return worn end
	local S = ns.Score
	local function usable(inst, role)
		return Equip.CanUse(inst, o.cls, o.level) and (inst.rl or 0) <= o.level and not Equip.RuleWhy(o.rules, role, inst)
	end
	local w16, w17 = worn[16], worn[17]
	local w2h = w16 and w16.inst.inv == 17
	local mh, oh = {}, {}
	if w16 then mh[1] = w16 end
	if w17 and not w2h then oh[1] = w17 end
	local any = false
	for _, inst in ipairs(owned) do
		if has(o.mhInvs, inst.inv) and usable(inst, "mh") then
			mh[#mh + 1] = { inst = inst, score = S.Score(inst, o.w, o.cls, "mh"), bag = true }
			any = true
		end
		if has(o.ohInvs, inst.inv) and usable(inst, "oh") then
			oh[#oh + 1] = { inst = inst, score = S.Score(inst, o.w, o.cls, "oh"), bag = true }
			any = true
		end
	end
	if not any then return worn end
	local function pairs2(a, b)
		if a.inst == b.inst then return false end -- one physical item
		return not (a.inst.unique and a.inst.id == b.inst.id)
	end
	local best = (w16 and w16.score or 0) + ((not w2h and w17) and w17.score or 0)
	local bm, bo, found
	for _, m in ipairs(mh) do
		local total, partner = m.score, nil
		if m.inst.inv ~= 17 then
			for _, x in ipairs(oh) do
				if x.score > 0 and pairs2(m, x) and (not partner or x.score > partner.score) then partner = x end
			end
			if partner then total = total + partner.score end
		end
		if total > best + 1e-6 then best, bm, bo, found = total, m, partner, true end
	end
	if not found then return worn end
	local out = {}
	for k, v in pairs(worn) do out[k] = v end
	out[16], out[17] = bm, bo
	return out
end

-- The owned set's weapons for display: base (OwnedBase's) -> "<item> (in bags)[ + <item>]" when one of
-- them is in the bags, else nil.
function Equip.OwnedText(base)
	local a, b = base and base[16], base and base[17]
	if not ((a and a.bag) or (b and b.bag)) then return nil end
	local function name(e) return (e.inst.name or "?") .. (e.bag and " (in bags)" or "") end
	if a and b then return name(a) .. " + " .. name(b) end
	return name(a or b)
end

-- Dual spec: the items the OTHER spec is compared with: per slot the best item the character owns for
-- that spec's weights, worn or in the bags (bag = true); rings and trinkets the best two (never one item
-- twice, never two copies of a unique item); weapons by the weapon-set rule (Equip.OwnedBase).
-- worn: slot -> { inst, score }; owned: Live instances from the bags; o: as OwnedBase's. -> a new table,
-- or worn itself when nothing owned is better.
local PAIR_SLOTS = { [11] = { 11, 12 }, [12] = { 13, 14 } } -- ring, trinket inventory types -> their slots
function Equip.BestOwned(worn, owned, o)
	if not owned or #owned == 0 then return worn end
	local S = ns.Score
	local out, changed = {}, false
	for k, v in pairs(worn) do out[k] = v end
	local function usable(inst, role)
		return Equip.CanUse(inst, o.cls, o.level) and (inst.rl or 0) <= o.level and not Equip.RuleWhy(o.rules, role, inst)
	end
	local pairsOf = { [11] = {}, [12] = {} }
	for inv, slots in pairs(PAIR_SLOTS) do
		for _, slot in ipairs(slots) do
			if worn[slot] then pairsOf[inv][#pairsOf[inv] + 1] = worn[slot] end
		end
	end
	for _, inst in ipairs(owned) do
		local slot = SLOT_OF_INV[inst.inv]
		if PAIR_SLOTS[inst.inv] then
			if usable(inst, "gear") then
				local list = pairsOf[inst.inv]
				list[#list + 1] = { inst = inst, score = S.Score(inst, o.w, o.cls, "gear"), bag = true }
			end
		elseif slot then
			local role = Equip.ROLE_OF_SLOT[slot] or "gear"
			if usable(inst, role) then
				local s = S.Score(inst, o.w, o.cls, role)
				if s > ((out[slot] and out[slot].score) or 0) + 1e-6 then
					out[slot], changed = { inst = inst, score = s, bag = true }, true
				end
			end
		end
	end
	for inv, slots in pairs(PAIR_SLOTS) do
		local list = pairsOf[inv]
		table.sort(list, function(a, b) return a.score > b.score + 1e-9 or (math.abs(a.score - b.score) <= 1e-9 and not a.bag and b.bag) end)
		local first, second = list[1], nil
		for i = 2, #list do
			local e = list[i]
			if e.inst ~= first.inst and not (e.inst.unique and e.inst.id == first.inst.id) then second = e break end
		end
		if first and (first ~= worn[slots[1]] or second ~= worn[slots[2]]) then
			out[slots[1]], out[slots[2]], changed = first, second, true
		end
	end
	local b = Equip.OwnedBase(out, owned, o)
	if b ~= out then return b end
	return changed and out or worn
end
