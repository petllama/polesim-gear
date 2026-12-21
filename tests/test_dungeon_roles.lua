local T, F, U = require("t"), require("winfix"), require("ui")
local function plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function has(s, text) T.ok(plain(s):find(text, 1, true), "missing " .. text .. " in " .. s) end
local function lacks(s, text) T.ok(not plain(s):find(text, 1, true), "unexpected " .. text .. " in " .. s) end
local function fixture(cls, spec, level)
	local wow = require("wow")
	local oldLevel, oldClass = wow.level, wow.class
	local fx = F.load({ cls = cls or "priest", spec = spec or "shadow", mode = "questing", level = level or 38, worn = {} })
	local done = fx.done
	function fx.done()
		done()
		wow.level, wow.class = oldLevel, oldClass
	end
	return fx, fx.ns, fx.ns.Context.Get()
end
local function item(id, inv, stats)
	local weapon = inv == 13 or inv == 17
	return { id = id, name = "Item " .. id, inv = inv, c = weapon and 2 or 4, sc = weapon and (inv == 17 and 10 or 4) or 0,
		stats = stats, dps = 0, armor = 0, rl = 1 }
end
local function wear(ns, ctx, slot, it)
	ctx.worn[slot] = { inst = it, score = ns.Score.Score(it, ctx.w, ctx.cls, ns.Equip.ROLE_OF_SLOT[slot] or "gear") }
end
local function check(ns, ctx, it)
	local cmp = ns.Equip.Compare(it, ctx.w, ctx.cls, ctx.worn, ctx.canDw, ctx.rules, ctx)
	for _, l in ipairs(ns.Tooltip.Lines(cmp, it, ctx, false, false)) do
		if l[1]:find("Dungeon check:", 1, true) then return l[1], cmp end
	end
	return "", cmp
end
local function dock() return "GameTooltip" end

return {
	small_trade_does_not_display_as_tie = function()
		local fx, ns, ctx = fixture()
		wear(ns, ctx, 1, item(900154, 1, { spShadow = 10 }))
		for _, trial in ipairs({ { 10.01, "+0.01" }, { 9.99, "-0.01" }, { 10.001, "+<0.01" }, { 10, "0.0" } }) do
			local offer = item(900155, 1, { spShadow = trial[1] })
			local _, cmp = check(ns, ctx, offer)
			T.eq(ns.Tooltip.Lines(cmp, offer, ctx, false, false)[1][2], trial[2])
		end
		fx.done()
	end,
	shadow_real_gear_dock_and_text = function()
		local fx, ns, ctx = fixture()
		local tip = U.tip
		local hood = ns.Score.Instance(ns.Items.Get(4323)) -- Shadow Hood
		wear(ns, ctx, 1, hood)
		local old = ctx.worn[1].score
		ns.Live.Client.Info = function() return "INVTYPE_HEAD", 36, 4, 1 end
		ns.Live.Client.Stats = function() return nil end
		tip.GetObjectType = dock
		ns.Tooltip.Add(tip, "item:2623") -- Holy Diadem (Sta/Spi only; Shadow Hood wins in all 3 modes)
		local card = ns.Tooltip.DockCard(tip)
		has(card.main.delta.text, "-")
		local text = card.check.text
		has(text, "Dungeon DPS: keep current")
		has(text, "Dungeon Healing: keep current")
		lacks(text, "Healing?")
		lacks(text, "Raid")
		for role in plain(text):gmatch("Compare [^\n]+") do lacks(role, "%"); T.ok(not role:find("%d")) end
		T.eq(ctx.worn[1].score, old)
		T.eq(ns.Context.Get().mode, "questing")
		tip.GetObjectType = nil
		ns.Tooltip.Add(tip, "item:2623")
		has(table.concat(tip.lines, "\n"), plain(text))
		tip.GetObjectType = dock
		ns.Tooltip.Add(tip, "item:7050") -- Silk Headband (Sta/SP upgrade for Questing & Dungeon DPS, keep current for Heal)
		has(card.main.delta.text, "+")
		has(card.check.text, "Dungeon DPS: equip")
		has(card.check.text, "Dungeon Healing: keep current")
		local row = { c = { inst = hood, score = old }, slot = { slot = 1, key = "head" } }
		for _, mode in ipairs({ "dungeon_dps", "dungeon_heal", "questing" }) do
			ctx.mode = mode
			if mode == "questing" then ctx.level = 60 end
			ns.Tooltip.ShowRowCard(tip, row, ctx, ctx, false)
			T.ok(not card.check:IsShown()); T.eq(card.check.text, "")
		end
		fx.done()
	end,
	role_specific_ring_and_unique_suffix = function()
		local fx, ns, ctx = fixture()
		wear(ns, ctx, 11, item(900101, 11, { heal = 10 }))
		wear(ns, ctx, 12, item(900102, 11, { spShadow = 10 }))
		local offer = item(900102, 11, { sp = 5 })
		offer.bonus = 1
		local text, cmp = check(ns, ctx, offer)
		T.eq(cmp.slot, 11)
		has(text, "Dungeon DPS: equip in Ring 1")
		has(text, "Dungeon Healing: equip in Ring 2 instead")
		offer.unique = true
		text = check(ns, ctx, offer)
		has(text, "Dungeon DPS: keep current")
		has(text, "Dungeon Healing: equip in Ring 2")
		ctx.worn[11].inst.statsUnknown = true
		lacks(check(ns, ctx, offer), "Dungeon Healing:")
		fx.done()
	end,
	role_caps_and_set_thresholds = function()
		local fx, ns, ctx = fixture()
		wear(ns, ctx, 1, item(900110, 1, { spShadow = 1 }))
		wear(ns, ctx, 5, item(900111, 5, { spellHit = 6 }))
		local offer = item(900112, 1, { spellHit = 1 })
		has(check(ns, ctx, offer), "Dungeon DPS: keep current")
		ctx.worn[5].inst.stats.spellHit = 5 -- above questing cap, still below dungeon cap
		has(check(ns, ctx, offer), "Dungeon DPS: equip")
		has(check(ns, ctx, offer), "Dungeon Healing: same score")
		ns.DATA.itemSet = { [900110] = 901, [900111] = 901 }
		ns.DATA.sets = { [901] = { name = "Pair", b = { [2] = { s = { ["priest/shadow:dungeon_dps"] = 5 } } } } }
		has(check(ns, ctx, offer), "Dungeon DPS: keep current")
		ctx.worn[5] = nil
		has(check(ns, ctx, offer), "Dungeon DPS: equip")
		fx.done()
	end,
	weapon_pair_uses_one_cap_and_both_slots = function()
		local fx, ns, ctx = fixture()
		wear(ns, ctx, 16, item(900120, 17, { sp = 4 }))
		wear(ns, ctx, 1, item(900121, 1, { spellHit = 5 }))
		local main, off = item(900122, 13, { spellHit = 1 }), item(900123, 23, { spellHit = 1, int = 2 })
		local alone = check(ns, ctx, off)
		has(alone, "Needs a one-hander"); lacks(alone, "equip")
		local rows = ns.Browser.Gains({ mainhand = { { inst = main, score = 3.9 } }, offhand = { { inst = off, score = 4.14 } } }, ctx)
		U.tip.GetObjectType = nil
		T.ok(rows.mainhand[1] and rows.offhand[1])
		for _, r in ipairs({ rows.mainhand[1], rows.offhand[1] }) do
			local _, text = ns.Tooltip.ShowRowCard(U.tip, r, ctx, ctx, false)
			has(text, "Dungeon DPS: keep current") -- only 1% useful for the pair
			has(text, "Dungeon Healing: equip pair")
		end
		wear(ns, ctx, 16, item(900125, 13, { sp = 4 }))
		wear(ns, ctx, 17, item(900126, 23, { sp = 4 }))
		ctx.worn[17].bag = true
		local text = check(ns, ctx, item(900127, 17, { sp = 6 }))
		has(text, "vs both hands (best owned)")
		has(text, "Dungeon DPS: keep current"); has(text, "Dungeon Healing: keep current")
		fx.done()
	end,
	hunter_commendation_trades_group_damage_for_solo_score = function()
		local fx, ns, ctx = fixture("hunter", "beastmastery", 35)
		wear(ns, ctx, 2, ns.Score.Instance(ns.Items.Get(7731))) -- Ghostshard Talisman
		local text, cmp = check(ns, ctx, ns.Score.Instance(ns.Items.Get(7746)))
		T.ok(cmp.gain < 0, "Ghostshard Talisman beats Explorers' League Commendation in Questing too")
		has(text, "keep current for Dungeon DPS; check pet skills and ammo")
		lacks(text, "Compare Dungeon DPS")
		fx.done()
	end,
	dual_wield_and_unsupported_hands = function()
		local fx, ns, ctx = fixture("rogue", "assassination", 35)
		local sword = item(900150, 13, { agi = 3 })
		sword.sc = 7
		local text, cmp = check(ns, ctx, sword)
		T.eq(cmp.slot, 17)
		has(text, "Dungeon DPS: equip in off hand")
		sword.inv = 21 -- main-hand only, wrong subclass
		T.eq(check(ns, ctx, sword), "")
		fx.done()
		fx, ns, ctx = fixture("warrior", "fury", 19)
		sword.inv = 22 -- off-hand weapon, Dual Wield not yet learned
		lacks(check(ns, ctx, sword), "Dungeon DPS: equip")
		fx.done()
	end,
	no_fallback_mode_or_future_advice = function()
		local fx, ns, ctx = fixture("hunter", "beastmastery", 59)
		local offer = item(900130, 1, { agi = 5 })
		local text = check(ns, ctx, offer)
		has(text, "equip for Dungeon DPS; check pet skills and ammo")
		lacks(text, "Dungeon Healing")
		offer.rl = 60
		lacks(check(ns, ctx, offer), "equip for")
		offer.rl, ctx.other = 1, true
		lacks(check(ns, ctx, offer), "equip for")
		ctx.other, ctx.preview = nil, true
		T.eq(check(ns, ctx, offer), "")
		fx.done()
	end,
	hidden_and_pending_data_do_not_become_verdicts = function()
		local oldID, oldLink, oldSecret = GetInventoryItemID, GetInventoryItemLink, issecretvalue
		local wow = require("wow")
		local oldLevel, oldClass = wow.level, wow.class
		_G.issecretvalue = function(v) return v == 817 end
		local ok, err = pcall(function()
			local ns = T.addon({ "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua",
				"Score.lua", "Bands.lua", "Spec.lua", "Equip.lua", "Live.lua", "Browser.lua", "Context.lua", "Tooltip.lua" })
			ns.char, ns.db, wow.level = { spec = "shadow", mode = "questing" }, {}, 38
			local pending, rating = 900140, 10
			GetInventoryItemLink = function() end
			GetInventoryItemID = function(_, slot) if slot == 11 then return pending end end
			ns.Live.Client.Info = function() return "INVTYPE_HEAD", 1, 4, 1 end
			ns.Live.Client.Stats = function() return { ITEM_MOD_HIT_SPELL_RATING_SHORT = rating } end
			local function draw()
				local ctx = ns.Context.Get()
				local hit = ns.Tooltip.Lookup("item:900141", ctx)
				return check(ns, ctx, hit[1])
			end
			lacks(draw(), "Dungeon DPS: equip")
			pending = 817; wow.flush()
			has(draw(), "comparison unavailable")
			pending, rating = nil, 817; wow.flush()
			has(draw(), "item stats unavailable")
			rating = 10
			has(draw(), "Dungeon DPS: equip") -- same link after a restricted read
		end)
		GetInventoryItemID, GetInventoryItemLink, issecretvalue = oldID, oldLink, oldSecret
		wow.level, wow.class = oldLevel, oldClass
		if not ok then error(err, 0) end
	end,
}
