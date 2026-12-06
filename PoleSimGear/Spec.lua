-- The character's PoleSim spec: from the talents (the column with the most points on Forever's
-- C_Traits class tree), or the one the player chose (/psg spec).
local ADDON, ns = ...
local Spec = {}
ns.Spec = Spec

-- Talent columns left to right on Forever's class tree (Polestar's class table has the same order).
-- A class's columns may name specs with no shipped weights (Feral, Enhancement, Protection,
-- Retribution: the melee weapon rules aren't done): they are detected, never scored (Context).
Spec.ORDER = {
	priest = { "discipline", "holy", "shadow" }, mage = { "arcane", "fire", "frost" },
	warlock = { "affliction", "demonology", "destruction" }, druid = { "balance", "feral", "restoration" },
	shaman = { "elemental", "enhancement", "restoration" }, paladin = { "holy", "protection", "retribution" },
	warrior = { "arms", "fury", "protection" }, rogue = { "assassination", "combat", "subtlety" },
	hunter = { "beastmastery", "marksmanship", "survival" },
}
-- Specs a player picks by hand (Settings > Spec, /psg spec) that the talents never name: PoleSim's Feral
-- bear tank ("bear") has the same Feral tree as the cat build, so detection keeps saying "feral" and only
-- the player's choice selects the tank's weights (listed after the class's columns, when it has weights).
Spec.EXTRA = { druid = { "bear" } }
-- Display names where the key alone is ambiguous (the website's labels: 'Feral Druid (cat)' / '(tank)').
Spec.TITLES = { druid = { feral = "Feral (cat)", bear = "Feral (tank)" } }

-- cls, key -> the spec's display name ("Shadow", "Feral (tank)")
function Spec.Title(cls, key)
	local t = cls and Spec.TITLES[cls] and key and Spec.TITLES[cls][key]
	return t or ((key or ""):gsub("^%l", string.upper))
end

-- The spec with no talent points: armory.DEFAULT_BUILD, shipped in Data/Weights.lua (the website's),
-- except the hybrids, which start as casters here (CASTER_DEFAULT, when that spec has weights).
Spec.CASTER_DEFAULT = { druid = "balance", shaman = "elemental", paladin = "holy" }
Spec.DEFAULT = {}
for cls, key in pairs((ns.DATA and ns.DATA.defaultSpec) or {}) do Spec.DEFAULT[cls] = key end
for cls, key in pairs(Spec.CASTER_DEFAULT) do
	if ns.DATA and ns.DATA.specs and ns.DATA.specs[cls] and ns.DATA.specs[cls][key] then Spec.DEFAULT[cls] = key end
end

-- points[column], names[column] (the client's column headers, any language) -> spec key | nil.
-- A column is named by its header when that is a spec key, else by its position. Most points wins;
-- a tie goes to the larger key, as the website's import (armory.guess_build: max of (points, build)).
function Spec.Pick(points, names, cls)
	local order = Spec.ORDER[cls]
	if not order then return nil end
	local isKey = {}
	for _, key in ipairs(order) do isKey[key] = true end
	local best, most = nil, 0
	for i = 1, #order do
		local p = points[i] or 0
		local name = names and names[i] and names[i]:lower()
		local key = isKey[name] and name or order[i]
		if p > 0 and (p > most or (p == most and key > best)) then best, most = key, p end
	end
	return best
end

-- A node's column from its x position: the n columns stand apart, so the n - 1 widest gaps split them.
function Spec.ColumnsByX(xs, n)
	local s = {}
	for i, x in ipairs(xs) do s[i] = x end
	table.sort(s)
	local gaps = {}
	for i = 2, #s do
		if s[i] > s[i - 1] then gaps[#gaps + 1] = { at = (s[i] + s[i - 1]) / 2, size = s[i] - s[i - 1] } end
	end
	table.sort(gaps, function(a, b) return a.size > b.size end)
	local cuts = {}
	for i = 1, math.min(n - 1, #gaps) do cuts[i] = gaps[i].at end
	return function(x)
		local col = 1
		for _, c in ipairs(cuts) do
			if x > c then col = col + 1 end
		end
		return col
	end
end

-- Dual spec (Forever, level 40): how many spec groups the character has (1 without dual spec).
function Spec.Groups()
	if type(GetNumSpecGroups) ~= "function" then return 1 end
	local ok, n = pcall(GetNumSpecGroups)
	return ok and type(n) == "number" and n > 1 and n or 1
end

-- The spec group in use (1 or 2; 1 without the API).
function Spec.ActiveGroup()
	local S = C_SpecializationInfo
	if not (S and S.GetActiveSpecGroup) then return 1 end
	local ok, g = pcall(S.GetActiveSpecGroup)
	return ok and (g == 1 or g == 2) and g or 1
end

-- group -> the talent config to read: nil = the active config (C_ClassTalents.GetActiveConfigID),
-- else the group's own config (C_SpecializationInfo.GetCombatConfigIDForSpecGroup) | nil
local function configOf(group)
	if group then
		local S = C_SpecializationInfo
		if not (S and S.GetCombatConfigIDForSpecGroup) then return nil end
		local ok, cfg = pcall(S.GetCombatConfigIDForSpecGroup, group)
		return ok and cfg or nil
	end
	local ok, cfg = pcall(C_ClassTalents.GetActiveConfigID)
	return ok and cfg or nil
end

-- The player's choice for a group (Settings, /psg spec): group 1 = char.spec, group 2 = char.spec2,
-- group "off" = char.offSpec (manual off-spec without Dual Spec; nil or "none" = disabled).
function Spec.Chosen(group)
	local char = ns.char
	if not char then return nil end
	if group == "off" then return char.offSpec end
	if group == 2 then return char.spec2 end
	return char.spec
end
function Spec.SetChosen(group, v)
	if not ns.char then return end
	if group == "off" then
		ns.char.offSpec = (v and v ~= "none" and v ~= "auto") and v or nil
	elseif group == 2 then
		ns.char.spec2 = v
	else
		ns.char.spec = v
	end
end

-- Weight type (playstyle) per spec group: "questing" (default), "dungeon_heal", "dungeon_dps",
-- "dungeon_tank", "raid_dps", "raid_heal", or "raid_tank".
-- Saved on PoleSimGearCharDB: group 1 = char.mode, group 2 = char.mode2, group "off" = char.offMode.
local MODE_SHORT = {
	dungeon_heal = "Dungeon Heal", dungeon_dps = "Dungeon DPS", dungeon_tank = "Dungeon Tank",
	raid_dps = "Raid DPS", raid_heal = "Raid Heal", raid_tank = "Raid Tank",
}
local VALID_MODES = {
	questing = true, dungeon_heal = true, dungeon_dps = true, dungeon_tank = true,
	raid_dps = true, raid_heal = true, raid_tank = true,
}
local MODE_ALIAS = {
	quest = "questing", questing = "questing", open = "questing", solo = "questing",
	heal = "dungeon_heal", healing = "dungeon_heal", dungeon_heal = "dungeon_heal",
	dps = "dungeon_dps", dungeon_dps = "dungeon_dps",
	tank = "dungeon_tank", dungeon_tank = "dungeon_tank",
	raid = "raid_dps", raid_dps = "raid_dps", raiddps = "raid_dps",
	raid_heal = "raid_heal", raidheal = "raid_heal",
	raid_tank = "raid_tank", raidtank = "raid_tank",
}
function Spec.Mode(group)
	local char = ns.char
	local m = char and (group == "off" and char.offMode or (group == 2 and char.mode2 or char.mode)) or nil
	if m == nil and group ~= "off" and ns.Options and ns.Options.Get then
		m = ns.Options.Get("defaultMode")
	end
	return (m and VALID_MODES[m]) and m or "questing"
end
function Spec.SetMode(group, v)
	if not ns.char then return end
	local m = MODE_ALIAS[(v or ""):lower()] or "questing"
	if group == "off" then ns.char.offMode = m
	elseif group == 2 then ns.char.mode2 = m
	else ns.char.mode = m end
end
-- Effective mode for (cls, spec, group[, level]): honors the player's chosen mode when allowed at
-- this level, else falls back to the spec's default for this level ("questing" < 60, endgame at 60+).
function Spec.EffectiveMode(cls, specKey, group, level)
	local want = Spec.Mode(group or Spec.ActiveGroup())
	if not (ns.Bands and ns.Bands.SpecData) then return "questing" end
	local lvl = level
	if lvl == nil and ns.Context then
		if ns.Context.Level then lvl = ns.Context.Level()
		elseif ns.Context.Get then local c = ns.Context.Get(); lvl = c and c.level end
	end
	if lvl == nil and type(UnitLevel) == "function" then lvl = UnitLevel("player") end
	if ns.Bands.Modes then
		local avail = ns.Bands.Modes(cls, specKey, lvl)
		if #avail > 0 then
			for _, m in ipairs(avail) do
				if m == want then return m end
			end
			return avail[1]
		end
	end
	local _, eff = ns.Bands.SpecData(cls, specKey, want)
	return eff
end
function Spec.ModeLabel(mode)
	return ns.Bands and ns.Bands.ModeLabel(mode) or "Open World Questing"
end
function Spec.ModeShort(mode) return MODE_SHORT[mode] end
function Spec.Display(cls, key, mode)
	local t = Spec.Title(cls, key)
	local s = mode and MODE_SHORT[mode]
	return s and (t .. " (" .. s .. ")") or t
end
-- Parse "spec:mode" (AH picker) or plain "spec" -> specKey, mode (or nil when unspecified)
function Spec.ParseKey(k)
	if type(k) ~= "string" then return nil, nil end
	local sp, md = k:match("^([^:]+):(.+)$")
	if sp then return sp, md end
	return k, nil
end
function Spec.MakeKey(key, mode)
	if not key then return nil end
	if mode and mode ~= "questing" then return key .. ":" .. mode end
	return key
end

-- cls, group (nil = the active config) -> spec key | nil, points per column (for /psg spec)
function Spec.Detect(cls, group)
	if not Spec.ORDER[cls] then return nil end -- columns of this class unknown: the default
	local CT, Tr = C_ClassTalents, C_Traits
	if not (CT and CT.GetActiveConfigID and Tr and Tr.GetConfigInfo and Tr.GetTreeNodes and Tr.GetNodeInfo) then return nil end
	local cfg = configOf(group)
	if not cfg then return nil end
	local ok2, info = pcall(Tr.GetConfigInfo, cfg)
	local tree = ok2 and info and info.treeIDs and info.treeIDs[1]
	if not tree then return nil end
	local groups = {}
	if Tr.GetGroupDisplayInfoByTreeID then
		local ok3, list = pcall(Tr.GetGroupDisplayInfoByTreeID, tree)
		if ok3 and type(list) == "table" then
			for i, g in ipairs(list) do groups[#groups + 1] = { id = g.groupID, name = g.displayName, order = g.orderIndex or i } end
		end
	end
	table.sort(groups, function(a, b) return a.order < b.order end)
	local colOf, names = {}, {}
	for i, g in ipairs(groups) do colOf[g.id], names[i] = i, g.name end
	local points, loose, xs = {}, {}, {}
	local ok4, nodes = pcall(Tr.GetTreeNodes, tree)
	for _, id in ipairs(ok4 and type(nodes) == "table" and nodes or {}) do
		local ok5, node = pcall(Tr.GetNodeInfo, cfg, id)
		if ok5 and node and node.ID and node.ID ~= 0 then
			if node.isVisible ~= false and type(node.posX) == "number" then xs[#xs + 1] = node.posX end
			local rank = node.ranksPurchased or 0
			if rank > 0 then
				local col
				for _, g in ipairs(node.groupIDs or {}) do col = col or colOf[g] end
				if col then
					points[col] = (points[col] or 0) + rank
				elseif type(node.posX) == "number" then
					loose[#loose + 1] = { x = node.posX, rank = rank }
				end
			end
		end
	end
	if #loose > 0 and #xs > 0 then
		local colAt = Spec.ColumnsByX(xs, #Spec.ORDER[cls])
		for _, l in ipairs(loose) do
			local c = colAt(l.x)
			points[c] = (points[c] or 0) + l.rank
		end
	end
	return Spec.Pick(points, #names > 0 and names or nil, cls), points
end

-- Whether the addon ships weights it can score with for this spec: melee and hunter specs
-- (needsWeaponModel) only once their bands come from a weights run with the weapon speed / off-hand
-- measurement (weaponModel; PoleSim design 2026-11-22-melee-weapon-weights): they light up with that data.
function Spec.Supported(cls, key)
	local specs = ns.DATA.specs[cls]
	local sd = key ~= nil and specs ~= nil and specs[key]
	return sd ~= nil and sd ~= false and (not sd.needsWeaponModel or sd.weaponModel ~= nil)
end

-- The class's specs with weights (the ones a player can pick): its talent columns in order, then its
-- hand-picked specs (EXTRA), else its weight files by name.
function Spec.Keys(cls)
	local out = {}
	if Spec.ORDER[cls] then
		for _, k in ipairs(Spec.ORDER[cls]) do
			if Spec.Supported(cls, k) then out[#out + 1] = k end
		end
		for _, k in ipairs(Spec.EXTRA[cls] or {}) do
			if Spec.Supported(cls, k) then out[#out + 1] = k end
		end
		return out
	end
	for k in pairs(ns.DATA.specs[cls] or {}) do out[#out + 1] = k end
	table.sort(out)
	return out
end

-- cls, group (nil = the active group) -> spec key, "chosen" | "talents" | "default". The inactive group
-- gets no default: nil when it has neither a choice nor talent points.
function Spec.Current(cls, group)
	local active = Spec.ActiveGroup()
	group = group or active
	local o = Spec.Chosen(group)
	if o and o ~= "auto" and Spec.Supported(cls, o) then return o, "chosen" end
	local key = Spec.Detect(cls, group ~= active and group or nil)
	if key then return key, "talents" end
	if group ~= active then return nil end
	return Spec.DEFAULT[cls] or Spec.Keys(cls)[1], "default"
end

-- The secondary spec to track (blue tooltips, bag arrows, quest reward mark, loot keep-it line,
-- clickable window spec card): with Dual Spec, the inactive talent group's spec; without Dual Spec,
-- the player's chosen Off-spec in Settings (char.offSpec + char.offMode). Only active when it differs
-- from the primary spec or weight type. -> key, source, group (1 | 2 | "off") | nil
function Spec.Other(cls)
	local ag = Spec.ActiveGroup()
	local akey = Spec.Current(cls, ag)
	local amode = akey and Spec.EffectiveMode(cls, akey, ag) or "questing"
	if Spec.Groups() >= 2 then
		local g = 3 - ag
		local key, source = Spec.Current(cls, g)
		if not key or not Spec.Supported(cls, key) then return nil end
		if key == akey and Spec.EffectiveMode(cls, key, g) == amode then return nil end
		return key, source, g
	end
	local key = Spec.Chosen("off")
	if not key or not Spec.Supported(cls, key) then return nil end
	if key == akey and Spec.EffectiveMode(cls, key, "off") == amode then return nil end
	return key, "chosen", "off"
end

ns.Slash("offspec", function(arg)
	local cls = ns.Context and ns.Context.ClassKey()
	if not cls then return ns.Print(ns.Context and ns.Context.Unsupported and ns.Context.Unsupported() or "no weights for this class yet") end
	local parts = {}
	for tok in (arg or ""):lower():gmatch("%S+") do parts[#parts + 1] = tok end
	if parts[1] == "none" or parts[1] == "off" or parts[1] == "clear" then
		Spec.SetChosen("off", nil)
		ns.Fire("STATE", "SPEC")
	elseif parts[1] and Spec.Supported(cls, parts[1]) then
		Spec.SetChosen("off", parts[1])
		if parts[2] then Spec.SetMode("off", parts[2]) end
		ns.Fire("STATE", "SPEC")
	end
	local cur = Spec.Chosen("off")
	local keys = Spec.Keys(cls)
	if cur then
		local m = Spec.EffectiveMode(cls, cur, "off")
		ns.Print("off-spec " .. Spec.Display(cls, cur, m) .. ". /psg offspec none|" .. table.concat(keys, "|") .. " [questing|heal|dps]")
	else
		ns.Print("off-spec none. /psg offspec " .. table.concat(keys, "|") .. " [questing|heal|dps]")
	end
end)

ns.Slash("mode", function(arg)
	local cls = ns.Context and ns.Context.ClassKey()
	if not cls then return ns.Print(ns.Context and ns.Context.Unsupported and ns.Context.Unsupported() or "no weights for this class yet") end
	local g = Spec.ActiveGroup()
	local key = Spec.Current(cls, g)
	local lvl = ns.Context and ns.Context.Level and ns.Context.Level() or nil
	local avail = ns.Bands and ns.Bands.Modes(cls, key, lvl) or { "questing" }
	local mapped = MODE_ALIAS[(arg or ""):lower()]
	if mapped then
		local ok = false
		for _, m in ipairs(avail) do if m == mapped then ok = true break end end
		if ok then
			Spec.SetMode(g, mapped)
			ns.Fire("STATE", "MODE")
		elseif mapped == "questing" and ns.Bands and ns.Bands.IsEndgame and ns.Bands.IsEndgame(lvl) then
			ns.Print("Level 60 characters use endgame weights only (" .. table.concat(avail, ", ") .. ").")
		else
			ns.Print(Spec.Title(cls, key) .. " does not have " .. Spec.ModeLabel(mapped) .. " weights.")
		end
	end
	local eff = Spec.EffectiveMode(cls, key, g, lvl)
	local prof = ns.Bands and ns.Bands.Profile(cls, key, eff, lvl)
	ns.Print("weight type: " .. Spec.ModeLabel(eff) .. " (" .. Spec.Title(cls, key) .. "). /psg mode " .. table.concat(avail, "|"))
	if prof and prof.summary then ns.Print(prof.summary .. (prof.warning and (" " .. prof.warning) or "")) end
end)

ns.Slash("spec", function(arg)
	local cls = ns.Context and ns.Context.ClassKey()
	if not cls then return ns.Print(ns.Context and ns.Context.Unsupported and ns.Context.Unsupported() or "no weights for this class yet") end
	arg = (arg or ""):lower()
	if arg == "auto" or Spec.Supported(cls, arg) then
		Spec.SetChosen(Spec.ActiveGroup(), arg)
		ns.Fire("STATE", "SPEC")
	end
	local key, source = Spec.Current(cls)
	local _, points = Spec.Detect(cls)
	local keys, shown = Spec.Keys(cls), {}
	for i = 1, #(Spec.ORDER[cls] or {}) do shown[i] = (points and points[i]) or 0 end -- columns without points: 0
	ns.Print("spec " .. tostring(key) .. " (" .. source .. ")" ..
		(#shown > 0 and ("; talent points " .. table.concat(shown, "/")) or "") ..
		". /psg spec auto|" .. table.concat(keys, "|"))
	local other = Spec.Other(cls)
	if other then ns.Print("other spec " .. other .. " (spec " .. (3 - Spec.ActiveGroup()) .. ")") end
	local why = ns.Context and ns.Context.SpecUnsupported and ns.Context.SpecUnsupported()
	if why then ns.Print(why) end
end)
