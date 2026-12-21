-- The upgrade browser's model (pure: the window in Window.lua and the Tab*.lua files draws it). Layout "B": best
-- per slot right now, every upgrade of a slot, and "coming up" (the next levels, each scored with the
-- weights of the band it would be worn in).
local ADDON, ns = ...
local Browser = {}
ns.Browser = Browser

Browser.SLOTS = {
	{ key = "head", label = "Head", slot = 1, invs = { 1 } }, { key = "neck", label = "Neck", slot = 2, invs = { 2 } },
	{ key = "shoulder", label = "Shoulder", slot = 3, invs = { 3 } }, { key = "back", label = "Back", slot = 15, invs = { 16 } },
	{ key = "chest", label = "Chest", slot = 5, invs = { 5, 20 } }, { key = "wrist", label = "Wrist", slot = 9, invs = { 9 } },
	{ key = "hands", label = "Hands", slot = 10, invs = { 10 } }, { key = "waist", label = "Waist", slot = 6, invs = { 6 } },
	{ key = "legs", label = "Legs", slot = 7, invs = { 7 } }, { key = "feet", label = "Feet", slot = 8, invs = { 8 } },
	{ key = "finger", label = "Rings", slot = 11, invs = { 11 } }, { key = "trinket", label = "Trinkets", slot = 13, invs = { 12 } },
	{ key = "mainhand", label = "Main hand", slot = 16 }, { key = "offhand", label = "Off hand", slot = 17 },
	{ key = "ranged", label = "Ranged / wand", short = "Ranged", slot = 18, invs = { 15, 25, 26, 28 } },
}
-- Paired slots (two rings, two trinkets): scanned once under Browser.SLOTS ("finger"/"trinket")
-- and split into two independent Gear Plan / Slot Upgrades rows ("Ring 1"/"Ring 2", "Trinket 1"/"Trinket 2").
Browser.PAIRED = {
	finger = {
		def1 = { key = "finger", label = "Ring 1", slot = 11, invs = { 11 }, pair = "finger" },
		def2 = { key = "finger2", label = "Ring 2", slot = 12, invs = { 11 }, pair = "finger" },
	},
	trinket = {
		def1 = { key = "trinket", label = "Trinket 1", slot = 13, invs = { 12 }, pair = "trinket" },
		def2 = { key = "trinket2", label = "Trinket 2", slot = 14, invs = { 12 }, pair = "trinket" },
	},
}
Browser.PAIR_BASE = { finger = "finger", finger2 = "finger", trinket = "trinket", trinket2 = "trinket" }
Browser.PLAN_SLOTS = {}
for _, def in ipairs(Browser.SLOTS) do
	local p = Browser.PAIRED[def.key]
	if p then
		Browser.PLAN_SLOTS[#Browser.PLAN_SLOTS + 1] = p.def1
		Browser.PLAN_SLOTS[#Browser.PLAN_SLOTS + 1] = p.def2
	else
		Browser.PLAN_SLOTS[#Browser.PLAN_SLOTS + 1] = def
	end
end

-- The weapons PoleSim gives the spec at that band (armory: mh_invs / oh_invs by weapon style; casters
-- "any"). Dual wield ("dw" bands, once the class has Dual Wield: canDw): one-handers and off-hand weapons
-- in the off hand, scored with the off-hand weights.
local MH = { ["2h"] = { 17 }, dw = { 13, 21 }, shield = { 13, 21 }, ["1h"] = { 13, 21 }, any = { 13, 17, 21 } }
local OH = { ["2h"] = {}, shield = { 14 }, ["1h"] = { 14, 23 }, any = { 14, 23 }, dw = { 13, 22 } }
function Browser.Invs(def, style, canDw)
	if def.key == "mainhand" then return MH[style] or MH.any end
	if def.key == "offhand" then
		if style == "dw" and not canDw then return {} end
		return OH[style] or OH.any
	end
	return def.invs
end

-- One item -> { id, inst (best suffix), score, sources (ok ones), kinds, rl } | nil (unusable, retired,
-- no source the character can use).
function Browser.Candidate(id, env, lim, w, role)
	local it = env.items.Get(id)
	if not it or it.rl > lim then return nil end
	if not ns.Equip.CanUse(it, env.cls, math.max(env.level, it.rl)) then return nil end
	if ns.Equip.RuleWhy(env.rules, role, it) then return nil end -- a weapon type the spec's rotation can't use
	if not ns.Sources.RaceOk(it.rm, env.player.raceBit) then return nil end
	local srcs = ns.Sources.For(id, env.codex, env.player, lim, it)
	if not srcs then return nil end
	local ok, kinds = {}, {}
	for _, s in ipairs(srcs) do
		if s.ok then
			if s.questId then s.route = env.routeStep(s.questId) end
			ok[#ok + 1] = s
			kinds[s.kind] = true
		end
	end
	if #ok == 0 then return nil end
	local inst, score = ns.Score.BestSuffix(it, w, env.cls, role, false) -- once per build: not kept
	return { id = id, inst = inst, score = score, sources = ok, kinds = kinds, rl = it.rl }
end

-- One indexed id: its candidate if its required level is in the window. -> in (window), candidate
local function consider(id, env, rlFrom, rlTo, lim, w, role)
	-- the index's required level when it has one (nothing decoded outside the window)
	local rl = env.items.Rl and env.items.Rl(id)
	if rl == nil then
		local it = env.items.Get(id)
		rl = it and it.rl
	end
	if not (rl and rl >= rlFrom and rl <= rlTo) then return false end
	return true, Browser.Candidate(id, env, lim, w, role)
end

-- Candidates per slot for items with rlFrom <= required level <= rlTo, scored with the band of `at`.
-- yield (optional) is called after the index, every YIELD_EVERY items in the window and after each
-- slot's sort, so the window can spread the work over frames (no step over ~8 ms under lua5.1 with the
-- real data); only (optional) = { [slotKey] = true } limits it to those slots. An item that throws is skipped and
-- reported once per session (ns.ReportOnce): one bad record does not end the build.
-- 10, not 15: with the GC running, level 60's worst frame (Start) was 27.8 ms at 15, 18-21 ms at 10
-- (lua5.1, real data); the rest of a long frame is GC steps, which no item count bounds.
Browser.YIELD_EVERY = 10
function Browser.Collect(env, at, rlFrom, rlTo, lim, yield, only)
	local band = env.at(at)
	local byInv = env.items.ByInv()
	if yield then yield() end
	local cands, n = {}, 0
	for _, def in ipairs(Browser.SLOTS) do
		cands[def.key] = {}
		if not only or only[def.key] then
			local role = ns.Equip.ROLE_OF_SLOT[def.slot] or "gear"
			local list = {}
			for _, inv in ipairs(Browser.Invs(def, band.style, band.canDw)) do
				local r = inv == 17 and "mh" or role
				for _, id in ipairs(byInv[inv] or {}) do
					local ok, inWindow, c = pcall(consider, id, env, rlFrom, rlTo, lim, band.w, r)
					if not ok then
						ns.ReportOnce("browser:" .. id, inWindow)
						inWindow = true
					end
					if inWindow then
						if c then list[#list + 1] = c end
						n = n + 1
						if yield and n % Browser.YIELD_EVERY == 0 then yield() end
					end
				end
			end
			table.sort(list, function(a, b)
				if a.score ~= b.score then return a.score > b.score end
				return a.id < b.id
			end)
			cands[def.key] = list
			if yield then yield() end
		end
	end
	return cands, band
end

local function byGain(a, b)
	if a.gain ~= b.gain then return a.gain > b.gain end
	return a.c.id < b.c.id
end
Browser.ByGain = byGain

-- worn: the same item with the same suffix (armory._same)
local function same(a, b) return a and b and a.id == b.id and (a.bonus or 0) == (b.bonus or 0) end

-- cands (Collect), band ({ worn }) -> { [slotKey] = { { c, gain, base, note, slot }, ... } } with gain > 0, best
-- first. base = the score of everything the item replaces (Gain % = gain / base, as the tooltip's
-- Equip.Compare and the website): main + off hand for a two-hander, the worn two-hander for a one-hander
-- or off hand paired under it, the weaker ring/trinket (or the unique one worn), else the slot's item.
-- pair (optional, Collect's shape): where the one-hander / off hand to pair with under a worn two-hander
-- comes from (default cands); the website picks them from every candidate up to the level.
function Browser.Gains(cands, band, pair)
	pair = pair or cands
	local worn = band.worn
	local w = band.w
	local wornCounts = band.wornSetCounts
		or (w and ns.Score and ns.Score.WornSetCounts and ns.Score.WornSetCounts(worn))
		or nil
	local function setDelta(added, removed)
		if w and wornCounts and ns.Score and ns.Score.SetBonusDelta then
			return ns.Score.SetBonusDelta(added, removed, wornCounts, w)
		end
		return 0, nil
	end
	local function at(slot)
		local e = worn[slot]
		return e and e.score or 0, e and e.inst
	end
	local mhS, mh = at(16)
	local ohS, oh = at(17)
	local mh2h = mh and mh.inv == 17
	local best1h
	for _, c in ipairs(pair.mainhand or {}) do
		if c.inst.inv ~= 17 then best1h = c break end
	end
	local bestOh = (pair.offhand or {})[1]
	local out, low = {}, { mainhand = {}, offhand = {} }
	for _, def in ipairs(Browser.SLOTS) do
		local rows = {}
		for _, c in ipairs(cands[def.key] or {}) do
			local gain, note, base, vs2h, sd, sparts, compareSlot
			if def.key == "finger" or def.key == "trinket" then
				local sa, ia = at(def.slot)
				local sb, ib = at(def.slot + 1)
				if not (same(ia, c.inst) or same(ib, c.inst)) then
					-- unique-equipped and worn with another suffix: it can only replace that one
					if c.inst.unique and ia and ia.id == c.id then
						compareSlot = def.slot
						sd, sparts = setDelta(c.inst, { ia })
						gain, note, base = (c.score - sa) + sd, "unique: replaces the one you wear", sa
					elseif c.inst.unique and ib and ib.id == c.id then
						compareSlot = def.slot + 1
						sd, sparts = setDelta(c.inst, { ib })
						gain, note, base = (c.score - sb) + sd, "unique: replaces the one you wear", sb
					else
						local sda, spa = setDelta(c.inst, ia and { ia } or {})
						local sdb, spb = setDelta(c.inst, ib and { ib } or {})
						local ga = (c.score - sa) + sda
						local gb = (c.score - sb) + sdb
						if gb > ga + 1e-6 or (math.abs(gb - ga) <= 1e-6 and sb < sa) then
							compareSlot = def.slot + 1
							base, gain, sd, sparts = sb, gb, sdb, spb
						else
							compareSlot = def.slot
							base, gain, sd, sparts = sa, ga, sda, spa
						end
					end
				end
			elseif def.key == "mainhand" then
				if not same(mh, c.inst) then
					if c.inst.inv == 17 then
						base = mhS + (mh2h and 0 or ohS)
						local rep = {}
						if mh then rep[#rep + 1] = mh end
						if not mh2h and oh then rep[#rep + 1] = oh end
						sd, sparts = setDelta(c.inst, rep)
						gain = (c.score - base) + sd
						note = (oh and not mh2h) and "replaces your main and off hand" or nil
					elseif mh2h then
						base, vs2h = mhS, true
						local added = bestOh and { c.inst, bestOh.inst } or { c.inst }
						sd, sparts = setDelta(added, mh and { mh } or {})
						gain = c.score + (bestOh and bestOh.score or 0) - mhS + sd
						note = bestOh and ("with " .. bestOh.inst.name .. " in the off hand") or "leaves the off hand empty"
					else
						base = mhS
						sd, sparts = setDelta(c.inst, mh and { mh } or {})
						gain = (c.score - mhS) + sd
					end
				end
			elseif def.key == "offhand" then
				if not same(oh, c.inst) then
					if mh2h then
						base, vs2h = mhS, true
						local added = best1h and { c.inst, best1h.inst } or { c.inst }
						sd, sparts = setDelta(added, mh and { mh } or {})
						gain = c.score + (best1h and best1h.score or 0) - mhS + sd
						note = best1h and ("with " .. best1h.inst.name .. " in the main hand") or "needs a one-hander"
					else
						base = ohS
						sd, sparts = setDelta(c.inst, oh and { oh } or {})
						gain = (c.score - ohS) + sd
					end
				end
			else
				local s, i = at(def.slot)
				if not same(i, c.inst) then
					sd, sparts = setDelta(c.inst, i and { i } or {})
					gain, base = (c.score - s) + sd, s
				end
			end
			if gain then
				local partner
				if vs2h then
					if def.key == "mainhand" then partner = bestOh else partner = best1h end
				end
				local r = {
					c = c, gain = gain, base = base, note = note, slot = def, vs2h = vs2h,
					compareSlot = compareSlot, partnerInst = partner and partner.inst,
					setDelta = (sd and sd ~= 0) and sd or nil,
					setParts = (sparts and #sparts > 0) and sparts or nil,
				}
				if gain > 1e-6 then
					rows[#rows + 1] = r
				elseif vs2h then -- under a worn two-hander: a pair from other sources may still win (SlotRows)
					low[def.key][#low[def.key] + 1] = r
				end
			end
		end
		table.sort(rows, byGain)
		out[def.key] = rows
	end
	table.sort(low.mainhand, byGain)
	table.sort(low.offhand, byGain)
	return out, low
end

Browser.AHEAD = 5 -- "coming up": the next levels (the website's look-ahead default)
Browser.KEEP = 25 -- rows kept per slot and source kind (and for "coming up")

Browser.KINDS = { "quest", "dungeon", "crafted", "vendor", "world", "raid" }
local KINDS = Browser.KINDS

-- An item as worn/kept: id and random suffix (armory._same's key).
function Browser.KeyOf(inst) return inst.id .. ":" .. (inst.bonus or 0) end

-- rows (best first) -> the rows among the best `n` of at least one source kind, in the same order:
-- each filter still lists its own best n. keep (optional): { [KeyOf] = true } rows always kept (the
-- player's picks and wishlist).
function Browser.Trim(rows, n, keep)
	local seen, out = {}, {}
	for _, r in ipairs(rows) do
		local keepIt = false
		for _, k in ipairs(KINDS) do
			if r.c.kinds[k] then
				seen[k] = (seen[k] or 0) + 1
				if seen[k] <= n then keepIt = true end
			end
		end
		if keep and keep[Browser.KeyOf(r.c.inst)] then keepIt = true end
		if keepIt then out[#out + 1] = r end
	end
	return out
end

-- A row's kinds as a number (bit i-1 = KINDS[i]; arithmetic, no `bit`).
local function maskOf(kinds)
	local m = 0
	for i, k in ipairs(KINDS) do if kinds[k] then m = m + 2 ^ (i - 1) end end
	return m
end

-- rows -> { all = n, quest = n, dungeon = n, crafted = n, vendor = n, world = n, raid = n, masks = { [mask] = n } }
local function counts(rows)
	local out = { all = #rows, masks = {} }
	for _, k in ipairs(KINDS) do out[k] = 0 end
	for _, r in ipairs(rows) do
		for _, k in ipairs(KINDS) do
			if r.c.kinds[k] then out[k] = out[k] + 1 end
		end
		local mk = maskOf(r.c.kinds)
		out.masks[mk] = (out.masks[mk] or 0) + 1
	end
	return out
end

-- -> { now = { [slotKey] = rows (trimmed) }, counts = { [slotKey] = counts before the trim },
-- coming = { [slotKey] = rows with `at` (trimmed) }, level }. env.keep (optional): { [KeyOf] = true }
-- items kept through both trims (picks, wishlist).
function Browser.Build(env, yield)
	local keep = env.keep
	local cands0, band0 = Browser.Collect(env, env.level, 0, env.level, env.level, yield)
	local now, low = Browser.Gains(cands0, band0)
	local setPool, setSeen = {}, {}
	for _, def in ipairs(Browser.SLOTS) do setPool[def.key], setSeen[def.key] = {}, {} end
	local function addSetCands(cands, atLvl)
		if not (ns.Score and ns.Score.SetOf) then return end
		for _, def in ipairs(Browser.SLOTS) do
			local sp, ss = setPool[def.key], setSeen[def.key]
			for _, c in ipairs(cands[def.key] or {}) do
				if ns.Score.SetOf(c.inst) then
					local k = Browser.KeyOf(c.inst)
					local prev = ss[k]
					if not prev then
						local row = { c = c, gain = 0, base = 0, at = atLvl, slot = def }
						sp[#sp + 1] = row
						ss[k] = row
					elseif c.score > prev.c.score + 1e-9 then
						prev.c, prev.at = c, atLvl
					end
				end
			end
		end
	end
	addSetCands(cands0, nil)
	local n = {}
	for key, rows in pairs(now) do
		n[key] = counts(rows)
		now[key] = Browser.Trim(rows, Browser.KEEP, keep)
	end
	local under2h = { mainhand = low.mainhand, offhand = low.offhand }
	local coming = {}
	for _, def in ipairs(Browser.SLOTS) do coming[def.key] = {} end
	local lim = env.level + (env.ahead or Browser.AHEAD)
	local last = math.min(60, lim)
	-- Under a worn two-hander a level L one-hander pairs with the best off hand available by L (and the
	-- reverse), from any level up to L (the website's rule). The weapons are collected once per band, up
	-- to its last coming level, and filtered by required level for each L.
	local pools = {}
	local function pairAt(L, band)
		local pool = pools[band.w]
		if not pool then
			local top = L
			for L2 = L + 1, last do
				if env.at(L2).w == band.w then top = L2 end
			end
			pool = Browser.Collect(env, L, 0, top, lim, yield, { mainhand = true, offhand = true })
			pools[band.w] = pool
		end
		local out = {}
		for _, key in ipairs({ "mainhand", "offhand" }) do
			local list = {}
			for _, c in ipairs(pool[key]) do
				if c.rl <= L then list[#list + 1] = c end
			end
			out[key] = list
		end
		return out
	end
	for L = env.level + 1, last do
		local cands, band = Browser.Collect(env, L, L, L, lim, yield)
		addSetCands(cands, L)
		local mh, pair = band.worn[16], nil
		if mh and mh.inst and mh.inst.inv == 17 then pair = pairAt(L, band) end
		local gains, lowL = Browser.Gains(cands, band, pair)
		for key, rows in pairs(gains) do
			local list = coming[key]
			for _, r in ipairs(rows) do
				r.at = L
				list[#list + 1] = r
			end
		end
		for key, rows in pairs(lowL) do
			for _, r in ipairs(rows) do
				r.at = L
				under2h[key][#under2h[key] + 1] = r
			end
		end
	end
	for key, list in pairs(coming) do
		table.sort(list, byGain)
		coming[key] = Browser.Trim(list, Browser.KEEP, keep)
	end
	for key, list in pairs(under2h) do
		table.sort(list, byGain)
		under2h[key] = Browser.Trim(list, Browser.KEEP, keep)
	end
	local worn0 = band0 and band0.worn or nil
	local wsc0 = band0 and band0.wornSetCounts
		or (worn0 and ns.Score and ns.Score.WornSetCounts and ns.Score.WornSetCounts(worn0))
		or nil
	return {
		now = now, counts = n, coming = coming, under2h = under2h, level = env.level,
		w = band0 and band0.w or nil, worn = worn0, wornSetCounts = wsc0, setPool = setPool,
	}
end

-- { [slotKey] = rows } -> one list, biggest gain first (the old flat "coming up").
function Browser.Flat(bySlot)
	local out = {}
	for _, def in ipairs(Browser.SLOTS) do
		for _, r in ipairs(bySlot[def.key] or {}) do out[#out + 1] = r end
	end
	table.sort(out, byGain)
	return out
end

-- Whether a row passes a kinds filter ({ [kind] = true }; nil = every kind): any of its kinds on.
function Browser.Pass(r, filters)
	if not filters then return true end
	for k in pairs(r.c.kinds) do
		if filters[k] then return true end
	end
	return false
end

-- A slot's upgrade rows for the window: now, plus coming rows up to level + ahead (each scored with
-- its own band, Build's rule), passing the filter; biggest gain first. A new list (the model's lists
-- are not changed).
-- Weapons are one set: under a worn two-hander (rows flagged vs2h) each one-hander is paired again
-- with the best off hand that passes the same filters and look ahead, and each off hand with the best
-- one-hander (opts.partner: the player's pick for the other hand, "id:bonus", is the partner when it
-- passes); a pair that does not beat the two-hander is not an upgrade (kept with opts.all, negative).
local function passing(model, key, ahead, filters)
	local out = {}
	local top = (model.level or 0) + (ahead or 0)
	local function add(list)
		for _, r in ipairs(list or {}) do
			if (not r.at or r.at <= top) and Browser.Pass(r, filters) then out[#out + 1] = r end
		end
	end
	add((model.now or {})[key])
	add((model.coming or {})[key])
	add((model.under2h or {})[key])
	return out
end

-- the partner for the other hand's rows: the pick when it passes, else the best by its own score
local function partnerOf(pool, pick)
	local best
	for _, r in ipairs(pool) do
		if pick and Browser.KeyOf(r.c.inst) == pick then return r end
		if not best or r.c.score > best.c.score or (r.c.score == best.c.score and r.c.id < best.c.id) then best = r end
	end
	return best
end

function Browser.SlotRows(model, key, ahead, filters, opts)
	opts = opts or {}
	local out = {}
	local rows = passing(model, key, ahead, filters)
	local weapon = key == "mainhand" or key == "offhand"
	local partner
	if weapon then
		local pool = {}
		for _, r in ipairs(passing(model, key == "mainhand" and "offhand" or "mainhand", ahead, filters)) do
			if r.c.inst.inv ~= 17 then pool[#pool + 1] = r end
		end
		partner = partnerOf(pool, opts.partner)
	end
	local w = opts.w or model.w
	local worn = opts.worn or model.worn
	local wornCounts = opts.wornSetCounts or model.wornSetCounts
		or (w and worn and ns.Score and ns.Score.WornSetCounts and ns.Score.WornSetCounts(worn))
		or nil
	for _, r in ipairs(rows) do
		if weapon and r.vs2h then
			local p = partner
			local note
			if key == "mainhand" then
				note = p and ("with " .. (p.c.inst.name or "?") .. " in the off hand") or "leaves the off hand empty"
			else
				note = p and ("with " .. (p.c.inst.name or "?") .. " in the main hand") or "needs a one-hander"
			end
			local sd, sparts = 0, nil
			if w and wornCounts and ns.Score and ns.Score.SetBonusDelta then
				local added = p and { r.c.inst, p.c.inst } or { r.c.inst }
				local mh = worn and worn[16] and worn[16].inst
				local rep = mh and { mh } or {}
				sd, sparts = ns.Score.SetBonusDelta(added, rep, wornCounts, w)
			end
			r = {
				c = r.c, gain = r.c.score + (p and p.c.score or 0) - (r.base or 0) + sd, base = r.base, at = r.at,
				slot = r.slot, vs2h = true, note = note, pairWith = p,
				setDelta = sd ~= 0 and sd or nil, setParts = (sparts and #sparts > 0) and sparts or nil,
			}
		end
		if opts.all or r.gain > 1e-6 then out[#out + 1] = r end
	end
	table.sort(out, byGain)
	return out
end

-- The worn entry ({ inst, score } | nil) an upgrade of this slot replaces: rings and trinkets the
-- weaker of the two (an empty one first: it is "replaced" by nothing), else the slot's own.
function Browser.WornFor(def, worn)
	if def.key == "finger" or def.key == "trinket" then
		local a, b = worn[def.slot], worn[def.slot + 1]
		if not a or not b then return nil end
		return (b.score < a.score) and b or a
	end
	return worn[def.slot]
end

-- Gear score: the sum of the worn items' scores (plus active set bonuses when `w` is given).
function Browser.GearScore(worn, w)
	local s = 0
	for _, e in pairs(worn) do s = s + (e.score or 0) end
	if w and ns.Score and ns.Score.WornSetCounts and ns.Score.ActiveSetBonuses then
		s = s + (ns.Score.ActiveSetBonuses(ns.Score.WornSetCounts(worn), w))
	end
	return s
end

-- How many upgrades a slot has under a source filter (before the model's trim).
function Browser.Count(model, key, filter)
	key = Browser.PAIR_BASE and Browser.PAIR_BASE[key] or key
	local c = model.counts and model.counts[key]
	return c and c[filter] or 0
end

-- How many of a slot's upgrades now pass a kinds filter (nil = every kind), before the model's trim.
function Browser.CountPassing(model, key, filters)
	key = Browser.PAIR_BASE and Browser.PAIR_BASE[key] or key
	local c = model.counts and model.counts[key]
	if not c then return 0 end
	if not filters then return c.all end
	local n = 0
	for mk, cnt in pairs(c.masks or {}) do
		for i, k in ipairs(KINDS) do
			if filters[k] and math.floor(mk / 2 ^ (i - 1)) % 2 == 1 then
				n = n + cnt
				break
			end
		end
	end
	return n
end

-- Every upgrade of one slot now (the drill-down's "Show all"): that slot scored again, untrimmed (the
-- weapons together: a two-hander is weighed against the pair).
function Browser.SlotAll(env, key, yield)
	key = Browser.PAIR_BASE and Browser.PAIR_BASE[key] or key
	local only = { [key] = true }
	if key == "mainhand" or key == "offhand" then only.mainhand, only.offhand = true, true end
	local cands, band = Browser.Collect(env, env.level, 0, env.level, env.level, yield, only)
	return Browser.Gains(cands, band)[key] or {}
end

-- rows passing a source filter ("all", "quest", "dungeon", "crafted")
function Browser.Rows(rows, filter)
	local out = {}
	for _, r in ipairs(rows) do
		if filter == "all" or r.c.kinds[filter] then out[#out + 1] = r end
	end
	return out
end

-- Best per slot right now: the top upgrade of every slot, biggest gain first.
function Browser.Best(now, filter)
	local out = {}
	for _, def in ipairs(Browser.SLOTS) do
		local r = Browser.Rows(now[def.key] or {}, filter)[1]
		if r then out[#out + 1] = r end
	end
	table.sort(out, byGain)
	return out
end

-- Build over several frames (no stutter opening the window); done(model) at the end. Each frame
-- resumes the build until FRAME_MS milliseconds are spent (debugprofilestop), then waits for the next
-- frame (one step per frame without the clock). -> a handle; handle:Cancel() stops the build.
-- work(env, yield) (optional) replaces Build (SlotAll for "Show all"). An error ending the build is
-- reported to the client's handler and passed to onError(err) (optional); done is not called.
Browser.FRAME_MS = 8
function Browser.Start(env, done, work, onError)
	local co = coroutine.create(function() return (work or Browser.Build)(env, coroutine.yield) end)
	local clock = type(debugprofilestop) == "function" and debugprofilestop or nil
	local handle = { Cancel = function(self) self.cancelled = true end }
	local function step()
		if handle.cancelled then return end
		local t0 = clock and clock()
		while true do
			local ok, res = coroutine.resume(co)
			if not ok then
				if onError then onError(res) end -- first: the window's state does not hang on the handler
				return geterrorhandler()(res)
			end
			if coroutine.status(co) == "dead" then return done(res) end
			if not clock or clock() - t0 >= Browser.FRAME_MS then break end
		end
		C_Timer.After(0, step)
	end
	step()
	return handle
end
