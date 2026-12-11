-- Phase 1 Forever epic fallback source & raid gating:
-- LocalCodex decodes 'f' -> raid_tbd, Sources.View classifies raid_tbd and Onyxia's Head quests
-- (7490, 7491, 7495, 7496) as kind = "raid", Sources.For falls back to LocalCodex raid_tbd when
-- live Polestar.Codex lacks a source, and Browser.Candidate/SlotRows/Pass/Rows gate them behind
-- the `raid` filter (default OFF, matching `raids=False` on the web Armory).
local T = require("t")

local function fakeSources(itemsBlob, npcsBlob)
	return {
		items = itemsBlob or "\n\n",
		quests = "\n\n",
		npcs = npcsBlob or "\n\n",
		objects = "\n\n",
		instances = {},
		zones = {},
		factions = {},
		skills = {},
	}
end

local function player(overrides)
	local p = {
		faction = "H",
		classBit = 16,
		raceBit = 16,
		completed = function() return false end,
	}
	for k, v in pairs(overrides or {}) do p[k] = v end
	return p
end

return {
	localcodex_decodes_f_to_raid_tbd = function()
		local ns = T.addon({ "Core.lua", "LocalCodex.lua" })
		ns.DATA = {
			sources = fakeSources("\n\n279484\t\tfp1_raid\n280924\t\tf\n"),
		}
		local a = ns.LocalCodex.Item(279484)
		T.ok(a and #a.sources == 1, "decoded fp1_raid")
		T.eq(a.sources[1].type, "raid_tbd")
		T.eq(a.sources[1].tag, "p1_raid")

		local b = ns.LocalCodex.Item(280924)
		T.ok(b and #b.sources == 1, "decoded bare f with default tag")
		T.eq(b.sources[1].type, "raid_tbd")
		T.eq(b.sources[1].tag, "p1_raid")
	end,

	sources_view_formats_raid_tbd = function()
		local ns = T.addon({ "Core.lua", "Sources.lua" })
		local v = ns.Sources.View({ type = "raid_tbd", tag = "p1_raid" }, {}, player(), 60, false)
		T.ok(v, "raid_tbd produced a source view")
		T.eq(v.kind, "raid")
		T.ok(v.kind ~= "dungeon", "raid_tbd is raid, not dungeon")
		T.eq(v.ok, true)
		T.eq(v.text, "Phase 1 Raid (source TBD)")
		T.eq(v.where, "Phase 1 Raid (source TBD)")
		T.eq(v.instanceKey, "phase1-raid-tbd")
	end,

	sources_view_gates_onyxia_head_quests_as_raid = function()
		local ns = T.addon({ "Core.lua", "Sources.lua" })
		local quests = {
			[7490] = { id = 7490, title = "Victory for the Horde", level = 60, minLevel = 60, faction = "H", zone = 1454 },
			[7491] = { id = 7491, title = "For All To See", level = 60, minLevel = 60, faction = "H", zone = 1454, pre = { 7490 } },
			[7495] = { id = 7495, title = "Victory for the Alliance", level = 60, minLevel = 60, faction = "A", zone = 1453 },
			[7496] = { id = 7496, title = "Celebrating Good Times", level = 60, minLevel = 60, faction = "A", zone = 1453, pre = { 7495 } },
			[100]  = { id = 100,  title = "Normal Quest", level = 60, minLevel = 55, faction = "H", zone = 1454 },
		}
		local codex = {
			Quest = function(id) return quests[id] end,
			Zone = function(id) return id == 1454 and { name = "Orgrimmar" } or { name = "Stormwind City" } end,
		}
		local horde = player({ faction = "H" })
		local ally = player({ faction = "A", raceBit = 1 })

		local vh = ns.Sources.View({ type = "quest", quest = 7491, choice = true }, codex, horde, 60, false)
		T.ok(vh, "7491 view created")
		T.eq(vh.kind, "raid", "Onyxia Horde turn-in 7491 has kind = raid")
		T.eq(vh.ok, true)
		T.eq(vh.questId, 7491)
		T.eq(vh.title, "For All To See")
		T.eq(vh.level, 60)
		T.eq(vh.where, "Onyxia's Lair")
		T.eq(vh.instanceKey, "onyxias-lair")
		T.eq(vh.text, "Quest: For All To See (60), a choice")
		T.eq(vh.needs, "Victory for the Horde")

		local va = ns.Sources.View({ type = "quest", quest = 7496, choice = true }, codex, ally, 60, false)
		T.ok(va, "7496 view created")
		T.eq(va.kind, "raid", "Onyxia Alliance turn-in 7496 has kind = raid")
		T.eq(va.ok, true)
		T.eq(va.questId, 7496)
		T.eq(va.title, "Celebrating Good Times")
		T.eq(va.where, "Onyxia's Lair")
		T.eq(va.instanceKey, "onyxias-lair")
		T.eq(va.needs, "Victory for the Alliance")

		-- Pre-quests 7490 and 7495 are also marked as raid
		T.eq(ns.Sources.View({ type = "quest", quest = 7490 }, codex, horde, 60, false).kind, "raid")
		T.eq(ns.Sources.View({ type = "quest", quest = 7495 }, codex, ally, 60, false).kind, "raid")

		-- Non-Onyxia quests stay kind = "quest"
		local vn = ns.Sources.View({ type = "quest", quest = 100 }, codex, horde, 60, false)
		T.eq(vn.kind, "quest")
		T.eq(vn.where, "Orgrimmar")
		T.eq(vn.instanceKey, nil)
	end,

	sources_for_falls_back_to_localcodex_when_polestar_lacks_source = function()
		local ns = T.addon({ "Core.lua", "LocalCodex.lua", "Sources.lua" })
		ns.DATA = {
			sources = fakeSources(
				"\n\n279484\t\tfp1_raid\n279485\t\tv100,500,\n280924\t\tfp1_raid\n",
				"\n\n100\tTrader\t60\t\t\tH\t1411\t50\t50\n"
			),
		}
		local live = {
			Item = function(id)
				if id == 279484 then return { id = id, sources = {} } end
				if id == 280924 then return nil end
				if id == 279485 then return { id = id, sources = {} } end
				if id == 279486 then return { id = id, status = "retired", sources = {} } end
				return nil
			end,
			Quest = function() return nil end,
			IsLoaded = function() return true end,
		}
		_G.Polestar = { Codex = live }

		-- Empty sources in live Polestar.Codex -> falls back to LocalCodex raid_tbd
		local v1 = ns.Sources.For(279484, live, player(), 60, { rl = 60, il = 65 })
		T.eq(#v1, 1, "empty Polestar sources fell back to LocalCodex raid_tbd")
		T.eq(v1[1].kind, "raid")
		T.eq(v1[1].ok, true)
		T.eq(v1[1].text, "Phase 1 Raid (source TBD)")
		T.eq(v1[1].instanceKey, "phase1-raid-tbd")

		-- Missing item record in live Polestar.Codex -> also falls back to LocalCodex raid_tbd
		local v2 = ns.Sources.For(280924, live, player(), 60, { rl = 60, il = 65 })
		T.eq(#v2, 1, "nil Polestar item fell back to LocalCodex raid_tbd")
		T.eq(v2[1].text, "Phase 1 Raid (source TBD)")

		-- Non-raid_tbd sources in LocalCodex are NOT pulled when Polestar.Codex returns empty
		local v3 = ns.Sources.For(279485, live, player(), 60, { rl = 60, il = 65 })
		T.eq(#v3, 0, "only raid_tbd falls back from LocalCodex")

		-- Retired items stay hidden (nil)
		T.eq(ns.Sources.For(279486, live, player(), 60, { rl = 60, il = 65 }), nil)

		-- Level-less items respect the item-level gate on raid_tbd
		local v4 = ns.Sources.For(279484, live, player(), 20, { rl = 0, il = 65 })
		T.eq(#v4, 1)
		T.eq(v4[1].ok, false)

		_G.Polestar = nil
	end,

	browser_candidate_and_slot_rows_surface_at_l60 = function()
		local ns = T.addon({
			"Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua",
			"Items.lua", "Score.lua", "Bands.lua", "Spec.lua", "Equip.lua",
			"Options.lua", "LocalCodex.lua", "Sources.lua", "Browser.lua",
		})
		-- Shawl of the Seventh Vision (279484): real Phase 1 Forever cloth epic head in Data/Items.lua
		-- Onyxia Tooth Pendant (18404): real Onyxia's Head quest reward neck in Data/Items.lua
		-- Dragonslayer's Signet (18403): real Onyxia's Head quest reward ring in Data/Items.lua
		local epicId, neckId, ringId = 279484, 18404, 18403
		local itEpic = ns.Items.Get(epicId)
		local itNeck = ns.Items.Get(neckId)
		local itRing = ns.Items.Get(ringId)
		T.ok(itEpic and itEpic.inv == 1 and itEpic.q == 4 and itEpic.rl == 60, "279484 present in Data/Items.lua")
		T.ok(itNeck and itNeck.inv == 2, "18404 Onyxia Tooth Pendant present in Data/Items.lua")
		T.ok(itRing and itRing.inv == 11, "18403 Dragonslayer's Signet present in Data/Items.lua")
		ns.DATA.sources = fakeSources("\n\n" .. epicId .. "\t\tfp1_raid\n")

		local live = {
			Item = function(id)
				if id == epicId then return { id = epicId, sources = {} } end
				if id == neckId or id == ringId then
					return { id = id, sources = { { type = "quest", quest = 7491, choice = true }, { type = "quest", quest = 7496, choice = true } } }
				end
				return nil
			end,
			Quest = function(id)
				if id == 7491 then return { id = 7491, title = "For All To See", level = 60, minLevel = 60, faction = "H", zone = 1454 } end
				if id == 7496 then return { id = 7496, title = "Celebrating Good Times", level = 60, minLevel = 60, faction = "A", zone = 1453 } end
				return nil
			end,
			IsLoaded = function() return true end,
		}
		_G.Polestar = { Codex = live }

		local band, _, sd = ns.Bands.For("priest", "shadow", 60, "raid_dps")
		T.ok(band and sd, "priest/shadow L60 raid_dps band present")
		local byId = { [epicId] = itEpic, [neckId] = itNeck, [ringId] = itRing }
		local env = {
			cls = "priest",
			level = 60,
			ahead = 0,
			codex = live,
			rules = sd.rules,
			items = {
				Get = function(id) return byId[id] end,
				ByInv = function() return { [1] = { epicId }, [2] = { neckId }, [11] = { ringId } } end,
				Rl = function(id) return byId[id] and byId[id].rl or nil end,
			},
			player = player(),
			routeStep = function() return nil end,
			at = function() return { w = band.w, worn = {}, style = band.style, canDw = false } end,
		}

		-- Candidate tags both p1_raid and Onyxia's Head rewards with kind = "raid" only
		local cEpic = ns.Browser.Candidate(epicId, env, 60, band.w, "gear")
		T.ok(cEpic, "Browser.Candidate returned fallback P1 epic at L60")
		T.eq(cEpic.id, epicId)
		T.ok(cEpic.score > 0, "positive score")
		T.eq(cEpic.kinds.raid, true)
		T.eq(cEpic.kinds.dungeon, nil, "p1_raid is not tagged dungeon")
		T.eq(cEpic.sources[1].text, "Phase 1 Raid (source TBD)")

		local cNeck = ns.Browser.Candidate(neckId, env, 60, band.w, "gear")
		T.ok(cNeck, "Browser.Candidate returned Onyxia Tooth Pendant at L60")
		T.eq(cNeck.kinds.raid, true)
		T.eq(cNeck.kinds.quest, nil, "Onyxia reward is not tagged quest")
		T.eq(cNeck.sources[1].where, "Onyxia's Lair")

		local cRing = ns.Browser.Candidate(ringId, env, 60, band.w, "gear")
		T.ok(cRing, "Browser.Candidate returned Dragonslayer's Signet at L60")
		T.eq(cRing.kinds.raid, true)
		T.eq(cRing.kinds.quest, nil)

		-- Default filters (Options.FILTER_DEFAULTS, raid = false) EXCLUDE p1_raid and Onyxia rewards
		local defaults = ns.Options.FILTER_DEFAULTS
		T.eq(defaults.raid, false, "raid filter defaults OFF")
		local model = ns.Browser.Build(env)

		T.eq(#ns.Browser.SlotRows(model, "head", 0, defaults), 0, "default Pre-Raid filters exclude p1_raid head")
		T.eq(#ns.Browser.SlotRows(model, "neck", 0, defaults), 0, "default Pre-Raid filters exclude Onyxia neck")
		T.eq(#ns.Browser.SlotRows(model, "finger", 0, defaults), 0, "default Pre-Raid filters exclude Onyxia ring")
		T.eq(ns.Browser.Pass(model.now.head[1], defaults), false, "Browser.Pass rejects p1_raid under default filters")
		T.eq(ns.Browser.Pass(model.now.neck[1], defaults), false, "Browser.Pass rejects Onyxia reward under default filters")
		T.eq(#ns.Browser.Rows(model.now.head, "dungeon"), 0, "Browser.Rows('dungeon') excludes p1_raid")
		T.eq(#ns.Browser.Rows(model.now.neck, "quest"), 0, "Browser.Rows('quest') excludes Onyxia reward")

		-- Turning raid = true INCLUDES both p1_raid and Onyxia rewards
		local withRaid = { quest = true, dungeon = true, crafted = true, vendor = true, world = false, raid = true }
		local headRows = ns.Browser.SlotRows(model, "head", 0, withRaid)
		T.eq(#headRows, 1, "raid=true surfaces p1_raid head")
		T.eq(headRows[1].c.id, epicId)
		T.ok(headRows[1].gain > 0, "positive gain")
		T.eq(headRows[1].c.sources[1].text, "Phase 1 Raid (source TBD)")

		local neckRows = ns.Browser.SlotRows(model, "neck", 0, withRaid)
		T.eq(#neckRows, 1, "raid=true surfaces Onyxia Tooth Pendant")
		T.eq(neckRows[1].c.id, neckId)

		local ringRows = ns.Browser.SlotRows(model, "finger", 0, withRaid)
		T.eq(#ringRows, 1, "raid=true surfaces Dragonslayer's Signet")
		T.eq(ringRows[1].c.id, ringId)

		T.eq(#ns.Browser.Rows(model.now.head, "raid"), 1, "Browser.Rows('raid') returns p1_raid")
		T.eq(#ns.Browser.Rows(model.now.neck, "raid"), 1, "Browser.Rows('raid') returns Onyxia reward")

		_G.Polestar = nil
	end,

	real_localcodex_gates_onyxia_rewards_and_p1_raid = function()
		local ns = T.addon({
			"Core.lua", "Data/Sources.lua", "LocalCodex.lua", "Sources.lua",
		})
		T.ok(ns.LocalCodex.IsLoaded(), "bundled Data/Sources.lua loaded")
		local horde = player({ faction = "H" })
		local ally = player({ faction = "A", raceBit = 1 })
		for _, id in ipairs({ 18403, 18404, 18406 }) do
			local vh = ns.Sources.For(id, ns.LocalCodex, horde, 60)
			T.ok(#vh >= 1, "item " .. id .. " has sources for Horde")
			for _, s in ipairs(vh) do
				T.eq(s.kind, "raid", "item " .. id .. " source is raid (Horde)")
				T.eq(s.where, "Onyxia's Lair")
			end
			local va = ns.Sources.For(id, ns.LocalCodex, ally, 60)
			T.ok(#va >= 1, "item " .. id .. " has sources for Alliance")
			for _, s in ipairs(va) do
				T.eq(s.kind, "raid", "item " .. id .. " source is raid (Alliance)")
				T.eq(s.where, "Onyxia's Lair")
			end
		end
		local vp1 = ns.Sources.For(279484, ns.LocalCodex, horde, 60)
		T.eq(#vp1, 1, "279484 has raid_tbd source in LocalCodex")
		T.eq(vp1[1].kind, "raid")
	end,
}
