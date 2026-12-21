local T = require("t")

-- A private set of APIs per test: the recorder and the global WoW fixture aren't loaded.
local function setup()
	local function no() return false end
	local function yes() return true end
	local api = {
		pcall = pcall, type = type, math = math, table = table,
		issecretvalue = no, canaccessvalue = yes, issecrettable = no, canaccesstable = yes,
		InCombatLockdown = no, UnitAffectingCombat = no,
		C_Secrets = {
			ShouldUnitAuraIndexBeSecret = no, ShouldSpellAuraBeSecret = no,
			ShouldAurasBeSecret = no, ShouldUnitIdentityBeSecret = no,
		},
		Enum = { SpellBookSpellBank = { Player = 0 }, SpellBookItemType = { Spell = 1 } },
	}
	local ns = {}
	local chunk = assert(loadfile("PoleSimGear/RecordContext.lua"))
	setfenv(chunk, api)("PoleSimGear", ns)
	return ns.RecordContext, api
end

local function array(got, expected)
	T.eq(#got, #expected, "array size")
	for i, v in pairs(got) do T.eq(v, expected[i], "array field " .. i) end
end

local function spell(id, kind, off)
	return { spellID = id, itemType = kind or 1, isOffSpec = off or false }
end

local function book(api, count, getter)
	api.C_SpellBook = {
		GetNumSpellBookSkillLines = function() return 1 end,
		GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = count } end,
		GetSpellBookItemInfo = getter,
		IsSpellKnown = function(_, bank) return bank == 0 end,
	}
	api.C_ActionBar = { IsHighestSpellRank = function() return true end }
end

local function weapons(api, inventory, lines)
	api.GetInventoryItemID = function(unit, slot) if unit == "player" then return inventory[slot] end end
	api.C_Item = { GetItemInfoInstant = function(id)
		return id, nil, nil, nil, nil, id == 99 and 4 or 2, id - 10
	end }
	api.C_SkillInfo = { GetSkillLineInfoByID = function(key) return lines[key] end }
end

local function rank(key, value, cap)
	return { skillID = key, isHeader = false, rank = value, maxRank = cap, modifier = 5, tempPoints = 3 }
end

return {
	no_apis_never_implies_empty_success_or_zero_skill = function()
		local C, api = setup()
		local r = C.Capture()
		array(r.context, { -1, 0, 0, -1, -1, -1, -1, -1 })
		array(r.quality, { 0, 0, 0, 0 })
		array(r.buffs, {})
		array(r.known, {})
		api.C_UnitAuras = { GetAuraDataByIndex = function() return nil end }
		api.C_Secrets.ShouldUnitAuraIndexBeSecret = nil
		local ids, s = C.Buffs()
		array(ids, {})
		T.eq(s, 0)
		api.issecretvalue = nil
		api.UnitCreatureFamily = function() return nil, 64 end
		T.eq(C.Capture().context[8], -1)
	end,

	combat_or_unreadable_combat_state_blocks_all_scans = function()
		local C, api = setup()
		local calls = 0
		local function accessed() calls = calls + 1 end
		api.C_UnitAuras = { GetAuraDataByIndex = accessed }
		api.UnitCreatureFamily = accessed
		api.C_PaperDollInfo = { GetInventorySlotInfo = accessed }
		book(api, 1, accessed)
		api.InCombatLockdown = function() return true end
		array(C.Capture().quality, { 3, 3, 3, 3 })
		api.InCombatLockdown = function() return false end
		api.UnitAffectingCombat = function(unit) return unit == "player" end
		local _, status = C.Buffs()
		T.eq(status, 3)
		api.issecretvalue = function(v) return v == false end
		array(C.Capture().quality, { 3, 3, 3, 3 })
		T.eq(calls, 0)
	end,

	helpful_only_sorted_refresh_and_bounded_error = function()
		local C, api = setup()
		local n = 0
		api.C_UnitAuras = { GetAuraDataByIndex = function(unit, i, filter)
			n = n + 1
			if unit == "player" and filter == "HELPFUL" then return { spellId = 50 - i } end
		end }
		local ids, s = C.Buffs()
		T.eq(n, 40)
		T.eq(s, 2)
		T.eq(ids[1], 10)
		T.eq(ids[40], 49)
		local auras = { { spellId = 32 }, { spellId = 2 }, { spellId = 32 } }
		api.C_UnitAuras.GetAuraDataByIndex = function(_, i) return auras[i] end
		local r = C.Capture()
		array(r.buffs, { 2, 32 })
		T.eq(r.quality[1], 1)
		api.C_UnitAuras.GetAuraDataByIndex = function(_, i)
			if i == 3 then error("private diagnostic") end
			return auras[i]
		end
		ids, s = C.Buffs()
		array(ids, { 2, 32 })
		T.eq(s, 2)
		array(r.buffs, { 2, 32 })
	end,

	restrictions_skip_queries_and_inaccessible_rows = function()
		local C, api = setup()
		local queried, gated, indexed = {}, {}, false
		local locked = setmetatable({}, { __index = function() indexed = true end })
		api.canaccesstable = function(t) return t ~= locked end
		api.issecretvalue = function(v) return v == 88 end
		local rows = { locked, { spellId = 88 }, { spellId = 32 }, { spellId = 3 }, { spellId = 20 } }
		api.C_Secrets.ShouldUnitAuraIndexBeSecret = function(_, i) return i == 3 end
		api.C_Secrets.ShouldSpellAuraBeSecret = function(id) gated[id] = true; return id == 3 end
		api.C_UnitAuras = { GetAuraDataByIndex = function(_, i) queried[i] = true; return rows[i] end }
		local ids, s = C.Buffs()
		array(ids, { 20 })
		T.eq(s, 3)
		T.eq(indexed, false)
		T.eq(queried[3], nil)
		T.eq(gated[88], nil)
		queried = {}
		api.C_Secrets.ShouldAurasBeSecret = function() return true end
		ids, s = C.Buffs()
		array(ids, {})
		T.eq(s, 3)
		T.eq(next(queried), nil)
	end,

	player_spellbook_offsets_highest_known_not_largest_id = function()
		local C, api = setup()
		local rows = { [3] = spell(820), [4] = spell(52), [5] = spell(70, 2), [8] = spell(52),
			[9] = spell(36), [10] = spell(31, 1, true), [11] = spell(16), [12] = spell(401, 4) }
		book(api, 0, function(slot, bank) if bank == 0 then return rows[slot] end end)
		local b = api.C_SpellBook
		b.GetNumSpellBookSkillLines = function() return 2 end
		b.GetSpellBookSkillLineInfo = function(i)
			if i == 1 then return { itemIndexOffset = 2, numSpellBookItems = 3 } end
			return { itemIndexOffset = 7, numSpellBookItems = 5 }
		end
		api.C_ActionBar.IsHighestSpellRank = function(id) return id ~= 820 end
		b.IsSpellKnown = function(id, bank) return bank == 0 and id ~= 36 end
		local r = C.Capture()
		array(r.known, { 16, 52 })
		T.eq(r.quality[2], 1)
		api.C_ActionBar = nil
		r = C.Capture()
		array(r.known, {})
		T.eq(r.quality[2], 0)
	end,

	spellbook_limits_and_denied_fields = function()
		local C, api = setup()
		local n = 0
		book(api, 5000, function(slot) n = n + 1; return spell(slot) end)
		local r = C.Capture()
		T.eq(n, 160)
		T.eq(r.known[160], 160)
		T.eq(r.quality[2], 2)
		local locked = spell(456)
		api.issecrettable = function(t) return t == locked end
		api.canaccessvalue = function(v) return v ~= 912 end
		local slots = { locked, spell(912), spell(8.5), spell(10000001), spell(0), spell(51) }
		book(api, #slots, function(i) return slots[i] end)
		local ranked = {}
		api.C_ActionBar.IsHighestSpellRank = function(id) ranked[#ranked + 1] = id; return true end
		r = C.Capture()
		array(r.known, { 51 })
		array(ranked, { 51 })
		T.eq(r.quality[2], 3)
	end,

	equipped_skills_ammo_and_numeric_pet_family = function()
		local C, api = setup()
		local items = { [0] = 134, [16] = 17, [17] = 23, [18] = 28 }
		local lines = { [43] = rank(43, 101, 105), [162] = rank(162, 0, 105), [226] = rank(226, 74, 105) }
		weapons(api, items, lines)
		api.C_PaperDollInfo = { GetInventorySlotInfo = function(slot) if slot == "AmmoSlot" then return 0 end end }
		api.UnitCreatureFamily = function(unit) if unit == "pet" then return "unused family", 34 end end
		local r = C.Capture()
		array(r.context, { -1, 0, 0, 134, 101, 0, 74, 34 })
		array(r.quality, { 0, 0, 1, 1 })
		items[0], items[17], items[18] = nil, 99, nil
		lines[43].maxRank = 0
		api.UnitCreatureFamily = function() return "unused family" end
		r = C.Capture()
		array(r.context, { -1, 0, 0, -1, -1, -1, -1, -1 })
		array(r.quality, { 0, 0, 2, 0 })
	end,

	no_skill_guessing_or_identity_bypass = function()
		local C, api = setup()
		local items = { [0] = 123, [16] = 14, [17] = 25, [18] = 29 }
		local lines = { [54] = rank(54, 0, 0), [173] = rank(55, 22, 50), [228] = rank(228, 91, 105) }
		weapons(api, items, lines)
		api.C_PaperDollInfo = { GetInventorySlotInfo = function() return 0 end }
		api.issecretvalue = function(v) return v == 91 or v == 123 end
		local calls = 0
		api.UnitCreatureFamily = function() calls = calls + 1; return nil, 91 end
		api.C_Secrets.ShouldUnitIdentityBeSecret = function(unit) return unit == "pet" end
		local r = C.Capture()
		array(r.context, { -1, 0, 0, -1, -1, -1, -1, -1 })
		array(r.quality, { 0, 0, 3, 3 })
		T.eq(calls, 0)
		api.C_Secrets.ShouldUnitIdentityBeSecret = function() return false end
		r = C.Capture()
		T.eq(calls, 1)
		T.eq(r.context[8], -1)
		T.eq(r.quality[4], 3)
	end,
}
