-- The level band of a spec (and optional weight type/mode) for a level (armory.bands_for):
-- (band, its first level, spec/mode data).
local ADDON, ns = ...
local Bands = {}
ns.Bands = Bands

local DEFAULT_ORDER = { "questing", "dungeon_heal", "dungeon_dps" }

-- cls, spec, mode (nil or "questing" = Open World Questing) -> spec/mode data table | nil, effective mode
function Bands.SpecData(cls, spec, mode)
	local sd = ns.DATA.specs[cls] and ns.DATA.specs[cls][spec]
	if not sd then return nil, "questing" end
	if mode and mode ~= "questing" and sd.modes and sd.modes[mode] then
		return sd.modes[mode], mode
	end
	return sd, "questing"
end

-- Available weight types for (cls, spec), in UI display order ("questing" first).
function Bands.Modes(cls, spec)
	local sd = ns.DATA.specs[cls] and ns.DATA.specs[cls][spec]
	if not sd then return {} end
	local out = { "questing" }
	if sd.modes then
		local order = ns.DATA.weightTypeOrder or DEFAULT_ORDER
		for _, m in ipairs(order) do
			if m ~= "questing" and sd.modes[m] then out[#out + 1] = m end
		end
	end
	return out
end

function Bands.ModeLabel(mode)
	local t = ns.DATA and ns.DATA.weightTypes
	if t and mode and t[mode] then return t[mode] end
	if mode == "dungeon_heal" then return "Dungeon Healing" end
	if mode == "dungeon_dps" then return "Dungeon DPS" end
	return "Open World Questing"
end

-- Plain-English { summary, warning } for (cls, spec, mode) | nil
function Bands.Profile(cls, spec, mode)
	local data = Bands.SpecData(cls, spec, mode)
	return data and data.profile or nil
end

function Bands.For(cls, spec, level, mode)
	local sd = Bands.SpecData(cls, spec, mode)
	if not sd or type(level) ~= "number" then return nil end
	local lo, last, lastLo = 1, nil, 1
	for _, b in ipairs(sd.bands) do
		if level <= b.upTo then return b, lo, sd end
		last, lastLo = b, lo
		lo = b.upTo + 1
	end
	return last, lastLo, sd -- above the last band: that band, with its own first level
end
