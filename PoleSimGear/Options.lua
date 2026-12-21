-- Settings: account-wide switches (PoleSimGearDB.options) and the window's per-character view state
-- (PoleSimGearCharDB.view: source filters, show mode, look ahead, tab). Read at call time; a change
-- fires OPTIONS(key, value) so tooltips, arrows, reward marks and the window follow at once.
local ADDON, ns = ...
local Options = {}
ns.Options = Options

Options.DEFAULTS = { tooltip = true, arrows = true, rewardMark = true, ahead = 0, preferQuest = false, ahPanel = true,
	askEquip = true, askMinPct = 0, record = false, recAsked = false, recPrompt = true, shareVersion = true,
	recEvery = 2, ownedBase = true, defaultMode = "questing", onboarded = false }
-- keys with a fixed set of values (anything else is refused)
Options.CHOICES = {
	recEvery = { [2] = true, [4] = true, [6] = true },
	defaultMode = {
		questing = true, dungeon_heal = true, dungeon_dps = true, dungeon_tank = true,
		raid_dps = true, raid_heal = true, raid_tank = true,
	},
}
Options.KINDS = { "quest", "dungeon", "crafted", "vendor", "world", "raid" } -- Browser.KINDS (Browser loads later)
Options.FILTER_DEFAULTS = { quest = true, dungeon = true, crafted = true, vendor = true, world = false, raid = false }
Options.SHOWS = { all = true, upgrades = true, wishlist = true }
Options.TABS = { plan = true, slot = true, sources = true, consumables = true, weights = true, settings = true }
Options.AHEAD_MAX = 5
Options.AHEAD_ENDGAME = "endgame"

-- Before ADDON_LOADED (or in a test without it) the settings live in spare tables for the session; a
-- switch Set then is queued and saved at load (the player's latest word wins over the saved value).
local spareDb, spareChar = {}, {}
local queued = {}
local function opts()
	local db = ns.db or spareDb
	if type(db.options) ~= "table" then db.options = {} end
	local o = db.options
	for k, v in pairs(Options.DEFAULTS) do
		if type(o[k]) ~= type(v) or (Options.CHOICES[k] and not Options.CHOICES[k][o[k]]) then o[k] = v end
	end
	return o
end

function Options.Get(key) return opts()[key] end

function Options.Set(key, value)
	if Options.DEFAULTS[key] == nil or type(value) ~= type(Options.DEFAULTS[key]) then return false end
	if Options.CHOICES[key] and not Options.CHOICES[key][value] then return false end
	if not ns.db then queued[key] = value end
	local o = opts()
	o[key] = value
	if key == "record" then o.recSchema = 2 end
	ns.Fire("OPTIONS", key, value)
	return true
end

ns.On("DB_READY", function()
	-- Existing volunteers agreed to the earlier, narrower scope. Keep their saved data,
	-- but wait for a fresh answer. Never reopen a prior refusal.
	local o = opts()
	if o.record and o.recSchema ~= 2 then o.record, o.recAsked = false, false end
	local q = queued
	queued = {}
	for key, value in pairs(q) do Options.Set(key, value) end
end)

local function clampAhead(a)
	if type(a) ~= "number" then return nil end
	return math.max(0, math.min(Options.AHEAD_MAX, math.floor(a)))
end

-- The character's view state, repaired and filled with defaults (the same table every call).
function Options.View()
	local char = ns.char or spareChar
	if type(char.view) ~= "table" then char.view = {} end
	local v = char.view
	if type(v.filters) ~= "table" then v.filters = {} end
	for _, k in ipairs(Options.KINDS) do
		if type(v.filters[k]) ~= "boolean" then v.filters[k] = Options.FILTER_DEFAULTS[k] end
	end
	if not Options.SHOWS[v.show] then v.show = "upgrades" end
	if not Options.TABS[v.tab] then v.tab = "plan" end
	if v.ahead == Options.AHEAD_ENDGAME then
		local lvl = ns.Context and ns.Context.Level and ns.Context.Level() or nil
		if type(lvl) == "number" and lvl >= (ns.Bands and ns.Bands.ENDGAME_LEVEL or 60) then
			v.ahead = 0
		end
	else
		v.ahead = clampAhead(v.ahead) or clampAhead(Options.Get("ahead")) or 0
	end
	return v
end

function Options.IsEndgamePreview()
	return Options.View().ahead == Options.AHEAD_ENDGAME
end

function Options.NumericAhead()
	local a = Options.View().ahead
	return type(a) == "number" and a or 0
end
