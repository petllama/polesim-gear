local T = require("t")
local FILES = { "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua", "Score.lua",
	"Equip.lua", "Sources.lua", "Browser.lua", "Plan.lua" }
local function load(char)
	local ns = T.addon(FILES)
	_G.PoleSimGearDB, _G.PoleSimGearCharDB = {}, char or {}
	ns._frame.scripts.OnEvent(ns._frame, "ADDON_LOADED", "PoleSimGear")
	return ns
end
return {
	storage = function()
		local char = {}
		local ns = load(char)
		local P = ns.Plan
		T.eq(P.Get("shadow", "head"), nil)
		P.Set("shadow", "head", { id = 10, bonus = 3 })
		T.eq(char.plan.shadow.head, "10:3"); T.eq(P.Get("shadow", "head"), "10:3")
		T.eq(P.Get("holy", "head"), nil, "per spec")
		local id, bonus = P.Parse("10:3"); T.eq(id, 10); T.eq(bonus, 3)
		id, bonus = P.Parse("10:0"); T.eq(id, 10); T.eq(bonus, nil)
		T.eq(P.Parse("junk"), nil)
		P.Clear("shadow", "head")
		T.eq(P.Get("shadow", "head"), nil)
		local fired = 0
		ns.On("PLAN_CHANGED", function() fired = fired + 1 end)
		P.Set("shadow", "neck", { id = 2 }); P.Clear("shadow", "neck")
		T.eq(fired, 2)
		P.Clear("shadow", "neck"); P.Clear("holy", "head")
		T.eq(fired, 2, "nothing to clear: no PLAN_CHANGED")
	end,
	bad_saved_value = function()
		local ns = load({ plan = { shadow = "x" } })
		T.eq(ns.Plan.Get("shadow", "head"), nil)
		ns.Plan.Set("shadow", "head", { id = 1 })
		T.eq(ns.Plan.Get("shadow", "head"), "1:0")
	end,
	resolve = function()
		local ns = load({})
		local P = ns.Plan
		local function r(id, gain, kinds, at, bonus)
			return { c = { id = id, inst = { id = id, bonus = bonus, name = "I" .. id }, kinds = kinds or { quest = true } }, gain = gain, at = at }
		end
		local rows = { r(1, 5), r(2, 3), r(3, 1, nil, nil, 7) }
		-- no pick: the suggestion
		local e = P.Resolve(rows, nil)
		T.eq(e.plan.c.id, 1); T.eq(e.isPick, false); T.eq(e.suggestion.c.id, 1); T.eq(e.betterBy, nil)
		-- a pick in the rows
		e = P.Resolve(rows, "3:7")
		T.eq(e.plan.c.id, 3); T.eq(e.isPick, true); T.near(e.betterBy, 4, 1e-9, "best: I1 +4 over the pick")
		e = P.Resolve(rows, "1:0")
		T.eq(e.isPick, true); T.eq(e.betterBy, nil, "the pick is the best")
		-- a pick not in the rows: missing (why from the model, Task 2.5)
		e = P.Resolve(rows, "9:0")
		T.eq(e.plan, nil); T.eq(e.missing.id, 9); T.eq(e.isPick, true); T.eq(e.suggestion.c.id, 1)
		-- nothing at all
		e = P.Resolve({}, nil)
		T.eq(e.plan, nil); T.eq(e.missing, nil); T.eq(e.suggestion, nil)
	end,
	-- The suggestion prefers an upgrade from an upcoming guide quest within 2 levels (Resolve's level)
	-- over the overall best: quest on the Polestar route (s.route), quest level and wear level <= level + 2.
	near_quest = function()
		local ns = load({})
		local P = ns.Plan
		-- q = { level, route (ahead) | false }; at = the coming row's level
		local function r(id, gain, q, at, kind)
			local srcs = {}
			if q then
				srcs[1] = { kind = "quest", ok = true, questId = 500 + id, level = q.level,
					route = q.route ~= false and { ahead = q.route, guide = "G" } or nil }
			else
				srcs[1] = { kind = kind or "dungeon", ok = true }
			end
			local kinds = {}
			for _, s in ipairs(srcs) do kinds[s.kind] = true end
			return { c = { id = id, inst = { id = id, name = "I" .. id }, kinds = kinds, sources = srcs, rl = q and q.rl or 18 }, gain = gain, at = at }
		end
		local bis = r(1, 7) -- a dungeon drop (the quests' 4 are over half of it: Plan.NEAR_SHARE)
		local craft = r(2, 6, nil, nil, "crafted")
		local quest = r(3, 4, { level = 21, route = 12 })
		local rows = { bis, craft, quest }
		-- near quest beats a higher dungeon/craft BiS
		local e = P.Resolve(rows, nil, 20)
		T.eq(e.suggestion.c.id, 3); T.eq(e.plan.c.id, 3); T.eq(e.best.c.id, 1); T.eq(e.near, true)
		-- no level: no preference (setting off)
		e = P.Resolve(rows, nil, nil)
		T.eq(e.suggestion.c.id, 1); T.eq(e.plan.c.id, 1); T.eq(e.near, nil)
		-- quest at level + 3: not near
		e = P.Resolve({ bis, r(4, 4, { level = 23, route = 1 }) }, nil, 20)
		T.eq(e.suggestion.c.id, 1, "quest level 23 > 22")
		-- missing quest level: the item's required level counts
		e = P.Resolve({ bis, r(5, 4, { rl = 23, route = 1 }) }, nil, 20)
		T.eq(e.suggestion.c.id, 1, "no quest level, item rl 23")
		e = P.Resolve({ bis, r(5, 4, { rl = 22, route = 1 }) }, nil, 20)
		T.eq(e.suggestion.c.id, 5, "no quest level, item rl 22")
		-- a quest not on the guide route never replaces BiS
		e = P.Resolve({ bis, r(6, 4, { level = 20, route = false }) }, nil, 20)
		T.eq(e.suggestion.c.id, 1, "not on the route")
		-- unavailable (not ok: done / other class): no
		local done = r(7, 4, { level = 20, route = 3 })
		done.c.sources[1].ok = false
		e = P.Resolve({ bis, done }, nil, 20)
		T.eq(e.suggestion.c.id, 1, "quest not available")
		-- look-ahead rows beyond +2 excluded, within +2 allowed
		e = P.Resolve({ bis, r(8, 4, { level = 20, route = 3 }, 23) }, nil, 20)
		T.eq(e.suggestion.c.id, 1, "worn from 23")
		e = P.Resolve({ bis, r(8, 4, { level = 20, route = 3 }, 22) }, nil, 20)
		T.eq(e.suggestion.c.id, 8, "worn from 22")
		-- "needs X first" still qualifies
		local needs = r(9, 4, { level = 20, route = 3 })
		needs.c.sources[1].needs = "Quest 1"
		T.eq(P.Resolve({ bis, needs }, nil, 20).suggestion.c.id, 9)
		-- tie-break: equal gains (within 0.05) -> fewest steps ahead
		local far, close = r(10, 5, { level = 20, route = 30 }), r(11, 4.97, { level = 20, route = 2 })
		e = P.Resolve({ bis, far, close }, nil, 20)
		T.eq(e.suggestion.c.id, 11, "fewer steps ahead")
		e = P.Resolve({ bis, r(12, 5.2, { level = 20, route = 30 }), close }, nil, 20)
		T.eq(e.suggestion.c.id, 12, "a real gain difference wins")
		-- the BiS itself a near quest: suggestion = best, no BiS note
		e = P.Resolve({ quest, r(13, 2, nil, nil, "crafted") }, nil, 20)
		T.eq(e.suggestion.c.id, 3); T.eq(e.best.c.id, 3)
		-- the player's pick wins over both; betterBy vs the overall best
		e = P.Resolve(rows, "2:0", 20)
		T.eq(e.plan.c.id, 2); T.eq(e.isPick, true); T.near(e.betterBy, 1, 1e-9)
	end,
	-- A near quest replaces the best only when it gains at least half as much (Plan.NEAR_SHARE 0.5):
	-- the Feral report (Spellshifter Rod +5.9 near quest over the BiS mace +124.7) keeps the BiS, the
	-- quest staying a hint (nearAlt); 60% and exactly 50% still prefer the quest.
	near_quest_half_as_good = function()
		local ns = load({})
		local P = ns.Plan
		T.eq(P.NEAR_SHARE, 0.5)
		local function r(id, gain, q)
			local s = q and { kind = "quest", ok = true, questId = 500 + id, level = 20, route = { ahead = 5, guide = "G" } }
				or { kind = "dungeon", ok = true }
			return { c = { id = id, inst = { id = id, name = "I" .. id }, kinds = { [s.kind] = true }, sources = { s }, rl = 18 }, gain = gain }
		end
		local mace, rod = r(1, 124.7), r(2, 5.9, true)
		local e = P.Resolve({ mace, rod }, nil, 20)
		T.eq(e.suggestion.c.id, 1, "+5.9 vs +124.7: BiS stays"); T.eq(e.plan.c.id, 1); T.eq(e.near, nil)
		T.eq(e.nearAlt.c.id, 2, "the quest is kept as a hint")
		e = P.Resolve({ r(1, 10), r(3, 6, true) }, nil, 20)
		T.eq(e.suggestion.c.id, 3, "60%: the quest"); T.eq(e.near, true); T.eq(e.nearAlt, nil)
		e = P.Resolve({ r(1, 10), r(4, 5, true) }, nil, 20)
		T.eq(e.suggestion.c.id, 4, "exactly half: the quest")
		e = P.Resolve({ r(1, 10), r(5, 4.99, true) }, nil, 20)
		T.eq(e.suggestion.c.id, 1, "just under half: BiS")
		-- a tie at the top (the near quest equals the best): the quest
		e = P.Resolve({ r(1, 10), r(6, 10, true) }, nil, 20)
		T.eq(e.suggestion.c.id, 6); T.eq(e.near, true)
		-- the best is itself the near quest
		e = P.Resolve({ r(7, 10, true), r(1, 3) }, nil, 20)
		T.eq(e.suggestion.c.id, 7); T.eq(e.nearAlt, nil)
		-- a pick wins whatever the share; the setting off (no level): no hint either
		e = P.Resolve({ mace, rod }, "2:0", 20)
		T.eq(e.plan.c.id, 2); T.eq(e.isPick, true)
		e = P.Resolve({ mace, rod }, nil, nil)
		T.eq(e.nearAlt, nil)
	end,
	why = function()
		local ns = load({})
		local P = ns.Plan
		local function r(id, kinds, at) return { c = { id = id, inst = { id = id }, kinds = kinds }, gain = 1, at = at } end
		local m = { level = 20, now = { head = { r(1, { vendor = true, world = true }) } }, coming = { head = { r(2, { quest = true }, 24) } } }
		T.eq(P.Why(m, "head", "1:0", 0, { quest = true }), "its sources are off: Vendors, BoE / World")
		T.eq(P.Why(m, "head", "2:0", 2, { quest = true }), "needs level 24 (look ahead +4)")
		T.eq(P.Why(m, "head", "3:0", 5, { quest = true }), "not available now (quest done, retired, or no longer an upgrade)")
	end,
	clear_worn = function()
		local char = { plan = { shadow = { head = "10:3", finger = "20:0", neck = "30:0" }, holy = { head = "10:3" } } }
		local ns = load(char)
		local worn = { [1] = { inst = { id = 10, bonus = 3 } }, [12] = { inst = { id = 20 } }, [2] = { inst = { id = 30, bonus = 1 } } }
		local n = ns.Plan.ClearWorn(worn)
		T.eq(n, 3)
		T.eq(char.plan.shadow.head, nil); T.eq(char.plan.holy.head, nil, "every spec")
		T.eq(char.plan.shadow.finger, nil, "the second ring slot counts")
		T.eq(char.plan.shadow.neck, "30:0", "another suffix: not the picked one")
		-- wired: SCORES_CHANGED reads Context's worn items
		char.plan.shadow.head = "10:3"
		ns.Context = { Get = function() return { worn = worn } end }
		ns.Fire("SCORES_CHANGED")
		T.eq(char.plan.shadow.head, nil)
	end,
	-- preferQuest applies ONLY when leveling (< 60) in "questing" mode outside endgame preview.
	-- At level >= 60, Plan.Resolve / Plan.NearQuest / Plan.NearSource must suppress near quests
	-- (and nearAlt hints) so true BiS is always suggested.
	near_quest_endgame_and_mode_suppression = function()
		local ns = T.addon({ "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua",
			"Score.lua", "Bands.lua", "Equip.lua", "Sources.lua", "Browser.lua", "Plan.lua" })
		_G.PoleSimGearDB, _G.PoleSimGearCharDB = {}, {}
		ns._frame.scripts.OnEvent(ns._frame, "ADDON_LOADED", "PoleSimGear")
		local P = ns.Plan

		-- PreferQuestAllowed truth table
		T.eq(P.PreferQuestAllowed(26, "questing", false), true, "L26 questing allowed")
		T.eq(P.PreferQuestAllowed(59, "questing", false), true, "L59 questing allowed")
		T.eq(P.PreferQuestAllowed(26, nil, false), true, "default mode is questing")
		T.eq(P.PreferQuestAllowed(60, "questing", false), false, "L60 suppressed")
		T.eq(P.PreferQuestAllowed(61, "questing", false), false, "L61 suppressed")
		T.eq(P.PreferQuestAllowed(26, "questing", true), false, "endgame preview suppressed")
		T.eq(P.PreferQuestAllowed(26, "dungeon_dps", false), false, "dungeon_dps suppressed")
		T.eq(P.PreferQuestAllowed(26, "dungeon_heal", false), false, "dungeon_heal suppressed")
		T.eq(P.PreferQuestAllowed(26, "dungeon_tank", false), false, "dungeon_tank suppressed")
		T.eq(P.PreferQuestAllowed(60, "raid_dps", false), false, "raid_dps suppressed")
		T.eq(P.PreferQuestAllowed(60, "raid_heal", false), false, "raid_heal suppressed")
		T.eq(P.PreferQuestAllowed(60, "raid_tank", false), false, "raid_tank suppressed")

		local function mkRow(id, gain, qLevel)
			local s = qLevel
				and { kind = "quest", ok = true, questId = 900 + id, level = qLevel, route = { ahead = 2, guide = "G" } }
				or { kind = "dungeon", ok = true }
			return {
				c = { id = id, inst = { id = id, name = "I" .. id }, kinds = { [s.kind] = true }, sources = { s }, rl = qLevel or 60 },
				gain = gain,
			}
		end
		local bis = mkRow(1, 10)
		local qStrong = mkRow(2, 8, 60) -- 80% of BiS
		local qWeak = mkRow(3, 3, 60) -- 30% of BiS (< NEAR_SHARE)

		-- Level 59 still prefers a strong upcoming route quest within 59 + 2
		T.eq(P.NearQuest({ bis, qStrong }, 59), qStrong)
		local e59 = P.Resolve({ bis, qStrong }, nil, 59)
		T.eq(e59.suggestion.c.id, 2); T.eq(e59.plan.c.id, 2); T.eq(e59.near, true)

		-- Level 60 suppresses NearSource, NearQuest, Resolve near override, and nearAlt hint
		T.eq(P.NearSource(qStrong, 60), nil, "NearSource nil at 60")
		T.eq(P.NearQuest({ bis, qStrong }, 60), nil, "NearQuest nil at 60")
		local e60 = P.Resolve({ bis, qStrong }, nil, 60)
		T.eq(e60.suggestion.c.id, 1, "L60 suggests BiS"); T.eq(e60.plan.c.id, 1)
		T.eq(e60.best.c.id, 1); T.eq(e60.near, nil); T.eq(e60.nearAlt, nil)
		local e60Weak = P.Resolve({ bis, qWeak }, nil, 60)
		T.eq(e60Weak.suggestion.c.id, 1); T.eq(e60Weak.near, nil); T.eq(e60Weak.nearAlt, nil)

		-- Explicit player pick still honored at level 60 while suggestion stays BiS
		local e60Pick = P.Resolve({ bis, qStrong }, "2:0", 60)
		T.eq(e60Pick.plan.c.id, 2); T.eq(e60Pick.isPick, true)
		T.eq(e60Pick.suggestion.c.id, 1); T.eq(e60Pick.near, nil)
	end,
	-- Direct View.PlanEntries / View.Weapons / View.PairedSlots calls enforce the same rule even
	-- when the caller passes st.preferQuest = true directly at level 60, in preview, or in non-questing modes.
	view_direct_prefer_quest_suppression = function()
		local ns = T.addon({ "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua",
			"Score.lua", "Bands.lua", "Equip.lua", "Sources.lua", "Browser.lua", "Plan.lua", "Wishlist.lua", "View.lua" })
		_G.PoleSimGearDB, _G.PoleSimGearCharDB = {}, {}
		ns._frame.scripts.OnEvent(ns._frame, "ADDON_LOADED", "PoleSimGear")
		local ALL = { quest = true, dungeon = true, crafted = true, vendor = true, world = true, raid = true }

		local function makeModel(level)
			local function item(id, score, inv, key, qLevel)
				local s = qLevel
					and { kind = "quest", ok = true, questId = 800 + id, level = qLevel, route = { ahead = 2, guide = "G" } }
					or { kind = "dungeon", ok = true }
				return {
					c = {
						id = id, score = score,
						inst = { id = id, inv = inv, name = "I" .. id },
						kinds = { [s.kind] = true }, sources = { s }, rl = qLevel or level,
					},
					gain = score, base = 0, slot = { key = key, label = key },
				}
			end
			return {
				level = level,
				coming = {},
				now = {
					head = { item(1, 20, 1, "head"), item(2, 16, 1, "head", level) },
					finger = { item(11, 20, 11, "finger"), item(12, 16, 11, "finger", level), item(13, 10, 11, "finger") },
					mainhand = { item(21, 50, 17, "mainhand"), item(22, 40, 17, "mainhand", level) },
					offhand = { item(31, 15, 23, "offhand"), item(32, 12, 23, "offhand", level) },
				},
			}
		end

		local function findSlot(entries, key)
			for _, e in ipairs(entries) do if e.def.key == key then return e end end
		end

		-- Level 26 questing: preferQuest overrides head, ring, and weapons to the route quest
		local m26 = makeModel(26)
		local st26 = { spec = "shadow", mode = "questing", preview = false, filters = ALL, ahead = 0, show = "upgrades", preferQuest = true }
		local es26 = ns.View.PlanEntries(m26, {}, st26)
		T.eq(findSlot(es26, "head").entry.plan.c.id, 2, "L26 questing head prefers route quest")
		T.eq(findSlot(es26, "head").entry.near, true)
		T.eq(findSlot(es26, "mainhand").entry.plan.c.id, 22, "L26 questing weapon prefers route quest")
		local e1, _ = ns.View.PairedSlots(m26, {}, st26, "finger", 0)
		T.eq(e1.entry.plan.c.id, 12, "L26 questing ring prefers route quest"); T.eq(e1.entry.near, true)
		local mh26 = ns.View.Weapons(m26, {}, st26, 0)
		T.eq(mh26.plan.c.id, 22); T.eq(mh26.near, true)

		-- Level 60 even with st.preferQuest = true: BiS everywhere
		local m60 = makeModel(60)
		local st60 = { spec = "shadow", filters = ALL, ahead = 0, show = "upgrades", preferQuest = true }
		local es60 = ns.View.PlanEntries(m60, {}, st60)
		T.eq(findSlot(es60, "head").entry.plan.c.id, 1, "L60 head keeps BiS")
		T.eq(findSlot(es60, "head").entry.near, nil)
		T.eq(findSlot(es60, "mainhand").entry.plan.c.id, 21, "L60 weapon keeps BiS")
		local r1_60 = ns.View.PairedSlots(m60, {}, st60, "finger", 0)
		T.eq(r1_60.entry.plan.c.id, 11, "L60 ring keeps BiS"); T.eq(r1_60.entry.near, nil)
		local mh60 = ns.View.Weapons(m60, {}, st60, 0)
		T.eq(mh60.plan.c.id, 21); T.eq(mh60.near, nil)

		-- Preview mode (st.preview = true or st.ahead = "endgame") at level 26: BiS everywhere
		for _, stPrev in ipairs({
			{ spec = "shadow", preview = true, filters = ALL, ahead = 0, show = "upgrades", preferQuest = true },
			{ spec = "shadow", filters = ALL, ahead = "endgame", show = "upgrades", preferQuest = true },
		}) do
			local esP = ns.View.PlanEntries(m26, {}, stPrev)
			T.eq(findSlot(esP, "head").entry.plan.c.id, 1, "preview head keeps BiS")
			T.eq(findSlot(esP, "head").entry.near, nil)
			T.eq(findSlot(esP, "mainhand").entry.plan.c.id, 21, "preview weapon keeps BiS")
			local rp = ns.View.PairedSlots(m26, {}, stPrev, "finger", 0)
			T.eq(rp.entry.plan.c.id, 11, "preview ring keeps BiS"); T.eq(rp.entry.near, nil)
			local mhp = ns.View.Weapons(m26, {}, stPrev, 0)
			T.eq(mhp.plan.c.id, 21); T.eq(mhp.near, nil)
		end

		-- Non-questing weight modes (via st.mode or "spec:mode" plan key): BiS everywhere
		for _, stMode in ipairs({
			{ spec = "shadow", mode = "dungeon_dps", filters = ALL, ahead = 0, show = "upgrades", preferQuest = true },
			{ spec = "shadow", mode = "raid_dps", filters = ALL, ahead = 0, show = "upgrades", preferQuest = true },
			{ spec = "shadow", mode = "dungeon_heal", filters = ALL, ahead = 0, show = "upgrades", preferQuest = true },
			{ spec = "shadow:dungeon_dps", filters = ALL, ahead = 0, show = "upgrades", preferQuest = true },
			{ spec = "shadow:raid_dps", filters = ALL, ahead = 0, show = "upgrades", preferQuest = true },
		}) do
			local esM = ns.View.PlanEntries(m26, {}, stMode)
			T.eq(findSlot(esM, "head").entry.plan.c.id, 1, "non-questing mode head keeps BiS")
			T.eq(findSlot(esM, "head").entry.near, nil)
			T.eq(findSlot(esM, "mainhand").entry.plan.c.id, 21, "non-questing mode weapon keeps BiS")
			local rm = ns.View.PairedSlots(m26, {}, stMode, "finger", 0)
			T.eq(rm.entry.plan.c.id, 11, "non-questing mode ring keeps BiS"); T.eq(rm.entry.near, nil)
			local mhm = ns.View.Weapons(m26, {}, stMode, 0)
			T.eq(mhm.plan.c.id, 21); T.eq(mhm.near, nil)
		end
	end,
}
