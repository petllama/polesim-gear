local T = require("t")
local FILES = { "Core.lua", "Data/Weights.lua", "Spec.lua" }

-- Forever dual spec: two talent configs (group 1 = config 7, group 2 = config 8) on one priest tree.
-- ranks1/ranks2 = points per column (Discipline, Holy, Shadow) of each group; active = the group in use;
-- groups = GetNumSpecGroups() (1 = dual spec not bought).
local function dual(ranks1, ranks2, active, groups)
	local GROUPS = { { 11, "Discipline", 1 }, { 22, "Holy", 2 }, { 33, "Shadow", 3 } }
	local ranks = { [7] = ranks1, [8] = ranks2 }
	_G.GetNumSpecGroups = function() return groups or 2 end
	_G.C_SpecializationInfo = {
		GetActiveSpecGroup = function() return active end,
		GetCombatConfigIDForSpecGroup = function(g) return ({ 7, 8 })[g] end,
	}
	_G.C_ClassTalents = { GetActiveConfigID = function() return active == 2 and 8 or 7 end }
	_G.C_Traits = {
		GetConfigInfo = function(cfg) return (cfg == 7 or cfg == 8) and { treeIDs = { 70 } } or nil end,
		GetTreeNodes = function() return { 1, 2, 3 } end,
		GetNodeInfo = function(cfg, id)
			local col = id
			return { ID = id, posX = col * 2000, ranksPurchased = (ranks[cfg] or {})[col] or 0,
				groupIDs = { GROUPS[col][1] }, isVisible = true }
		end,
		GetGroupDisplayInfoByTreeID = function()
			local out = {}
			for _, g in ipairs(GROUPS) do out[#out + 1] = { groupID = g[1], displayName = g[2], orderIndex = g[3] } end
			return out
		end,
	}
end

return {
	-- No dual spec (no API, or one group): group 1, the other spec is nil, Current as before.
	single_spec_unchanged = function()
		local ns = T.addon(FILES)
		local S = ns.Spec
		ns.char = { spec = "auto" }
		T.eq(S.Groups(), 1, "no API: one group")
		T.eq(S.ActiveGroup(), 1, "no API: group 1")
		T.eq(S.Other("priest"), nil, "no API: no other spec")
		dual({ 0, 0, 20 }, { 0, 25, 0 }, 1, 1)
		T.eq(S.Groups(), 1)
		T.eq((S.Current("priest")), "shadow")
		T.eq(S.Other("priest"), nil, "one group: no other spec")
	end,
	-- Each group's talents are read from its own config.
	detect_per_group = function()
		local ns = T.addon(FILES)
		local S = ns.Spec
		dual({ 0, 0, 20 }, { 0, 25, 0 }, 1)
		T.eq(S.Groups(), 2)
		T.eq(S.ActiveGroup(), 1)
		T.eq((S.Detect("priest")), "shadow", "no group: the active config")
		T.eq((S.Detect("priest", 1)), "shadow")
		T.eq((S.Detect("priest", 2)), "holy")
		_G.C_SpecializationInfo.GetCombatConfigIDForSpecGroup = function() return nil end
		T.eq(S.Detect("priest", 2), nil, "no config for the group: nil")
	end,
	-- The other spec: the inactive group's spec, its source and group; it follows a swap.
	other_spec = function()
		local ns = T.addon(FILES)
		local S = ns.Spec
		ns.char = { spec = "auto" }
		dual({ 0, 0, 20 }, { 0, 25, 0 }, 1)
		local key, source = S.Current("priest")
		T.eq(key, "shadow"); T.eq(source, "talents")
		local o, osrc, og = S.Other("priest")
		T.eq(o, "holy"); T.eq(osrc, "talents"); T.eq(og, 2)
		dual({ 0, 0, 20 }, { 0, 25, 0 }, 2) -- swapped to group 2
		T.eq((S.Current("priest")), "holy")
		o, osrc, og = S.Other("priest")
		T.eq(o, "shadow"); T.eq(og, 1)
	end,
	-- The inactive group with no talent points gets no default: no other spec. Same spec in both: none.
	other_spec_none = function()
		local ns = T.addon(FILES)
		local S = ns.Spec
		ns.char = { spec = "auto" }
		dual({ 0, 0, 20 }, { 0, 0, 0 }, 1)
		T.eq(S.Other("priest"), nil, "no points in group 2")
		T.eq((S.Current("priest", 2)), nil, "Current of the inactive group: no default")
		dual({ 0, 0, 20 }, { 0, 0, 30 }, 1)
		T.eq(S.Other("priest"), nil, "the same spec twice")
	end,
	-- The player's choice is kept per group: group 1 = char.spec (the existing field), group 2 = char.spec2.
	choice_per_group = function()
		local ns = T.addon(FILES)
		local S = ns.Spec
		ns.char = { spec = "discipline" }
		dual({ 0, 0, 20 }, { 0, 25, 0 }, 1)
		T.eq(S.Chosen(1), "discipline"); T.eq(S.Chosen(2), nil)
		local key, source = S.Current("priest")
		T.eq(key, "discipline"); T.eq(source, "chosen")
		T.eq((S.Other("priest")), "holy", "group 2 has no choice: its talents")
		S.SetChosen(2, "shadow")
		T.eq(ns.char.spec2, "shadow")
		local o, osrc = S.Other("priest")
		T.eq(o, "shadow"); T.eq(osrc, "chosen")
		dual({ 0, 0, 20 }, { 0, 25, 0 }, 2) -- in group 2 its own choice applies
		key, source = S.Current("priest")
		T.eq(key, "shadow"); T.eq(source, "chosen")
		T.eq((S.Other("priest")), "discipline")
		S.SetChosen(2, "auto")
		T.eq((S.Current("priest")), "holy", "auto: talents again")
	end,
	-- /psg spec sets the ACTIVE group's choice.
	slash_sets_active_group = function()
		local ns = T.addon(FILES)
		ns.Context = { ClassKey = function() return "priest" end }
		ns.Print = function() end
		ns.char = { spec = "auto" }
		dual({ 0, 0, 20 }, { 0, 25, 0 }, 2)
		SlashCmdList.POLESIMGEAR("spec discipline")
		T.eq(ns.char.spec2, "discipline")
		T.eq(ns.char.spec, "auto", "group 1's choice untouched")
	end,
	-- A swap is a STATE event (Core) that re-reads the spec.
	swap_events_are_state = function()
		local ns = T.addon({ "Core.lua" })
		T.ok(ns._frame.events.ACTIVE_PLAYER_SPECIALIZATION_CHANGED, "ACTIVE_PLAYER_SPECIALIZATION_CHANGED")
		T.ok(ns._frame.events.ACTIVE_TALENT_GROUP_CHANGED, "ACTIVE_TALENT_GROUP_CHANGED")
	end,
}
