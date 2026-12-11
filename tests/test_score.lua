local T = require("t")
local FILES = { "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua", "Score.lua" }
local W = { hit = 2.0, spellHit = 3.0, int = 0.5, dps = 4.0, rdps = 6.0, armor = 0.1 }
local function inst(stats) return { stats = stats, armor = 50, dps = 10.0, weapon = true, inv = 13 } end
return {
	forever_hit_and_roles = function()
		local S = T.addon(FILES).Score
		local i = inst({ hit = 1, int = 10 })
		local gear = 1 * (2 + 3) + 10 * 0.5 + 50 * 0.1
		T.near(S.Score(i, W, "rogue", "gear"), gear)
		T.near(S.Score(i, W, "rogue", "mh"), gear + 40)
		T.near(S.Score(i, W, "rogue", "oh"), gear + 20)
		T.near(S.Score(i, W, "rogue", "ranged"), gear + 60)
		T.near(S.Score(inst({ mhit = 1 }), W, "rogue", "gear"), 2 + 5)
	end,
	off_hand_dps_only_for_one_handers = function()
		local S = T.addon(FILES).Score
		local i = inst({})
		i.inv = 17
		T.near(S.Score(i, W, "rogue", "oh"), 5)
	end,
	spell_damage_and_feral = function()
		local S = T.addon(FILES).Score
		local w = { sp = 1, ap = 0.5, rap = 0.25 }
		T.near(S.StatScore({ spDmg = 4 }, w, "priest"), 4)
		T.near(S.StatScore({ ap = 4 }, w, "priest"), 3)
		T.near(S.StatScore({ apFeral = 10 }, w, "priest"), 0)
		T.near(S.StatScore({ apFeral = 10 }, w, "druid"), 5)
	end,
	paladin_spell_damage_vs_healing = function()
		-- armory.split_spell_power: paladin weights carry spDmg (= spHoly) and heal (= sp - spHoly)
		local ns = T.addon(FILES)
		local S = ns.Score
		local w = { sp = 1.8, spHoly = 1.2, spDmg = 1.2, heal = 0.6, str = 1 }
		T.near(S.StatScore({ spDmg = 10, str = 5 }, w, "paladin"), 10 * 1.2 + 5)
		T.near(S.StatScore({ spDmg = 15, heal = 45 }, w, "paladin"), 15 * 1.2 + 45 * 0.6)
		T.near(S.StatScore({ sp = 10 }, w, "paladin"), 18)
		local p = S.Parts({ stats = { spDmg = 15, heal = 45 }, armor = 0 }, w, "paladin", "gear")
		T.eq(p[1][1], "heal"); T.eq(p[1][3], "heal"); T.near(p[1][5], 27)
		T.eq(p[2][1], "spDmg"); T.eq(p[2][3], "spDmg"); T.near(p[2][5], 18)
		-- without a spDmg weight (other classes) spell damage alone takes the generic weight
		T.near(S.StatScore({ spDmg = 10 }, { sp = 1.8, spHoly = 1.2 }, "priest"), 18)
		-- the shipped paladin bands carry the split (gen_addon_data -> armory.band_weights)
		for _, spec in ipairs({ "retribution", "holy", "protection" }) do
			local sd = ns.DATA.specs.paladin[spec]
			if sd then
				for _, b in ipairs(sd.bands) do
					T.near(b.w.spDmg, b.w.spHoly, 1e-9, spec .. b.upTo)
					T.near(b.w.heal or 0, math.max(0, b.w.sp - b.w.spHoly), 1e-3, spec .. b.upTo)
				end
			end
		end
		for _, b in ipairs(ns.DATA.specs.priest.shadow.bands) do T.eq(b.w.spDmg, nil) end
	end,
	parts_sum_to_score = function()
		local S = T.addon(FILES).Score
		local i = inst({ hit = 1, int = 10 })
		for _, role in ipairs({ "gear", "mh", "oh", "ranged" }) do
			local sum = 0
			for _, p in ipairs(S.Parts(i, W, "rogue", role)) do sum = sum + p[5] end
			T.near(sum, S.Score(i, W, "rogue", role), 1e-3, role)
		end
		local p = S.Parts(i, W, "rogue", "gear")
		T.eq(p[1][1], "hit"); T.eq(p[1][3], "hit"); T.eq(p[2][3], "spellHit"); T.near(p[2][5], 3)
		T.eq(p[#p][1], "armor")
	end,
	parts_off_hand_half = function()
		local p = T.addon(FILES).Score.Parts(inst({}), W, "rogue", "oh")
		T.eq(p[#p][1], "dps"); T.near(p[#p][4], 2)
	end,
	suffix_stats = function()
		local ns = T.addon(FILES)
		local name, st = ns.Score.SuffixStats(ns.Items.Get(6540), 12720)
		T.eq(name, "of the Owl"); T.eq(st.int, 3); T.eq(st.spi, 3)
		local inst = ns.Score.Instance(ns.Items.Get(6540), 12720)
		T.eq(inst.name, "Willow Pants of the Owl"); T.eq(inst.armor, 28); T.eq(inst.bonus, 12720)
		T.eq(ns.Score.SuffixStats(ns.Items.Get(11288), 12720), nil, "not this item's suffix")
	end,
	best_suffix = function()
		local ns = T.addon(FILES)
		local w = ns.DATA.specs.priest.shadow.bands[1].w
		local it = ns.Items.Get(6540)
		local best, s = ns.Score.BestSuffix(it, w, "priest", "gear")
		T.ok(best.name:find("^Willow Pants of"))
		for _, bl in ipairs(it.sfx) do
			T.ok(ns.Score.Score(ns.Score.Instance(it, bl), w, "priest", "gear") <= s + 1e-9)
		end
		local plain, ps = ns.Score.BestSuffix(ns.Items.Get(11288), w, "priest", "ranged")
		T.eq(plain.bonus, nil); T.ok(ps > 0)
	end,
	-- keep == false (the browser: each item once per build): the same answer, nothing kept.
	best_suffix_not_kept = function()
		local ns = T.addon(FILES)
		local w = ns.DATA.specs.priest.shadow.bands[1].w
		local it = ns.Items.Get(6540)
		local a, sa = ns.Score.BestSuffix(it, w, "priest", "gear", false)
		local b, sb = ns.Score.BestSuffix(it, w, "priest", "gear", false)
		T.ok(a ~= b, "not kept"); T.eq(a.name, b.name); T.near(sa, sb)
		local c, sc = ns.Score.BestSuffix(it, w, "priest", "gear")
		T.ok(c ~= a); T.eq(c.name, a.name); T.near(sc, sa)
		T.eq(ns.Score.BestSuffix(it, w, "priest", "gear", false), c, "a kept answer is still used")
	end,
	-- 0.7.10: caster random suffixes (of Healing/Magic/the Sorcerer/...: ItemBonus Type 54) cut a weapon's
	-- damage to its caster share (one-hand 2/3, two-hand 29/39 of its table), as in game and on the website
	caster_suffix_weapon_damage = function()
		local ns = T.addon(FILES)
		local S, I = ns.Score, ns.Items
		local knife = I.Get(2140) -- Carving Knife: 6-13 @1.6 bare, 4-8 "of Healing"
		local heal = S.Instance(knife, 12920)
		T.eq(heal.name, "Carving Knife of Healing")
		T.eq(heal.dps, 3.75)
		T.eq(ns.DATA.suffixes[12920].cd, 1)
		T.eq(ns.DATA.suffixes[12718].cd, nil)
		T.eq(S.Instance(knife).dps, 5.94)
		T.eq(S.Instance(knife, 12718).dps, 5.94, "a non-caster suffix keeps the damage")
		local w = { int = 0.5, spDmg = 1, heal = 0.5, sta = 0.3, dps = 4 }
		T.near(S.Score(heal, w, "priest", "mh"), S.StatScore(heal.stats, w, "priest") + 3.75 * 4)
		local eagle = S.Instance(knife, 12718)
		T.near(S.Score(eagle, w, "priest", "mh"), S.StatScore(eagle.stats, w, "priest") + 5.94 * 4)
		local dpsPart
		for _, p in ipairs(S.Parts(heal, w, "priest", "mh")) do if p[1] == "dps" then dpsPart = p end end
		T.near(dpsPart[2], 3.75)
		-- a two-hander: 29/39 (Ballast Maul 67-101 @3.4 bare, 50-75 "of the Sorcerer")
		local maul = I.Get(1990)
		local bare, sorc = S.Instance(maul).dps, S.Instance(maul, 12905).dps
		T.eq(bare, 24.71)
		T.eq(sorc, 18.38)
		T.ok(math.abs(sorc / bare - 29 / 39) < 0.005, sorc / bare)
		T.eq(S.Instance(maul, 12718).dps, 24.71)
	end,
	nil_item = function()
		T.eq(T.addon(FILES).Score.Score(nil, W, "priest", "gear"), 0)
		T.eq(T.addon(FILES).Score.BestSuffix(nil, W, "priest", "gear"), nil)
	end,
	-- Sim-derived trinket effects (Heart of Wyrmthalak, Mindtap Talisman) score per spec/mode
	-- via w._effectKey, appear in Score.Parts, and unmodeled combat-effect items flag UnscoredEffect.
	trinket_effects_and_unscored = function()
		local ns = T.addon({ "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua", "Bands.lua", "Score.lua" })
		local S, B, I = ns.Score, ns.Bands, ns.Items
		local heart = S.Instance(I.Get(22321)) -- Heart of Wyrmthalak
		for _, sp in ipairs({ "beastmastery", "marksmanship", "survival" }) do
			local band = B.For("hunter", sp, 60)
			local sc = S.Score(heart, band.w, "hunter", "gear")
			T.ok(sc >= 20, sp .. " Heart of Wyrmthalak score = " .. tostring(sc))
			local parts = S.Parts(heart, band.w, "hunter", "gear")
			T.eq(#parts, 1); T.eq(parts[1][1], "effect")
			T.ok(parts[1][3]:find("Flame Lash", 1, true), parts[1][3])
			T.near(parts[1][5], sc, 1e-3)
			T.eq(S.UnscoredEffect(heart, band.w), false)
		end
		-- Dungeon Healing mode does NOT give Heart of Wyrmthalak DPS proc credit, but DOES score Mindtap Talisman
		local healBand = B.For("priest", "shadow", 60, "dungeon_heal")
		T.eq(S.Score(heart, healBand.w, "priest", "gear"), 0, "DPS proc trinket gets 0 in dungeon_heal")
		local mindtap = S.Instance(I.Get(18371)) -- Mindtap Talisman (Phase 1 Dire Maul West)
		T.ok(S.EffectBonus(mindtap, healBand.w) >= 25, "Mindtap Talisman effect scored in dungeon_heal")
		T.ok(S.Score(mindtap, healBand.w, "priest", "gear") >= 25, "Mindtap Talisman total score in dungeon_heal")
		T.eq(S.UnscoredEffect(mindtap, healBand.w), false, "Mindtap Talisman not flagged unscored")
		-- Devilsaur Eye (19991) has an unmodeled on-use effect in Forever: flagged by UnscoredEffect
		local eye = S.Instance(I.Get(19991))
		local bmBand = B.For("hunter", "beastmastery", 60)
		T.eq(S.UnscoredEffect(eye, bmBand.w), true, "Devilsaur Eye flagged as unscored effect")
	end,
}
