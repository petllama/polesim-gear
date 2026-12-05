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
		T.eq(table.concat(ns.Bands.Modes("priest", "shadow"), ","), "questing,dungeon_heal,dungeon_dps")
		T.eq(table.concat(ns.Bands.Modes("warrior", "arms"), ","), "questing,dungeon_dps")
		T.eq(table.concat(ns.Bands.Modes("paladin", "holy"), ","), "questing,dungeon_heal")
		T.eq(table.concat(ns.Bands.Modes("warrior", "protection"), ","), "questing")
		local qprof = ns.Bands.Profile("priest", "shadow", "questing")
		T.ok(qprof and qprof.summary:lower():find("wand", 1, true), "shadow questing mentions wand")
		T.ok(qprof and qprof.warning:lower():find("dungeon", 1, true), "shadow questing warns about dungeons")
		local hprof = ns.Bands.Profile("priest", "shadow", "dungeon_heal")
		T.ok(hprof and hprof.summary:lower():find("intellect", 1, true), "dungeon heal mentions intellect")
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
		T.ok((bwq.w.spi or 0) > 1, "warrior questing values Spirit")
		T.eq(bwd.w.spi or 0, 0, "warrior dungeon dps drops Spirit")
		T.eq(bwd.w.dodge or 0, 0, "warrior dungeon dps drops Dodge")
		T.ok((bwd.w.sta or 0) >= 0.2, "warrior dungeon dps keeps light Sta floor")
		T.ok((bd.w.sta or 0) >= 0.2, "shadow dungeon dps keeps light Sta floor")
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
		-- Pure DPS at 60: only dungeon_dps
		T.eq(table.concat(ns.Bands.Modes("hunter", "marksmanship", 60), ","), "dungeon_dps")
		T.eq(table.concat(ns.Bands.Modes("warrior", "arms", 60), ","), "dungeon_dps")
		-- Hybrid DPS at 60: dungeon_dps first, dungeon_heal second, no questing
		T.eq(table.concat(ns.Bands.Modes("priest", "shadow", 60), ","), "dungeon_dps,dungeon_heal")
		-- Primary healer at 60: only dungeon_heal
		T.eq(table.concat(ns.Bands.Modes("paladin", "holy", 60), ","), "dungeon_heal")
		T.eq(table.concat(ns.Bands.Modes("priest", "holy", 60), ","), "dungeon_heal")
		-- Tanks at 60 keep their tank profile (not forced into healer)
		T.eq(table.concat(ns.Bands.Modes("warrior", "protection", 60), ","), "questing")
		T.eq(table.concat(ns.Bands.Modes("paladin", "protection", 60), ","), "questing,dungeon_heal")
		T.eq(table.concat(ns.Bands.Modes("druid", "bear", 60), ","), "questing,dungeon_heal")
		-- Below 60 still includes questing
		T.eq(table.concat(ns.Bands.Modes("hunter", "marksmanship", 59), ","), "questing,dungeon_dps")

		-- EffectiveMode upgrades saved "questing" at 60 to endgame mode automatically
		ns.char = { mode = "questing" }
		T.eq(ns.Spec.EffectiveMode("hunter", "marksmanship", 1, 60), "dungeon_dps")
		T.eq(ns.Spec.EffectiveMode("priest", "shadow", 1, 60), "dungeon_dps")
		T.eq(ns.Spec.EffectiveMode("paladin", "holy", 1, 60), "dungeon_heal")
		T.eq(ns.Spec.EffectiveMode("paladin", "protection", 1, 60), "questing")

		-- Full UI at level 60 Hunter: TabWeights, AHPanel, and Onboarding modal disable Questing
		local fx = F.load({ cls = "hunter", spec = "marksmanship", level = 60, mode = "dungeon_dps" })
		local U, fns = fx.U, fx.ns
		fx.open()
		local wp = fx.tab("weights")
		local wModes = U.menu(wp.mode)
		T.eq(#wModes, 1, "level 60 MM hunter has only 1 weight type")
		T.eq(wModes[1].text, "Dungeon DPS")
		T.eq(wp.mode:IsEnabled(), false, "single endgame mode locks dropdown")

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

		-- AH dropdown at 60 shows endgame modes only (no Questing)
		local api = A.stub({}, 50)
		_G.C_AuctionHouse = api
		local ahf = U.new("Frame", _G.UIParent, "AuctionHouseFrame")
		ahf:SetSize(800, 540)
		ahf.BrowseResultsFrame, ahf.ItemBuyFrame = false, false
		fns._frame.scripts.OnEvent(fns._frame, "ADDON_LOADED", "Blizzard_AuctionHouseUI")
		local ahItems = U.menu(fns.AHPanel.frame.spec)
		T.ok(#ahItems >= 3, "level 60 Hunter AH picker lists specs")
		for _, it in ipairs(ahItems) do
			T.ok(it.text:find("Dungeon DPS", 1, true) ~= nil, "level 60 Hunter AH picker only lists Dungeon DPS: " .. tostring(it.text))
		end
		_G.C_AuctionHouse, _G.AuctionHouseFrame = nil, nil
		fx.done()
	end,
}
