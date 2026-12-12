-- The leveling recorder (Record.lua): opt-in, what it records from the client's events, what it never
-- records, the storage cap and the active-play clock.
local T = require("t")
local RF = require("recfix")

local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

return {
	opt_in_is_asked_once_and_nothing_is_recorded_before_yes = function()
		local R = RF.setup()
		R.login()
		R.wait(10)
		R.tick()
		local ui = R.ns.RecordUI
		T.ok(ui.OptInShown(), "the opt-in dialog shows on the first load")
		T.ok(R.U.texts(ui.OptInFrame()):find("Help improve PoleSim's gear weights?", 1, true), "title")
		R.fight(20, { { 448, 12, "Beast", false, 50 } }, { 116 })
		T.eq(#R.all("p"), 0, "no pull recorded before the answer")
		R.U.button(ui.OptInFrame(), "Yes, record"):Click()
		T.ok(not ui.OptInShown(), "closed after the answer")
		T.eq(R.ns.Options.Get("record"), true, "recording on")
		T.eq(R.ns.Options.Get("recAsked"), true, "asked")
		R.fight(20, { { 448, 12, "Beast", false, 50 } }, { 116 })
		T.eq(#R.all("p"), 1, "recorded after yes")
		R.done()
		-- next login (same account): no question
		local R2 = RF.setup({ db = R.db })
		R2.login()
		R2.wait(10)
		R2.tick()
		T.ok(not R2.ns.RecordUI.OptInShown(), "asked only once")
		R2.done()
	end,

	no_thanks_keeps_recording_off_and_never_asks_again = function()
		local R = RF.setup()
		R.login()
		R.wait(10)
		R.tick()
		R.U.button(R.ns.RecordUI.OptInFrame(), "No thanks"):Click()
		T.eq(R.ns.Options.Get("record"), false)
		T.eq(R.ns.Options.Get("recAsked"), true)
		R.fight(20, { { 448, 12, "Beast", false, 50 } })
		T.eq(#R.all("p"), 0, "nothing recorded")
		R.done()
	end,

	opt_in_waits_for_a_calm_moment = function()
		local R = RF.setup()
		R.login()
		R.combat = true
		R.wait(10)
		R.tick()
		T.ok(not R.ns.RecordUI.OptInShown(), "not in combat")
		R.combat = false
		R.wait(5)
		R.tick()
		T.ok(R.ns.RecordUI.OptInShown(), "after combat")
		R.done()
	end,

	a_pull_records_mobs_kills_xp_and_casts = function()
		local R = RF.setup({ record = true })
		R.login()
		R.play(30)
		R.fight(24, { { 448, 13, "Beast", false, 60 }, { 257, 12, "Humanoid", true, 45 } }, { 116, 116, 168 })
		local p = R.all("p")
		T.eq(#p, 1, "one pull")
		p = p[1]
		T.near(p.e - p.s, 24, 1.5, "fight length")
		T.eq(p.n, 2, "two mobs engaged")
		T.eq(#p.m, 2, "each mob described")
		T.eq(p.m[1][1], 448, "npc id from the GUID")
		T.eq(p.m[1][2], 13, "mob level")
		T.eq(p.m[1][3], "Beast", "creature type")
		T.eq(p.m[1][4], 0, "not a caster")
		T.eq(p.m[2][4], 1, "a caster (mana)")
		T.eq(#p.k, 2, "two kills")
		T.eq(p.k[1][3], 60, "XP of the first kill from the XP line")
		T.eq(p.k[2][3], 45, "XP of the second")
		T.eq(p.c[116], 2, "casts per spell id")
		T.eq(p.c[168], 1)
		T.eq(p.l, 12, "player level")
		R.done()
	end,

	the_gap_between_pulls_is_end_to_next_start = function()
		local R = RF.setup({ record = true })
		R.login()
		R.fight(10, { { 448, 12, "Beast", false, 50 } })
		R.play(17) -- R.fight waits 3 s after the end
		R.fight(10, { { 448, 12, "Beast", false, 50 } })
		local p = R.all("p")
		T.eq(#p, 2)
		T.near(p[2].g, 20, 1.5, "gap")
		T.near(p[2].s - p[1].e, 20, 1.5)
		R.done()
	end,

	the_opener_cast_just_before_combat_counts_for_the_pull = function()
		local R = RF.setup({ record = true })
		R.login()
		R.play(20)
		R.cast(116)
		R.wait(1)
		R.fight(10, { { 448, 12, "Beast", false, 50 } }, { 116 })
		T.eq(R.all("p")[1].c[116], 2, "opener + the cast in the fight")
		R.done()
	end,

	a_character_snapshot_at_login_and_every_level_up = function()
		local R = RF.setup({ record = true })
		R.U.equipped[1] = "|cff1eff00|Hitem:1234:15:0:0:0:0:0:0:12:0:0:0:1:2045|h[Cap of the Owl]|h|r"
		R.login()
		R.play(20)
		local c = R.all("c")
		T.eq(#c, 1, "one snapshot after login")
		c = c[1]
		T.eq(c.l, 12)
		T.eq(c.cls, "PRIEST")
		T.eq(c.race, "Scourge")
		T.eq(c.st[1][1], 11, "base Strength")
		T.eq(c.st[5][2], 25, "effective Spirit")
		T.eq(c.hp, 500, "max health")
		T.eq(c.mp, 800, "max mana")
		T.eq(c.ar, 320, "armor (effective)")
		T.eq(c.ap, 45, "attack power base + buffs")
		T.eq(c.sp[6], 25, "shadow spell power")
		T.eq(c.heal, 12)
		T.near(c.cr, 5.25, 1e-9, "melee crit")
		T.near(c.scr[6], 3.75, 1e-9, "spell crit per school")
		T.near(c.mr[1], 8.5, 1e-9, "mana regen out of combat")
		T.near(c.mr[2], 1.25, 1e-9, "mana regen while casting")
		T.near(c.wp[3], 2.6, 1e-9, "main hand speed")
		T.near(c.wp[9], 2.0, 1e-9, "ranged speed")
		T.eq(c.it[1], "1:1234:15:2045", "slot:item:enchant:suffix bonus")
		R.event("PLAYER_LEVEL_UP", 13)
		R.level = 13
		R.wait(4)
		R.tick()
		c = R.all("c")
		T.eq(#c, 2, "a snapshot after the level up")
		T.eq(c[2].l, 13)
		local x = R.all("x")
		T.eq(x[#x].w, "l", "xp mark at the level up")
		R.done()
	end,

	snapshots_wait_for_the_end_of_combat = function()
		local R = RF.setup({ record = true })
		R.login()
		R.combat = true
		R.event("PLAYER_REGEN_DISABLED")
		R.wait(20)
		R.tick()
		T.eq(#R.all("c"), 0, "none in combat")
		R.combat = false
		R.event("PLAYER_REGEN_ENABLED")
		R.wait(5)
		R.tick()
		T.eq(#R.all("c"), 1, "after combat")
		R.done()
	end,

	a_meal_records_its_length_and_aura_duration = function()
		local R = RF.setup({ record = true })
		R.login()
		R.play(20)
		R.auras[1] = { name = "Drink", duration = 30, expirationTime = R.now + 30, spellId = 1133 }
		R.event("UNIT_AURA", "player")
		R.wait(18)
		R.auras[1] = nil
		R.event("UNIT_AURA", "player")
		local m = R.all("m")
		T.eq(#m, 1)
		T.eq(m[1].k, "d", "drink")
		T.near(m[1].d, 18, 0.2, "seconds")
		T.eq(m[1].a, 30, "the aura's duration")
		T.eq(m[1].i, nil, "not interrupted")
		R.done()
	end,

	a_pull_interrupting_a_meal_is_flagged = function()
		local R = RF.setup({ record = true })
		R.login()
		R.play(20)
		R.auras[1] = { name = "Food", duration = 24, expirationTime = R.now + 24, spellId = 1131 }
		R.event("UNIT_AURA", "player")
		R.wait(6)
		R.fight(10, { { 448, 12, "Beast", false, 50 } })
		local m = R.all("m")
		T.eq(#m, 1)
		T.eq(m[1].k, "f")
		T.eq(m[1].i, 1, "interrupted by the pull")
		T.ok(R.all("p")[1].f:find("a"), "the pull follows a meal")
		R.done()
	end,

	a_death_records_its_context_and_the_time_to_the_next_pull = function()
		local R = RF.setup({ record = true })
		R.login()
		R.play(20)
		local a = R.mob("target", 448, 14, "Beast", false)
		local b = R.mob("nameplate2", 449, 13, "Beast", false)
		R.pullStart()
		R.tick()
		R.wait(15)
		R.event("PLAYER_DEAD")
		R.combat = false
		R.event("PLAYER_REGEN_ENABLED")
		R.units = {}
		R.wait(60)
		R.event("PLAYER_ALIVE")
		R.wait(30)
		R.event("PLAYER_UNGHOST")
		R.play(20)
		R.fight(10, { { 448, 12, "Beast", false, 50 } })
		local d = R.all("d")
		T.eq(#d, 1)
		d = d[1]
		T.eq(d.l, 12, "level")
		T.eq(d.n, 2, "mobs")
		T.eq(table.concat(d.ml, ","), "14,13", "mob levels")
		T.near(d.f, 15, 1.5, "fight so far")
		T.near(d.r, 90, 1.5, "dead to alive")
		T.near(d.nx, 110, 2, "death to the next pull")
		T.ok(R.all("p")[1].f:find("d"), "the pull is flagged died")
		T.eq(a.guid ~= nil and b.guid ~= nil, true)
		R.done()
	end,

	afk_and_long_pauses_are_not_active_play = function()
		local R = RF.setup({ record = true })
		R.login()
		R.play(600)
		local before = R.ns.Record.ActiveSeconds()
		T.near(before, 600, 15, "ten minutes of play")
		R.afk = true
		R.event("PLAYER_FLAGS_CHANGED", "player")
		R.wait(900)
		R.tick()
		R.afk = false
		R.event("PLAYER_FLAGS_CHANGED", "player")
		R.play(60)
		T.near(R.ns.Record.ActiveSeconds() - before, 60, 15, "AFK left out")
		-- an idle pause without the flag (no input, combat or movement for 5 minutes)
		local mid = R.ns.Record.ActiveSeconds()
		R.wait(300)
		R.tick()
		R.play(60)
		T.near(R.ns.Record.ActiveSeconds() - mid, 60, 15, "the idle pause left out")
		local k = R.all("k")
		T.eq(#k, 2, "two pauses over 2 minutes recorded")
		R.done()
	end,

	xp_marks_at_login_and_session_end = function()
		local R = RF.setup({ record = true })
		R.rested = 300
		R.login()
		R.play(20)
		R.xp = 400
		R.event("PLAYER_LOGOUT")
		local x = R.all("x")
		T.eq(x[1].w, "s")
		T.eq(x[1].r, 300, "rested")
		T.eq(x[#x].w, "e")
		T.eq(x[#x].x, 400)
		R.done()
	end,

	storage_keeps_about_twenty_hours_of_active_play = function()
		local R = RF.setup({ record = true })
		R.login()
		for _ = 1, 23 do
			R.play(3600)
			R.fight(10, { { 448, 12, "Beast", false, 50 } })
		end
		local total = 0
		for _, b in ipairs(R.blocks()) do total = total + b.a end
		T.ok(total <= 20 * 3600 + 60, "at most ~20 h kept: " .. total)
		T.ok(total >= 19 * 3600, "the newest ~20 h kept: " .. total)
		T.ok(#R.all("p") <= 21, "the oldest pulls dropped")
		R.done()
	end,

	cheap_per_event = function()
		local R = RF.setup({ record = true })
		R.login()
		R.play(20)
		R.mob("target", 448, 12, "Beast", false)
		R.pullStart()
		local t0 = os.clock()
		for i = 1, 1000 do
			R.ns._frame.scripts.OnEvent(R.ns._frame, "UNIT_SPELLCAST_SUCCEEDED", "player", "c", 116)
			R.ns._frame.scripts.OnEvent(R.ns._frame, "UNIT_DIED", "Creature-0-1-0-1-999-" .. i)
		end
		local per = (os.clock() - t0) / 2000
		T.ok(per < 0.0002, ("%.1f us per event"):format(per * 1e6))
		R.done()
	end,

	-- Forever hides unit identity in some fights (UnitGUID and the UNIT_DIED/PARTY_KILL GUIDs come back
	-- secret): uploads 0.7.6 had 118 of 133 hunter pulls with no mob and no kill. The kill XP line is
	-- still readable: it is a kill of the pull.
	kills_count_from_the_xp_line_when_mob_identity_is_secret = function()
		local R = RF.setup({ record = true })
		R.login()
		R.play(30)
		local secret = { secret = true }
		R.units.target = { guid = secret, lvl = 23, ctype = "Beast", threat = 1, combat = true }
		R.pullStart()
		R.tick()
		R.wait(12)
		R.event("UNIT_DIED", secret)
		R.event("CHAT_MSG_COMBAT_XP_GAIN", RF.NAMES[4] .. " dies, you gain 118 experience.", "")
		R.pullEnd()
		R.units = {}
		R.wait(3)
		R.tick()
		local p = R.all("p")
		T.eq(#p, 1, "one pull")
		T.eq(#p[1].k, 1, "the kill counted from its XP line")
		T.eq(p[1].k[1][3], 118, "with its XP")
		T.eq(p[1].k[1][1], 0, "npc unknown")
		T.ok(p[1].f:find("s", 1, true), "flagged secret")
		R.done()
	end,

	an_xp_line_before_the_death_is_still_one_kill = function()
		local R = RF.setup({ record = true })
		R.login()
		R.play(30)
		local m = R.mob("target", 448, 13, "Beast", false)
		R.pullStart()
		R.tick()
		R.wait(10)
		R.event("CHAT_MSG_COMBAT_XP_GAIN", RF.NAMES[4] .. " dies, you gain 60 experience.", "")
		R.event("UNIT_DIED", m.guid)
		R.pullEnd()
		R.units = {}
		R.wait(3)
		R.tick()
		local p = R.all("p")[1]
		T.eq(#p.k, 1, "one kill, not an XP kill plus a death kill")
		T.eq(p.k[1][1], 448, "the death names the mob")
		T.eq(p.k[1][2], 13)
		T.eq(p.k[1][3], 60)
		R.done()
	end,

	a_mob_that_is_target_and_nameplate_counts_once = function()
		local R = RF.setup({ record = true })
		R.login()
		R.play(30)
		local m = R.mob("target", 448, 13, "Beast", false)
		R.units.nameplate1 = m
		R.event("NAME_PLATE_UNIT_ADDED", "nameplate1")
		_G.UnitIsUnit = function(a, b) return R.units[a] ~= nil and R.units[a] == R.units[b] end
		R.pullStart()
		R.tick()
		R.wait(10)
		R.kill(m, 60)
		R.pullEnd()
		R.units = {}
		R.wait(3)
		R.tick()
		_G.UnitIsUnit = nil
		T.eq(R.all("p")[1].n, 1, "one mob engaged, not two tokens")
		R.done()
	end,

	the_level_up_xp_mark_waits_for_the_new_level = function()
		local R = RF.setup({ record = true })
		R.login()
		R.play(20)
		-- the client still reports the old level and XP while PLAYER_LEVEL_UP fires
		R.xp, R.xpMax = 990, 1000
		R.event("PLAYER_LEVEL_UP", 13)
		R.level, R.xp, R.xpMax = 13, 40, 1200
		R.wait(4)
		R.tick()
		local x = R.all("x")
		T.eq(x[#x].w, "l")
		T.eq(x[#x].l, 13, "the new level")
		T.eq(x[#x].x, 40, "XP into the new level")
		T.eq(x[#x].mx, 1200)
		R.done()
	end,

	the_logout_xp_mark_keeps_the_last_readable_values = function()
		local R = RF.setup({ record = true })
		R.login()
		R.play(20)
		R.xp = 400
		R.tick()
		-- on logout the client hands out 0 / level 0
		R.xp, R.xpMax = 0, 0
		R.event("PLAYER_LOGOUT")
		local x = R.all("x")
		T.eq(x[#x].w, "e")
		T.eq(x[#x].x, 400, "the last readable XP")
		T.eq(x[#x].mx, 1000)
		T.eq(x[#x].l, 12)
		R.done()
	end,

	the_sheet_records_stat_buffs_apart = function()
		local R = RF.setup({ record = true })
		_G.UnitStat = function(_, i) return 20 + i, 20 + i, i == 3 and 32 or 0, 0 end
		R.login()
		R.play(20)
		local c = R.all("c")[1]
		T.eq(c.bf[3], 32, "Stamina from buffs (Power Word: Fortitude)")
		T.eq(c.bf[1], 0)
		R.done()
	end,

	settings_switches_turn_recording_and_asking_on_and_off = function()
		local R = RF.setup({ record = false })
		R.login()
		local fx = R.fx
		fx.open()
		local p = fx.tab("settings")
		local rec = R.U.find(p, function(w) return w.get and R.U.ownText(w) == "Record leveling data for PoleSim" end)
		local ask = R.U.find(p, function(w) return w.get and R.U.ownText(w) == "Ask me to upload every" end)
		T.ok(rec and ask, "both switches")
		-- the interval: our own dropdown (never Blizzard's Menu), 2 h / 4 h / 6 h
		local items = R.U.menu(p.recEvery)
		local texts = {}
		for i, it in ipairs(items) do texts[i] = it.text end
		T.eq(table.concat(texts, ","), "2 h,4 h,6 h")
		T.eq(items[1].isSelected(), true, "2 h by default")
		items[3].select()
		T.eq(R.ns.Options.Get("recEvery"), 6)
		T.eq(R.U.menu(p.recEvery)[3].isSelected(), true)
		-- the label fits left of the dropdown, whose label fits inside it
		local _, ax = ask:GetPoint(1)
		local _, dx = p.recEvery:GetPoint(1)
		T.ok(ax + 20 + R.U.textWidth("Ask me to upload every", 12) <= dx - 4, "label clear of the dropdown")
		T.ok(ax + ask:GetWidth() <= dx, "switch click area ends before the dropdown")
		T.ok(R.U.textWidth("6 h", 12) <= 52 - 26, "6 h fits")
		rec:Click()
		T.eq(R.ns.Options.Get("record"), true, "recording on from Settings")
		ask:Click()
		T.eq(R.ns.Options.Get("recPrompt"), false, "asking off")
		T.ok(R.U.texts(p):find("h of active play recorded", 1, true), "status line")
		T.ok(R.U.button(p, "Export now"), "export button")
		R.done()
	end,

	no_names_anywhere_in_saved_variables = function()
		local R = RF.setup({ record = true })
		R.login()
		R.play(30)
		R.fight(10, { { 448, 12, "Beast", false, 50 } }, { 116 })
		R.event("PLAYER_LEVEL_UP", 13)
		R.level = 13
		R.wait(5)
		R.tick()
		for _, s in ipairs(RF.strings({ _G.PoleSimGearDB, _G.PoleSimGearCharDB })) do
			for _, name in ipairs(RF.NAMES) do
				T.ok(not s:find(name, 1, true), "a name in SavedVariables: " .. s)
			end
			T.ok(not s:find("Player%-"), "a player GUID in SavedVariables: " .. s)
			T.ok(not s:find("Creature%-"), "a creature GUID in SavedVariables: " .. s)
		end
		R.done()
	end,

	-- Issue #2: localized COMBATLOG_XPGAIN_* format strings (positional %1$s / %2$d, reordered args,
	-- bonuses, literal %%, Lua pattern metacharacters, numeric mob names) parse cleanly without
	-- throwing "invalid capture index" and always return argument 2 (the XP gained).
	parse_xp_localized_and_positional_formats = function()
		local saved = {}
		local keys = { "COMBATLOG_XPGAIN_EXHAUSTION1", "COMBATLOG_XPGAIN_EXHAUSTION2", "COMBATLOG_XPGAIN_EXHAUSTION1_GROUP",
			"COMBATLOG_XPGAIN_EXHAUSTION2_GROUP", "COMBATLOG_XPGAIN_FIRSTPERSON_GROUP", "COMBATLOG_XPGAIN_FIRSTPERSON" }
		for _, k in ipairs(keys) do saved[k] = _G[k] end
		local function restore()
			for _, k in ipairs(keys) do _G[k] = saved[k] end
		end
		local ok, err = pcall(function()
			-- End-to-end with localized positional GlobalStrings (deDE / reordered / bonus / literal %%)
			local R = RF.setup({ record = true })
			_G.COMBATLOG_XPGAIN_FIRSTPERSON = "%1$s stirbt, Ihr bekommt %2$d Erfahrung."
			_G.COMBATLOG_XPGAIN_EXHAUSTION1 = "%1$s stirbt, Ihr bekommt %2$d Erfahrung. (+%3$d EP %4$s-Bonus, 100%%)"
			_G.COMBATLOG_XPGAIN_FIRSTPERSON_GROUP = "Ihr erhaltet %2$d Erfahrung [+%3$d Gruppe] von %1$s."
			_G.COMBATLOG_XPGAIN_EXHAUSTION2 = nil
			_G.COMBATLOG_XPGAIN_EXHAUSTION1_GROUP = nil
			_G.COMBATLOG_XPGAIN_EXHAUSTION2_GROUP = nil
			local P = R.ns.Record.ParseXP
			local X = R.ns.Record.XPPattern
			-- 1) Localized positional placeholders (deDE)
			T.eq(P("Kobold stirbt, Ihr bekommt 145 Erfahrung."), 145, "positional %1$s / %2$d")
			-- 2) Rested + bonus XP with literal %% and parentheses/plus/dash metacharacters
			T.eq(P("Kobold stirbt, Ihr bekommt 290 Erfahrung. (+145 EP Erholt-Bonus, 100%)"), 290, "bonus + literal %")
			-- 3) Reordered arguments (%2$d before %3$d and %1$s) + bracket metacharacters
			T.eq(P("Ihr erhaltet 180 Erfahrung [+25 Gruppe] von Defias-Bandit."), 180, "reordered args")
			-- 4) Numeric mob name: must return arg 2 (XP), never arg 1 (mob name)
			T.eq(P("404 stirbt, Ihr bekommt 95 Erfahrung."), 95, "numeric mob name")
			-- 5) Standard English message (via fallback and via XPPattern)
			T.eq(P("Murloc dies, you gain 120 experience."), 120, "English fallback")
			local enPat = X("%s dies, you gain %d experience.")
			T.eq(tonumber(("Murloc dies, you gain 215 experience."):match(enPat)), 215, "standard %s / %d")
			-- 6) Bonus appearing before XP in a reordered format: still captures arg 2, not arg 3
			local bonusFirst = X("(+%3$d bonus) You gain %2$d experience from %1$s.")
			T.eq(tonumber(("(+50 bonus) You gain 310 experience from Wolf."):match(bonusFirst)), 310, "arg 2 when %3$d comes first")
			-- 7) Stray single % and missing arg 2 capture are handled safely
			T.eq(tonumber(("Mob 50% -> 77 XP"):match(X("%1$s 50% -> %2$d XP"))), 77, "stray % escaped safely")
			T.eq(X("You gain experience."), nil, "format without arg 2 returns nil")
			-- 8) Unrelated message rejected
			T.eq(P("You receive loot: [Linen Cloth]."), nil, "unrelated chat message")
			R.done()
		end)
		restore()
		if not ok then error(err, 0) end
	end,

	level_60_secret_and_nil_unit_died_counts_without_xp = function()
		for _, badGuid in ipairs({ { secret = true }, false }) do
			local guid = badGuid or nil
			local R = RF.setup({ record = true, level = 60 })
			R.login()
			R.play(30)
			R.units.target = { guid = { secret = true }, lvl = 60, ctype = "Humanoid", threat = 1, combat = true }
			R.pullStart()
			R.tick()
			R.cast(23881)
			R.wait(10)
			R.event("UNIT_DIED", guid)
			R.pullEnd()
			R.units = {}
			R.wait(3)
			R.tick()
			local p = R.all("p")
			T.eq(#p, 1, "one pull")
			T.eq(#p[1].k, 1, "one XP-free kill counted")
			T.eq(p[1].k[1][1], 0, "npc unknown")
			T.eq(p[1].k[1][2], 0, "level unknown")
			T.eq(p[1].k[1][3], nil, "no XP at level 60")
			T.ok(p[1].f:find("s", 1, true), "flagged secret")
			R.done()
		end
	end,

	level_60_multi_mob_secret_aoe_counts_each_kill = function()
		local R = RF.setup({ record = true, level = 60 })
		R.login()
		R.play(30)
		local s1, s2 = { secret = true }, { secret = true }
		R.units.target = { guid = s1, lvl = 60, ctype = "Beast", threat = 1, combat = true }
		R.units.nameplate2 = { guid = s2, lvl = 60, ctype = "Beast", threat = 1, combat = true }
		R.event("NAME_PLATE_UNIT_ADDED", "nameplate2")
		R.pullStart()
		R.tick()
		R.cast(1680)
		R.wait(12)
		-- Both mobs die on the same timestamp (AoE cleave) with no XP lines
		R.event("UNIT_DIED", s1)
		R.event("UNIT_DIED", s2)
		R.pullEnd()
		R.event("NAME_PLATE_UNIT_REMOVED", "nameplate2")
		R.units = {}
		R.wait(3)
		R.tick()
		local p = R.all("p")[1]
		T.eq(p.n, 2, "two engaged mobs")
		T.eq(#p.k, 2, "two secret AoE kills counted")
		T.eq(p.k[1][1], 0)
		T.eq(p.k[1][2], 0)
		T.eq(p.k[1][3], nil)
		T.eq(p.k[2][1], 0)
		T.eq(p.k[2][2], 0)
		T.eq(p.k[2][3], nil)
		R.done()
	end,

	level_60_secret_unit_died_and_party_kill_deduplicate = function()
		local cases = {
			-- UNIT_DIED then PARTY_KILL (secret attacker)
			function(R, s)
				R.event("UNIT_DIED", s)
				R.event("PARTY_KILL", { secret = true }, s)
			end,
			-- PARTY_KILL (secret attacker) then UNIT_DIED
			function(R, s)
				R.event("PARTY_KILL", { secret = true }, s)
				R.event("UNIT_DIED", s)
			end,
			-- PARTY_KILL (readable player attacker) then UNIT_DIED
			function(R, s)
				R.event("PARTY_KILL", "Player-1-0000ABCD", s)
				R.event("UNIT_DIED", s)
			end,
			-- UNIT_DIED then PARTY_KILL (readable player attacker)
			function(R, s)
				R.event("UNIT_DIED", s)
				R.event("PARTY_KILL", "Player-1-0000ABCD", s)
			end,
		}
		for i, fire in ipairs(cases) do
			local R = RF.setup({ record = true, level = 60 })
			R.login()
			R.play(30)
			local s = { secret = true }
			R.units.target = { guid = s, lvl = 60, ctype = "Humanoid", threat = 1, combat = true }
			R.pullStart()
			R.tick()
			R.cast(23881)
			R.wait(8)
			fire(R, s)
			R.pullEnd()
			R.units = {}
			R.wait(3)
			R.tick()
			local p = R.all("p")[1]
			T.eq(#p.k, 1, "case " .. i .. ": UNIT_DIED + PARTY_KILL counts once")
			T.eq(p.k[1][1], 0)
			T.eq(p.k[1][2], 0)
			T.eq(p.k[1][3], nil)
			R.done()
		end
	end,

	level_60_player_death_pull_counts_zero_kills = function()
		for i, diedBeforeEvent in ipairs({ false, true }) do
			local R = RF.setup({ record = true, level = 60 })
			R.login()
			R.play(30)
			local s = { secret = true }
			R.units.target = { guid = s, lvl = 60, ctype = "Humanoid", threat = 1, combat = true }
			R.pullStart()
			R.tick()
			R.cast(23881)
			R.wait(10)
			if diedBeforeEvent then
				-- Secret UNIT_DIED for the player arrives at the exact moment of PLAYER_DEAD
				R.event("UNIT_DIED", { secret = true })
				R.event("PLAYER_DEAD")
			else
				R.event("PLAYER_DEAD")
				R.event("UNIT_DIED", { secret = true })
			end
			R.pullEnd()
			R.units = {}
			R.wait(3)
			R.tick()
			local p = R.all("p")[1]
			T.eq(#p.k, 0, "order " .. i .. ": player death is never counted as a kill")
			T.ok(p.f:find("d", 1, true), "pull flagged died")
			R.done()
		end
	end,

	level_60_evade_and_zero_damage_combat_counts_zero_kills = function()
		-- Case 1: engaged secret mob with casts, then evade/flee (no death, no loot)
		local R = RF.setup({ record = true, level = 60 })
		R.login()
		R.play(30)
		R.units.target = { guid = { secret = true }, lvl = 60, ctype = "Beast", threat = 1, combat = true }
		R.pullStart()
		R.tick()
		R.cast(23881)
		R.wait(8)
		R.pullEnd()
		R.units = {}
		R.wait(3)
		R.tick()
		T.eq(#R.all("p")[1].k, 0, "evade pull with no death/loot counts 0 kills")
		R.done()

		-- Case 2: zero-cast / zero-damage body-pull evade even if player opens a chest/loot right after
		local R2 = RF.setup({ record = true, level = 60 })
		R2.login()
		R2.play(30)
		R2.units.target = { guid = { secret = true }, lvl = 60, ctype = "Beast", threat = 1, combat = true }
		R2.pullStart()
		R2.tick()
		R2.wait(5)
		R2.pullEnd()
		R2.wait(1)
		R2.event("LOOT_READY")
		R2.event("LOOT_OPENED")
		R2.units = {}
		R2.wait(3)
		R2.tick()
		T.eq(#R2.all("p")[1].k, 0, "zero-cast evade pull ignores loot and counts 0 kills")
		R2.done()

		-- Case 3: combat with no engaged/secret mobs ignores stray secret UNIT_DIED
		local R3 = RF.setup({ record = true, level = 60 })
		R3.login()
		R3.play(30)
		R3.pullStart()
		R3.tick()
		R3.wait(4)
		R3.event("UNIT_DIED", { secret = true })
		R3.pullEnd()
		R3.wait(3)
		R3.tick()
		T.eq(#R3.all("p")[1].k, 0, "unengaged pull ignores stray secret UNIT_DIED")
		R3.done()
	end,

	level_60_loot_fallback_when_unit_died_suppressed = function()
		-- Secret pull with casts, no UNIT_DIED/PARTY_KILL, player loots corpse right after combat
		local R = RF.setup({ record = true, level = 60 })
		R.login()
		R.play(30)
		R.units.target = { guid = { secret = true }, lvl = 60, ctype = "Beast", threat = 1, combat = true }
		R.pullStart()
		R.tick()
		R.cast(23881)
		R.wait(9)
		R.pullEnd()
		R.wait(1)
		R.event("LOOT_READY")
		R.event("LOOT_OPENED")
		R.units = {}
		R.wait(3)
		R.tick()
		local p = R.all("p")[1]
		T.eq(#p.k, 1, "loot fallback counts 1 kill when UNIT_DIED was suppressed")
		T.eq(p.k[1][1], 0)
		T.eq(p.k[1][2], 0)
		T.eq(p.k[1][3], nil)
		R.done()

		-- If UNIT_DIED already fired, subsequent LOOT_READY/LOOT_OPENED never double-counts
		local R2 = RF.setup({ record = true, level = 60 })
		R2.login()
		R2.play(30)
		local s = { secret = true }
		R2.units.target = { guid = s, lvl = 60, ctype = "Beast", threat = 1, combat = true }
		R2.pullStart()
		R2.tick()
		R2.cast(23881)
		R2.wait(9)
		R2.event("UNIT_DIED", s)
		R2.pullEnd()
		R2.wait(1)
		R2.event("LOOT_READY")
		R2.event("LOOT_OPENED")
		R2.units = {}
		R2.wait(3)
		R2.tick()
		T.eq(#R2.all("p")[1].k, 1, "loot after UNIT_DIED does not double-count")
		R2.done()
	end,

	below_60_xp_and_secret_deaths_never_double_count = function()
		-- 1) Single mob: XP line BEFORE secret UNIT_DIED (plus PARTY_KILL)
		local R1 = RF.setup({ record = true, level = 25 })
		R1.login()
		R1.play(30)
		local s = { secret = true }
		R1.units.target = { guid = s, lvl = 25, ctype = "Beast", threat = 1, combat = true }
		R1.pullStart()
		R1.tick()
		R1.wait(10)
		R1.event("CHAT_MSG_COMBAT_XP_GAIN", RF.NAMES[4] .. " dies, you gain 142 experience.", "")
		R1.event("UNIT_DIED", s)
		R1.event("PARTY_KILL", { secret = true }, s)
		R1.pullEnd()
		R1.units = {}
		R1.wait(3)
		R1.tick()
		local p1 = R1.all("p")[1]
		T.eq(#p1.k, 1, "XP-then-secret-UNIT_DIED is 1 kill")
		T.eq(p1.k[1][3], 142, "XP preserved")
		R1.done()

		-- 2) Multi-mob: 2 secret UNIT_DIED events THEN 2 XP lines
		local R2 = RF.setup({ record = true, level = 25 })
		R2.login()
		R2.play(30)
		local a1, a2 = { secret = true }, { secret = true }
		R2.units.target = { guid = a1, lvl = 25, ctype = "Beast", threat = 1, combat = true }
		R2.units.nameplate2 = { guid = a2, lvl = 25, ctype = "Beast", threat = 1, combat = true }
		R2.event("NAME_PLATE_UNIT_ADDED", "nameplate2")
		R2.pullStart()
		R2.tick()
		R2.wait(12)
		R2.event("UNIT_DIED", a1)
		R2.event("UNIT_DIED", a2)
		R2.event("CHAT_MSG_COMBAT_XP_GAIN", RF.NAMES[4] .. " dies, you gain 110 experience.", "")
		R2.event("CHAT_MSG_COMBAT_XP_GAIN", RF.NAMES[4] .. " dies, you gain 125 experience.", "")
		R2.pullEnd()
		R2.event("NAME_PLATE_UNIT_REMOVED", "nameplate2")
		R2.units = {}
		R2.wait(3)
		R2.tick()
		local p2 = R2.all("p")[1]
		T.eq(#p2.k, 2, "2 secret UNIT_DIED then 2 XP lines is 2 kills")
		T.eq((p2.k[1][3] or 0) + (p2.k[2][3] or 0), 235, "total XP exact")
		R2.done()

		-- 3) Multi-mob: 2 XP lines THEN 2 secret UNIT_DIED events (+ PARTY_KILL)
		local R3 = RF.setup({ record = true, level = 25 })
		R3.login()
		R3.play(30)
		local b1, b2 = { secret = true }, { secret = true }
		R3.units.target = { guid = b1, lvl = 25, ctype = "Beast", threat = 1, combat = true }
		R3.units.nameplate2 = { guid = b2, lvl = 25, ctype = "Beast", threat = 1, combat = true }
		R3.event("NAME_PLATE_UNIT_ADDED", "nameplate2")
		R3.pullStart()
		R3.tick()
		R3.wait(12)
		R3.event("CHAT_MSG_COMBAT_XP_GAIN", RF.NAMES[4] .. " dies, you gain 110 experience.", "")
		R3.event("CHAT_MSG_COMBAT_XP_GAIN", RF.NAMES[4] .. " dies, you gain 125 experience.", "")
		R3.event("UNIT_DIED", b1)
		R3.event("PARTY_KILL", { secret = true }, b1)
		R3.event("UNIT_DIED", b2)
		R3.event("PARTY_KILL", { secret = true }, b2)
		R3.pullEnd()
		R3.event("NAME_PLATE_UNIT_REMOVED", "nameplate2")
		R3.units = {}
		R3.wait(3)
		R3.tick()
		local p3 = R3.all("p")[1]
		T.eq(#p3.k, 2, "2 XP lines then 2 secret UNIT_DIED is 2 kills")
		T.eq(p3.k[1][3], 110, "first XP exact")
		T.eq(p3.k[2][3], 125, "second XP exact")
		R3.done()
	end,

	record_export_summary_handles_xp_free_secret_kills = function()
		local R = RF.setup({ record = true, level = 60 })
		R.login()
		R.play(30)
		local s1, s2 = { secret = true }, { secret = true }
		R.units.target = { guid = s1, lvl = 60, ctype = "Humanoid", threat = 1, combat = true }
		R.units.nameplate2 = { guid = s2, lvl = 60, ctype = "Humanoid", threat = 1, combat = true }
		R.event("NAME_PLATE_UNIT_ADDED", "nameplate2")
		R.pullStart()
		R.tick()
		R.cast(23881)
		R.wait(10)
		R.event("UNIT_DIED", s1)
		R.event("UNIT_DIED", s2)
		R.pullEnd()
		R.event("NAME_PLATE_UNIT_REMOVED", "nameplate2")
		R.units = {}
		R.wait(3)
		R.tick()
		local E = R.ns.RecordExport
		local doc = E.Summary()
		T.ok(doc, "summary produced")
		T.eq(#doc.pulls.rows, 1, "one pull row")
		T.eq(doc.pulls.rows[1][7], "0:0:;0:0:", "two XP-free secret kills encoded cleanly")
		local parts = E.Build(doc)
		T.ok(parts and #parts >= 1, "export built")
		local decoded, err = E.Decode(table.concat(parts, "\n"))
		T.ok(decoded, err)
		T.eq(decoded.pulls.rows[1][7], "0:0:;0:0:", "XP-free secret kills round-trip")
		R.done()
	end,
}
