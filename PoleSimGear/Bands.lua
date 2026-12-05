-- The level band of a spec (and optional weight type/mode) for a level (armory.bands_for):
-- (band, its first level, spec/mode data).
local ADDON, ns = ...
local Bands = {}
ns.Bands = Bands

local DEFAULT_ORDER = { "questing", "dungeon_heal", "dungeon_dps" }
local ENDGAME_ORDER = { "dungeon_dps", "dungeon_heal" }
-- Tank specs do not have a separate dungeon_tank weight profile yet, so they keep their base profile at 60.
local TANK_SPECS = {
	["warrior/protection"] = true,
	["paladin/protection"] = true,
	["druid/bear"] = true,
}

Bands.ENDGAME_LEVEL = 60

function Bands.IsEndgame(level)
	return type(level) == "number" and level >= Bands.ENDGAME_LEVEL
end

function Bands.IsTankSpec(cls, spec)
	return cls ~= nil and spec ~= nil and TANK_SPECS[cls .. "/" .. spec] == true
end

-- cls, spec, mode (nil or "questing" = Open World Questing) -> spec/mode data table | nil, effective mode
function Bands.SpecData(cls, spec, mode)
	local sd = ns.DATA.specs[cls] and ns.DATA.specs[cls][spec]
	if not sd then return nil, "questing" end
	if mode and mode ~= "questing" and sd.modes and sd.modes[mode] then
		return sd.modes[mode], mode
	end
	return sd, "questing"
end

-- Available weight types for (cls, spec[, level]), in UI display order.
-- At level 60+, leveling ("questing") weights are hidden for non-tank specs so only endgame weights show.
function Bands.Modes(cls, spec, level)
	local sd = ns.DATA.specs[cls] and ns.DATA.specs[cls][spec]
	if not sd then return {} end
	if Bands.IsEndgame(level) and not Bands.IsTankSpec(cls, spec) and sd.modes then
		local out = {}
		for _, m in ipairs(ENDGAME_ORDER) do
			if sd.modes[m] then out[#out + 1] = m end
		end
		if #out > 0 then return out end
	end
	local out = { "questing" }
	if sd.modes then
		local order = ns.DATA.weightTypeOrder or DEFAULT_ORDER
		for _, m in ipairs(order) do
			if m ~= "questing" and sd.modes[m] then out[#out + 1] = m end
		end
	end
	return out
end

-- Preferred default weight type for (cls, spec[, level]): "questing" while leveling,
-- endgame mode ("dungeon_dps" or "dungeon_heal") at level 60+.
function Bands.DefaultMode(cls, spec, level)
	local modes = Bands.Modes(cls, spec, level)
	return modes[1] or "questing"
end

function Bands.ModeLabel(mode)
	local t = ns.DATA and ns.DATA.weightTypes
	if t and mode and t[mode] then return t[mode] end
	if mode == "dungeon_heal" then return "Dungeon Healing" end
	if mode == "dungeon_dps" then return "Dungeon DPS" end
	return "Open World Questing"
end

-- Level-40+ profile summary overrides for specs whose playstyle shifts sharply at 40 (e.g. Shadowform).
local SUMMARY_40 = {
	["priest/shadow/questing"] = "Solo open-world questing (40+ Shadowform): shifts from wanding to Mind Flay & Shadow casting — prioritizes Shadow SP, MP5, Spirit, and Intellect (Wand DPS drops off).",
}

-- Plain-English { summary, warning } for (cls, spec, mode[, level]) | nil
function Bands.Profile(cls, spec, mode, level)
	local data, eff = Bands.SpecData(cls, spec, mode)
	local prof = data and data.profile
	if not prof then return nil end
	if type(level) == "number" and level >= 40 then
		local ov = SUMMARY_40[(cls or "") .. "/" .. (spec or "") .. "/" .. (eff or "questing")]
		if ov then return { summary = ov, warning = prof.warning } end
	end
	return prof
end

-- Concise heads-up at levels 35-39 for classes/specs with a major level-40 gear milestone.
function Bands.TransitionNote(cls, spec, mode, level)
	if type(level) ~= "number" or level < 35 or level > 39 then return nil end
	local eff = mode or "questing"
	if cls == "priest" and spec == "shadow" and eff ~= "dungeon_heal" then
		return "Approaching 40 (Shadowform): Intellect rises and Wand DPS/Stamina drop — keep strong Int/SP/Spirit pieces."
	end
	if cls == "druid" and spec == "balance" and eff ~= "dungeon_heal" then
		return "Approaching 40 (Moonkin Form): spell casting ramps up — keep strong Int/Spell Power pieces."
	end
	if cls == "warrior" or cls == "paladin" then
		return "Approaching 40: Plate unlocks at 40 — raise Look Ahead to preview upcoming Plate upgrades."
	end
	if cls == "hunter" or cls == "shaman" then
		return "Approaching 40: Mail unlocks at 40 — raise Look Ahead to preview upcoming Mail upgrades."
	end
	return nil
end

function Bands.For(cls, spec, level, mode)
	local sd, effMode = Bands.SpecData(cls, spec, mode)
	if not sd or type(level) ~= "number" then return nil end
	local ek = effMode == "dungeon_heal" and (cls .. "/" .. spec .. ":dungeon_heal") or (cls .. "/" .. spec)
	local lo, last, lastLo = 1, nil, 1
	for _, b in ipairs(sd.bands) do
		if b.w and b.w._effectKey == nil then b.w._effectKey = ek end
		if level <= b.upTo then return b, lo, sd end
		last, lastLo = b, lo
		lo = b.upTo + 1
	end
	if last and last.w and last.w._effectKey == nil then last.w._effectKey = ek end
	return last, lastLo, sd -- above the last band: that band, with its own first level
end
