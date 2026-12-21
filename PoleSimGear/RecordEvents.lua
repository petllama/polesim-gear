-- Extra dungeon observations only. Record.lua owns the opt-in gate and the legacy cast counter.
local _, ns = ...
local Events = {}
ns.RecordEvents = Events

local LIMIT, PENDING, LIFETIME = 180, 8, 15
local units = { "player", "pet", "party1", "party2", "party3", "party4",
	"partypet1", "partypet2", "partypet3", "partypet4" }
local kinds = {
	UNIT_SPELLCAST_SUCCEEDED = 1, UNIT_SPELLCAST_FAILED = 2,
	UNIT_SPELLCAST_FAILED_QUIET = 2, UNIT_SPELLCAST_INTERRUPTED = 3,
}
local frame, obs, start, pending, slot

-- Both guards are in Forever. Never inspect even the type of a rejected value.
local function public(v)
	local ok, secret = pcall(issecretvalue, v)
	if not ok or secret ~= false then return nil end
	local accessible, allowed = pcall(canaccessvalue, v)
	if accessible and allowed == true then return v end
	return nil
end

local function read(fn, ...)
	local ok, v = pcall(fn, ...)
	if ok then return public(v) end
	return nil
end

local function text(v)
	v = public(v)
	if type(v) == "string" and v ~= "" then return v end
end

local function spellID(v)
	v = public(v)
	if type(v) == "number" and v >= 1 and v <= 10000000 and v % 1 == 0 then return v end
	return -1
end

-- Resolve the SENT name immediately. An unreadable member could be a second match.
-- Other players' pets can make a name ambiguous but are not the player's pet.
local function targetRole(target)
	if not target or target == UNKNOWNOBJECT or target == UNKNOWN then return 0 end
	local short, server = target:match("^([^%-]+)%-(.+)$")
	local match
	for i, unit in ipairs(units) do
		local exists = read(UnitExists, unit)
		if exists == true then
			local ok, name, realm = pcall(server and UnitFullName or UnitName, unit)
			name = ok and text(name)
			if not name or name == UNKNOWNOBJECT or name == UNKNOWN then return 0 end
			if server and short == name then
				realm = text(realm)
				if not realm then return 0 end
			end
			if target == name or (short == name and server == realm) then
				if match or i > 6 then return 0 end
				match = unit
			end
		elseif exists ~= false then
			return 0
		end
	end
	if not match then return 0 end
	if match == "player" then return 1 end
	if match == "pet" then return 4 end
	local role = read(UnitGroupRolesAssigned, match)
	if role == "TANK" then return 2 end
	if role == "DAMAGER" or role == "HEALER" or role == "NONE" then return 3 end
	return 0
end

-- A short ring for overlapping casts. Never put names or cast GUIDs in obs. A duplicate
-- SENT, mismatched rank, expired entry or second outcome cannot supply a target.
local function findCast(guid, now)
	for _, cast in ipairs(pending) do
		if cast.guid and now - cast.at > LIFETIME then cast.guid = nil end
		if cast.guid == guid then return cast end
	end
end

local function sent(now, target, guid, id)
	guid = text(guid)
	if not guid then return end
	local cast = findCast(guid, now)
	if cast then cast.role = 0 return end
	id = spellID(id)
	local role = id ~= -1 and targetRole(text(target)) or 0
	slot = slot % PENDING + 1
	cast = pending[slot] or {}
	cast.guid, cast.at, cast.id, cast.role = guid, now, id, role
	pending[slot] = cast
end

local function outcome(now, guid, id)
	guid = text(guid)
	local cast = guid and findCast(guid, now)
	if not cast then return 0 end
	cast.guid = nil
	if id == cast.id and now >= cast.at then return cast.role end
	return 0
end

local function onEvent(_, event, unit, a, b, c)
	if not obs then return end
	unit = public(unit)
	local kind = kinds[event]
	if unit == "pet" and kind == 1 then kind = 4
	elseif unit ~= "player" then return end
	local now = read(GetTime)
	if type(now) ~= "number" or not (now >= start and now - start <= 100000) then return end
	if event == "UNIT_SPELLCAST_SENT" then return sent(now, a, b, c) end
	if not kind then return end
	local rows = obs.events
	local offset = math.floor((now - start) * 10 + 0.5)
	if #rows > 0 and offset < rows[#rows][1] then return end
	local id = spellID(b)
	local role = kind == 4 and 0 or outcome(now, a, id)
	-- Forever 16001 UnitDocumentation: FAILED/FAILED_QUIET append castBarID, not an error;
	-- INTERRUPTED appends interruptedBy and castBarID. No cast-linked reason is provided.
	rows[#rows + 1] = { offset, kind, id, role, 0 }
	if #rows == LIMIT then
		obs.clip[2] = 1
		Events.Stop()
	end
end

function Events.Stop()
	if not obs then return end
	obs, start, pending, slot = nil, nil, nil, nil
	frame:SetScript("OnEvent", nil)
	frame:UnregisterAllEvents()
end

local function register(event, ...)
	local ok, registered = pcall(frame.RegisterUnitEvent, frame, event, ...)
	return ok and registered ~= false
end

function Events.Start(observations, at)
	Events.Stop()
	at = public(at)
	if type(at) ~= "number" or #observations.events >= LIMIT then return end
	frame = frame or CreateFrame("Frame")
	if not frame.RegisterUnitEvent or not frame.UnregisterAllEvents then return end
	obs, start, pending, slot = observations, at, {}, 0
	frame:SetScript("OnEvent", onEvent)
	if not register("UNIT_SPELLCAST_SENT", "player") then return Events.Stop() end
	for event, kind in pairs(kinds) do
		if kind == 1 then
			if not register(event, "player", "pet") then return Events.Stop() end
		elseif not register(event, "player") then
			return Events.Stop()
		end
	end
end
