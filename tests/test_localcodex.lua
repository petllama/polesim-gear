-- LocalCodex (Data/Sources.lua): bundled GPL-3.0 open-source Codex fallback when Polestar is absent
-- or Polestar_Codex is disabled; optional LibForeverData coordinate/quest enrichment; priority ordering.
local T = require("t")
local F = require("winfix")

local FILES = { "Core.lua", "Data/Items.lua", "Data/Reagents.lua", "Data/Sources.lua",
	"Items.lua", "LocalCodex.lua", "Sources.lua", "Reagents.lua" }

return {
	-- Real Data/Sources.lua: all 7 Codex methods decode cleanly for quest, dungeon, craft, vendor and world items
	real_sources_decode = function()
		local ns = T.addon(FILES)
		local L = ns.LocalCodex
		T.ok(L.IsLoaded(), "Data/Sources.lua loaded")
		T.eq(L.Load(), true)

		-- Dungeon boss drop: Cruel Barb (5191) from Edwin VanCleef (639) in Deadmines
		local barb = L.Item(5191)
		T.ok(barb and #barb.sources > 0, "Cruel Barb has sources")
		local sawDrop = false
		for _, s in ipairs(barb.sources) do
			if s.type == "drop" and s.npc == 639 then sawDrop = true end
		end
		T.ok(sawDrop, "Cruel Barb drops from Edwin VanCleef (639)")
		local vancleef = L.Npc(639)
		T.ok(vancleef and vancleef.name and vancleef.boss, "VanCleef decoded as boss")
		T.ok(vancleef.instance, "VanCleef has instance key")
		local dm = L.Instance(vancleef.instance)
		T.ok(dm and dm.name and dm.kind == "dungeon", "Deadmines instance decoded")
		T.ok(dm.entrance and dm.entrance.map and dm.entrance.x and dm.entrance.y, "Deadmines has entrance coords")

		-- Crafted item: Spidersilk Boots (4320) -> Tailoring
		local boots = L.Item(4320)
		T.ok(boots and #boots.sources > 0, "Spidersilk Boots has craft source")
		local craft
		for _, s in ipairs(boots.sources) do if s.type == "craft" then craft = s break end end
		T.ok(craft and craft.skillLine == 197 and craft.profession == "Tailoring", "Tailoring profession resolved")

		-- Quest reward: Well-used Sword (1008) -> Quest 46
		local sword = L.Item(1008)
		local qsrc
		for _, s in ipairs(sword and sword.sources or {}) do if s.type == "quest" then qsrc = s break end end
		T.ok(qsrc and qsrc.quest == 46, "quest reward decoded")
		local q = L.Quest(46)
		T.ok(q and q.title and q.level and q.zone, "quest metadata decoded")
		local z = L.Zone(q.zone)
		T.ok(z and z.name, "zone name resolved")
		T.ok(q.start and q.start.npc and q.start.npc[1], "quest giver NPC present for waypoints")
		local giver = L.Npc(q.start.npc[1])
		T.ok(giver and giver.spawns and giver.spawns[1] and giver.spawns[1].map, "quest giver has spawn coords")

		-- Vendor item: Thick Cloth Vest (200)
		local vest = L.Item(200)
		local vsrc
		for _, s in ipairs(vest and vest.sources or {}) do if s.type == "vendor" then vsrc = s break end end
		T.ok(vsrc and vsrc.npc and vsrc.cost and vsrc.cost > 0, "vendor source + cost decoded")
		local vend = L.Npc(vsrc.npc)
		T.ok(vend and vend.name and vend.spawns and vend.spawns[1], "vendor NPC + spawn decoded")

		-- Faction lookup
		local fac = L.Faction(892)
		T.ok(fac and fac.name, "faction name resolved")

		-- Standalone reagent vendor price (e.g. Coarse Thread 2320)
		_G.Polestar = nil
		ns.Reagents.Reset()
		local price, tag = ns.Reagents.Price(2320)
		T.ok(price and price > 0 and tag == "vendor", "reagent vendor price works standalone: " .. tostring(price))

		-- Missing IDs return nil safely
		T.eq(L.Item(99999999), nil)
		T.eq(L.Quest(99999999), nil)
		T.eq(L.Npc(99999999), nil)
		T.eq(L.Object(99999999), nil)
		T.eq(L.Instance("no-such-instance"), nil)
		L.Release()
	end,

	-- Priority: Polestar.Codex wins when installed & loaded; LocalCodex takes over when absent or unloaded
	codex_priority = function()
		local ns = T.addon(FILES)
		_G.Polestar = nil
		T.eq(ns.Sources.Codex(), ns.LocalCodex, "no Polestar -> LocalCodex")

		local fake = { Item = function() return {} end, Quest = function() return {} end, IsLoaded = function() return true end }
		_G.Polestar = { Codex = fake }
		T.eq(ns.Sources.Codex(), fake, "loaded Polestar.Codex preferred")

		fake.IsLoaded = function() return false end
		T.eq(ns.Sources.Codex(), ns.LocalCodex, "unloaded Polestar.Codex falls back to LocalCodex")
		_G.Polestar = nil
	end,

	-- Optional LibForeverData enrichment fills missing NPC spawns and quest start NPCs
	libforeverdata_enrichment = function()
		local ns = T.addon({ "Core.lua", "LocalCodex.lua" })
		ns.DATA = {
			sources = {
				quests = "\n\n500\tTest Quest\t20\t15\tA\t0\t0\t1429\t\t\t\t\n",
				npcs = "\n\n600\tTest Giver\t20\t\t\tA\t\t\t\n",
				items = "\n\n", objects = "\n\n", instances = {}, zones = {}, factions = {}, skills = {},
			},
		}
		_G.LibForeverData = {
			Quest = function(id) return id == 500 and { start = { { kind = "npc", id = 600 } } } or nil end,
			Spawns = function(kind, id) return (kind == "npc" and id == 600) and { { map = 0, x = 100, y = 200 } } or {} end,
			ToUiMap = function(m, x, y) return 1429, 44.5, 62.3 end,
		}
		local q = ns.LocalCodex.Quest(500)
		T.eq(q.start.npc[1], 600, "start NPC enriched from LibForeverData")
		local npc = ns.LocalCodex.Npc(600)
		T.eq(npc.spawns[1].map, 1429)
		T.near(npc.spawns[1].x, 44.5)
		T.near(npc.spawns[1].y, 62.3)
		_G.LibForeverData = nil
	end,

	-- Full standalone window run with _G.Polestar = nil and real Data/Sources.lua
	standalone_window_full = function()
		_G.Polestar = nil
		local fx = F.load({ codex = false, level = 25, cls = "priest", spec = "shadow" })
		local ns, U = fx.ns, fx.U
		local f = fx.open()
		T.ok(f and f:IsShown(), "window opens standalone")
		T.ok(ns.Window.state.model, "model built from LocalCodex")
		T.eq(ns.Window.state.codex, ns.LocalCodex, "uses LocalCodex")
		-- Gear Plan has real upgrades
		local planRows = U.rows(ns.Window.Panel("plan").list)
		T.ok(#planRows > 0 and planRows[1].e and not planRows[1].e.empty, "Gear Plan populated standalone")
		-- Slot Upgrades, Sources, Weights, Settings all render cleanly
		ns.Window.OpenSlot("chest")
		T.ok(#U.rows(ns.Window.Panel("slot").list) > 0, "Slot Upgrades populated standalone")
		local src = fx.tab("sources")
		T.ok(ns.Window.state.groups and #ns.Window.state.groups.dungeon > 0, "Sources dungeons populated standalone")
		fx.tab("weights")
		local set = fx.tab("settings")
		T.ok(not set.polestarTitle.shown, "Settings hides Polestar section standalone")
		T.ok(not set.ask.shown, "Settings hides Ask again standalone")
		fx.done()
	end,
}
