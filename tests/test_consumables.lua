local T = require("t")

local function loadAddon()
	return T.addon({
		"Core.lua",
		"Data/Weights.lua",
		"Data/Consumables.lua",
		"Bands.lua",
		"Spec.lua",
		"Consumables.lua",
		"AH.lua",
	})
end

return {
	["catalog and lookup decode cleanly across modes"] = function()
		local ns = loadAddon()
		local C = ns.Consumables
		T.ok(ns.DATA.consumables and ns.DATA.consumables.catalog, "consumables data loaded")
		local flask = C.Meta(13512)
		T.ok(flask, "Flask of Supreme Power in catalog")
		T.eq(flask.cat, "flask")
		T.eq(flask.name, "Flask of Supreme Power")

		local mageCtx = { cls = "mage", spec = "frost", mode = "raid_dps", level = 60, ref = "spFrost" }
		local r = C.Lookup(13512, mageCtx)
		T.ok(r and r.eq > 150, "Flask of Supreme Power scores >150 Frost SP on Raid Frost Mage")
		T.eq(r.slotRank, 1, "Flask of Supreme Power is #1 Flask for Frost Mage")

		local oil = C.Lookup(20750, mageCtx)
		local lesser = C.Lookup(20746, mageCtx)
		T.ok(oil and lesser and oil.eq > lesser.eq and lesser.eq > 0, "Wizard Oil outranks Lesser Wizard Oil for Frost")
	end,

	["dual-wield OH values and Engineering filter"] = function()
		local ns = loadAddon()
		local C = ns.Consumables
		local rogueCtx = { cls = "rogue", spec = "combat", mode = "dungeon_dps", level = 60, ref = "agi" }
		local dp = C.Lookup(20844, rogueCtx)
		T.ok(dp and dp.eq > 40, "Deadly Poison V has strong MH score on Combat Rogue")
		T.ok(dp.ohEq and dp.ohEq > 20, "Deadly Poison V carries dual-wield OH score")

		local withEng = C.List(rogueCtx, { eng = true })
		local noEng = C.List(rogueCtx, { eng = false })
		T.ok(#withEng > #noEng, "Engineering filter removes Engineering-only explosives")
		for _, r in ipairs(noEng) do
			T.ok(not r.meta.reqProf, "no Engineering item in eng=false list")
		end
	end,

	["TooltipLines and BestBySlot"] = function()
		local ns = loadAddon()
		local C = ns.Consumables
		local ctx = { cls = "warrior", spec = "arms", mode = "raid_dps", level = 60, ref = "str" }
		local best = C.BestBySlot(ctx, { eng = false })
		T.ok(#best >= 4, "BestBySlot returns multiple stacking slots")
		local seen = {}
		for _, r in ipairs(best) do
			T.ok(not seen[r.meta.cat], "one #1 per slot")
			seen[r.meta.cat] = true
		end
		local lines = C.TooltipLines(best[1].id, ctx, true)
		T.ok(lines and #lines >= 3, "TooltipLines returns formatted lines")
		T.ok(lines[1][1]:find("PoleSim consumable", 1, true), "labelled header")
		T.ok(lines[1][2]:find("pts", 1, true), "score in pts")
		T.ok(lines[2][1]:find("Equivalent to", 1, true), "plain-English stat equivalence line")
		T.ok(lines[3][1]:find("#1 ", 1, true), "#1 slot rank shown")
	end,

	["AH.ConsumableQueries and AH.BuildConsumables score AH listings by Gain/g"] = function()
		local ns = loadAddon()
		local qs = ns.AH.ConsumableQueries(60, 0)
		T.eq(#qs, 2, "two AH consumable browse queries (Consumables + Explosives)")
		local ctx = { cls = "mage", spec = "frost", mode = "raid_dps", level = 60, ref = "spFrost" }
		local found = {
			["13512:0:0"] = { itemKey = { itemID = 13512, itemSuffix = 0, itemLevel = 0 }, minPrice = 500000, totalQuantity = 3, result = { minPrice = 500000 } },
			["13454:0:0"] = { itemKey = { itemID = 13454, itemSuffix = 0, itemLevel = 0 }, minPrice = 20000, totalQuantity = 10, result = { minPrice = 20000 } },
		}
		local rows, counts, prices = ns.AH.BuildConsumables(found, ctx, {})
		T.eq(#rows, 2, "both consumables scored")
		T.eq(counts.results, 2)
		T.eq(rows[1].c.inst.id, 13512, "Flask wins by raw Gain")
		T.ok(rows[1].result ~= nil, "row carries browse result for AH.Select")
		T.ok(prices.exact and prices.any and prices.hist, "prices table has exact/any/hist")
		local byVal = ns.AH.Sort(rows, "value", false)
		T.eq(byVal[1].c.inst.id, 13454, "2g Greater Arcane Elixir wins by Gain/g over 50g Flask")
		T.ok(byVal[1].value > byVal[2].value, "Gain/g computed accurately")

		local fired = 0
		ns.On("AH_CHANGED", function() fired = fired + 1 end)
		T.eq(ns.AH.ScanKind(), "gear")
		ns.AH.SetScanKind("consumables")
		T.eq(ns.AH.ScanKind(), "consumables")
		T.eq(fired, 1, "SetScanKind fires AH_CHANGED")
		ns.AH.SetScanKind("gear")
		T.eq(ns.AH.ScanKind(), "gear")
		T.eq(fired, 2)
	end,

	["TabConsumables renders level 26 questing consumables and Best by Slot"] = function()
		local F = require("winfix")
		local W = require("wow")
		local prevLvl, prevCls = W.level, W.class
		local fx = F.load({ cls = "warrior", spec = "arms", level = 26 })
		fx.open()
		local p = fx.tab("consumables")
		T.eq(fx.ns.Options.View().tab, "consumables", "Options.TABS accepts consumables")
		T.ok(p.list and p.list.provided and #p.list.provided >= 20, "level 26 list populated")
		T.ok(p.prepRows and #p.prepRows >= 3, "Best by Slot prep rows created")
		T.ok(p.bandTxt and p.bandTxt.text == "L29", "questing band resolves to L29 at level 26")
		-- render rows through initRow and click a prep row to filter by category
		fx.U.rows(p.list, 10)
		T.eq(p.engBtn.label.text, "Eng: On", "Eng button starts On")
		p.engBtn:Click("LeftButton")
		T.eq(p.engBtn.label.text, "Eng: Off", "Eng button updates label to Off")
		p.engBtn:Click("LeftButton")
		T.eq(p.engBtn.label.text, "Eng: On", "Eng button toggles back to On")
		local firstCat = p.prepRows[1].catKey
		p.prepRows[1].scripts.OnClick(p.prepRows[1])
		T.eq(fx.ns.TabConsumables.view.cat, firstCat, "clicking Best by Slot row filters list")
		T.ok(#p.list.provided > 0 and #p.list.provided < 50, "filtered list is narrower")
		fx.done()
		W.level, W.class = prevLvl, prevCls
	end,

	["pure HP and mana potions are excluded and exact durations preserved"] = function()
		local ns = loadAddon()
		local C = ns.Consumables
		local healCtx = { cls = "priest", spec = "shadow", mode = "dungeon_heal", level = 26, ref = "heal" }
		-- Pure HP/Mana restores are excluded
		for _, id in ipairs({ 118, 929, 13446, 2455, 3385, 3827, 13444, 18253, 12662, 282011, 282013 }) do
			T.eq(C.Lookup(id, healCtx), nil, "pure restore excluded: " .. id)
		end
		-- Persistent buffs & combat potions remain scored with exact DBC durations and no noisy GCD cooldowns
		local cleric = C.Lookup(250331, healCtx)
		T.ok(cleric and cleric.eq >= 19.5, "Lesser Cleric's Elixir scored")
		T.eq(cleric.meta.dur, 30, "Lesser Cleric's Elixir has exact 30m duration")
		T.eq(cleric.meta.cd, 0, "3s item GCD omitted from cooldown")
		local mender = C.Lookup(250949, { cls = "priest", spec = "holy", mode = "raid_heal", level = 60, ref = "heal" })
		T.ok(mender and mender.eq > 10, "combat buff potion (Major Mender's Potion) stays scored")
		T.eq(mender.meta.cd, 120, "real 120s combat potion CD preserved")
	end,

	["Arrows paints +# consumable badges on bags, crafting, and quest reward icons"] = function()
		local F = require("winfix")
		local W = require("wow")
		local prevLvl, prevCls = W.level, W.class
		local fx = F.load({ cls = "priest", spec = "shadow", mode = "dungeon_heal", level = 26 })
		local ns, U = fx.ns, fx.U
		local btn = U.new("Button", _G.UIParent)
		-- Lesser Cleric's Elixir (250331, L25, +20 Healing) gets +20 top badge and no gear arrow
		ns.Arrows.Paint(btn, "item:250331:0:0:0:0:0:0:0")
		local badge = ns.Arrows.ConsumableBadge(btn)
		T.ok(badge and badge:IsShown(), "consumable badge shown on bag/vendor icon")
		T.ok(badge.text:find("+20", 1, true), "badge shows +20: " .. tostring(badge.text))
		-- Minor Wizard Oil (20744, L5, +8.0 Healing) gets +8.0
		ns.Arrows.Paint(btn, "item:20744:0:0:0:0:0:0:0")
		T.ok(badge:IsShown() and badge.text:find("+8.0", 1, true), "badge shows +8.0: " .. tostring(badge.text))
		-- Above-level consumable (Flask 13512, L50) hidden in bags at L26, shown when allowAboveLevel=true (crafting)
		ns.Arrows.Paint(btn, "item:250333:0:0:0:0:0:0:0")
		T.eq(badge:IsShown(), false, "above-level consumable hidden in bags")
		ns.Arrows.Paint(btn, "item:250333:0:0:0:0:0:0:0", nil, true)
		T.eq(badge:IsShown(), true, "above-level recipe shown in crafting UI")
		-- Clearing link hides badge
		ns.Arrows.Paint(btn, nil)
		T.eq(badge:IsShown(), false, "badge hidden when slot empty")
		fx.done()
		W.level, W.class = prevLvl, prevCls
	end,

	["Misc label, seasonal event items hidden by default, and Blasted Lands gated to L45+"] = function()
		local ns = loadAddon()
		local C = ns.Consumables
		-- Category label renamed to "Misc"
		local miscCat
		for _, cdef in ipairs(C.Categories()) do
			if cdef.key == "other" then miscCat = cdef.label end
		end
		T.eq(miscCat, "Misc", "other category renamed to Misc")
		-- Level 26 Shadow Priest questing: no seasonal buffs by default, no L45 Blasted Lands turn-ins
		local q26 = { cls = "priest", spec = "shadow", mode = "questing", level = 26, ref = "spShadow" }
		local defList = C.List(q26)
		local evList = C.List(q26, { events = true })
		T.ok(#evList > #defList, "enabling events adds seasonal items")
		for _, r in ipairs(defList) do
			T.ok(not r.meta.event, "no seasonal item in default list: " .. r.meta.name)
			T.ok(r.meta.lvl <= 29, "no above-band L45 Blasted Lands item at L26: " .. r.meta.name)
		end
		T.eq(C.Lookup(8410, { cls = "warrior", spec = "arms", mode = "questing", level = 26, ref = "ap" }), nil, "R.O.I.D.S. gated out of L29 band")
		T.ok(C.Lookup(8410, { cls = "warrior", spec = "arms", mode = "questing", level = 49, ref = "ap" }) ~= nil, "R.O.I.D.S. present at L49")
		-- Toasted Smorc (23211) is tagged seasonal/event
		local smorc = C.Meta(23211)
		T.ok(smorc and smorc.event == true, "Toasted Smorc tagged as seasonal event")
	end,

	["TabConsumables respects player level + Look Ahead in Dungeon Healing mode"] = function()
		local F = require("winfix")
		local W = require("wow")
		local prevLvl, prevCls = W.level, W.class
		local fx = F.load({ cls = "priest", spec = "shadow", mode = "dungeon_heal", level = 26 })
		fx.open()
		local p = fx.tab("consumables")
		-- Look Ahead = 0 ("Now"): every shown consumable must have req lvl <= 26 (no L50 Flasks or L45 Oils)
		T.ok(#p.list.provided > 0, "has usable consumables at L26")
		for _, row in ipairs(p.list.provided) do
			T.ok((row.entry.meta.lvl or 0) <= 26, "L26 Now excludes >L26: " .. row.entry.meta.name .. " L" .. tostring(row.entry.meta.lvl))
			T.ok(not row.entry.meta.event, "excludes Toasted Smorc / seasonal items by default: " .. row.entry.meta.name)
		end
		-- Look Ahead = +5 (L31): expands to include L27-L31 items (e.g. Lesser Wizard Oil L30)
		local nNow = #p.list.provided
		fx.ns.Window.SetAhead(5)
		T.ok(#p.list.provided > nNow, "Look Ahead +5 adds L27-L31 consumables")
		for _, row in ipairs(p.list.provided) do
			T.ok((row.entry.meta.lvl or 0) <= 31, "L26 +5 excludes >L31: " .. row.entry.meta.name)
		end
		fx.done()
		W.level, W.class = prevLvl, prevCls
	end,
}
