-- Dual spec arrows: an item that is no upgrade for the active spec but is one for the other spec
-- (Context.Other) gets a blue arrow and its gain in blue; custom verdicts (auction house rows) never do.
local T = require("t")
local WITH_TOOLTIP = { "Core.lua", "Options.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua", "Score.lua", "Equip.lua",
	"Bands.lua", "Spec.lua", "Tooltip.lua", "Arrows.lua" }
local ACTIVE = { cls = "priest", spec = "shadow", level = 20, w = { int = 1 }, worn = { [1] = { inst = { id = 9, inv = 1 }, score = 5 } } }
local OTHER = { cls = "priest", spec = "holy", level = 20, other = true, group = 2, w = { int = 3 }, worn = {} }
local function head(int, rl) return { id = 1, inv = 1, c = 4, sc = 1, cm = 0, rl = rl or 10, stats = { int = int }, armor = 0, dps = 0 } end

local function live(items, other)
	local ns = T.addon(WITH_TOOLTIP)
	ns.Context = { Get = function() return ACTIVE end, Other = function() return other end }
	ns.Live = { Instance = function(link) return items[link] end }
	return ns
end
-- a button with our texture (vertex colour kept) and a font string for the gain
local function button()
	local b = {}
	b.CreateTexture = function(self)
		local t = { shown = false }
		function t:SetAtlas() end
		function t:SetPoint() end
		function t:SetShown(v) self.shown = v end
		function t:SetVertexColor(r, g, bl) self.vertex = { r, g, bl } end
		self.arrow = t
		return t
	end
	b.CreateFontString = function(self)
		local fs = { shown = false }
		function fs:SetPoint() end
		function fs:SetText(s) self.text = s end
		function fs:SetShown(v) self.shown = v end
		self.fs = fs
		return fs
	end
	b.IsShown = function() return true end
	return b
end

return {
	other_verdict = function()
		local ns = live({ down = head(4), up = head(6) }, OTHER)
		local up, gain, cmp = ns.Arrows.OtherVerdict("down")
		T.eq(up, true); T.near(gain, 12); T.ok(cmp and cmp.gain, "the comparison")
		T.eq(ns.Arrows.Verdict("down"), false, "no upgrade for the active spec")
		T.eq(ns.Arrows.OtherVerdict(nil), false)
		T.eq(live({ down = head(4) }, nil).Arrows.OtherVerdict("down"), false, "no other spec")
		T.eq(ns.Arrows.OtherVerdict("later"), false, "unknown item")
		T.eq(live({ later = head(9, 23) }, OTHER).Arrows.OtherVerdict("later"), false, "needs level 23")
	end,
	blue_arrow_for_the_other_spec = function()
		local ns = live({ down = head(4) }, OTHER)
		local b = button()
		ns.Arrows.Paint(b, "down")
		T.eq(b.arrow.shown, true)
		T.eq(b.arrow.vertex[1], 0.4); T.eq(b.arrow.vertex[2], 0.7); T.eq(b.arrow.vertex[3], 1)
		T.eq(b.fs.text, "|cff66b3ff+12.0|r"); T.eq(b.fs.shown, true)
	end,
	-- An upgrade for the active spec keeps the green arrow (white vertex), even when the other spec likes it too.
	green_wins = function()
		local ns = live({ down = head(4), up = head(6) }, OTHER)
		local b = button()
		ns.Arrows.Paint(b, "down")
		ns.Arrows.Paint(b, "up")
		T.eq(b.arrow.shown, true)
		T.eq(b.arrow.vertex[1], 1); T.eq(b.arrow.vertex[2], 1); T.eq(b.arrow.vertex[3], 1)
		T.eq(b.fs.text, "|cff4cff4c+1.0|r")
	end,
	-- A custom verdict (auction house wide rows) is the only answer: no other-spec arrow.
	custom_verdict_only = function()
		local ns = live({ down = head(4) }, OTHER)
		local b = button()
		ns.Arrows.Paint(b, "down", function() return false end)
		T.ok(not (b.arrow and b.arrow.shown), "no arrow")
	end,
	-- Without an other spec nothing changes: no arrow for a non-upgrade.
	no_other_spec = function()
		local ns = live({ down = head(4) }, nil)
		local b = button()
		ns.Arrows.Paint(b, "down")
		T.ok(not (b.arrow and b.arrow.shown), "no arrow")
	end,
}
