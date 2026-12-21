-- Exercise the extra frame independently from the legacy SUCCEEDED listener.
local T = require("t")

local function setup()
	local r = { now = 100, registrations = {}, units = {
		player = { "Aster", "Blue", "HEALER" }, pet = { "Shadow" },
		party1 = { "Birch", "Blue", "TANK" }, party2 = { "Cedar", "Red", "DAMAGER" },
	} }
	local frame = {}
	function frame:RegisterUnitEvent(event, ...)
		local units = {}
		for i = 1, select("#", ...) do units[select(i, ...)] = true end
		r.registrations[event] = units
		return true
	end
	function frame:SetScript(_, handler) r.handler = handler end
	function frame:UnregisterAllEvents() r.registrations = {} end
	local env = {
		CreateFrame = function() r.created = true return frame end,
		GetTime = function() return r.now end,
		UnitExists = function(u) return r.units[u] ~= nil end,
		UnitName = function(u) return r.units[u][1] end,
		UnitFullName = function(u) return r.units[u][1], r.units[u][2] end,
		UnitGroupRolesAssigned = function(u) return r.units[u][3] end,
		issecretvalue = function(v) return v == "secret" or v == 4321 end,
		canaccessvalue = function(v) return v ~= "locked" and v ~= 1234 end,
		math = math, type = type, pcall = pcall, pairs = pairs, ipairs = ipairs,
	}
	local ns = {}
	local chunk = assert(loadfile("PoleSimGear/RecordEvents.lua"))
	setfenv(chunk, env)("PoleSimGear", ns)
	r.api, r.frame, r.capture = env, frame, ns.RecordEvents
	function r.start()
		r.obs = { events = {}, clip = { 0, 0 } }
		r.capture.Start(r.obs, r.now)
		return r.obs.events
	end
	function r.emit(kind, unit, ...)
		local event = "UNIT_SPELLCAST_" .. kind
		local units = r.registrations[event]
		if units and units[unit] then r.handler(frame, event, unit, ...) end
	end
	function r.sent(target, guid, id) r.emit("SENT", "player", target, guid, id) end
	function r.cast(target, guid, id)
		r.sent(target, guid, id)
		r.emit("SUCCEEDED", "player", guid, id)
	end
	return r
end

local function row(got, ...)
	T.ok(got, "missing event")
	T.eq(#got, 5)
	for i = 1, 5 do T.eq(got[i], (select(i, ...)), "event column " .. i) end
	for k, v in pairs(got) do
		T.ok(type(k) == "number" and k >= 1 and k <= 5 and k % 1 == 0)
		T.ok(type(v) == "number" and v % 1 == 0, "no free strings or GUIDs")
	end
end

return {
	only_active_fight_can_receive_casts = function()
		local r = setup()
		T.ok(not r.created)
		r.capture.Stop()
		r.sent("Aster", "before", 139)
		local rows = r.start()
		r.emit("SUCCEEDED", "player", "before", 139)
		row(rows[1], 0, 1, 139, 0, 0)
		r.sent("Birch", "pending", 2061)
		local old = r.handler
		r.capture.Stop()
		T.eq(next(r.registrations), nil)
		T.eq(r.handler, nil)
		old(r.frame, "UNIT_SPELLCAST_SUCCEEDED", "player", "pending", 2061)
		T.eq(#rows, 1)
		rows = r.start()
		r.emit("SUCCEEDED", "player", "pending", 2061)
		row(rows[1], 0, 1, 2061, 0, 0)
		r.sent("Birch", "again", 2061)
		local nextRows = r.start()
		r.emit("SUCCEEDED", "player", "again", 2061)
		row(nextRows[1], 0, 1, 2061, 0, 0)
		T.eq(#rows, 1)
	end,

	forever_payloads_have_no_failure_reason = function()
		local r = setup()
		local rows = r.start()
		r.sent("Aster", "self", 139)
		r.sent("Birch", "tank", 2061)
		r.sent("Cedar", "other", 2050)
		r.sent("Shadow", "pet", 136)
		r.now = 100.36
		r.emit("FAILED", "player", "tank", 2061, 4)
		r.emit("INTERRUPTED", "player", "other", 2050, "interrupter-guid", 3)
		r.emit("FAILED_QUIET", "player", "pet", 136, "out of range")
		r.emit("SUCCEEDED", "pet", "self", 139)
		r.now = 101
		r.emit("SUCCEEDED", "player", "self", 139)
		r.emit("FAILED", "pet", "pet-2", 123)
		r.handler(r.frame, "UNIT_SPELLCAST_SUCCEEDED", "party1", "ally", 139)
		r.handler(r.frame, "UNIT_SPELLCAST_INTERRUPTED", "pet", "other", 2050)
		T.eq(#rows, 5)
		row(rows[1], 4, 2, 2061, 2, 0)
		row(rows[2], 4, 3, 2050, 3, 0)
		row(rows[3], 4, 2, 136, 4, 0)
		row(rows[4], 4, 4, 139, 0, 0)
		row(rows[5], 10, 1, 139, 1, 0)
	end,

	exact_unambiguous_roster_match_at_send_time_only = function()
		local r = setup()
		local rows = r.start()
		r.units.party3 = { "Birch", "Red", "HEALER" }
		r.cast("Birch", "ambiguous", 2061)
		r.cast("Birch-Blue", "blue", 2061)
		r.cast("Birch-Red", "red", 2061)
		r.cast("Birch-Other", "wrong", 2061)
		r.units.partypet1 = { "Shadow" }
		r.cast("Shadow", "pets", 2061)
		r.cast("", "blank", 2061)
		r.cast("NotInParty", "missing", 2061)
		r.sent("Cedar", "changed", 2061)
		r.units.party2[3] = "TANK"
		r.emit("SUCCEEDED", "player", "changed", 2061)
		for i, role in ipairs({ 0, 2, 3, 0, 0, 0, 0, 3 }) do row(rows[i], 0, 1, 2061, role, 0) end
	end,

	bounded_pending_casts_and_single_use_correlation = function()
		local r = setup()
		local rows = r.start()
		for i = 1, 100 do r.sent("Aster", "cast-" .. i, 139) end
		r.emit("SUCCEEDED", "player", "cast-1", 139)
		r.emit("SUCCEEDED", "player", "cast-100", 139)
		r.emit("SUCCEEDED", "player", "cast-100", 139)
		r.sent("Birch", "duplicate", 139)
		r.cast("Aster", "duplicate", 139)
		r.sent("Aster", "rank", 139)
		r.emit("SUCCEEDED", "player", "rank", 6074)
		r.emit("SUCCEEDED", "player", "rank", 139)
		r.now = 130
		r.emit("SUCCEEDED", "player", "cast-99", 139)
		for i, role in ipairs({ 0, 1, 0, 0, 0, 0, 0 }) do
			row(rows[i], i == 7 and 300 or 0, 1, i == 5 and 6074 or 139, role, 0)
		end
	end,

	restricted_payloads_never_supply_an_id_or_target = function()
		local r = setup()
		local rows = r.start()
		r.handler(r.frame, "UNIT_SPELLCAST_SUCCEEDED", "secret", "g", 139)
		for i, id in ipairs({ 4321, 1234, 0, 1.5, 10000001, "139", math.huge, 0/0 }) do
			r.cast("Birch", "bad-" .. i, id)
			row(rows[i], 0, 1, -1, 0, 0)
		end
		r.cast("secret", "a", 139)
		r.cast("Birch", "secret", 139)
		r.units.party1[3] = "locked"
		r.cast("Birch", "b", 139)
		r.units.party1[1] = "secret"
		r.cast("Aster", "c", 139)
		r.api.UnitName = function() error("unreadable") end
		r.cast("Aster", "d", 139)
		for i = 9, 13 do row(rows[i], 0, 1, 139, 0, 0) end
		r.now = 4321
		r.emit("SUCCEEDED", "player", "clock", 139)
		T.eq(#rows, 13)
	end,

	missing_api_or_guard_never_leaves_a_listener = function()
		local r = setup()
		r.start()
		r.api.canaccessvalue = nil
		r.start()
		T.eq(next(r.registrations), nil)
		r = setup()
		r.api.issecretvalue = function() error("blocked") end
		r.start()
		T.eq(next(r.registrations), nil)
		r = setup()
		r.frame.RegisterUnitEvent = nil
		r.start()
		T.eq(next(r.registrations), nil)
		T.eq(r.handler, nil)
		r = setup()
		local register = r.frame.RegisterUnitEvent
		function r.frame:RegisterUnitEvent(event, ...)
			if event == "UNIT_SPELLCAST_INTERRUPTED" then error("unsupported") end
			return register(self, event, ...)
		end
		r.start()
		T.eq(next(r.registrations), nil)
		T.eq(r.handler, nil)
	end,

	cap_and_offsets_are_independent_of_power = function()
		local r = setup()
		local rows = r.start()
		r.now = 101
		r.emit("SUCCEEDED", "player", "first", 1)
		r.now = 100
		r.emit("SUCCEEDED", "player", "rewound", 2)
		r.now = 100101
		r.emit("SUCCEEDED", "player", "late", 3)
		T.eq(#rows, 1)
		r.now = 100100
		for i = 2, 179 do r.emit("SUCCEEDED", "pet", "g", i) end
		T.eq(r.obs.clip[2], 0)
		r.emit("SUCCEEDED", "player", "last", 10000000)
		r.emit("SUCCEEDED", "player", "extra", 139)
		T.eq(#rows, 180)
		row(rows[180], 1000000, 1, 10000000, 0, 0)
		T.eq(r.obs.clip[1], 0)
		T.eq(r.obs.clip[2], 1)
		T.eq(next(r.registrations), nil)
		T.eq(r.handler, nil)
	end,
}
