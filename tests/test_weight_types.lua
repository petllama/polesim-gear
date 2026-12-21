-- Weight types (Open World Questing, Dungeon Healing, Dungeon DPS) across Bands, Spec, Context,
-- Tooltip, Window, TabWeights, TabSettings, and AHPanel.
local T = require("t")
local F = require("winfix")
local A = require("ahstub")

local CORE = { "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua",
	"Score.lua", "Bands.lua", "Spec.lua", "Equip.lua", "Live.lua", "Browser.lua", "Options.lua",
	"Context.lua", "Tooltip.lua" }

return {
	modes_and_profiles = function()
		local ns = T.addon(CORE)
		-- Leveling (< 60) includes questing + dungeon modes, hides level-60-only raid modes
		T.eq(table.concat(ns.Bands.Modes("priest", "shadow", 34), ","), "questing,dungeon_dps,dungeon_heal")
		T.eq(table.concat(ns.Bands.Modes("warrior", "arms", 34), ","), "questing,dungeon_dps")
		T.eq(table.concat(ns.Bands.Modes("paladin", "holy", 34), ","), "questing,dungeon_heal")
		T.eq(table.concat(ns.Bands.Modes("warrior", "protection", 34), ","), "questing,dungeon_tank")
		T.eq(table.concat(ns.Bands.Modes("paladin", "protection", 34), ","), "questing,dungeon_tank,dungeon_heal")
		T.eq(table.concat(ns.Bands.Modes("druid", "bear", 34), ","), "questing,dungeon_tank,dungeon_heal")
		local qprof = ns.Bands.Profile("priest", "shadow", "questing")
		T.ok(qprof and qprof.summary:lower():find("wand", 1, true), "shadow questing mentions wand")
		T.ok(qprof and qprof.warning:lower():find("dungeon", 1, true), "shadow questing warns about dungeons")
		local hprof = ns.Bands.Profile("priest", "shadow", "dungeon_heal")
		T.ok(hprof and hprof.summary:lower():find("intellect", 1, true), "dungeon heal mentions intellect")
		local function profile(cls, spec, mode, level)
			return ns.Bands.Profile(cls, spec, mode, level)
		end
		for _, mode in ipairs({ "questing", "dungeon_dps" }) do
			T.ok(profile("hunter", "beastmastery", mode, 35).warning:find("mana", 1, true))
		end
		T.ok(profile("priest", "shadow", "dungeon_heal", 26).warning:find("between pulls", 1, true))
		T.eq(profile("priest", "shadow", "dungeon_heal", 60), hprof, "leveling guidance leaves endgame profile intact")
		local tprof = ns.Bands.Profile("warrior", "protection", "dungeon_tank")
		T.ok(tprof and tprof.summary:lower():find("tank", 1, true), "dungeon tank profile present")
		local rprof = ns.Bands.Profile("warrior", "arms", "raid_dps")
		T.ok(rprof and rprof.summary:lower():find("raid", 1, true), "raid dps profile present")
	end,

	shadow_priest_dungeon_heal_vs_questing_scores = function()
		local ns = T.addon(CORE)
		local bq = ns.Bands.For("priest", "shadow", 34, "questing")
		local bh, _, sdh = ns.Bands.For("priest", "shadow", 34, "dungeon_heal")
		local bd = ns.Bands.For("priest", "shadow", 34, "dungeon_dps")
		T.eq(sdh.ref, "heal")
		T.eq(bh.style, "any")
		-- Compare +10 Int vs +10 Sta
		local intItem = { stats = { int = 10 }, armor = 0, dps = 0 }
		local staItem = { stats = { sta = 10 }, armor = 0, dps = 0 }
		T.ok(ns.Score.Score(staItem, bq.w, "priest", "gear") > ns.Score.Score(intItem, bq.w, "priest", "gear"),
			"questing 30-39 favors Sta over Int")
		T.ok(ns.Score.Score(intItem, bh.w, "priest", "gear") > ns.Score.Score(staItem, bh.w, "priest", "gear") * 5,
			"dungeon healing strongly favors Int over Sta")
		-- Generic +Spell Power counts as healing, pure +Spell Damage only does not
		local spItem = { stats = { sp = 10 }, armor = 0, dps = 0 }
		local spDmgItem = { stats = { spDmg = 10 }, armor = 0, dps = 0 }
		T.eq(ns.Score.Score(spItem, bh.w, "priest", "gear"), 10)
		T.eq(ns.Score.Score(spDmgItem, bh.w, "priest", "gear"), 0)
		-- Warrior Dungeon DPS drops solo Spirit & Dodge
		local bwq = ns.Bands.For("warrior", "arms", 34, "questing")
		local bwd = ns.Bands.For("warrior", "arms", 34, "dungeon_dps")
		local bwd60 = ns.Bands.For("warrior", "arms", 60, "dungeon_dps")
		T.ok((bwq.w.spi or 0) > 0.3 and (bwq.w.spi or 0) <= (bwq.w.sta or 0), "warrior questing values Spirit moderately below Stamina")
		T.eq(bwd.w.spi or 0, 0, "warrior dungeon dps drops Spirit")
		T.eq(bwd.w.dodge or 0, 0, "warrior dungeon dps drops Dodge")
		T.ok((bwd.w.sta or 0) >= 0.1, "warrior pre-60 dungeon dps keeps light Sta floor")
		T.ok((bd.w.sta or 0) >= 0.1, "shadow pre-60 dungeon dps keeps light Sta floor")
		T.ok((bwd60.w.sta or 0) >= 0.2, "warrior L60 dungeon dps keeps 0.2 Sta floor")
	end,

	context_mode_switch_and_tooltip = function()
		local fx = F.load({ cls = "priest", spec = "shadow", level = 34 })
		local ns = fx.ns
		-- Replace F.load's stubbed Context with real mode switching on Spec + Bands + Tooltip
		T.eq(ns.Spec.Mode(1), "questing")
		ns.Spec.SetMode(1, "heal")
		T.eq(ns.Spec.Mode(1), "dungeon_heal")
		T.eq(ns.Spec.Display("priest", "shadow", "dungeon_heal"), "Shadow (Dungeon Heal)")
		local bh, lo, sd = ns.Bands.For("priest", "shadow", 34, "dungeon_heal")
		local ctx = { cls = "priest", spec = "shadow", mode = "dungeon_heal", level = 34, band = bh, lo = lo, ref = sd.ref, w = bh.w }
		local cmp = { score = 24, gain = 10, base = 14, slot = 5 }
		local lines = ns.Tooltip.Lines(cmp, { stats = { int = 10 }, rl = 30 }, ctx, false, true)
		T.ok(lines[2][1]:find("Shadow %(Dungeon Heal%)"), "tooltip names Dungeon Heal: " .. lines[2][1])
		T.ok(lines[2][1]:find("Healing"), "tooltip ref is Healing: " .. lines[2][1])
		fx.done()
	end,

	ah_dropdown_dungeon_heal_mode = function()
		local fx = F.load({ cls = "priest", spec = "shadow", level = 34 })
		local U, ns = fx.U, fx.ns
		local api = A.stub({}, 50)
		_G.C_AuctionHouse = api
		local ahf = U.new("Frame", _G.UIParent, "AuctionHouseFrame")
		ahf:SetSize(800, 540)
		ahf.BrowseResultsFrame, ahf.ItemBuyFrame = false, false
		ns._frame.scripts.OnEvent(ns._frame, "ADDON_LOADED", "Blizzard_AuctionHouseUI")
		local items = U.menu(ns.AHPanel.frame.spec)
		local foundHeal, foundDps = false, false
		for _, it in ipairs(items) do
			if it.text == "Shadow (Dungeon Heal)" then foundHeal = true end
			if it.text == "Shadow (Dungeon DPS)" then foundDps = true end
		end
		T.ok(foundHeal, "AH dropdown offers Shadow (Dungeon Heal)")
		T.ok(foundDps, "AH dropdown offers Shadow (Dungeon DPS)")
		T.eq(#U.overflows(ns.AHPanel.frame), 0, table.concat(U.overflows(ns.AHPanel.frame), "; "))
		_G.C_AuctionHouse, _G.AuctionHouseFrame = nil, nil
		fx.done()
	end,

	manual_offspec_without_dual_spec = function()
		local fx = F.load({ cls = "priest", spec = "shadow", level = 34 })
		local U, ns = fx.U, fx.ns
		-- No dual spec (GetNumSpecGroups = 1)
		_G.GetNumSpecGroups = function() return 1 end
		fx.open()
		local p = fx.tab("settings")
		T.eq(p.offLabel:IsShown(), true)
		T.eq(p.offSpec:IsShown(), true)
		T.eq(p.offMode:IsShown(), true)
		T.eq(p.offMode:IsEnabled(), false, "offMode disabled while Off-spec is None")
		T.eq(ns.Spec.Other("priest"), nil, "no other spec when Off-spec is None")
		-- Pick Off-spec = Shadow, then Off-spec Weight type = Dungeon Healing
		for _, it in ipairs(U.menu(p.offSpec)) do if it.text == "Shadow" then it.select() end end
		T.eq(ns.char.offSpec, "shadow")
		-- Same spec + same questing mode -> still nil (no duplicate blue line)
		T.eq(ns.Spec.Other("priest"), nil, "same spec and same mode does not duplicate")
		T.eq(p.offMode:IsEnabled(), true, "offMode enabled once Off-spec is picked")
		for _, it in ipairs(U.menu(p.offMode)) do if it.text == "Dungeon Healing" then it.select() end end
		T.eq(ns.char.offMode, "dungeon_heal")
		local okey, osrc, ogrp = ns.Spec.Other("priest")
		T.eq(okey, "shadow"); T.eq(osrc, "chosen"); T.eq(ogrp, "off")
		-- Tooltip line shows (off-spec)
		local oline = ns.Tooltip.OtherLine({ gain = 14.2, base = 20 }, { cls = "priest", spec = "shadow", mode = "dungeon_heal", group = "off" })
		T.eq(oline[1], "Shadow (Dungeon Heal) (off-spec)")
		T.eq(#U.overflows(p), 0, table.concat(U.overflows(p), "; "))
		-- Switching Off-spec back to None clears it
		for _, it in ipairs(U.menu(p.offSpec)) do if it.text == "None" then it.select() end end
		T.eq(ns.char.offSpec, nil)
		T.eq(ns.Spec.Other("priest"), nil)
		fx.done()
	end,

	endgame_level_60_hides_questing = function()
		local ns = T.addon(CORE)
		-- Pure DPS at 60: dungeon_dps + raid_dps (no questing)
		T.eq(table.concat(ns.Bands.Modes("hunter", "marksmanship", 60), ","), "dungeon_dps,raid_dps")
		T.eq(table.concat(ns.Bands.Modes("warrior", "arms", 60), ","), "dungeon_dps,raid_dps")
		-- Hybrid DPS at 60: dungeon + raid DPS & Healing, no questing
		T.eq(table.concat(ns.Bands.Modes("priest", "shadow", 60), ","), "dungeon_dps,raid_dps,dungeon_heal,raid_heal")
		-- Primary healer at 60: dungeon_heal + raid_heal
		T.eq(table.concat(ns.Bands.Modes("paladin", "holy", 60), ","), "dungeon_heal,raid_heal")
		T.eq(table.concat(ns.Bands.Modes("priest", "holy", 60), ","), "dungeon_heal,raid_heal")
		-- All 3 Tanks at 60 are now 100% endgame-only too (dungeon_tank + raid_tank, no questing!)
		T.eq(table.concat(ns.Bands.Modes("warrior", "protection", 60), ","), "dungeon_tank,raid_tank")
		T.eq(table.concat(ns.Bands.Modes("paladin", "protection", 60), ","), "dungeon_tank,raid_tank,dungeon_heal,raid_heal")
		T.eq(table.concat(ns.Bands.Modes("druid", "bear", 60), ","), "dungeon_tank,raid_tank,dungeon_heal,raid_heal")
		-- Below 60 includes questing and hides level-60-only raid modes
		T.eq(table.concat(ns.Bands.Modes("hunter", "marksmanship", 59), ","), "questing,dungeon_dps")
		T.eq(table.concat(ns.Bands.Modes("warrior", "protection", 59), ","), "questing,dungeon_tank")

		-- EffectiveMode upgrades saved "questing" at 60 to endgame mode for ALL specs including tanks
		ns.char = { mode = "questing" }
		T.eq(ns.Spec.EffectiveMode("hunter", "marksmanship", 1, 60), "dungeon_dps")
		T.eq(ns.Spec.EffectiveMode("priest", "shadow", 1, 60), "dungeon_dps")
		T.eq(ns.Spec.EffectiveMode("paladin", "holy", 1, 60), "dungeon_heal")
		T.eq(ns.Spec.EffectiveMode("warrior", "protection", 1, 60), "dungeon_tank")
		T.eq(ns.Spec.EffectiveMode("paladin", "protection", 1, 60), "dungeon_tank")
		T.eq(ns.Spec.EffectiveMode("druid", "bear", 1, 60), "dungeon_tank")
		-- Saved raid_dps works at 60 and falls back to questing below 60
		ns.char = { mode = "raid_dps" }
		T.eq(ns.Spec.EffectiveMode("hunter", "marksmanship", 1, 60), "raid_dps")
		T.eq(ns.Spec.EffectiveMode("hunter", "marksmanship", 1, 59), "questing")

		-- Full UI at level 60 Hunter: TabWeights offers Dungeon DPS + Raid DPS, no Questing
		local fx = F.load({ cls = "hunter", spec = "marksmanship", level = 60, mode = "dungeon_dps" })
		local U, fns = fx.U, fx.ns
		fx.open()
		local wp = fx.tab("weights")
		local wModes = U.menu(wp.mode)
		T.eq(#wModes, 2, "level 60 MM hunter has Dungeon DPS + Raid DPS")
		T.eq(wModes[1].text, "Dungeon DPS")
		T.eq(wModes[2].text, "Raid DPS")
		T.eq(wp.mode:IsEnabled(), true, "two endgame modes keep dropdown enabled")

		-- Onboarding modal at 60 disables Questing card and defaults to Dungeon DPS
		local ob = fns.Onboard.Show()
		local qCard, dpsCard
		for _, c in ipairs(ob.cards) do
			if c.key == "questing" then qCard = c end
			if c.key == "dungeon_dps" then dpsCard = c end
		end
		T.eq(qCard.disabled, true, "Questing card disabled at 60")
		T.eq(dpsCard.selected, true, "Dungeon DPS selected by default at 60")
		qCard.scripts.OnClick(qCard)
		T.eq(dpsCard.selected, true, "clicking disabled Questing card does not switch away")
		ob:Hide()

		-- AH dropdown at 60 shows endgame modes only (Dungeon DPS / Raid DPS, no Questing)
		local api = A.stub({}, 50)
		_G.C_AuctionHouse = api
		local ahf = U.new("Frame", _G.UIParent, "AuctionHouseFrame")
		ahf:SetSize(800, 540)
		ahf.BrowseResultsFrame, ahf.ItemBuyFrame = false, false
		fns._frame.scripts.OnEvent(fns._frame, "ADDON_LOADED", "Blizzard_AuctionHouseUI")
		local ahItems = U.menu(fns.AHPanel.frame.spec)
		T.ok(#ahItems >= 4, "level 60 Hunter AH picker lists endgame specs and modes")
		for _, it in ipairs(ahItems) do
			T.ok(it.text:find("Dungeon DPS", 1, true) ~= nil or it.text:find("Raid DPS", 1, true) ~= nil,
				"level 60 Hunter AH picker only lists endgame modes: " .. tostring(it.text))
		end
		_G.C_AuctionHouse, _G.AuctionHouseFrame = nil, nil
		fx.done()
	end,

	non_trinket_combat_effects = function()
		local ns = T.addon(CORE)
		-- Ironfoe (11684), Felstriker (12590), Thrash Blade (17705), Wolfshead Helm (8345)
		local bf = ns.Bands.For("warrior", "fury", 60, "raid_dps")
		local ironfoe = ns.Score.Instance(ns.Items.Get(11684))
		local fs = ns.Score.Instance(ns.Items.Get(12590))
		local effIf, edIf = ns.Score.EffectBonus(ironfoe, bf.w)
		local effFs, edFs = ns.Score.EffectBonus(fs, bf.w)
		T.ok(effIf > 10, "Ironfoe effect bonus scored for Fury: " .. tostring(effIf))
		T.ok(edIf and edIf.note and edIf.note:find("Orcs", 1, true), "Ironfoe carries Orc caveat note")
		T.ok(effFs > 15, "Felstriker effect bonus scored for Fury: " .. tostring(effFs))
		T.ok(edFs and edFs.note and edFs.note:find("Guaranteed crits", 1, true), "Felstriker carries proc caveat note")
		T.eq(ns.Score.UnscoredEffect(ironfoe, bf.w), false, "Ironfoe no longer flagged unscored")
		T.eq(ns.Score.UnscoredEffect(fs, bf.w), false, "Felstriker no longer flagged unscored")

		-- Prot Warrior Dungeon Tank uses Stamina-scaled effect scores (:dungeon_tank)
		local bt = ns.Bands.For("warrior", "protection", 60, "dungeon_tank")
		local effFsTank = ns.Score.EffectBonus(fs, bt.w)
		T.ok(effFsTank > 5 and effFsTank < effFs, "Felstriker tank bonus scaled to Stamina points: " .. tostring(effFsTank))

		-- Wolfshead Helm (8345) scored for Feral Cat
		local bc = ns.Bands.For("druid", "feral", 60, "raid_dps")
		local wolf = ns.Score.Instance(ns.Items.Get(8345))
		local effWolf = ns.Score.EffectBonus(wolf, bc.w)
		T.ok(effWolf > 10, "Wolfshead Helm scored for Feral Cat: " .. tostring(effWolf))
	end,

	live_hit_cap_awareness = function()
		local ns = T.addon(CORE)
		-- Exact WoW: Forever target hit caps
		local p, s = ns.Bands.HitCap("questing"); T.eq(p, 5); T.eq(s, 4)
		p, s = ns.Bands.HitCap("dungeon_dps"); T.eq(p, 6); T.eq(s, 6)
		p, s = ns.Bands.HitCap("dungeon_tank"); T.eq(p, 6); T.eq(s, 6)
		p, s = ns.Bands.HitCap("raid_dps"); T.eq(p, 8); T.eq(s, 17)
		p, s = ns.Bands.HitCap("raid_tank"); T.eq(p, 8); T.eq(s, 17)
		p, s = ns.Bands.HitCap("raid_heal"); T.eq(p, nil); T.eq(s, nil)

		-- Talent hit exported on bands (Mage Frost has 6% Precision spell hit; Fury Warrior excludes OH-only Furious Precision)
		local bFrost = ns.Bands.For("mage", "frost", 60, "raid_dps")
		T.eq(bFrost.spellHitTal, 6, "Frost Mage L60 has 6% Precision spell hit")
		local bFury = ns.Bands.For("warrior", "fury", 60, "raid_dps")
		T.eq(bFury.hitTal or 0, 0, "Fury Warrior yellow hitTal excludes off-hand-only Furious Precision")
		local bRogue = ns.Bands.For("rogue", "combat", 60, "raid_dps")
		T.eq(bRogue.hitTal, 3, "Combat Rogue L60 has 3% Precision hit")

		-- 2H Raid Arms Warrior at exact 8% Hit cap: +2% Hit ring gains 0 from Hit and shows Hit capped note
		local bArms = ns.Bands.For("warrior", "arms", 60, "raid_dps")
		local wArms = bArms.w
		local wornAtCap = {
			[1] = { inst = { id = 1, inv = 1, stats = { hit = 8 } }, score = 0 },
			[11] = { inst = { id = 2, inv = 11, stats = { str = 10 } }, score = 10 },
			[12] = { inst = { id = 3, inv = 11, stats = { str = 20 } }, score = 20 },
		}
		local wh, wsh = ns.Score.WornHit(wornAtCap, bArms)
		T.eq(wh, 8, "WornHit sums gear hit")
		local hitCtx = { mode = "raid_dps", canDw = false, wornHit = wh, wornSpellHit = wsh }
		local hitRing = { id = 4, inv = 11, stats = { str = 10, hit = 2 }, armor = 0, dps = 0 }
		local cmpCap = ns.Equip.Compare(hitRing, wArms, "warrior", wornAtCap, false, nil, hitCtx)
		T.near(cmpCap.gain, 0, 1e-4, "extra +2% hit above 8% cap yields 0 gain for 2H Arms")
		T.ok(cmpCap.hitCapAdj < -10, "hitCapAdj strips full excess hit value")
		T.ok(cmpCap.hitCapNote and cmpCap.hitCapNote:find("Hit capped", 1, true), "shows Hit capped note: " .. tostring(cmpCap.hitCapNote))

		-- Dropping excess Hit above cap (10% -> 8%) recovers redundant Hit penalty so pure Str ring is an UPGRADE!
		local wornOver = {
			[1] = { inst = { id = 1, inv = 1, stats = { hit = 8 } }, score = 0 },
			[11] = { inst = { id = 2, inv = 11, stats = { str = 5, hit = 2 } }, score = 5 + 2 * wArms.hit },
			[12] = { inst = { id = 3, inv = 11, stats = { str = 30 } }, score = 30 },
		}
		local whO, wshO = ns.Score.WornHit(wornOver, bArms)
		T.eq(whO, 10)
		local pureStrRing = { id = 5, inv = 11, stats = { str = 15 }, armor = 0, dps = 0 }
		local cmpDrop = ns.Equip.Compare(pureStrRing, wArms, "warrior", wornOver, false, nil,
			{ mode = "raid_dps", canDw = false, wornHit = whO, wornSpellHit = wshO })
		T.near(cmpDrop.gain, 10, 1e-4, "dropping redundant 2% hit (10% -> 8%) for +10 Str is a +10 Str upgrade")

		-- Dual Wield tapers past 8% cap to 35% value instead of 0%
		local cmpDw = ns.Equip.Compare(hitRing, wArms, "warrior", wornAtCap, true, nil,
			{ mode = "raid_dps", canDw = true, wornHit = 8, wornSpellHit = 8 })
		T.near(cmpDw.gain, 2 * wArms.hit * ns.Score.DW_OVER_CAP_SHARE, 1e-3, "DW retains 35% hit value past 8% yellow cap")
		T.ok(cmpDw.hitCapNote and cmpDw.hitCapNote:find("Special Hit capped", 1, true), "DW shows Special Hit capped note")

		-- Tooltip.Lines renders Hit capped note and Shift breakdown Hit cap adjustment
		local ctx = { cls = "warrior", spec = "arms", mode = "raid_dps", level = 60, band = bArms, lo = 60, ref = "str", w = wArms, worn = wornAtCap }
		local lines = ns.Tooltip.Lines(cmpCap, hitRing, ctx, true, true)
		local sawNote, sawAdj = false, false
		for _, ln in ipairs(lines) do
			if ln[1] and ln[1]:find("Hit capped", 1, true) then sawNote = true end
			if ln[1] and ln[1]:find("Hit cap adjustment", 1, true) then sawAdj = true end
		end
		T.ok(sawNote, "tooltip lines include Hit capped note")
		T.ok(sawAdj, "Shift breakdown includes Hit cap adjustment line")
	end,

	shift_breakdown_expands_under_main_and_offspec = function()
		local fx = F.load({ cls = "priest", spec = "shadow", level = 28, mode = "dungeon_heal" })
		local U, ns = fx.U, fx.ns
		-- Main spec: Shadow (Dungeon Healing) where Draconic Infused Emblem (22268) has 0 healing effect
		-- Off-spec: Shadow (Dungeon DPS) where Draconic Infused Emblem has +8.4 proc
		ns.char.offSpec = "shadow"
		ns.char.offMode = "dungeon_dps"
		local bh, lo, sdh = ns.Bands.For("priest", "shadow", 28, "dungeon_heal")
		local bd, loD, sdd = ns.Bands.For("priest", "shadow", 28, "dungeon_dps")
		local ctx = { cls = "priest", spec = "shadow", mode = "dungeon_heal", level = 28, band = bh, lo = lo, ref = sdh.ref, w = bh.w, worn = {} }
		local off = { cls = "priest", spec = "shadow", mode = "dungeon_dps", level = 28, band = bd, lo = loD, ref = sdd.ref, w = bd.w, worn = {}, other = true, group = "off" }
		local origOther = ns.Context.Other
		ns.Context.Other = function() return off end

		local tip = U.new("GameTooltip", _G.UIParent, "TestShiftTip")
		tip.GetObjectType = function() return "GameTooltip" end
		local inst = ns.Score.Instance(ns.Items.Get(22268)) -- Draconic Infused Emblem (Phase 1 UBRS)
		local row = { c = { inst = inst, score = 0 }, gain = 0, base = 0, slot = { key = "trinket1", slot = 13 } }

		local function yOf(w) local p = w.points[1]; return p and p[#p] end
		-- Without Shift: neither breakdown shown; off-spec sits 4px below main (-(73+4) = -77)
		ns.Tooltip.ShowRowCard(tip, row, ctx, nil, false)
		local card = ns.Tooltip.DockCard(tip)
		T.ok(card and card:IsShown(), "dock card shown")
		T.eq(card.partDiv:IsShown(), false, "main breakdown hidden without Shift")
		T.eq(card.offPartDiv:IsShown(), false, "off-spec breakdown hidden without Shift")
		T.eq(yOf(card.off), -77, "off-spec sits 4px below main when collapsed")

		-- With Shift: main breakdown expands below main, off-spec shifts down below main breakdown,
		-- and off-spec's own breakdown expands below off-spec showing the Draconic Infused Emblem proc!
		ns.Tooltip.ShowRowCard(tip, row, ctx, nil, true)
		T.eq(card.partDiv:IsShown(), true, "main breakdown shown with Shift")
		T.eq(card.offPartDiv:IsShown(), true, "off-spec breakdown shown with Shift")
		local mainPartY = -yOf(card.parts[1].l)
		local offBoxY = -yOf(card.off)
		local offPartY = -yOf(card.offParts[1].l)
		T.ok(mainPartY > 73 and mainPartY < offBoxY, "main breakdown sits between main box and off-spec box")
		T.ok(offPartY > offBoxY + 24, "off-spec breakdown sits below off-spec box")
		local sawOffProc = false
		for _, pr in ipairs(card.offParts) do
			if pr.l:IsShown() and pr.l.text and pr.l.text:find("Draconic Infused Emblem", 1, true) then
				sawOffProc = true
				T.eq(pr.r.text, "8.40", "off-spec breakdown displays proc score")
			end
		end
		T.ok(sawOffProc, "off-spec Shift breakdown shows Draconic Infused Emblem proc (sim)")
		ns.Context.Other = origOther
		fx.done()
	end,
}
