local T, RF = require("t"), require("recfix")
local function party()
	local R = RF.setup({ record = true, level = 23 })
	R.login()
	R.play(10)
	R.instance = true
	R.member("party1", "WARRIOR", 24, { role = "TANK", name = RF.NAMES[6] })
	R.wait(1)
	R.tick()
	return R
end
return {
	prior_consent_is_not_extended = function()
		local R = RF.setup({ db = { options = { record = true, recAsked = true } } })
		R.login()
		R.play(10)
		T.eq(R.ns.Record.On(), false)
		T.ok(R.ns.RecordUI.OptInShown())
		R.done()
	end,
	prior_refusal_still_suppresses_opt_in = function()
		local R = RF.setup({ db = { options = { record = false, recAsked = true } } })
		R.login()
		R.play(10)
		T.eq(R.ns.Record.On(), false)
		T.ok(not R.ns.RecordUI.OptInShown())
		R.done()
	end,
	old_code_still_confirms_only_the_old_blocks_after_reconsent = function()
		local R = party()
		RF.groupFight(R, {}, 3)
		R.all("g")[1].obs = nil
		local E = R.ns.RecordExport
		local parts = E.Export()
		local code = E.Last().code
		local char = R.ns.char
		R.done()
		R = RF.setup({ db = { options = { record = true, recAsked = true } }, char = char })
		R.login()
		R.play(10)
		E = R.ns.RecordExport
		T.eq(E.Json(E.Summary()), E.Json(E.Decode(table.concat(parts, "\n"))))
		R.U.button(R.ns.RecordUI.OptInFrame(), "Yes, record"):Click()
		R.instance = true
		R.member("party1", "WARRIOR", 24, { role = "TANK" })
		R.play(5)
		RF.groupFight(R, {}, 3)
		local mixed = E.Summary().groups
		T.eq(mixed.v, 2); T.eq(#mixed.fights, 2); T.eq(mixed.fights[1].obs, nil)
		T.ok(E.Confirm(code))
		local fresh = E.Summary().groups.fights
		T.eq(#fresh, 1); T.ok(fresh[1].obs)
		R.done()
	end,
	maximum_and_current_have_independent_read_status = function()
		local R = party()
		R.mana = 0
		local maxReads = 0
		_G.UnitPowerMax = function() maxReads = maxReads + 1; return 800 end
		C_Secrets.ShouldUnitPowerMaxBeSecret = function() return true end
		RF.groupFight(R, {}, 3, function(_, s)
			if s == 1 then
				T.eq(maxReads, 0)
				C_Secrets.ShouldUnitPowerMaxBeSecret = function() return false end
				_G.UnitPower = function() return nil end
			elseif s == 2 then _G.UnitPowerType = function() return nil end end
		end)
		local p = R.all("g")[1].obs.power
		T.eq(p[1][4], 0); T.eq(p[1][5], -1); T.eq(p[1][6], 0); T.eq(p[1][7], 2)
		T.eq(p[2][4], -1); T.eq(p[2][5], 800); T.eq(p[2][6], 4); T.eq(p[2][7], 0)
		T.eq(p[3][3], -1); T.eq(p[3][6], 5); T.eq(p[3][7], 5)
		R.done()
	end,
	zero_blocked_and_non_mana_are_distinct = function()
		local R = party()
		local calls = 0
		_G.UnitPower = function(_, kind) calls = calls + 1 return kind == 0 and 0 or 42 end
		RF.groupFight(R, {}, 4, function(_, s)
			if s == 1 then C_Secrets.ShouldUnitPowerBeSecret = function() return true end end
			if s == 2 then
				T.eq(calls, 1)
				C_Secrets.ShouldUnitPowerBeSecret = function() return false end
				_G.UnitPowerType = function() return 3 end
			elseif s == 3 then C_Secrets.ShouldUnitPowerBeSecret = function() error("restricted") end
			elseif s == 4 then C_Secrets.ShouldUnitPowerBeSecret = nil end
		end)
		local g = R.all("g")[1]
		local p = g.obs.power
		T.eq(p[1][4], 0); T.eq(p[1][6], 0)
		T.eq(p[2][4], -1); T.eq(p[2][6], 2); T.eq(p[2][5], 800)
		T.eq(p[3][3], 3); T.eq(p[3][4], 42); T.eq(g.mp.z, 0)
		T.eq(p[4][6], 3); T.eq(p[5][6], 1)
		T.eq(p[#p][2], 3); T.ok(p[#p][1] > 10 * g.d)
		R.done()
	end,
	sheet_change_and_mixed_history = function()
		local R = party()
		local E = R.ns.RecordExport
		RF.groupFight(R, {}, 4, function(_, s)
			if s == 1 then
				R.event("UNIT_SPELLCAST_SENT", "player", RF.NAMES[6], "Cast-test", 2061)
				R.event("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-test", 2061)
			elseif s == 2 then R.event("PLAYER_TALENT_UPDATE") end
		end)
		local first = E.Summary().groups.fights[1].obs
		T.eq(first.events[1][4], 2); T.eq(first.context[2], 1)
		R.play(10)
		RF.groupFight(R, {}, 4)
		local second = E.Summary().groups.fights[2].obs
		T.eq(second.context[2], 0); T.ok(second.context[1] > first.context[1])
		R.all("g")[1].obs = nil
		local mixed = E.Summary().groups
		T.eq(mixed.v, 2); T.eq(mixed.fights[1].obs, nil); T.eq(#mixed.fights, 2)
		R.all("g")[2].obs = nil
		T.eq(E.Summary().groups.v, 1)
		R.done()
	end,
	opt_out_discards_inflight_observations = function()
		local R = party()
		R.pullStart(); R.cast(139); R.ns.Options.Set("record", false); R.pullEnd()
		T.eq(#R.all("g"), 0)
		R.done()
	end,
	power_limit_preserves_legacy_last_value = function()
		local R = party()
		RF.groupFight(R, {}, 185, function(_, s) R.mana = s end)
		local g = R.all("g")[1]
		T.eq(#g.obs.power, 180); T.eq(g.obs.clip[1], 1); T.eq(g.mp.z, 185)
		R.done()
	end,
	batch_confirmation_keeps_unexported_fight = function()
		local R = party()
		local E = R.ns.RecordExport
		local b = R.blocks()[1]
		for i = 1, 2000 do b.c[i] = { t = i } end
		R.rec().cut = true
		R.ns.Record.Block().c[1] = { t = 2001 }
		RF.groupFight(R, {}, 3)
		local parts, more = E.Export()
		T.ok(more); T.eq(#E.Decode(table.concat(parts, "\n")).groups.fights, 0)
		T.ok(E.Confirm(E.CodeFor(parts[1]:match("^PSG1:[^:]+:(%x+):"))))
		local retained = E.Summary().groups.fights[1]
		T.eq(retained.obs.context[1], -1); T.eq(retained.obs.context[2], 1)
		R.done()
	end,
}
