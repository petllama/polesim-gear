-- Called by the opt-in recorder out of combat. Only public numeric IDs and ranks leave this file.
local _, ns = ...
local Context = {}
ns.RecordContext = Context

local UNAVAILABLE, COMPLETE, PARTIAL, RESTRICTED = 0, 1, 2, 3
local UNKNOWN, MAX_ID = -1, 10000000
local MAX_BUFFS, MAX_KNOWN = 40, 160
local MAX_LINES, MAX_SLOTS = 32, 1024 -- bound work even with missing/overlapping skill lines

-- Forever's access predicates must succeed before even a nil test. A public table may
-- still have secret contents; check the container before indexing, then the field itself.
local function guard(fn, value, expected)
	local ok, result = pcall(fn, value)
	return ok and result == expected
end

local function public(value)
	if not guard(issecretvalue, value, false) or not guard(canaccessvalue, value, true) then return nil, RESTRICTED end
	if type(value) == "table" and (not guard(issecrettable, value, false) or not guard(canaccesstable, value, true)) then
		return nil, RESTRICTED
	end
	return value, COMPLETE
end

local function read(fn, ...)
	if type(fn) ~= "function" then return nil, UNAVAILABLE end
	local ok, value = pcall(fn, ...)
	if not ok then return nil, PARTIAL end
	return public(value)
end

local function get(row, key) return row[key] end
local function integer(v, lo, hi) return type(v) == "number" and v >= lo and v <= hi and v % 1 == 0 end
local function validID(v) return integer(v, 1, MAX_ID) end

local function allowed(fn, ...)
	local blocked, status = read(fn, ...)
	if status ~= COMPLETE then return status end
	if blocked ~= false then return RESTRICTED end
	return COMPLETE
end

local function outOfCombat()
	if type(issecretvalue) ~= "function" or type(canaccessvalue) ~= "function" then return UNAVAILABLE end
	local status = allowed(InCombatLockdown)
	if status ~= COMPLETE then return status end
	return allowed(UnitAffectingCombat, "player")
end

local function aura(getter, index)
	local status = allowed(C_Secrets.ShouldUnitAuraIndexBeSecret, "player", index, "HELPFUL")
	if status ~= COMPLETE then return nil, status, status == PARTIAL end
	local row, s = read(getter, "player", index, "HELPFUL")
	if s ~= COMPLETE then return nil, s, s == PARTIAL end
	if row == nil then return nil, COMPLETE, true end
	if type(row) ~= "table" then return nil, PARTIAL end
	local id, q = read(get, row, "spellId")
	if not validID(id) then return nil, math.max(q, PARTIAL) end
	local visible = allowed(C_Secrets.ShouldSpellAuraBeSecret, id)
	if visible ~= COMPLETE then return nil, visible end
	return id, COMPLETE
end

local function buffs()
	local getter = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
	if type(getter) ~= "function" or not C_Secrets or type(C_Secrets.ShouldUnitAuraIndexBeSecret) ~= "function"
		or type(C_Secrets.ShouldSpellAuraBeSecret) ~= "function" then return {}, UNAVAILABLE end
	local status = allowed(C_Secrets.ShouldAurasBeSecret)
	if status ~= COMPLETE then return {}, status end
	local ids, seen = {}, {}
	for i = 1, MAX_BUFFS do
		local id, s, done = aura(getter, i)
		status = math.max(status, s)
		if done then break end
		if id and not seen[id] then seen[id], ids[#ids + 1] = true, id end
		if i == MAX_BUFFS then status = math.max(status, PARTIAL) end
	end
	table.sort(ids)
	return ids, status
end

function Context.Buffs()
	local status = outOfCombat()
	if status ~= COMPLETE then return {}, status end
	return buffs()
end

-- Use the same highest-rank predicate as Camelot's action buttons. Neither increasing
-- spell IDs nor localized labels reliably describe ranks. Never substitute actionID.
local function learned(book, slot, bank, spellType)
	local row, status = read(book.GetSpellBookItemInfo, slot, bank)
	if type(row) ~= "table" then return nil, math.max(status, PARTIAL) end
	local kind, s = read(get, row, "itemType")
	if not integer(kind, 0, 4) then return nil, math.max(s, PARTIAL) end
	if kind ~= spellType then return nil, COMPLETE end
	local off, o = read(get, row, "isOffSpec")
	if type(off) ~= "boolean" then return nil, math.max(o, PARTIAL) end
	if off then return nil, COMPLETE end
	local id, a = read(get, row, "spellID")
	if not validID(id) then return nil, math.max(a, PARTIAL) end
	local highest, h = read(C_ActionBar.IsHighestSpellRank, id)
	if type(highest) ~= "boolean" then return nil, math.max(h, PARTIAL) end
	if not highest then return nil, COMPLETE end
	local known, k = read(book.IsSpellKnown, id, bank)
	if type(known) ~= "boolean" then return nil, math.max(k, PARTIAL) end
	if known then return id, COMPLETE end
	return nil, COMPLETE
end

local function spellbook()
	local book = C_SpellBook
	local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
	local spellType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
	if not bank or not spellType or not book or type(book.GetSpellBookSkillLineInfo) ~= "function"
		or type(book.GetSpellBookItemInfo) ~= "function" or type(book.IsSpellKnown) ~= "function"
		or not C_ActionBar or type(C_ActionBar.IsHighestSpellRank) ~= "function" then return {}, UNAVAILABLE end
	local count, status = read(book.GetNumSpellBookSkillLines)
	if status ~= COMPLETE then return {}, status end
	if not integer(count, 0, MAX_ID) then return {}, UNAVAILABLE end
	if count > MAX_LINES then status = PARTIAL end
	local ids, seen, remaining = {}, {}, MAX_SLOTS
	for i = 1, math.min(count, MAX_LINES) do
		local line, s = read(book.GetSpellBookSkillLineInfo, i)
		if type(line) == "table" then
			local offset, a = read(get, line, "itemIndexOffset")
			local n, b = read(get, line, "numSpellBookItems")
			if integer(offset, 0, MAX_ID) and integer(n, 0, MAX_ID) then
				for slot = offset + 1, offset + n do
					if remaining == 0 or #ids == MAX_KNOWN then
						status = math.max(status, PARTIAL)
						break
					end
					remaining = remaining - 1
					local id, q = learned(book, slot, bank, spellType)
					status = math.max(status, q)
					if id and not seen[id] then seen[id], ids[#ids + 1] = true, id end
				end
			else
				status = math.max(status, a, b, PARTIAL)
			end
		else
			status = math.max(status, s, PARTIAL)
		end
	end
	table.sort(ids)
	return ids, status
end

-- Camelot PaperDollFrameStats: item weapon subclass -> skill line. Fists use the
-- Unarmed rank. Report worn weapons only, not form overrides or inferred training.
local weaponLine = {
	[0] = 44, [1] = 172, [2] = 45, [3] = 46, [4] = 54, [5] = 160, [6] = 229, [7] = 43,
	[8] = 55, [10] = 136, [13] = 162, [15] = 173, [16] = 176, [18] = 226, [19] = 228,
}

local function skill(slot)
	local id, status = read(GetInventoryItemID, "player", slot)
	if id == nil then return UNKNOWN, status end
	if not validID(id) then return UNKNOWN, PARTIAL end
	local ok, _, _, _, _, _, class, subclass = pcall(C_Item.GetItemInfoInstant, id)
	if not ok then return UNKNOWN, PARTIAL end
	class, status = public(class)
	if not integer(class, 0, 255) then return UNKNOWN, math.max(status, PARTIAL) end
	if class ~= 2 then return UNKNOWN, COMPLETE end -- shield, held item or relic
	subclass, status = public(subclass)
	local line = integer(subclass, 0, 255) and weaponLine[subclass]
	if not line then return UNKNOWN, math.max(status, PARTIAL) end
	local row, s = read(C_SkillInfo.GetSkillLineInfoByID, line)
	if type(row) ~= "table" then return UNKNOWN, math.max(s, PARTIAL) end
	local key, a = read(get, row, "skillID")
	local header, b = read(get, row, "isHeader")
	local rank, c = read(get, row, "rank")
	local cap, d = read(get, row, "maxRank")
	if key ~= line or header ~= false or not integer(cap, 1, 10000) or not integer(rank, 0, cap) then
		return UNKNOWN, math.max(PARTIAL, a, b, c, d)
	end
	return rank, COMPLETE -- modifier and tempPoints are separate fields, not added to rank
end

local function skills(context)
	if type(GetInventoryItemID) ~= "function" or not C_Item or type(C_Item.GetItemInfoInstant) ~= "function"
		or not C_SkillInfo or type(C_SkillInfo.GetSkillLineInfoByID) ~= "function" then return UNAVAILABLE end
	local status = COMPLETE
	for slot = 16, 18 do
		local rank, s = skill(slot)
		context[slot - 11] = rank
		status = math.max(status, s)
	end
	return status
end

local function ammo()
	local slot = read(C_PaperDollInfo and C_PaperDollInfo.GetInventorySlotInfo, "AmmoSlot")
	if not integer(slot, 0, 255) then return UNKNOWN end
	local id = read(GetInventoryItemID, "player", slot)
	return validID(id) and id or UNKNOWN
end

local function family()
	if type(UnitCreatureFamily) ~= "function" then return UNKNOWN, UNAVAILABLE end
	local status = allowed(C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret, "pet")
	if status ~= COMPLETE then return UNKNOWN, status end
	local ok, _, id = pcall(UnitCreatureFamily, "pet")
	if not ok then return UNKNOWN, PARTIAL end
	id, status = public(id)
	if status ~= COMPLETE then return UNKNOWN, status end
	if not validID(id) then return UNKNOWN, UNAVAILABLE end
	return id, COMPLETE
end

function Context.Capture()
	local context = { UNKNOWN, 0, 0, UNKNOWN, UNKNOWN, UNKNOWN, UNKNOWN, UNKNOWN }
	local status = outOfCombat()
	if status ~= COMPLETE then
		return { context = context, buffs = {}, known = {}, quality = { status, status, status, status } }
	end
	local helpful, b = buffs()
	local known, k = spellbook()
	context[4] = ammo()
	local s = skills(context)
	local pet, p = family()
	context[8] = pet
	return { context = context, buffs = helpful, known = known, quality = { b, k, s, p } }
end
