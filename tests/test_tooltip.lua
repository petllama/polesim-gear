local T = require("t")
local FILES = { "Core.lua", "Options.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua", "Score.lua", "Equip.lua",
	"Sources.lua", "Bands.lua", "Browser.lua", "Wishlist.lua", "Tooltip.lua" }
local ctx = { cls = "priest", spec = "shadow", ref = "spShadow", lo = 30, band = { upTo = 39 }, level = 34,
	w = { int = 0.5, spShadow = 1 } }
local inst = { id = 1, inv = 1, stats = { int = 10, spShadow = 3 }, armor = 0, dps = 0, weapon = false, rl = 30 }
local function text(L)
	local out = {}
	for _, l in ipairs(L) do out[#out + 1] = l[1] .. "|" .. (l[2] or "") end
	return table.concat(out, "\n")
end
-- A client with GameTooltip and ItemRefTooltip modelled (shown item tooltips, Shift redraw), the
-- addon loaded, Context/Live stubbed: -> ns, GT, REF, show(tooltip, link) (runs the item post-call), key(name) (fires
-- MODIFIER_STATE_CHANGED)
local USABLE = { id = 1, inv = 1, c = 4, sc = 1, cm = 0, stats = { int = 10 }, armor = 0, dps = 0, rl = 30 }
local function client()
	local post
	local function tip()
		local t = { shown = true, kind = 0, refreshed = 0, lines = {}, hooks = {} }
		function t:IsShown() return self.shown end
		function t:RefreshData() self.refreshed = self.refreshed + 1 end
		function t:IsTooltipType(k) return self.kind == k end
		function t:HookScript(s, fn) self.hooks[s] = fn end
		function t:AddLine(s) self.lines[#self.lines + 1] = s end
		function t:AddDoubleLine(a, b) self.lines[#self.lines + 1] = a .. "|" .. b end
		return t
	end
	local GT, REF = tip(), tip()
	require("wow").install()
	_G.Enum = { TooltipDataType = { Item = 0, Unit = 2 } }
	_G.TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) if kind == 0 then post = fn _G.TooltipDataProcessor.post = fn end end }
	_G.TooltipUtil = { GetDisplayedItem = function(t) if t.kind == 0 then return "x", t.link end end }
	_G.GameTooltip, _G.ItemRefTooltip = GT, REF
	_G.IsShiftKeyDown = function() return false end
	_G.InCombatLockdown = function() return false end
	local ns = {}
	for _, f in ipairs(FILES) do assert(loadfile("PoleSimGear/" .. f))("PoleSimGear", ns) end
	ns.Context = { Get = function() return { cls = "priest", spec = "shadow", ref = "spShadow", lo = 30,
		band = { upTo = 39 }, level = 34, w = { int = 0.5, spShadow = 1 }, worn = {} } end }
	ns.Live = { Instance = function(link) if link == "cloth" or link == "item:1:cloth" then return USABLE end end }
	local function key(k) ns._frame.scripts.OnEvent(ns._frame, "MODIFIER_STATE_CHANGED", k, 1) end
	local function show(t, link) t.link, t.kind, t.shown, t.lines = link, 0, true, {} post(t) end
	return ns, GT, REF, show, key
end
local function unclient()
	_G.TooltipDataProcessor, _G.TooltipUtil, _G.Enum, _G.GameTooltip, _G.ItemRefTooltip = nil, nil, nil, nil, nil
	_G.InCombatLockdown = nil
end

return {
	-- Shift redraws only a shown item tooltip that carries our lines for the item it still shows.
	shift_redraws_our_item_tooltip = function()
		local _, GT, _, show, key = client()
		show(GT, "cloth")
		T.ok(#GT.lines > 0, "drawn")
		key("LSHIFT"); key("RSHIFT")
		T.eq(GT.refreshed, 2)
		unclient()
	end,
	shift_skips_non_item_or_other_tooltips = function()
		local _, GT, _, show, key = client()
		key("LSHIFT")
		T.eq(GT.refreshed, 0, "shown but never drawn by us")
		show(GT, "cloth")
		GT.kind = 2 -- now a unit tooltip
		key("LSHIFT")
		T.eq(GT.refreshed, 0, "unit tooltip")
		show(GT, "plate") -- an item we add nothing to
		key("LSHIFT")
		T.eq(GT.refreshed, 0, "another item, not ours")
		show(GT, "cloth"); GT.shown = false
		key("LSHIFT")
		T.eq(GT.refreshed, 0, "hidden")
		unclient()
	end,
	shift_cleared_on_hide = function()
		local _, GT, _, show, key = client()
		show(GT, "cloth")
		T.ok(GT.hooks.OnHide, "OnHide hooked")
		GT.hooks.OnHide(GT)
		key("LSHIFT")
		T.eq(GT.refreshed, 0)
		unclient()
	end,
	other_keys_ignored = function()
		local _, GT, _, show, key = client()
		show(GT, "cloth")
		key("LCTRL"); key("LALT")
		T.eq(GT.refreshed, 0)
		unclient()
	end,
	shift_skipped_in_combat = function()
		local _, GT, _, show, key = client()
		show(GT, "cloth")
		_G.InCombatLockdown = function() return true end
		key("LSHIFT")
		T.eq(GT.refreshed, 0)
		unclient()
	end,
	shift_redraws_item_ref_tooltip = function()
		local _, GT, REF, show, key = client()
		show(REF, "cloth")
		key("LSHIFT")
		T.eq(REF.refreshed, 1); T.eq(GT.refreshed, 0)
		unclient()
	end,
	-- The hover path: an item's instance and comparison are kept until scores change.
	hover_cached_until_scores_change = function()
		local ns, GT, _, show = client()
		local calls, live = 0, ns.Live.Instance
		ns.Live.Instance = function(link) calls = calls + 1 return live(link) end
		show(GT, "cloth"); show(GT, "cloth")
		T.eq(calls, 1)
		T.ok(#GT.lines > 0, "drawn from the cache")
		show(GT, "plate"); show(GT, "plate")
		T.eq(calls, 2, "an item we add nothing to is kept too")
		ns.Fire("SCORES_CHANGED")
		show(GT, "cloth")
		T.eq(calls, 3)
		unclient()
	end,
	-- Built from the shipped table while the client has no stats yet: drawn, not kept (the next hover
	-- reads the client again).
	hover_from_table_not_cached = function()
		local ns, GT, _, show = client()
		local calls = 0
		local fromTable = { id = 1, inv = 1, c = 4, sc = 1, cm = 0, stats = { int = 10 }, armor = 0, dps = 0, rl = 30, fromTable = true }
		ns.Live.Instance = function() calls = calls + 1 return fromTable end
		show(GT, "cloth")
		T.ok(#GT.lines > 0, "drawn")
		show(GT, "cloth")
		T.eq(calls, 2)
		unclient()
	end,
	hover_pending_not_cached = function()
		local ns, GT, _, show = client()
		local calls = 0
		ns.Live.Instance = function() calls = calls + 1 return nil, "pending" end
		show(GT, "cloth"); show(GT, "cloth")
		T.eq(calls, 2)
		unclient()
	end,
	-- A Lua error while drawing an item is reported once per link per session, not on every redraw.
	error_reported_once_per_link = function()
		local ns, GT, _, show = client()
		local reported = 0
		_G.geterrorhandler = function() return function() reported = reported + 1 end end
		ns.Live.Instance = function() error("boom") end
		show(GT, "cloth"); show(GT, "cloth")
		T.eq(reported, 1)
		show(GT, "other")
		T.eq(reported, 2)
		unclient()
	end,
	-- The post-call's own tooltip data gives the link (hyperlink, or the GUID of a bag/worn item);
	-- the displayed item only when the data has neither.
	link_from_tooltip_data = function()
		local ns, GT = client()
		local seen = {}
		ns.Tooltip.Add = function(_, link) seen[#seen + 1] = link end
		_G.C_Item = { GetItemLinkByGUID = function(g) return g == "G1" and "fromguid" or nil end }
		local post = _G.TooltipDataProcessor.post
		GT.link = "displayed"
		post(GT, { hyperlink = "fromdata" })
		post(GT, { guid = "G1" })
		post(GT, { hyperlink = "" })
		post(GT, nil)
		T.eq(table.concat(seen, ","), "fromdata,fromguid,displayed,displayed")
		_G.C_Item = nil
		unclient()
	end,
	short = function()
		local L = T.addon(FILES).Tooltip.Lines({ score = 8, gain = 2, base = 6 }, inst, ctx, false, false)
		T.eq(L[1][1], "Score 8.0"); T.eq(L[1][2], "+2.0 (+33%)")
		T.eq(L[2][1], "Shadow, levels 30-39: points of Shadow spell damage")
		T.eq(L[#L][1], "Shift: how?")
	end,
	label_and_equipped = function()
		local L = T.addon(FILES).Tooltip.Lines({ score = 8, gain = 0, base = 8, equipped = true }, inst, ctx, false, true)
		T.eq(L[1][1], "PoleSim score 8.0"); T.eq(L[1][2], "equipped")
	end,
	how = function()
		local L = T.addon(FILES).Tooltip.Lines({ score = 8, gain = 2, base = 6, note = "against your weaker one" }, inst, ctx, true, false)
		local s = text(L)
		T.ok(s:find("Intellect 10 x 0.5", 1, true), s)
		T.ok(s:find("Shadow spell damage 3 x 1|3.00", 1, true), s)
		T.ok(s:find("minus worn|6.00", 1, true), s)
		T.ok(s:find("against your weaker one", 1, true), s)
	end,
	future_level = function()
		local far = { id = 2, inv = 1, stats = {}, armor = 0, dps = 0, rl = 37 }
		local L = T.addon(FILES).Tooltip.Lines({ score = 1, gain = 1, base = 0 }, far, ctx, false, false)
		T.eq(L[1][2], "+1.0")
		T.ok(L[3][1]:find("requires level 37", 1, true))
	end,
	-- An equip bonus the client did not report (filled from the item table) says so in the how? sum.
	filled_labelled = function()
		local filled = { id = 3, inv = 1, stats = { int = 10, spShadow = 3 }, armor = 0, dps = 0, rl = 30, filled = { spShadow = true } }
		local s = text(T.addon(FILES).Tooltip.Lines({ score = 8, gain = 2, base = 6 }, filled, ctx, true, false))
		T.ok(s:find("Shadow spell damage 3 x 1 (item table)|3.00", 1, true), s)
		T.ok(s:find("Intellect 10 x 0.5|", 1, true), s)
		T.ok(not s:find("Intellect 10 x 0.5 (item table)", 1, true), s)
	end,
	-- Tooltip.Add: lines for an item the character can use (up to 5 levels above), none otherwise.
	add = function()
		local ns = T.addon(FILES)
		local c = { cls = "priest", spec = "shadow", ref = "spShadow", lo = 30, band = { upTo = 39 }, level = 34,
			w = { int = 0.5, spShadow = 1 }, worn = {} }
		ns.Context = { Get = function() return c end }
		local items = {
			cloth = { id = 1, inv = 1, c = 4, sc = 1, cm = 0, stats = { int = 10 }, armor = 0, dps = 0, rl = 30 },
			plate = { id = 2, inv = 1, c = 4, sc = 4, cm = 0, stats = { int = 10 }, armor = 0, dps = 0, rl = 30 },
			far = { id = 3, inv = 1, c = 4, sc = 1, cm = 0, stats = { int = 10 }, armor = 0, dps = 0, rl = 40 },
			near = { id = 4, inv = 1, c = 4, sc = 1, cm = 0, stats = { int = 10 }, armor = 0, dps = 0, rl = 39 },
		}
		ns.Live = { Instance = function(link) return items[link] end }
		_G.IsShiftKeyDown = function() return false end
		local function tip()
			local t = { lines = {} }
			function t:AddLine(s) self.lines[#self.lines + 1] = s end
			function t:AddDoubleLine(a, b) self.lines[#self.lines + 1] = a .. "|" .. b end
			return t
		end
		local t = tip()
		ns.Tooltip.Add(t, "cloth")
		T.eq(t.lines[1], "Score 5.0|+5.0"); T.eq(t.lines[#t.lines], "Shift: how?")
		t = tip(); ns.Tooltip.Add(t, "plate"); T.eq(#t.lines, 0, "priest wears no plate")
		t = tip(); ns.Tooltip.Add(t, "far"); T.eq(#t.lines, 0, "more than 5 levels above")
		t = tip(); ns.Tooltip.Add(t, "near"); T.ok(#t.lines > 0, "5 levels above")
		t = tip(); ns.Tooltip.Add(t, nil); T.eq(#t.lines, 0)
		ns.Context = { Get = function() return nil end }
		t = tip(); ns.Tooltip.Add(t, "cloth"); T.eq(#t.lines, 0, "no weights for this class")
	end,
	-- An upcoming quest reward on the Polestar route: one blue line (Route.ItemLine), score or not.
	route_line = function()
		local ns = T.addon(FILES)
		ns.Context = { Get = function() return nil end }
		ns.Route = { ItemLine = function(id) return id == 77 and "Polestar: in 12 steps (Assault on Fenris Isle)" or nil end }
		local t = { lines = {} }
		function t:AddLine(s, r, g, b) self.lines[#self.lines + 1] = s; self.blue = b end
		ns.Tooltip.Add(t, "|cff1eff00|Hitem:77::::|h[Robe]|h|r")
		T.eq(t.lines[1], "Polestar: in 12 steps (Assault on Fenris Isle)"); T.eq(t.blue, 1)
		t.lines = {}
		ns.Tooltip.Add(t, "|cff1eff00|Hitem:78::::|h[Robe]|h|r")
		T.eq(#t.lines, 0)
	end,
	-- The client hook: GameTooltip and ItemRefTooltip only, forbidden tooltips skipped.
	hook = function()
		local post
		local GT, REF, CMP = {}, {}, {}
		local function setup()
			_G.Enum = { TooltipDataType = { Item = 0 } }
			_G.TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) if kind == 0 then post = fn _G.TooltipDataProcessor.post = fn end end }
			_G.TooltipUtil = { GetDisplayedItem = function(t) return "x", t.link end }
			_G.GameTooltip, _G.ItemRefTooltip = GT, REF
		end
		require("wow").install()
		setup()
		local ns = {}
		for _, f in ipairs(FILES) do assert(loadfile("PoleSimGear/" .. f))("PoleSimGear", ns) end
		T.ok(post, "registered")
		local seen = {}
		ns.Tooltip.Add = function(t, link) seen[#seen + 1] = link end
		GT.link, REF.link, CMP.link = "a", "b", "c"
		post(GT); post(REF); post(CMP)
		T.eq(table.concat(seen, ","), "a,b", "not the comparison tooltips")
		GT.IsForbidden = function() return true end
		post(GT)
		T.eq(#seen, 2, "forbidden")
		_G.TooltipDataProcessor, _G.TooltipUtil, _G.Enum, _G.GameTooltip, _G.ItemRefTooltip = nil, nil, nil, nil, nil
	end,
	switch_off_no_line = function()
		local ns, GT = client()
		ns.Options.Set("tooltip", false)
		GT.lines = {}
		ns.Tooltip.Add(GT, "cloth")
		T.eq(#GT.lines, 0, "tooltip line off")
		ns.Options.Set("tooltip", true)
		ns.Tooltip.Add(GT, "cloth")
		T.ok(#GT.lines > 0)
		unclient()
	end,
	wishlist_star = function()
		local ns, GT = client()
		_G.PoleSimGearDB, _G.PoleSimGearCharDB = {}, { wish = { ["1:0"] = true } }
		ns._frame.scripts.OnEvent(ns._frame, "ADDON_LOADED", "PoleSimGear")
		GT.lines = {}
		ns.Tooltip.Add(GT, "item:1:cloth") -- USABLE has id 1
		local text = table.concat(GT.lines, "\n")
		T.ok(text:find("On your PoleSim wishlist", 1, true), text)
		unclient()
	end,
	-- The star line is the player's own mark: shown for any starred item, scored or not, switch on or off.
	wishlist_star_always = function()
		local ns, GT = client()
		_G.PoleSimGearDB, _G.PoleSimGearCharDB = {}, { wish = { ["1:0"] = true, ["7:0"] = true } }
		ns._frame.scripts.OnEvent(ns._frame, "ADDON_LOADED", "PoleSimGear")
		GT.lines = {}
		ns.Tooltip.Add(GT, "item:7:plate") -- not a scored hit (Live gives nothing)
		T.eq(#GT.lines, 1, "only the star line"); T.ok(GT.lines[1]:find("On your PoleSim wishlist", 1, true))
		ns.Options.Set("tooltip", false)
		GT.lines = {}
		ns.Tooltip.Add(GT, "item:1:cloth")
		T.eq(#GT.lines, 1, "score lines off, the star line stays"); T.ok(GT.lines[1]:find("On your PoleSim wishlist", 1, true))
		GT.lines = {}
		ns.Tooltip.Add(GT, "item:8:plate")
		T.eq(#GT.lines, 0, "not starred")
		ns.Options.Set("tooltip", true)
		unclient()
	end,
	-- Visual tooltip card (universal UIParent-docked card: never calls GameTooltip_InsertFrame, so it
	-- stays visible with DaylightUI Rich tooltips and avoids WoW 12.0 secret-number taint errors).
	visual_card_docked = function()
		local ns, GT = client()
		local U = require("ui")
		local oldCreate, oldParent = _G.CreateFrame, _G.UIParent
		_G.UIParent = U.new("Frame", nil, "UIParent")
		_G.CreateFrame = function(kind, name, parent, template) return U.new(kind, parent, name, template) end
		GT.GetObjectType = function() return "GameTooltip" end
		local insertCalled = false
		_G.GameTooltip_InsertFrame = function() insertCalled = true end
		ns.Context.Get = function()
			return { cls = "priest", spec = "shadow", mode = "questing", ref = "spShadow", lo = 30, band = { upTo = 39 }, level = 34,
				w = { int = 0.5, spShadow = 1 }, worn = { [1] = { inst = { id = 99, name = "Catacomb Hood" }, score = 2.0 } } }
		end
		ns.Context.Other = function()
			return { cls = "priest", spec = "shadow", mode = "dungeon_heal", group = "off", other = true, ref = "heal",
				lo = 30, band = { upTo = 39 }, level = 34, w = { int = 2.4, heal = 1 }, worn = {} }
		end
		GT.lines = {}
		ns.Tooltip.Add(GT, "cloth")
		T.eq(insertCalled, false, "never calls GameTooltip_InsertFrame (DaylightUI / 12.0 safe)")
		local c = _G.UIParent.children[#_G.UIParent.children]
		T.eq(c:IsShown(), true, "docked visual card shown")
		T.eq(c.main.spec.text, "Shadow")
		T.eq(c.main.score.text, "5.0")
		T.ok(c.main.delta.text:find("+3.0", 1, true), c.main.delta.text)
		T.eq(c.main.vs.text, "vs Catacomb Hood")
		T.eq(c.off:IsShown(), true, "off-spec compact card shown")
		T.eq(c.off.score.text, "24.0")
		T.ok(c.off.delta.text:find("+24.0", 1, true), c.off.delta.text)
		T.eq(c.partDiv:IsShown(), false, "breakdown hidden until Shift")
		-- Shift expands stat breakdown inside the docked card
		_G.IsShiftKeyDown = function() return true end
		ns.Tooltip.Add(GT, "cloth")
		T.eq(c.partDiv:IsShown(), true, "shift breakdown shown inside card")
		T.ok(#c.parts >= 2, "shift breakdown rows populated")
		_G.IsShiftKeyDown = function() return false end
		-- OnHide hides the card cleanly
		GT.hooks.OnHide(GT)
		T.eq(c:IsShown(), false)
		_G.GameTooltip_InsertFrame = nil
		_G.CreateFrame, _G.UIParent = oldCreate, oldParent
		unclient()
	end,
	-- Docked companion card for Main Window / AH rows and secret-value fallback: never calls GameTooltip_InsertFrame.
	dock_row_card = function()
		local ns, GT = client()
		local U = require("ui")
		local oldCreate, oldParent = _G.CreateFrame, _G.UIParent
		_G.UIParent = U.new("Frame", nil, "UIParent")
		_G.CreateFrame = function(kind, name, parent, template) return U.new(kind, parent, name, template) end
		GT.GetObjectType = function() return "GameTooltip" end
		local ctx = { cls = "priest", spec = "shadow", mode = "questing", ref = "spShadow", lo = 20, band = { upTo = 29 }, level = 28,
			w = { sta = 0.87, armor = 0.03 }, worn = { [1] = { inst = { id = 99, name = "Worn Hood" }, score = 0.84 } } }
		ns.Context.Other = function()
			return { cls = "priest", spec = "shadow", mode = "dungeon_heal", group = "off", other = true, ref = "heal",
				lo = 20, band = { upTo = 29 }, level = 24, w = { sta = 0.5, armor = 0.02 }, worn = {} }
		end
		local r = {
			c = { score = 7.98, inst = { id = 4385, inv = 1, c = 4, sc = 1, cm = 0, name = "Azure Silk Hood", rl = 24, stats = { sta = 8 }, armor = 34, dps = 0 } },
			gain = 7.14, base = 0.84, slot = { key = "head", slot = 1 },
		}
		T.eq(ns.Tooltip.ShowRowCard(GT, r, ctx, ctx, false), true, "docked card shown without GameTooltip_InsertFrame")
		local d = _G.UIParent.children[#_G.UIParent.children]
		T.eq(d:IsShown(), true)
		T.eq(d.main.spec.text, "Shadow")
		T.eq(d.main.score.text, "8.0")
		T.ok(d.main.delta.text:find("+7.1", 1, true), d.main.delta.text)
		T.eq(d.main.vs.text, "vs Worn Hood")
		T.eq(d.off:IsShown(), true, "off-spec compact row shown")
		T.eq(d.partDiv:IsShown(), false, "breakdown hidden until Shift")
		-- Shift expands stat breakdown inside the docked card
		T.eq(ns.Tooltip.ShowRowCard(GT, r, ctx, ctx, true), true)
		T.eq(d.partDiv:IsShown(), true, "breakdown shown with Shift")
		T.ok(#d.parts >= 3, "stat parts + minus worn + gain")
		-- OnHide hides the docked card cleanly
		GT.hooks.OnHide(GT)
		T.eq(d:IsShown(), false)
		-- Fallback when GameTooltip_InsertFrame throws (WoW 12.0 secret value) uses the docked card
		GT.GetWidth = function() return 300 end
		_G.GameTooltip_InsertFrame = function() error("secret number value") end
		ns.Context.Get = function() return ctx end
		GT.lines = {}
		ns.Tooltip.Add(GT, "cloth")
		T.eq(d:IsShown(), true, "fallback renders docked visual card cleanly")
		T.eq(d.detailBox:IsShown(), false, "no detail box on plain bag item")
		-- AH row details (price, gain/g, weapon set, deal, hints) render inside the docked card
		local ahRow = {
			c = { score = 28.8, inst = { id = 4385, inv = 13, c = 2, sc = 15, cm = 0, name = "Honed Stiletto", rl = 25, stats = { sta = 4 }, armor = 0, dps = 10.4 } },
			gain = 8.6, base = 28.6, empty = true, slot = { key = "mainhand", slot = 16 },
			note = "with Watcher's Star (AH) over your two-hander",
		}
		local details = {
			{ left = "Auction (4 listed)", right = "4429c" },
			{ left = "Gain per gold", right = "+2.50" },
			{ left = "Weapon set", right = "34428c total" },
			{ text = "+ Watcher's Star (29999c)", size = 10 },
			{ left = "Deal: 48% below usual", right = "med 8508c (4d)" },
			{ divider = true },
			{ text = "Click: open listings, cheapest first", size = 10 },
		}
		T.eq(ns.Tooltip.ShowRowCard(GT, ahRow, ctx, ctx, false, details), true)
		T.eq(d.main.vs.text, "vs empty slot", "empty flag forces vs empty slot")
		T.eq(d.detailBox:IsShown(), true, "AH details box shown inside docked card")
		T.eq(d.detailRows[1].l.text, "Auction (4 listed)")
		T.eq(d.detailRows[1].r.text, "4429c")
		T.eq(d.detailRows[3].l.text, "Weapon set")
		T.eq(d.detailRows[3].r.text, "34428c total")
		T.eq(d.detailDivs[1]:IsShown(), true, "footer divider shown")
		-- Non-AH tooltip hides detailBox cleanly
		ns.Tooltip.Add(GT, "cloth")
		T.eq(d.detailBox:IsShown(), false, "detail box hidden on non-AH item")
		-- Modeled trinket effect caveat + Shift breakdown label + unscored effect note on docked card
		local bmCtx = { cls = "hunter", spec = "beastmastery", mode = "questing", ref = "agi", lo = 60, band = { upTo = 60 }, level = 60,
			w = { _effectKey = "hunter/beastmastery", agi = 1, rap = 0.35 }, worn = {} }
		local heartRow = {
			c = { score = 27.0, inst = { id = 22321, inv = 12, c = 4, sc = 0, cm = 0, name = "Heart of Wyrmthalak", rl = 56, stats = { resFire = 13 }, armor = 0, dps = 0 } },
			gain = 27.0, base = 0, empty = true, slot = { key = "trinket", slot = 13 },
		}
		T.eq(ns.Tooltip.ShowRowCard(GT, heartRow, bmCtx, bmCtx, true), true)
		T.ok(d.main.sub.text:find("Fire damage", 1, true), "Heart of Wyrmthalak caveat shown: " .. tostring(d.main.sub.text))
		T.ok(d.parts[1].l.text:find("Flame Lash", 1, true), "Shift breakdown names Flame Lash: " .. tostring(d.parts[1].l.text))
		local eyeRow = {
			c = { score = 5.6, inst = { id = 19991, inv = 12, c = 4, sc = 0, cm = 0, name = "Devilsaur Eye", rl = 0, stats = { ap = 16 }, armor = 0, dps = 0 } },
			gain = 5.6, base = 0, empty = true, slot = { key = "trinket", slot = 13 },
		}
		T.eq(ns.Tooltip.ShowRowCard(GT, eyeRow, bmCtx, bmCtx, false), true)
		T.eq(d.main.sub.text, "Has equip/use effect (not scored)", "unscored effect warning shown")
		T.eq(d.main.arrow.desaturated, false, "upgrade arrow keeps native green")
		-- Downgrade arrow desaturates bags-greenarrow before red tinting so it renders red, not dark green
		local downRow = {
			c = { score = 0.8, inst = { id = 5343, inv = 16, c = 4, sc = 1, cm = 0, name = "Weak Cloak", rl = 20, stats = { sta = 3 }, armor = 16, dps = 0 } },
			gain = -1.7, base = 2.5, empty = false, slot = { key = "back", slot = 15 },
		}
		T.eq(ns.Tooltip.ShowRowCard(GT, downRow, bmCtx, bmCtx, false), true)
		T.eq(d.main.arrow.desaturated, true, "downgrade arrow desaturated before red tint")
		T.eq(d.main.arrow.vertex[1], 1, "downgrade arrow tinted red")
		T.ok(d.main.arrow.vertex[2] < 0.3, "downgrade arrow low green channel")
		_G.GameTooltip_InsertFrame = nil
		_G.CreateFrame, _G.UIParent = oldCreate, oldParent
		unclient()
	end,
	-- Ring tooltips compare against BOTH equipped rings (Ring 1 & Ring 2) in the docked card.
	ring_comparison_shows_both_rings = function()
		local ns, GT = client()
		local U = require("ui")
		local oldCreate, oldParent = _G.CreateFrame, _G.UIParent
		_G.UIParent = U.new("Frame", nil, "UIParent")
		_G.CreateFrame = function(kind, name, parent, template) return U.new(kind, parent, name, template) end
		GT.GetObjectType = function() return "GameTooltip" end
		local ctx = {
			cls = "priest", spec = "shadow", mode = "questing", ref = "spShadow",
			lo = 20, band = { upTo = 29 }, level = 26, w = { sta = 0.525 },
			worn = {
				[11] = { inst = { id = 101, name = "Horn Ring", inv = 11 }, score = 2.4 },
				[12] = { inst = { id = 102, name = "Skull Ring", inv = 11 }, score = 1.6 },
			},
		}
		local ringInst = { id = 103, inv = 11, c = 4, sc = 0, cm = 0, name = "Meadow Ring of Stamina", rl = 17, stats = { sta = 4 }, armor = 0, dps = 0 }
		local cmp = { score = 2.1, gain = 0.5, base = 1.6, slot = 12, note = "against your weaker one" }
		local rows = ns.Tooltip.RingRows(cmp, ringInst, ctx)
		T.eq(#rows, 2, "both rings returned")
		T.eq(rows[1].left, "Ring 1: Horn Ring")
		T.eq(rows[1].right, "-0.3 (-12%)")
		T.eq(rows[2].left, "Ring 2: Skull Ring")
		T.eq(rows[2].right, "+0.5 (+31%)")
		-- Unique match marks the non-matching slot as unique
		local urows = ns.Tooltip.RingRows({ score = 2.5, gain = 0.1, base = 2.4, slot = 11, note = "unique: replaces the one you wear" }, ringInst, ctx)
		T.eq(urows[1].right, "+0.1 (+4%)")
		T.eq(urows[2].right, "unique")
		-- Equipped ring returns empty (no redundant comparison box)
		T.eq(#ns.Tooltip.RingRows({ score = 2.4, gain = 0, base = 2.4, slot = 11, equipped = true }, ringInst, ctx), 0)
		-- Docked card renders both ring rows inside detailBox
		local row = { c = { score = 2.1, inst = ringInst }, gain = 0.5, base = 1.6, slot = { key = "finger2", slot = 12 }, note = "against your weaker one" }
		T.eq(ns.Tooltip.ShowRowCard(GT, row, ctx, ctx, false), true)
		local d = _G.UIParent.children[#_G.UIParent.children]
		T.eq(d.detailBox:IsShown(), true, "detail box shown for ring comparison")
		T.eq(d.detailRows[1].l.text, "Ring 1: Horn Ring")
		T.eq(d.detailRows[1].r.text, "-0.3 (-12%)")
		T.eq(d.detailRows[2].l.text, "Ring 2: Skull Ring")
		T.eq(d.detailRows[2].r.text, "+0.5 (+31%)")
		_G.CreateFrame, _G.UIParent = oldCreate, oldParent
		unclient()
	end,
}
