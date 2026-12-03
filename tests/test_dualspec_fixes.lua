-- Dual spec, review fixes, on the real Context: the swap clears the other spec before SCORES_CHANGED, bag
-- changes move the other spec's owned set, the window's view resets for good when the other spec goes, and a
-- new loot already read into the owned set still counts as an upgrade for the keep-it line.
local T = require("t")
local FILES = { "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua", "Score.lua", "Bands.lua",
	"Spec.lua", "Equip.lua", "Browser.lua", "Context.lua", "Tooltip.lua", "Arrows.lua" }

-- priest talents per group (columns Discipline, Holy, Shadow); active group
local function dual(active, ranks2)
	local GROUPS = { { 11, "Discipline", 1 }, { 22, "Holy", 2 }, { 33, "Shadow", 3 } }
	local ranks = { [7] = { 0, 0, 20 }, [8] = ranks2 or { 0, 25, 0 } }
	_G.GetNumSpecGroups = function() return 2 end
	_G.C_SpecializationInfo = {
		GetActiveSpecGroup = function() return active end,
		GetCombatConfigIDForSpecGroup = function(g) return ({ 7, 8 })[g] end,
	}
	_G.C_ClassTalents = { GetActiveConfigID = function() return active == 2 and 8 or 7 end }
	_G.C_Traits = {
		GetConfigInfo = function(cfg) return (cfg == 7 or cfg == 8) and { treeIDs = { 70 } } or nil end,
		GetTreeNodes = function() return { 1, 2, 3 } end,
		GetNodeInfo = function(cfg, id)
			return { ID = id, posX = id * 2000, ranksPurchased = (ranks[cfg] or {})[id] or 0, groupIDs = { GROUPS[id][1] }, isVisible = true }
		end,
		GetGroupDisplayInfoByTreeID = function()
			local out = {}
			for _, g in ipairs(GROUPS) do out[#out + 1] = { groupID = g[1], displayName = g[2], orderIndex = g[3] } end
			return out
		end,
	}
end
local function hood(id, int)
	return { id = id, name = "Hood " .. id, inv = 1, c = 4, sc = 1, cm = 0, rl = 0, stats = { int = int, heal = int }, armor = 0,
		dps = 0, link = "item:" .. id }
end
-- a level 45 dual-spec priest wearing nothing; bags = the list Context.ReadOwned returns (every call reads it)
local function setup()
	local ns = T.addon(FILES)
	require("wow").level = 45
	_G.GetInventoryItemLink = function() return nil end
	ns.char = { spec = "auto" }
	dual(1)
	local bags = {}
	ns.Context.ReadOwned = function() local out = {} for i, v in ipairs(bags) do out[i] = v end return out end
	local states = 0
	ns.On("STATE", function() states = states + 1 end)
	return ns, bags, function() return states end
end

return {
	swap_clears_the_other_spec_before_scores_changed = function()
		local ns = setup()
		T.eq(ns.Context.Other().spec, "holy")
		local seen
		ns.On("SCORES_CHANGED", function() local o = ns.Context.Other() seen = o and o.spec end)
		dual(2)
		ns.Fire("STATE", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED")
		T.eq(seen, "shadow", "listeners see the new other spec")
		T.eq(ns.Context.Get().spec, "holy")
	end,
	bag_change_moves_the_other_owned_set = function()
		local W = require("wow")
		local ns, bags, states = setup()
		local a, b = hood(72101, 5), hood(72102, 30)
		bags[1] = a
		T.eq(ns.Context.Other().worn[1].inst, a)
		local n = states()
		ns._frame.scripts.OnEvent(ns._frame, "BAG_UPDATE_DELAYED")
		W.flush()
		T.eq(states(), n, "nothing moved: no rescore")
		bags[2] = b
		ns._frame.scripts.OnEvent(ns._frame, "BAG_UPDATE_DELAYED")
		W.flush()
		T.eq(states(), n + 1, "the owned set moved: one rescore (weapon swap option off)")
		T.eq(ns.Context.Other().worn[1].inst, b)
	end,
	view_resets_for_good_when_the_other_spec_goes = function()
		local ns = setup()
		local C = ns.Context
		C.SetViewOther(true)
		T.eq(C.Viewing(), true)
		dual(1, { 0, 0, 0 }) -- spec 2 has no points now
		ns.Fire("STATE", "TRAIT_CONFIG_UPDATED")
		T.eq(C.View().spec, "shadow"); T.eq(C.Viewing(), false)
		dual(1)
		ns.Fire("STATE", "TRAIT_CONFIG_UPDATED")
		T.ok(C.Other(), "the other spec is back")
		T.eq(C.Viewing(), false, "the window stays on the active spec")
	end,
	new_loot_in_the_owned_set_still_counts = function()
		local ns, bags = setup()
		local b = hood(72102, 30)
		bags[1] = b
		ns.Live = { Instance = function(link) if link == b.link then return b end end, EQUIP_LOC = {} }
		local o = ns.Context.Other()
		T.eq(o.worn[1].inst, b, "the loot is already the base")
		T.eq(ns.Arrows.OtherVerdict(b.link), false, "no arrow over itself")
		local up, gain = ns.Arrows.OtherEquipVerdict(b.link)
		T.eq(up, true)
		T.near(gain, ns.Score.Score(b, o.w, "priest", "gear"))
	end,
	-- The latch clears at the STATE that finds no other spec, whether or not anything asks for the view.
	view_latch_clears_without_a_query = function()
		local ns = setup()
		local C = ns.Context
		C.SetViewOther(true)
		T.eq(C.Viewing(), true)
		dual(1, { 0, 0, 0 })
		ns.Fire("STATE", "TRAIT_CONFIG_UPDATED")
		dual(1)
		ns.Fire("STATE", "TRAIT_CONFIG_UPDATED")
		T.eq(C.Viewing(), false)
	end,
	-- A second physical copy of a non-unique ring the set already has competes for the other ring slot;
	-- a unique one never does.
	second_copy_of_a_ring = function()
		for _, unique in ipairs({ false, true }) do
			local ns, bags = setup()
			local function ring(link, int)
				return { id = link == "weak" and 801 or 802, name = link, inv = 11, c = 4, sc = 0, cm = 0, rl = 0, stats = { int = int, heal = int },
					armor = 0, dps = 0, link = link, unique = unique or nil }
			end
			local weak, b1, b2 = ring("weak", 1), ring("ringA", 30), ring("ringB", 30)
			bags[1], bags[2], bags[3] = weak, b1, b2
			local by = { weak = weak, ringA = b1, ringB = b2 }
			ns.Live = { Instance = function(link) return by[link] end, EQUIP_LOC = {} }
			local o = ns.Context.Other()
			local up, gain = ns.Arrows.OtherEquipVerdict("ringB")
			if unique then
				T.eq(o.worn[12].inst, weak, "unique: one copy in the set")
				T.eq(up, false, "a second unique copy is no upgrade")
			else
				T.eq(o.worn[11].inst.id, 802); T.eq(o.worn[12].inst.id, 802)
				T.eq(up, true, "the second copy beats the weak ring")
				T.near(gain, ns.Score.Score(b2, o.w, "priest", "gear") - ns.Score.Score(weak, o.w, "priest", "gear"))
			end
		end
	end,
	-- Dual wield: a second copy of the main-hand one-hander competes for the off hand (canDw); a two-hander or a
	-- character that does not dual wield gets nothing from the copy.
	second_copy_dual_wield = function()
		local ns = T.addon({ "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua", "Score.lua",
			"Bands.lua", "Spec.lua", "Equip.lua", "Tooltip.lua", "Arrows.lua" })
		local function dagger(link, int, inv)
			return { id = 803, name = link, inv = inv or 13, c = 2, sc = 15, cm = 0, rl = 0, stats = { int = int }, armor = 0, dps = 0, link = link }
		end
		local copy, mine, weak = dagger("copy", 20), dagger("mine", 20), dagger("weak", 2)
		weak.id = 804
		local base = { [16] = { inst = mine, score = 20, bag = true }, [17] = { inst = weak, score = 1, bag = true } }
		local o = { cls = "rogue", spec = "combat", other = true, level = 30, w = { int = 1 }, canDw = true, worn = base }
		ns.Context = { Get = function() return o end, Other = function() return o end, OtherWithout = function() return base end }
		ns.Live = { Instance = function(link) return ({ copy = copy })[link] end }
		local up, gain, cmp = ns.Arrows.OtherEquipVerdict("copy")
		T.eq(up, true); T.eq(cmp.slot, 17)
		T.near(gain, ns.Score.Score(copy, o.w, "rogue", "oh") - 1)
		o.canDw = false
		ns.Fire("SCORES_CHANGED")
		T.eq((ns.Arrows.OtherEquipVerdict("copy")), false, "no dual wield: no off hand")
	end,
}
