-- Dual spec in the tooltip: one line for the other spec (Context.Other) under the spec line, with its gain;
-- its comparisons are cached apart from the active spec's.
local T = require("t")
local FILES = { "Core.lua", "Options.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua", "Score.lua", "Equip.lua",
	"Sources.lua", "Bands.lua", "Spec.lua", "Browser.lua", "Wishlist.lua", "Tooltip.lua" }
local USABLE = { id = 1, inv = 1, c = 4, sc = 1, cm = 0, stats = { int = 10 }, armor = 0, dps = 0, rl = 30 }
local ACTIVE = { cls = "priest", spec = "shadow", ref = "spShadow", lo = 30, band = { upTo = 39 }, level = 34,
	w = { int = 0.5, spShadow = 1 }, worn = {} }
local function otherCtx(worn)
	return { cls = "priest", spec = "holy", ref = "heal", lo = 30, band = { upTo = 39 }, level = 34, other = true, group = 2,
		w = { int = 2 }, worn = worn or {} }
end

-- GameTooltip modelled; Context stubbed with Get and Other (other: the other context or nil)
local function client(other)
	local post
	local GT = { shown = true, kind = 0, refreshed = 0, lines = {}, hooks = {} }
	function GT:IsShown() return self.shown end
	function GT:RefreshData() self.refreshed = self.refreshed + 1 end
	function GT:IsTooltipType(k) return self.kind == k end
	function GT:HookScript(s, fn) self.hooks[s] = fn end
	function GT:AddLine(s) self.lines[#self.lines + 1] = s end
	function GT:AddDoubleLine(a, b) self.lines[#self.lines + 1] = a .. "|" .. b end
	require("wow").install()
	_G.Enum = { TooltipDataType = { Item = 0, Unit = 2 } }
	_G.TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) if kind == 0 then post = fn end end }
	_G.TooltipUtil = { GetDisplayedItem = function(t) if t.kind == 0 then return "x", t.link end end }
	_G.GameTooltip, _G.ItemRefTooltip = GT, nil
	_G.IsShiftKeyDown = function() return false end
	local ns = {}
	for _, f in ipairs(FILES) do assert(loadfile("PoleSimGear/" .. f))("PoleSimGear", ns) end
	ns.Context = { Get = function() return ACTIVE end, Other = function() return other end }
	ns.Live = { Instance = function(link) if link == "cloth" then return USABLE end end }
	local function show(link) GT.link, GT.kind, GT.shown, GT.lines = link, 0, true, {} post(GT) end
	return ns, GT, show
end
local function unclient()
	_G.TooltipDataProcessor, _G.TooltipUtil, _G.Enum, _G.GameTooltip = nil, nil, nil, nil
end

return {
	-- The other spec's line comes third (after the score and spec lines), with its own gain.
	other_spec_line = function()
		local _, GT, show = client(otherCtx())
		show("cloth")
		T.eq(GT.lines[1], "Score 5.0|+5.0")
		T.ok(GT.lines[2]:find("^Shadow, levels 30%-39"), GT.lines[2])
		T.eq(GT.lines[3], "Holy (other spec)|+20.0")
		T.eq(GT.lines[4], "Shift: how?")
		unclient()
	end,
	-- Its gain is over what the other spec is compared with (its owned base), with the percentage.
	other_gain_over_its_base = function()
		local hood = { id = 2, inv = 1, c = 4, sc = 1, cm = 0, stats = { int = 2.5 }, armor = 0, dps = 0, rl = 1 }
		local _, GT, show = client(otherCtx({ [1] = { inst = hood, score = 5, bag = true } }))
		show("cloth")
		T.eq(GT.lines[3], "Holy (other spec)|+15.0 (+300%)")
		unclient()
	end,
	-- Without dual spec (Other nil, or a Context without Other) the lines are as before.
	no_other_spec = function()
		local ns, GT, show = client(nil)
		show("cloth")
		T.eq(GT.lines[3], "Shift: how?")
		ns.Context.Other = nil
		show("cloth")
		T.eq(GT.lines[3], "Shift: how?")
		unclient()
	end,
	-- The two specs' comparisons are cached apart (the same link, two answers).
	caches_apart = function()
		local ns, GT, show = client(otherCtx())
		show("cloth")
		local a = ns.Tooltip.Lookup("cloth", ACTIVE)
		local o = ns.Tooltip.Lookup("cloth", otherCtx())
		T.near(a[2].gain, 5); T.near(o[2].gain, 20)
		unclient()
	end,
	-- OtherLine: the item is the other spec's owned base -> "you have it"; blocked -> "not for <Spec>".
	other_line_states = function()
		local ns = client(nil)
		local L = ns.Tooltip.OtherLine({ score = 9, gain = 0, base = 9, equipped = true }, otherCtx())
		T.eq(L[1], "Holy (other spec)"); T.eq(L[2], "you have it")
		L = ns.Tooltip.OtherLine({ score = 9, gain = 0, base = 9, blocked = "needs a dagger" }, otherCtx())
		T.eq(L[2], "not for Holy")
		L = ns.Tooltip.OtherLine({ score = 1, gain = -2, base = 3 }, otherCtx())
		T.eq(L[2], "-2.0 (-67%)")
		unclient()
	end,
}
