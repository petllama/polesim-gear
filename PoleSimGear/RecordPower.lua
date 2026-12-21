-- Dungeon observations. Check the resource-specific restriction before calling the getter.
local _, ns = ...
local P = {}
ns.RecordPower = P

-- Status: 0 measured (including zero), 1 missing API, 2 restricted, 3 error, 4 invalid, 5 no power type.
local function read(fn, ...)
	if type(fn) ~= "function" or not issecretvalue or not canaccessvalue then return nil, 1 end
	local ok, value = pcall(fn, ...)
	if not ok then return nil, 3 end
	local checked, secret = pcall(issecretvalue, value)
	if not checked or secret ~= false then return nil, 2 end
	local allowed, accessible = pcall(canaccessvalue, value)
	if not allowed or accessible ~= true then return nil, 2 end
	return value, 0
end
local function integer(v, limit)
	return type(v) == "number" and v >= 0 and v <= limit and v % 1 == 0 and v or nil
end
local function resource(kind, maximum)
	if not kind then return nil, 5 end
	local guard = maximum and "ShouldUnitPowerMaxBeSecret" or "ShouldUnitPowerBeSecret"
	local blocked, status = read(C_Secrets and C_Secrets[guard], "player", kind)
	if status ~= 0 then return nil, status end
	if blocked ~= false then return nil, blocked == true and 2 or 4 end
	local getter = maximum and "UnitPowerMax" or "UnitPower"
	local value, code = read(_G[getter], "player", kind)
	if code ~= 0 then return nil, code end
	if not integer(value, 1e9) then return nil, 4 end
	return value, 0
end
function P.ManaMax() return (resource(0, true)) end
local function flag(v)
	if v == true then return 1 end
	if v == false then return 0 end
	return -1
end
-- Phase 0 opens a fight; 1 in combat, 2 quiet, 3 closing. Legacy mana continues after the
-- active resource timeline fills and when a form changes the active resource.
function P.Sample(f, t, phase)
	f.sampleAt = t
	local obs, mp = f.rec.obs, f.rec.mp
	local kind = integer(read(UnitPowerType, "player"), 30)
	local current, status = resource(kind, false)
	local mana = current
	if kind ~= 0 then mana = resource(0, false) end
	if mana then
		if #mp.c < ns.Record.GROUP_SAMPLES then mp.c[#mp.c + 1] = mana end
		if mp.a == -1 then mp.a = mana end
		mp.z = mana
	elseif not f.rec.f:find("p", 1, true) then
		f.rec.f = f.rec.f .. "p"
	end
	if #obs.power >= 180 then obs.clip[1] = 1 return end
	local maximum, maxStatus = resource(kind, true)
	if phase == 0 then
		if kind ~= 0 then mp.mx = P.ManaMax() or 0 else mp.mx = maximum or 0 end
	end
	local pet = flag(read(UnitExists, "pet"))
	local combat = pet == 1 and flag(read(UnitAffectingCombat, "pet")) or -1
	local offset = math.min(1e6, math.max(0, math.floor((t - f.at) * 10 + 0.5)))
	obs.power[#obs.power + 1] = { offset, phase, kind or -1, current or -1, maximum or -1,
		status, maxStatus, integer(read(GetShapeshiftForm), 100) or -1, pet, combat }
end
