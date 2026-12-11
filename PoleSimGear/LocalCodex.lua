-- Bundled item-source adapter (Data/Sources.lua: open forever-db + open Polestar_Codex sources,
-- GPL-3.0). Implements the exact read contract PoleSim Gear expects from Polestar.Codex:
--   Item(id), Quest(id), Npc(id), Object(id), Instance(key), Zone(id), Faction(id), Load(), IsLoaded()
-- Used automatically whenever Polestar or Polestar_Codex is not installed/loaded. Records are stored
-- as sorted "\n<id>\t..." long-string blobs and binary-searched on demand (near-zero idle memory).
-- Optional LibForeverData enrichment: when LibForeverData is installed without Polestar, missing NPC
-- spawn coordinates or quest-giver NPCs fall back to LibForeverData.
local ADDON, ns = ...
local Local = {}
ns.LocalCodex = Local

local tonumber, type, floor = tonumber, type, math.floor
local sub, find, gmatch = string.sub, string.find, string.gmatch

local WEAK = { __mode = "v" }
local cache = {
	quest = setmetatable({}, WEAK),
	npc = setmetatable({}, WEAK),
	object = setmetatable({}, WEAK),
}

local function src()
	return type(ns.DATA) == "table" and type(ns.DATA.sources) == "table" and ns.DATA.sources or nil
end

function Local.IsLoaded() return src() ~= nil end
function Local.Load() return Local.IsLoaded() end

function Local.Release()
	cache.quest = setmetatable({}, WEAK)
	cache.npc = setmetatable({}, WEAK)
	cache.object = setmetatable({}, WEAK)
end

-- Binary-search a numeric-id-sorted "\n<id>\t<rest>" blob -> rest of line | nil.
local function findLine(blob, id)
	if type(blob) ~= "string" then return nil end
	id = tonumber(id)
	if not id then return nil end
	local lo, hi = 1, #blob
	while lo <= hi do
		local mid = floor((lo + hi) / 2)
		local nl = find(blob, "\n", mid, true)
		if not nl or nl > hi then
			hi = mid - 1
		else
			local _, e, v = find(blob, "^(%d+)\t", nl + 1)
			v = tonumber(v)
			if not v then
				-- fallback linear scan if a blob isn't strictly numeric
				local _, se = find(blob, "\n" .. id .. "\t", 1, true)
				if not se then return nil end
				local stop = find(blob, "\n", se + 1, true)
				return sub(blob, se + 1, (stop or #blob + 1) - 1)
			end
			if v == id then
				local stop = find(blob, "\n", e + 1, true)
				return sub(blob, e + 1, (stop or #blob + 1) - 1)
			end
			if v < id then lo = nl + 1 else hi = mid - 1 end
		end
	end
	return nil
end

local function splitTab(s)
	local t, n = {}, 0
	for f in gmatch(s .. "\t", "([^\t]*)\t") do
		n = n + 1
		t[n] = f
	end
	return t
end

local function splitComma(s)
	local t, n = {}, 0
	for f in gmatch(s .. ",", "([^,]*),") do
		n = n + 1
		t[n] = f
	end
	return t
end

local function numbers(s)
	local out = {}
	if not s or s == "" then return out end
	for d in gmatch(s, "%d+") do out[#out + 1] = tonumber(d) end
	return out
end

local function decodeSource(entry, skills)
	if not entry or entry == "" then return nil end
	local kind = sub(entry, 1, 1)
	local p = splitComma(sub(entry, 2))
	if kind == "q" then
		local q = tonumber(p[1])
		return q and { type = "quest", quest = q, choice = p[2] == "1" } or nil
	elseif kind == "d" then
		local npc = tonumber(p[1])
		return npc and { type = "drop", npc = npc, chance = tonumber(p[2]), instance = p[3] ~= "" and p[3] or nil } or nil
	elseif kind == "o" then
		local obj = tonumber(p[1])
		return obj and { type = "object", object = obj, chance = tonumber(p[2]) } or nil
	elseif kind == "c" then
		local spell = tonumber(p[1])
		local line = tonumber(p[2])
		return spell and { type = "craft", spell = spell, skillLine = line, skill = tonumber(p[3]),
			profession = line and skills and skills[line] or nil } or nil
	elseif kind == "v" then
		local npc = tonumber(p[1])
		return npc and { type = "vendor", npc = npc, cost = tonumber(p[2]), limited = p[3] == "1" } or nil
	elseif kind == "w" then
		return { type = "world", minLevel = tonumber(p[1]), maxLevel = tonumber(p[2]) }
	elseif kind == "f" then
		return { type = "raid_tbd", tag = p[1] ~= "" and p[1] or "p1_raid" }
	end
	return nil
end

function Local.Item(id)
	local D = src()
	if not D then return nil end
	id = tonumber(id)
	local line = id and findLine(D.items, id)
	if not line then return nil end
	local f = splitTab(line)
	local rec = { id = id, status = f[1] == "r" and "retired" or nil, sources = {} }
	local raw = f[2]
	if raw and raw ~= "" then
		local skills = D.skills
		for entry in gmatch(raw .. ";", "([^;]*);") do
			local s = decodeSource(entry, skills)
			if s then rec.sources[#rec.sources + 1] = s end
		end
	end
	return rec
end

-- Optional LibForeverData enrichment for missing NPC spawns or quest start NPCs.
local function lfd()
	local L = _G.LibForeverData
	return type(L) == "table" and L or nil
end

local function lfdStartNpc(qid)
	local L = lfd()
	if not (L and type(L.Quest) == "function") then return nil end
	local ok, q = pcall(L.Quest, qid)
	if not (ok and type(q) == "table" and type(q.start) == "table") then return nil end
	for _, s in ipairs(q.start) do
		if type(s) == "table" and s.kind == "npc" and type(s.id) == "number" then return s.id end
	end
	return nil
end

local function lfdNpcSpawn(nid)
	local L = lfd()
	if not (L and type(L.Spawns) == "function" and type(L.ToUiMap) == "function") then return nil end
	local ok, list = pcall(L.Spawns, "npc", nid)
	if not (ok and type(list) == "table" and type(list[1]) == "table") then return nil end
	local p = list[1]
	local okM, map, x, y = pcall(L.ToUiMap, p.map, p.x, p.y)
	if okM and map and x and y then return { map = map, x = x, y = y } end
	return nil
end

function Local.Quest(id)
	local D = src()
	if not D then return nil end
	id = tonumber(id)
	if not id then return nil end
	local hit = cache.quest[id]
	if hit ~= nil then return hit or nil end
	local line = findLine(D.quests, id)
	if not line then
		cache.quest[id] = false
		return nil
	end
	local f = splitTab(line)
	local startNpc = tonumber(f[8]) or lfdStartNpc(id)
	local elites = f[11]
	local objs = {}
	if elites and elites ~= "" then
		local e = {}
		if find(elites, "A", 1, true) then e.A = true end
		if find(elites, "H", 1, true) then e.H = true end
		objs[1] = { elites = e }
	end
	local rec = {
		id = id, title = f[1] ~= "" and f[1] or nil,
		level = tonumber(f[2]), minLevel = tonumber(f[3]),
		faction = f[4] ~= "" and f[4] or nil,
		races = tonumber(f[5]) or 0, classes = tonumber(f[6]) or 0,
		zone = tonumber(f[7]),
		start = startNpc and { npc = { startNpc } } or { npc = {} },
		pre = numbers(f[9]), preAny = numbers(f[10]),
		objectives = objs,
	}
	cache.quest[id] = rec
	return rec
end

function Local.Npc(id)
	local D = src()
	if not D then return nil end
	id = tonumber(id)
	if not id then return nil end
	local hit = cache.npc[id]
	if hit ~= nil then return hit or nil end
	local line = findLine(D.npcs, id)
	if not line then
		cache.npc[id] = false
		return nil
	end
	local f = splitTab(line)
	local inst = f[4] ~= "" and f[4] or nil
	local map, x, y = tonumber(f[6]), tonumber(f[7]), tonumber(f[8])
	local sp = (map and x and y) and { map = map, x = x, y = y } or (not inst and lfdNpcSpawn(id) or nil)
	local rec = {
		id = id, name = f[1] ~= "" and f[1] or nil,
		level = tonumber(f[2]), boss = f[3] == "1",
		instance = inst, faction = f[5] ~= "" and f[5] or nil,
		spawns = sp and { sp } or {},
	}
	cache.npc[id] = rec
	return rec
end

function Local.Object(id)
	local D = src()
	if not D then return nil end
	id = tonumber(id)
	if not id then return nil end
	local hit = cache.object[id]
	if hit ~= nil then return hit or nil end
	local line = findLine(D.objects, id)
	if not line then
		cache.object[id] = false
		return nil
	end
	local f = splitTab(line)
	local rec = { id = id, name = f[1] ~= "" and f[1] or nil, instance = f[2] ~= "" and f[2] or nil }
	cache.object[id] = rec
	return rec
end

function Local.Instance(key)
	local D = src()
	local r = D and D.instances and key and D.instances[key]
	if not r then return nil end
	local e = r.e
	if r.ea and UnitFactionGroup and UnitFactionGroup("player") == "Alliance" then e = r.ea end
	return {
		key = key, name = r.n, kind = r.k, levels = r.l,
		entrance = e and { map = e[1], x = e[2], y = e[3] } or nil,
	}
end

function Local.Zone(id)
	id = tonumber(id)
	if not id then return nil end
	local D = src()
	local name = D and D.zones and D.zones[id]
	if not name and C_Map then
		if type(C_Map.GetMapInfo) == "function" then
			local ok, info = pcall(C_Map.GetMapInfo, id)
			if ok and type(info) == "table" and info.name then name = info.name end
		end
		if not name and type(C_Map.GetAreaInfo) == "function" then
			local ok, a = pcall(C_Map.GetAreaInfo, id)
			if ok and type(a) == "string" and a ~= "" then name = a end
		end
	end
	return name and { id = id, name = name } or nil
end

function Local.Faction(id)
	id = tonumber(id)
	if not id then return nil end
	local D = src()
	local name = D and D.factions and D.factions[id]
	if not name and C_Reputation and type(C_Reputation.GetFactionDataByID) == "function" then
		local ok, data = pcall(C_Reputation.GetFactionDataByID, id)
		if ok and type(data) == "table" and data.name then name = data.name end
	end
	if not name and type(GetFactionInfoByID) == "function" then
		local ok, n = pcall(GetFactionInfoByID, id)
		if ok and type(n) == "string" and n ~= "" then name = n end
	end
	return name and { id = id, name = name } or nil
end
