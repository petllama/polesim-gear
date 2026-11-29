-- Weapon swap (Options ownedBase): the weapons are compared with the best weapon set the character owns,
-- worn or in the bags (Equip.OwnedBase), and every comparison follows it (Equip.Compare's owned/vsOwned).
local T = require("t")
local FILES = { "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua", "Score.lua", "Equip.lua" }
local W = { int = 1 }
-- a weapon whose score is its Intellect (w = { int = 1 }); sc: Data proficiency subclass
local n = 0
local function inst(name, inv, int, sc, extra)
	n = n + 1
	local i = { id = 70000 + n, name = name, inv = inv, c = inv == 14 and 4 or (inv == 23 and 4 or 2), sc = sc,
		cm = 0, rl = 0, stats = { int = int }, armor = 0, dps = 0, link = "item:" .. (70000 + n) }
	if inv == 23 then i.sc = 0 end
	for k, v in pairs(extra or {}) do i[k] = v end
	return i
end
local function worn(...)
	local out = {}
	for _, e in ipairs({ ... }) do out[e[1]] = { inst = e[2], score = e[2].stats.int } end
	return out
end
-- casters ("any"): two-handers, one-handers and main hands; off hands held or shields
local ANY = { mhInvs = { 13, 17, 21 }, ohInvs = { 14, 23 } }
local function opts(cls, level, style)
	local o = { w = W, cls = cls, level = level or 30, mhInvs = (style or ANY).mhInvs, ohInvs = (style or ANY).ohInvs }
	return o
end
return {
	-- The Discord report: a Feral druid wears a healing staff out of form (Staff of Lore) with the mace
	-- he fights with in the bags: the base is the mace (a two-hander), the off hand stays empty.
	druid_staff_worn_mace_in_bags = function()
		local E = T.addon(FILES).Equip
		local staff = inst("Staff of Lore", 17, 20, 10)
		local mace = inst("Mace", 17, 35, 5)
		local w = worn({ 16, staff })
		local b = E.OwnedBase(w, { mace }, opts("druid"))
		T.ok(b ~= w, "a new table: the worn one is kept for the gear score")
		T.eq(b[16].inst, mace); T.eq(b[16].bag, true); T.near(b[16].score, 35); T.eq(b[17], nil)
		T.eq(w[16].inst, staff, "worn untouched")
		T.eq(E.OwnedText(b), "Mace (in bags)")
		-- the mace weaker than the staff: the worn staff stays the base (the same table)
		T.eq(E.OwnedBase(w, { inst("Weak Mace", 17, 15, 5) }, opts("druid")), w)
		-- nothing in the bags
		T.eq(E.OwnedBase(w, {}, opts("druid")), w); T.eq(E.OwnedText(w), nil)
	end,
	-- Sets: a one-hander + off hand in the bags beat a worn two-hander when their sum does; a better
	-- two-hander beats the pair; the worn one-hander is kept when only an off hand in the bags is better.
	sets_two_hander_vs_pair = function()
		local E = T.addon(FILES).Equip
		local staff = inst("Staff", 17, 10, 10)
		local wand1h = inst("Blade", 13, 8, 7) -- a mage's one-hand sword
		local orb = inst("Orb", 23, 5)
		local b = E.OwnedBase(worn({ 16, staff }), { wand1h, orb }, opts("mage"))
		T.eq(b[16].inst, wand1h); T.eq(b[17].inst, orb); T.eq(E.OwnedText(b), "Blade (in bags) + Orb (in bags)")
		local big = inst("Big Staff", 17, 14, 10)
		b = E.OwnedBase(worn({ 16, staff }), { wand1h, orb, big }, opts("mage"))
		T.eq(b[16].inst, big); T.eq(b[17], nil, "a two-hander leaves the off hand empty")
		-- worn one-hander + off hand: a better off hand in the bags swaps only the off hand
		local sword, book = inst("Sword", 13, 9, 7), inst("Book", 23, 2)
		local w = worn({ 16, sword }, { 17, book })
		b = E.OwnedBase(w, { orb }, opts("mage"))
		T.eq(b[16], w[16], "the worn one-hander, the same entry"); T.eq(b[17].inst, orb); T.eq(b[17].bag, true)
		T.eq(E.OwnedText(b), "Sword + Orb (in bags)")
		-- a lone one-hander (no off hand anywhere) only beats a weaker two-hander
		b = E.OwnedBase(worn({ 16, staff }), { inst("Knife", 13, 11, 15) }, opts("mage"))
		T.near(b[16].score, 11); T.eq(b[17], nil)
		-- ties keep what is worn
		T.eq(E.OwnedBase(worn({ 16, staff }), { inst("Twin", 17, 10, 10) }, opts("mage"))[16].inst, staff)
	end,
	-- Only what the character can use now counts: class proficiency, required level, class mask, the
	-- band's weapon style (a "2h" druid band ignores one-handers and off hands), the spec's rules.
	unusable_ignored = function()
		local ns = T.addon(FILES)
		local E = ns.Equip
		local staff = inst("Staff", 17, 10, 10)
		local w = worn({ 16, staff })
		T.eq(E.OwnedBase(w, { inst("Greatsword", 17, 50, 8) }, opts("priest")), w, "priests: no two-hand swords")
		T.eq(E.OwnedBase(w, { inst("Later Staff", 17, 50, 10, { rl = 31 }) }, opts("priest", 30)), w, "required level 31 at 30")
		T.eq(E.OwnedBase(w, { inst("Mage Staff", 17, 50, 10, { cm = 128 }) }, opts("priest")), w, "a mage-only item")
		local twoH = { mhInvs = { 17 }, ohInvs = {} }
		T.eq(E.OwnedBase(w, { inst("Club", 13, 30, 4), inst("Shield", 14, 30, 6) }, opts("druid", 30, twoH)), w,
			"a 2h band: no one-handers or off hands")
		-- an assassination rogue's main hand must be a dagger (Data rules)
		local rules = ns.DATA.specs.rogue.assassination.rules
		local dagger = inst("Dagger", 13, 10, 15)
		local o = opts("rogue", 30, { mhInvs = { 13, 21 }, ohInvs = { 13, 22 } })
		o.rules = rules
		local b = E.OwnedBase(worn({ 16, dagger }), { inst("Sword", 13, 40, 7) }, o)
		T.eq(b[16].inst, dagger, "a sword never goes in the main hand")
		T.eq(b[17].inst.name, "Sword", "but may go in the off hand")
	end,
	-- Dual wield: one physical one-hander never fills both hands; two copies may (not a unique one).
	dual_wield_copies = function()
		local E = T.addon(FILES).Equip
		local o = opts("rogue", 30, { mhInvs = { 13, 21 }, ohInvs = { 13, 22 } })
		local claw = inst("Claw", 13, 20, 13)
		local b = E.OwnedBase({}, { claw }, o)
		T.eq(b[16].inst, claw); T.eq(b[17], nil, "the same claw is not in both hands")
		local copy = {}
		for k, v in pairs(claw) do copy[k] = v end
		b = E.OwnedBase({}, { claw, copy }, o)
		T.eq(b[16].inst, claw); T.eq(b[17].inst, copy, "a second copy")
		claw.unique, copy.unique = true, true
		b = E.OwnedBase({}, { claw, copy }, o)
		T.eq(b[17], nil, "unique: one only")
	end,
	-- Equip.Compare against the owned base: the base item from the bags is "equipped" (owned: no upgrade
	-- over itself), other weapons are marked vsOwned (the tooltip says what they are compared with);
	-- the worn staff compares as a loss against the mace.
	compare_with_owned = function()
		local E = T.addon(FILES).Equip
		local staff = inst("Staff of Lore", 17, 20, 10)
		local mace = inst("Mace", 17, 35, 5)
		local b = E.OwnedBase(worn({ 16, staff }), { mace }, opts("druid"))
		local c = E.Compare(mace, W, "druid", b, false, nil)
		T.eq(c.equipped, true); T.eq(c.owned, true); T.eq(c.gain, 0)
		c = E.Compare(staff, W, "druid", b, false, nil)
		T.eq(c.equipped, nil); T.near(c.gain, -15); T.eq(c.vsOwned, true)
		c = E.Compare(inst("Taran Icebreaker", 17, 74, 5), W, "druid", b, false, nil)
		T.near(c.gain, 39); T.near(c.base, 35); T.eq(c.vsOwned, true)
		-- the worn base (option off, or nothing better owned): neither flag
		c = E.Compare(mace, W, "druid", worn({ 16, staff }), false, nil)
		T.near(c.gain, 15); T.eq(c.owned, nil); T.eq(c.vsOwned, nil)
		-- armour is not touched
		T.eq(E.Compare(inst("Hat", 1, 3, 1, { c = 4 }), W, "druid", b, false, nil).vsOwned, nil)
	end,
}
