-- Dual spec: Context.Other (the inactive group's spec, compared with the best items owned for it),
-- Context.View / SetViewOther (what the window shows), Context.At(level, base), Context.ReadOwned(all).
local T = require("t")
local FILES = { "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua", "Score.lua", "Bands.lua",
	"Spec.lua", "Equip.lua", "Browser.lua", "Context.lua" }

-- priest talents: group 1 Shadow, group 2 Holy (columns Discipline, Holy, Shadow); active group
local function dual(active, groups)
	local GROUPS = { { 11, "Discipline", 1 }, { 22, "Holy", 2 }, { 33, "Shadow", 3 } }
	local ranks = { [7] = { 0, 0, 20 }, [8] = { 0, 25, 0 } }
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
			return { ID = id, posX = id * 2000, ranksPurchased = (ranks[cfg] or {})[id] or 0, groupIDs = { GROUPS[id][1] }, isVisible = true }
		end,
		GetGroupDisplayInfoByTreeID = function()
			local out = {}
			for _, g in ipairs(GROUPS) do out[#out + 1] = { groupID = g[1], displayName = g[2], orderIndex = g[3] } end
			return out
		end,
	}
end

local function hood(sp)
	return { id = 72001, name = "Healer Hood", inv = 1, c = 4, sc = 1, cm = 0, rl = 0, stats = { heal = sp, sp = sp, int = 5 },
		armor = 10, dps = 0, link = "item:72001" }
end

-- a dual-spec level 45 priest wearing nothing, a hood in the bags (Context.OwnedAll stubbed)
local function setup(active, groups)
	local ns = T.addon(FILES)
	require("wow").level = 45
	_G.GetInventoryItemLink = function() return nil end
	ns.char = { spec = "auto" }
	dual(active or 1, groups)
	local h = hood(20)
	local reads = 0
	ns.Context.OwnedAll = function() reads = reads + 1 return { h } end
	return ns, h, function() return reads end
end

return {
	other_context = function()
		local ns, h = setup()
		local C = ns.Context
		T.eq(C.Get().spec, "shadow")
		local o = C.Other()
		T.ok(o, "an other spec")
		T.eq(o.spec, "holy"); T.eq(o.group, 2); T.eq(o.other, true); T.eq(o.specSource, "talents")
		T.eq(o.cls, "priest"); T.eq(o.level, 45)
		local band, lo = ns.Bands.For("priest", "holy", 45)
		T.eq(o.band, band); T.eq(o.lo, lo); T.eq(o.w, band.w)
		T.eq(o.worn[1].inst, h, "the bag hood is the base"); T.eq(o.worn[1].bag, true)
		T.near(o.worn[1].score, ns.Score.Score(h, band.w, "priest", "gear"))
		T.eq(o.equipped, o.worn, "the other spec's set = what is owned")
		T.eq(o.faction, "H"); T.ok(o.classBit); T.eq(o.baseKey, C.BaseKey(o.worn))
		T.eq(C.Get().worn[1], nil, "the active spec still compares with what is worn")
	end,
	-- Kept until STATE (one read of the bags), like Get.
	other_cached_until_state = function()
		local ns, _, reads = setup()
		local C = ns.Context
		local o = C.Other()
		T.eq(C.Other(), o)
		T.eq(reads(), 1)
		ns.Fire("STATE", "PLAYER_EQUIPMENT_CHANGED")
		T.ok(C.Other() ~= o, "rebuilt")
		T.eq(reads(), 2)
	end,
	-- No dual spec: no other context, and the view is the active one.
	no_dual_spec = function()
		local ns = setup(1, 1)
		local C = ns.Context
		T.eq(C.Other(), nil)
		C.SetViewOther(true)
		T.eq(C.View(), C.Get())
		T.eq(C.Viewing(), false)
	end,
	-- The window's view: the active spec unless the player switched to the other one.
	view_switch = function()
		local ns = setup()
		local C = ns.Context
		local fired = 0
		ns.On("VIEW_SPEC", function() fired = fired + 1 end)
		T.eq(C.View(), C.Get()); T.eq(C.Viewing(), false)
		C.SetViewOther(true)
		T.eq(fired, 1)
		T.eq(C.View(), C.Other()); T.eq(C.Viewing(), true)
		C.SetViewOther(false)
		T.eq(C.View(), C.Get()); T.eq(fired, 2)
	end,
	-- At(level, base): another level of a context (default the active one); ViewAt follows the view.
	at_levels = function()
		local ns, h = setup()
		local C = ns.Context
		local a = C.At(50)
		T.eq(a.spec, "shadow"); T.eq(a.band, (ns.Bands.For("priest", "shadow", 50)))
		local o = C.At(50, C.Other())
		local band = ns.Bands.For("priest", "holy", 50)
		T.eq(o.spec, "holy"); T.eq(o.band, band); T.eq(o.w, band.w)
		T.eq(o.worn[1].inst, h); T.eq(o.equipped, o.worn)
		C.SetViewOther(true)
		T.eq(C.ViewAt(50).spec, "holy")
		C.SetViewOther(false)
		T.eq(C.ViewAt(50).spec, "shadow")
	end,
	-- ReadOwned(true): every gear item in the bags; ReadOwned(): weapons only (the weapon swap's list).
	read_owned_all = function()
		local ns = T.addon(FILES)
		local items = {
			["item:1"] = { id = 1, inv = 1, loc = "INVTYPE_HEAD" },
			["item:2"] = { id = 2, inv = 17, loc = "INVTYPE_2HWEAPON" },
		}
		_G.NUM_BAG_SLOTS = 0
		_G.C_Container = {
			GetContainerNumSlots = function() return 3 end,
			GetContainerItemInfo = function(_, slot) return ({ { hyperlink = "item:1" }, { hyperlink = "item:2" } })[slot] end,
		}
		_G.C_Item = { GetItemInfoInstant = function(link) return 0, nil, nil, items[link].loc end }
		ns.Live = { EQUIP_LOC = { INVTYPE_HEAD = 1, INVTYPE_2HWEAPON = 17 }, Instance = function(link) return items[link] end }
		local weapons = ns.Context.ReadOwned()
		T.eq(#weapons, 1); T.eq(weapons[1].id, 2)
		local all = ns.Context.ReadOwned(true)
		T.eq(#all, 2); T.eq(all[1].id, 1); T.eq(all[2].id, 2)
	end,
}
