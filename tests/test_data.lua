local T = require("t")
local FILES = { "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua" }
return {
	loads = function()
		local ns = T.addon(FILES)
		T.eq(ns.DATA.build, "1.60.1.71346")
		T.eq(ns.DATA.items:sub(1, 1), "\n")
		T.ok(ns.DATA.items:find("\n6540\tWillow Pants\t", 1, true))
		T.eq(ns.DATA.suffixes[12720].n, "of the Owl")
		T.eq(ns.DATA.rating.crit, 14)
		T.eq(#ns.DATA.specs.priest.holy.bands, 6)
		T.eq(ns.DATA.specs.priest.shadow.ref, "spShadow")
		T.eq(ns.DATA.proficiency.priest.bit, 16)
	end,
	healers_are_kill_sim = function()
		local ns = T.addon(FILES)
		for _, spec in ipairs({ "holy", "discipline" }) do
			for _, b in ipairs(ns.DATA.specs.priest[spec].bands) do
				T.eq(b.label, "Kill sim", spec)
				T.eq(b.w.heal, nil, spec)
			end
		end
	end,
	pvp_items_filtered_and_pve_preserved = function()
		local ns = T.addon(FILES)
		local items = ns.DATA.items
		local pvpIds = {
			272681, -- Premier High Warlord's Battle Mace
			272683, -- Premier High Warlord's Spellblade
			272857, -- Premier Grand Marshal's Warhammer
			19325, -- Don Julio's Band
			21563, -- Don Rodrigo's Band
			19323, -- The Unstoppable Force
			19321, -- The Immovable Object
			19312, -- Lei of the Lifegiver
			20057, -- Highlander's Plate Spaulders
			20157, -- Defiler's Chain Greaves
			19514, -- Protector's Band
			19510, -- Legionnaire's Band
			19518, -- Advisor's Ring
			19522, -- Lorekeeper's Ring
			19106, -- Ice Barbed Spear
			19024, -- Arena Grand Master
			274444, -- Greater Insignia of the Horde
		}
		for _, id in ipairs(pvpIds) do
			T.eq(items:find("\n" .. id .. "\t", 1, true), nil, "PvP item " .. id)
		end
		T.eq(items:find("\tPremier ", 1, true), nil, "Premier PvP item")
		if ns.DATA.sets then
			local pvpSets = {
				["The Defiler's Resolution"] = true,
				["Champion's Battlegear"] = true,
				["Field Marshal's Battlegear"] = true,
				["Warlord's Battlegear"] = true,
				["Lieutenant Commander's Battlegear"] = true,
			}
			for _, setDef in pairs(ns.DATA.sets) do
				T.eq(pvpSets[setDef.name], nil, "PvP set " .. tostring(setDef.name))
			end
		end
		local pveGuards = {
			"\n272434\tSentinel's Libram\t",
			"\n272436\tLibram of Economy\t",
			"\n22398\tIdol of Rejuvenation\t",
			"\n272438\tWeakness Analyzer\t",
			"\n272408\tCutthroat's Signet\t",
		}
		for _, entry in ipairs(pveGuards) do
			T.ok(items:find(entry, 1, true), "PvE guard missing: " .. entry:sub(2))
		end
	end,
}
