local T = require("t")
local F = require("winfix")
local U = require("ui")

local function plain(s)
	return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
local function has(text, value)
	T.ok(plain(text):find(plain(value), 1, true), "missing " .. value .. " in " .. text)
end
local function lacks(text, value)
	T.ok(not plain(text):find(value, 1, true), "unexpected " .. value .. " in " .. text)
end
local function dock() return "GameTooltip" end
local function item(id, inv, stats, armor)
	return { id = id, name = "Item " .. id, inv = inv, stats = stats, armor = armor or 0, dps = 0, rl = 1 }
end
local function fixture()
	local fx = F.load({ cls = "priest", spec = "shadow", mode = "questing", level = 38, worn = {} })
	return fx, fx.ns, fx.ns.Context.Get()
end
local function wear(ns, ctx, slot, inst)
	ctx.worn[slot] = { inst = inst, score = ns.Score.Score(inst, ctx.w, ctx.cls, ns.Equip.ROLE_OF_SLOT[slot] or "gear") }
end
local function lines(ns, ctx, it, cmp)
	cmp = cmp or ns.Equip.Compare(it, ctx.w, ctx.cls, ctx.worn, ctx.canDw, ctx.rules, ctx)
	local out = {}
	for _, l in ipairs(ns.Tooltip.Lines(cmp, it, ctx, false, false)) do out[#out + 1] = l[1] end
	return table.concat(out, "\n")
end

-- Run with public, out-of-combat APIs. Restore even after a failed assertion.
local function withSheet(fn)
	local names = { "issecretvalue", "canaccessvalue", "UnitAffectingCombat", "InCombatLockdown",
		"UnitHealthMax", "UnitStat", "UnitHealth", "UnitPowerMax", "C_Secrets", "C_ClassTalents", "C_Traits",
		"GetShapeshiftForm", "GetShapeshiftFormInfo" }
	local saved, reads = {}, { max = 0, sta = 0, current = 0 }
	for _, name in ipairs(names) do saved[name], _G[name] = _G[name], nil end
	_G.issecretvalue = function() return false end
	_G.canaccessvalue = function() return true end
	_G.UnitAffectingCombat = function(unit) return unit ~= "player" end
	_G.InCombatLockdown = function() return false end
	_G.UnitHealthMax = function(unit)
		reads.max = reads.max + 1
		if unit == "player" then return 1500 end
	end
	_G.UnitStat = function(unit, index)
		reads.sta = reads.sta + 1
		if unit == "player" and index == 3 then return 100 end
	end
	_G.UnitHealth = function() reads.current = reads.current + 1 end
	local ok, err = pcall(fn, reads)
	for _, name in ipairs(names) do _G[name] = saved[name] end
	if not ok then error(err, 0) end
	T.eq(reads.current, 0)
end

return {
	level_60_and_preview_have_no_questing_advisory = function()
		local fx, ns, ctx = fixture()
		local it = item(900028, 1, { int = 30 })
		wear(ns, ctx, 1, item(900029, 1, { sta = 15 }))
		local r = { c = { inst = it, score = 20 }, gain = 10, base = 10, slot = { slot = 1, key = "head" } }
		local tip = U.tip
		tip.GetObjectType = dock
		withSheet(function(reads)
			local function draw()
				ns.Tooltip.ShowRowCard(tip, r, ctx, ctx, false)
				return ns.Tooltip.DockCard(tip)
			end
			T.ok(draw().check:IsShown())
			local n = reads.max
			ctx.preview = true
			T.ok(not draw().check:IsShown())
			ctx.preview, ctx.level = nil, 60
			for _, mode in ipairs({ "questing", "dungeon_heal", "dungeon_dps", "raid_heal", "raid_dps" }) do
				ctx.mode = mode
				ctx.band, ctx.lo = ns.Bands.For(ctx.cls, ctx.spec, ctx.level, mode)
				ctx.w = ctx.band.w
				local card = draw()
				T.ok(not card.check:IsShown())
				lacks(card.bandTag.text, "Questing")
				lacks(lines(ns, ctx, it), "Dungeon check")
			end
			T.eq(reads.max, n, "no character-sheet reads in previews or at 60")
		end)
		fx.done()
	end,
	secret_item_stats_do_not_become_zero_loss_estimates = function()
		local original = _G.issecretvalue
		_G.issecretvalue = function(v) return v == 817 end
		local fx, ns, ctx = fixture()
		_G.issecretvalue = original
		local new = ns.Live.Instance("item:900027", {
			Info = function() return "INVTYPE_HEAD", 1, 4, 1 end,
			Stats = function() return { ITEM_MOD_INTELLECT_SHORT = 18, ITEM_MOD_STAMINA_SHORT = 817 } end,
		})
		wear(ns, ctx, 1, item(900028, 1, { sta = 10 }))
		withSheet(function(reads)
			local text = lines(ns, ctx, new)
			has(text, "item stats unavailable")
			lacks(text, "817")
			lacks(text, "-10 Sta")
			T.eq(reads.max, 0)
		end)
		fx.done()
	end,
	-- The actual item post-call goes through Live, Compare, the dock, and the raw GameTooltip path.
	questing_upgrade_costs_stamina = function()
		local post
		local enum, processor, util = Enum, TooltipDataProcessor, TooltipUtil
		_G.Enum = { TooltipDataType = { Item = 0 } }
		_G.TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) if kind == 0 then post = fn end end }
		_G.TooltipUtil = { GetDisplayedItem = function(t) return "item", t.link end }
		local fx, ns, ctx = fixture()
		_G.Enum, _G.TooltipDataProcessor, _G.TooltipUtil = enum, processor, util
		wear(ns, ctx, 1, ns.Score.Instance(ns.Items.Get(4385))) -- Green Tinted Goggles
		ns.Live.Client.Info = function() return "INVTYPE_HEAD", 29, 4, 1, 2, nil, "Shadow Hood" end
		ns.Live.Client.Stats = function()
			return { ITEM_MOD_INTELLECT_SHORT = 11, ITEM_MOD_SHADOW_SPELL_DAMAGE_DONE_SHORT = 7, RESISTANCE0_NAME = 37 }
		end
		local tip = U.tip
		U.postCall = post
		tip.GetObjectType = dock
		local function hover()
			withSheet(function()
				_G.UnitHealthMax = nil
				tip:SetHyperlink("item:4323")
			end)
		end
		hover()
		local card = ns.Tooltip.DockCard(tip)
		T.ok(card and card.check:IsVisible(), "advisory visible on the dock")
		has(card.bandTag.text, "Questing")
		has(card.main.delta.text, "+")
		local text = card.check.text
		has(text, "Mana: +11 Int, -7 Spirit")
		has(text, "Health: -8 Sta, +2 armor")
		has(text, "Spells: +7 Shadow")
		has(text, "Compare Dungeon Healing")
		has(text, "impact unknown")
		lacks(text, "HP")
		lacks(text, "%")
		tip.GetObjectType = nil
		hover()
		T.ok(not card:IsShown(), "old dock is gone on a fallback tooltip")
		has(table.concat(tip.lines, "\n"), text)
		U.postCall = nil
		fx.done()
	end,
	-- A real narrow Questing win that costs both survivability and school damage.
	shadow_49_lich_to_runecloth = function()
		local fx = F.load({ cls = "priest", spec = "shadow", mode = "questing", level = 49, worn = {} })
		local ns, ctx, tip = fx.ns, fx.ns.Context.Get(), U.tip
		wear(ns, ctx, 5, ns.Score.Instance(ns.Items.Get(10762)))
		ns.Live.Client.Info = function() return "INVTYPE_ROBE", 47, 4, 1, 2, nil, "Runecloth Robe" end
		ns.Live.Client.Stats = function() return nil end -- use the shipped stats on both sides
		withSheet(function()
			_G.UnitHealthMax = function() return 2800 end
			tip.GetObjectType = dock
			ns.Tooltip.Add(tip, "item:13858")
			local card = ns.Tooltip.DockCard(tip)
			has(card.main.vs.text, "Robes of the Lich")
			local delta = card.main.delta.text
			has(delta, "+")
			has(card.check.text, "Tradeoff — Caution: est. loss >10% of max health.")
			has(card.check.text, "Mana: +17 Int")
			has(card.check.text, "Health: -20 Sta, +6 armor")
			has(card.check.text, "Spells: +11 spell power, -14 Shadow, -14 Frost")
			has(card.check.text, "item-table stats")
			tip.GetObjectType = nil
			ns.Tooltip.Add(tip, "item:13858")
			has(table.concat(tip.lines, "\n"), card.check.text)
			tip.GetObjectType = dock
			_G.UnitHealthMax = nil
			ns.Tooltip.Add(tip, "item:13858")
			has(card.check.text, "impact unknown")
			lacks(card.check.text, "%")
			T.eq(card.main.delta.text, delta, "missing sheet must not change the score")
		end)
		fx.done()
	end,
	loss_and_gain_boundaries = function()
		local fx, ns, ctx = fixture()
		local it = item(900040, 1, { int = 15 })
		local cmp = { score = 21, gain = 1, base = 20, slot = 1 }
		local function draw() return lines(ns, ctx, it, cmp) end
		withSheet(function(reads)
			wear(ns, ctx, 1, item(900041, 1, { sta = 5 }))
			lacks(draw(), "est. loss") -- 75 / 1500: exactly 5%
			ctx.worn[1].inst.stats.health = 1
			has(draw(), "Small score gain: est. loss >5%")
			cmp.gain = 1.001
			has(draw(), "Caution: est. loss >5%")
			cmp.gain = 0.001
			has(draw(), "Small score gain")
			ctx.worn[1].inst.stats.health = 75
			has(draw(), "est. loss >5%") -- 150 / 1500: exactly 10%
			ctx.worn[1].inst.stats.health = 76
			has(draw(), "est. loss >10%")
			it.stats.health = 76
			lacks(draw(), "est. loss")
			it.stats.health = 0
			local n = reads.max
			for _, gain in ipairs({ -1, 0, 1e-6 }) do
				cmp.gain = gain
				lacks(draw(), "est. loss")
			end
			T.eq(reads.max, n)
			cmp.gain = 1
			_G.UnitStat = function() return 21 end
			ctx.worn[1].inst.stats.health = 50
			lacks(draw(), "est. loss") -- crossing 20: 15 + 4 + 50
			ctx.worn[1].inst.stats = { health = 76, hp5 = 99 }
			_G.UnitStat = nil
			has(draw(), "est. loss >5%")
		end)
		fx.done()
	end,
	active_talents_and_pool_breakpoints = function()
		local fx, ns, ctx = fixture()
		local it = item(900051, 1, { sp = 20 })
		local cmp = { slot = 1, score = 21, base = 20, gain = 1 }
		local function draw() return lines(ns, ctx, it, cmp) end
		withSheet(function()
			local ranks = {}
			_G.C_ClassTalents = { GetActiveConfigID = function() return 7 end }
			_G.C_Traits = { GetNodeInfo = function(cfg, id)
				if cfg == 7 then return { ranksPurchased = ranks[id] } end
			end }
			_G.C_Secrets = { ShouldUnitPowerMaxBeSecret = function(u, p) return u ~= "player" or p ~= 0 end }
			_G.UnitPowerMax = function(u, p) if u == "player" and p == 0 then return 1500 end end
			_G.UnitStat = function(_, i) return i == 3 and 106 or 110 end
			wear(ns, ctx, 1, item(900052, 1, { sta = 5, int = 5 }))
			ctx.cls, ctx.spec = "hunter", "beastmastery"
			ranks[104992] = 0
			lacks(draw(), "Tradeoff")
			ranks[104992] = 5
			has(draw(), ">5% of max health")
			lacks(draw(), "of max mana")
			ctx.cls = "warlock"
			ranks[105907], ranks[105903] = 2, 3
			has(draw(), ">5% of max health")
			has(draw(), ">5% of max mana")
			ranks[105907] = nil
			has(draw(), "Check health")
			ctx.cls = "priest"
			ranks[105837] = 5
			has(draw(), ">5% of max mana")
			ranks[105837] = 0
			lacks(draw(), "of max mana")
			ctx.raceBit = 64
			has(draw(), ">5% of max mana")
			ctx.raceBit = 32
			has(draw(), ">5% of max health")
			ctx.cls, ctx.raceBit = "druid", 8
			_G.GetShapeshiftForm = function() return 1 end
			_G.GetShapeshiftFormInfo = function() return nil, true, true, 5487 end
			ranks[104958] = 5
			_G.UnitStat = function() return 120 end
			has(draw(), ">5% of max health")
			_G.GetShapeshiftForm = function() return 0 end
			lacks(draw(), "of max health")
		end)
		fx.done()
	end,
	mana_secrets_thresholds_and_non_mana_classes = function()
		local fx, ns, ctx = fixture()
		local it = item(900053, 1, { sp = 24 })
		local old = item(900054, 1, { mana = 75 })
		wear(ns, ctx, 1, old)
		local function draw() return lines(ns, ctx, it) end
		withSheet(function()
			local reads = 0
			_G.UnitPowerMax = function() reads = reads + 1; return 1500 end
			_G.C_Secrets = { ShouldUnitPowerMaxBeSecret = function() return true end }
			has(draw(), "Check mana")
			T.eq(reads, 0)
			_G.C_Secrets.ShouldUnitPowerMaxBeSecret = function() return false end
			lacks(draw(), "Tradeoff")
			old.stats.mana = 150
			has(draw(), ">5% of max mana")
			old.stats.mana = 151
			has(draw(), ">10% of max mana")
			it.stats.mana = 76
			lacks(draw(), "Tradeoff")
			it.stats.mana = nil
			_G.issecretvalue = function(v) return v == 1500 end
			has(draw(), "Check mana")
			local n = reads
			ctx.cls = "rogue"
			lacks(draw(), "Check mana")
			ctx.cls = "warrior"
			lacks(draw(), "Check mana")
			T.eq(reads, n)
		end)
		fx.done()
	end,
	restricted_and_unusable_sheet = function()
		local fx, ns, ctx = fixture()
		wear(ns, ctx, 1, item(900042, 1, { sta = 9 }))
		local it = item(900043, 1, { spShadow = 17 })
		local function fallback(key, value)
			local old = _G[key]
			_G[key] = value
			local text = lines(ns, ctx, it)
			_G[key] = old
			has(text, "impact unknown")
			has(text, "Health: -9 Sta")
			lacks(text, "est. loss")
		end
		withSheet(function(reads)
			local function restricted() error("restricted") end
			fallback("InCombatLockdown", function() return true end)
			fallback("UnitAffectingCombat", function() return true end)
			fallback("UnitAffectingCombat", nil)
			fallback("issecretvalue", nil)
			fallback("canaccessvalue", restricted)
			fallback("C_Secrets", { ShouldUnitHealthMaxBeSecret = function() return true end })
			T.eq(reads.max, 0)
			fallback("issecretvalue", function(v) return v == 1500 end)
			fallback("canaccessvalue", function(v) return v ~= 1500 end)
			fallback("UnitHealthMax", restricted)
			fallback("UnitHealthMax", function() return 0 end)
			fallback("UnitHealthMax", function() return 0/0 end)
			fallback("UnitHealthMax", function() return "1500" end)
			T.eq(reads.sta, 0)
			fallback("UnitStat", restricted)
			fallback("issecretvalue", function(v) return v == 100 end)
			fallback("UnitStat", function() return 3 end)
			has(lines(ns, ctx, it), "est. loss >5%")
		end)
		fx.done()
	end,
	loss_tracks_the_replacement_not_the_slot_group = function()
		local fx, ns, ctx = fixture()
		wear(ns, ctx, 11, item(900044, 11, { sta = 20 }))
		wear(ns, ctx, 12, item(900045, 11, { sta = 6 }))
		local it = item(900046, 11, { int = 30 })
		local r = { c = { inst = it, score = 25 }, gain = 5, base = 20,
			slot = { slot = 11, key = "finger" }, compareSlot = 12 }
		withSheet(function(reads)
			local tip = U.tip
			tip.GetObjectType = dock
			ns.Tooltip.ShowRowCard(tip, r, ctx, ctx, true)
			local card = ns.Tooltip.DockCard(tip)
			has(card.check.text, "vs Ring 2")
			has(card.check.text, "est. loss >5%")
			tip.GetObjectType = nil
			local shown, text = ns.Tooltip.ShowRowCard(tip, r, ctx, ctx, false)
			T.ok(not shown)
			T.eq(text, card.check.text)
			r.compareSlot = 11
			local _, other = ns.Tooltip.ShowRowCard(tip, r, ctx, ctx, false)
			has(other, "est. loss >10%")
			local n = reads.max
			r.at = 39
			local _, future = ns.Tooltip.ShowRowCard(tip, r, ctx, ctx, false)
			has(future, "impact unknown")
			r.at, r.setDelta = nil, 1
			local _, set = ns.Tooltip.ShowRowCard(tip, r, ctx, ctx, false)
			has(set, "impact unknown")
			T.eq(reads.max, n)
		end)
		fx.done()
	end,
	loss_combines_both_hands_and_pair = function()
		local fx, ns, ctx = fixture()
		wear(ns, ctx, 16, item(900047, 13, { sta = 4 }))
		wear(ns, ctx, 17, item(900048, 23, { sta = 4 }))
		local staff = item(900049, 17, { int = 30, sta = 2 })
		withSheet(function(reads)
			has(lines(ns, ctx, staff), "est. loss >5%")
			ctx.worn[17].bag = true
			has(lines(ns, ctx, staff), "impact unknown")
			T.eq(reads.max, 1)
			staff.stats.sta = 12
			wear(ns, ctx, 16, staff)
			ctx.worn[17] = nil
			local main = item(900050, 13, { int = 30, sta = 2 })
			local off = item(900051, 23, { int = 30, sta = 4 })
			local cmp = { slot = 16, base = 20, gain = 1, score = 21, partnerInst = off }
			has(lines(ns, ctx, main, cmp), "est. loss >5%")
			off.stats.sta = 5
			lacks(lines(ns, ctx, main, cmp), "est. loss")
			cmp.slot, cmp.partnerInst = 17, nil
			has(lines(ns, ctx, off, cmp), "impact unknown")
		end)
		fx.done()
	end,
	ring_slot_survives_auction_and_planner = function()
		local fx, ns, ctx = fixture()
		wear(ns, ctx, 11, ns.Score.Instance(ns.Items.Get(1980))) -- Underworld Band
		wear(ns, ctx, 12, ns.Score.Instance(ns.Items.Get(1077))) -- Defias Mage Ring
		local result = require("ahstub").result(1993, 500)
		local rows = ns.AH.Build({ { itemKey = result.itemKey, minPrice = 500, result = result } }, ctx, 0)
		local r = rows[1]
		local tip = U.tip
		tip.GetObjectType = dock
		ns.Window.RowLines(r, ctx, ctx, nil, nil, { { left = "Auction", right = "5s" } })
		local card = ns.Tooltip.DockCard(tip)
		has(card.main.vs.text, "Defias Mage Ring")
		has(card.check.text, "vs Ring 2")
		has(card.check.text, "Mana: +3 Int")
		lacks(card.check.text, "Sta")
		has(card.detailRows[1].l.text, "Underworld Band")
		has(card.detailRows[2].l.text, "Defias Mage Ring")
		has(card.detailRows[3].l.text, "Auction")
		local browser = ns.Browser.Gains({ finger = { r.c } }, ctx)
		tip.GetObjectType = nil
		ns.Window.RowLines(browser.finger[1], ctx, ctx)
		local raw = table.concat(tip.lines, "\n")
		has(raw, "Questing Score")
		has(raw, card.check.text)
		r.anySuffix = { best = "one variant" }
		tip.GetObjectType = dock
		ns.Tooltip.ShowRowCard(tip, r, ctx, ctx, false)
		has(card.check.text, "unavailable")
		lacks(card.check.text, "+3 Int")
		fx.done()
	end,
	unique_trinket_and_direct_stats = function()
		local fx, ns, ctx = fixture()
		wear(ns, ctx, 13, item(900011, 12, {}))
		wear(ns, ctx, 14, item(900012, 12, { int = 6, sta = 9, mana = 20, health = 10, mp5 = 2, hp5 = 4 }))
		local it = item(900012, 12, { int = 8, sta = 5, mana = 5, health = 33, mp5 = 3, hp5 = 2 })
		it.unique, it.bonus = true, 1
		local text = lines(ns, ctx, it)
		has(text, "vs Trinket 2")
		has(text, "Mana: +2 Int, -15 mana, +1 MP5")
		has(text, "Health: -4 Sta, +23 HP, -2 HP5")
		fx.done()
	end,
	both_hands_versus_one_and_owned = function()
		local fx, ns, ctx = fixture()
		wear(ns, ctx, 16, item(900016, 13, { int = 10, sta = 3 }))
		wear(ns, ctx, 17, item(900017, 23, { int = 6, sta = 7 }))
		ctx.worn[17].bag = true
		ctx.equipped = { [16] = ctx.worn[16] }
		local staff = item(900018, 17, { int = 18, sta = 5 })
		local text = lines(ns, ctx, staff)
		has(text, "vs both hands (best owned)")
		has(text, "Mana: +2 Int")
		has(text, "Health: -5 Sta")
		ctx.canDw = true
		local sword = item(900019, 13, { int = 10, sta = 10 })
		local cmp = ns.Equip.CompareHand(sword, ctx.w, ctx.cls, ctx.worn, 17, nil, ctx)
		local off = lines(ns, ctx, sword, cmp)
		has(off, "vs off hand")
		has(off, "Mana: +4 Int")
		has(off, "Health: +3 Sta")
		fx.done()
	end,
	pair_over_staff_and_incomplete_swap = function()
		local fx, ns, ctx = fixture()
		wear(ns, ctx, 16, item(900021, 17, { int = 3, sta = 5 }))
		local main = item(900022, 13, { int = 7, sta = 2 })
		local off = item(900023, 23, { int = 4, sta = 1 })
		local alone = lines(ns, ctx, off)
		has(alone, "vs two-hander")
		has(alone, "Mana: +1 Int")
		has(alone, "Health: -4 Sta")
		has(alone, "Needs a one-hander; not included")
		local rows = ns.Browser.Gains({ mainhand = { { inst = main, score = 5 } }, offhand = { { inst = off, score = 4 } } }, ctx)
		U.tip.GetObjectType = dock
		T.ok(rows.mainhand[1] and rows.offhand[1], "both halves should upgrade the staff together")
		for _, r in ipairs({ rows.mainhand[1], rows.offhand[1] }) do
			ns.Tooltip.ShowRowCard(U.tip, r, ctx, ctx, true)
			local card = ns.Tooltip.DockCard(U.tip)
			has(card.main.vs.text, "Item 900021")
			has(card.check.text, "vs two-hander (pair)")
			has(card.check.text, "Mana: +8 Int")
			has(card.check.text, "Health: -2 Sta")
			lacks(card.check.text, "not included")
		end
		fx.done()
	end,
	set_change_missing_data_and_empty_slot = function()
		local fx, ns, ctx = fixture()
		local it = item(900024, 1, { int = 4 })
		has(lines(ns, ctx, it), "vs empty slot")
		local cmp = ns.Equip.Compare(it, ctx.w, ctx.cls, ctx.worn, false, nil, ctx)
		cmp.setParts = { { "set", -2, "Breaks set", -2, -2 } }
		it.fromTable = true
		local text = lines(ns, ctx, it, cmp)
		has(text, "Mana: +4 Int")
		has(text, "Set bonuses excluded")
		has(text, "item-table stats")
		ctx.worn[1] = { inst = { id = 900025 }, score = 1 }
		local unknown = lines(ns, ctx, it)
		has(unknown, "unavailable")
		lacks(unknown, "+4 Int")
		ctx.worn[1] = nil
		local partial = ns.Live.Instance("item:900025", { Info = function() return "INVTYPE_HEAD", 1, 4, 1 end,
			Stats = function() return { ITEM_MOD_INTELLECT_SHORT = 7, ITEM_MOD_STAMINA_SHORT = "unknown" } end })
		has(lines(ns, ctx, partial), "unavailable")
		fx.done()
	end,
	role_guidance_and_no_stale_card = function()
		local fx, ns, ctx = fixture()
		U.tip.GetObjectType = dock
		local it = item(900026, 1, { sta = 2 })
		local r = { c = { inst = it, score = 3 }, gain = 3, slot = { slot = 1, key = "head" } }
		local function draw(cls, spec, mode)
			ctx.cls, ctx.spec, ctx.mode = cls, spec, mode
			ctx.band, ctx.lo = ns.Bands.For(cls, spec, ctx.level, mode)
			ctx.w = ctx.band.w
			ns.Tooltip.ShowRowCard(U.tip, r, ctx, ctx, false)
			return ns.Tooltip.DockCard(U.tip)
		end
		local card = draw("hunter", "beastmastery", "questing")
		has(card.check.text, "Dungeon DPS; check pet skills and ammo")
		draw("druid", "bear", "questing")
		has(card.check.text, "Dungeon Tank")
		draw("priest", "shadow", "dungeon_heal")
		T.ok(not card.check:IsShown())
		lacks(card.bandTag.text, "Questing")
		lacks(lines(ns, ctx, it), "Dungeon check")
		ctx.mode = "questing"
		wear(ns, ctx, 1, it)
		lacks(lines(ns, ctx, it), "Dungeon check")
		lacks(lines(ns, ctx, it, { score = 1, blocked = "wrong weapon" }), "Dungeon check")
		fx.done()
	end,
}
