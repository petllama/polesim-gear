-- Dual spec: the other spec is compared with the best items the character owns for it, worn or in the
-- bags, in every slot (Equip.BestOwned): rings/trinkets the best two, weapons by Equip.OwnedBase's sets.
local T = require("t")
local FILES = { "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua", "Score.lua", "Equip.lua" }
local W = { int = 1 }
local n = 0
-- an item whose score is its Intellect; inv: client inventory type; c 4 = armor (sc 1 cloth, 0 misc), 2 = weapon
local function inst(name, inv, int, extra)
	n = n + 1
	local weapon = inv == 13 or inv == 17 or inv == 21
	local i = { id = 71000 + n, name = name, inv = inv, c = weapon and 2 or 4, sc = weapon and 10 or ((inv == 11 or inv == 12 or inv == 2 or inv == 23) and 0 or 1),
		cm = 0, rl = 0, stats = { int = int }, armor = 0, dps = 0, link = "item:" .. (71000 + n) }
	for k, v in pairs(extra or {}) do i[k] = v end
	return i
end
local function worn(...)
	local out = {}
	for _, e in ipairs({ ... }) do out[e[1]] = { inst = e[2], score = e[2].stats.int } end
	return out
end
local function opts(level)
	return { w = W, cls = "priest", level = level or 30, mhInvs = { 13, 17, 21 }, ohInvs = { 14, 23 } }
end

return {
	-- Armor: a better piece in the bags replaces the worn one for the comparison (bag = true); a weaker one
	-- does not; empty slots get the bag item; the worn table itself is never changed.
	armor_from_bags = function()
		local E = T.addon(FILES).Equip
		local hood, robe = inst("Hood", 1, 5), inst("Robe", 5, 10)
		local w = worn({ 1, hood }, { 5, robe })
		local bagHood, weakRobe, boots = inst("Healer Hood", 1, 9), inst("Weak Robe", 20, 4), inst("Boots", 8, 3)
		local b = E.BestOwned(w, { bagHood, weakRobe, boots }, opts())
		T.ok(b ~= w, "a new table")
		T.eq(b[1].inst, bagHood); T.eq(b[1].bag, true); T.near(b[1].score, 9)
		T.eq(b[5], w[5], "the worn robe stays (the same entry)")
		T.eq(b[8].inst, boots); T.eq(b[8].bag, true)
		T.eq(w[1].inst, hood, "worn untouched"); T.eq(w[8], nil)
	end,
	-- A cloak (inv 16) goes to slot 15, a robe (inv 20) to the chest (5).
	slot_mapping = function()
		local E = T.addon(FILES).Equip
		local b = E.BestOwned({}, { inst("Cape", 16, 2), inst("Long Robe", 20, 6) }, opts())
		T.eq(b[15].inst.name, "Cape"); T.eq(b[5].inst.name, "Long Robe")
	end,
	-- Rings and trinkets: the best two of worn + bags, never one physical item twice, never two copies of
	-- a unique item.
	rings_best_two = function()
		local E = T.addon(FILES).Equip
		local r1, r2 = inst("Ring A", 11, 3), inst("Ring B", 11, 6)
		local w = worn({ 11, r1 }, { 12, r2 })
		local r3, r4 = inst("Ring C", 11, 8), inst("Ring D", 11, 1)
		local b = E.BestOwned(w, { r3, r4 }, opts())
		T.eq(b[11].inst, r3, "best first"); T.eq(b[12].inst, r2, "then the better worn one")
		T.eq(b[11].bag, true); T.eq(b[12].bag, nil)
		-- two copies of a unique trinket: only one counts
		local u1 = inst("Idol", 12, 9, { unique = true })
		local u2 = inst("Idol", 12, 9, { unique = true, id = u1.id })
		local t1 = inst("Charm", 12, 2)
		b = E.BestOwned(worn({ 13, t1 }), { u1, u2 }, opts())
		T.eq(b[13].inst.name, "Idol"); T.eq(b[14].inst, t1)
	end,
	-- Only items the character can use now: class, required level.
	unusable_ignored = function()
		local E = T.addon(FILES).Equip
		local hood = inst("Hood", 1, 5)
		local w = worn({ 1, hood })
		local b = E.BestOwned(w, { inst("Plate Helm", 1, 50, { sc = 4 }), inst("Later Hood", 1, 50, { rl = 31 }),
			inst("Mage Hood", 1, 50, { cm = 128 }) }, opts(30))
		T.eq(b[1].inst, hood)
	end,
	-- Weapons follow the weapon-set rule (Equip.OwnedBase): a staff in the bags beats a worn wand-less
	-- one-hander + off hand when it scores more than the pair.
	weapons_by_sets = function()
		local E = T.addon(FILES).Equip
		local mace, book = inst("Mace", 13, 4), inst("Book", 23, 2)
		local staff = inst("Healing Staff", 17, 12)
		local b = E.BestOwned(worn({ 16, mace }, { 17, book }), { staff }, opts())
		T.eq(b[16].inst, staff); T.eq(b[16].bag, true); T.eq(b[17], nil)
	end,
	-- Nothing owned: the worn table itself.
	nothing_owned = function()
		local E = T.addon(FILES).Equip
		local w = worn({ 1, inst("Hood", 1, 5) })
		T.eq(E.BestOwned(w, {}, opts()), w)
		T.eq(E.BestOwned(w, nil, opts()), w)
	end,
}
