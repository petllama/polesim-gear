local T = require("t")
local F = require("winfix")
local function ctx()
	return { cls = "priest", spec = "shadow", level = 20, faction = "H", classBit = 16, raceBit = 16 }
end
return {
	-- A level 18 Frost mage (the fixture's cls option): its weights, Frost spell damage, the mage's class bit;
	-- the window builds and the Weights tab lists the mage's specs only.
	mage_window = function()
		local fx = F.load({ cls = "mage", level = 18 })
		local ns = fx.ns
		local ctx = ns.Context.Get()
		T.eq(ctx.cls, "mage"); T.eq(ctx.spec, "frost"); T.eq(ctx.ref, "spFrost"); T.eq(ctx.classBit, 128)
		T.eq(select(2, UnitClass("player")), "MAGE")
		local f = fx.open()
		T.ok(f and f:IsShown()); T.ok(ns.Window.state.model, "built")
		ns.Window.SetTab("weights")
		local specs = {}
		for _, b in ipairs(ns.Window.Panel("weights").radios) do specs[#specs + 1] = b.spec end
		T.eq(table.concat(specs, ","), "auto,arcane,fire,frost")
		fx.done()
	end,
	-- A class with no weights: /psg says so (the Unsupported line) and builds no window.
	unsupported_class_no_window = function()
		local fx = F.load()
		local ns = fx.ns
		local said
		ns.Print = function(...) said = table.concat({ ... }, " ") end
		ns.Context.ClassKey = function() return nil end
		ns.Context.Unsupported = function() return "Warlock isn't supported yet" end
		SlashCmdList.POLESIMGEAR("")
		T.eq(said, "Warlock isn't supported yet")
		T.eq(_G.PoleSimGearFrame, nil, "no window")
		fx.done()
	end,
	env_needs_the_codex = function()
		local fx = F.load()
		local ns = fx.ns
		-- With LocalCodex bundled, missing/unloaded Polestar falls back to LocalCodex cleanly
		_G.Polestar = nil
		local e = ns.Window.Env()
		T.ok(e and e.codex == ns.LocalCodex, "no Polestar -> LocalCodex fallback")
		_G.Polestar = { Codex = { Item = function() end, Quest = function() end, Load = function() return false, "disabled" end } }
		e = ns.Window.Env()
		T.ok(e and e.codex == ns.LocalCodex, "disabled Polestar_Codex -> LocalCodex fallback")
		_G.Polestar.Codex.Load = function() error("changed upstream") end
		e = ns.Window.Env()
		T.ok(e and e.codex == ns.LocalCodex, "Load errors -> LocalCodex fallback")
		-- When neither Polestar.Codex nor bundled Data/Sources.lua is available, Env returns nil
		local saved = ns.DATA.sources
		ns.DATA.sources = nil
		_G.Polestar = nil
		T.eq(ns.Window.Env(), nil, "no sources at all")
		ns.DATA.sources = saved
		fx.done()
	end,
	env_keeps_picks_and_stars = function()
		local fx = F.load({ char = { plan = { shadow = { head = "10:3" }, holy = { neck = "11:0" } }, wish = { ["12:0"] = true } } })
		local e = fx.ns.Window.Env()
		T.eq(e.level, 20); T.eq(e.player.faction, "H"); T.eq(e.items.Get, fx.ns.Items.Peek)
		T.ok(e.keep["10:3"]); T.ok(e.keep["12:0"]); T.eq(e.keep["11:0"], nil, "another spec's pick")
		fx.done()
	end,
	opens_builds_tabs_closes = function()
		local fx = F.load()
		local ns = fx.ns
		SlashCmdList.POLESIMGEAR("")
		local f = _G.PoleSimGearFrame
		T.ok(f and f:IsShown()); T.ok(ns.Window.state.building, "building over frames")
		T.ok(fx.U.texts(f):find("PoleSim Gear", 1, true))
		T.eq(UISpecialFrames[1], "PoleSimGearFrame", "Escape closes")
		fx.settle()
		T.ok(ns.Window.state.model, "built"); T.eq(ns.Window.state.building, nil)
		for _, t in ipairs(ns.Window.TABS) do T.ok(fx.U.button(f, t.label), "tab " .. t.label) end
		fx.U.button(f, "Weights"):Click()
		T.eq(ns.Options.View().tab, "weights", "saved per character")
		T.eq(ns.Window.Panel("weights"):IsShown(), true)
		T.eq(ns.Window.Panel("plan"):IsShown(), false)
		local released = 0
		local rel = ns.Items.ReleaseIndex
		ns.Items.ReleaseIndex = function() released = released + 1 rel() end
		fx.U.button(f, "X"):Click()
		T.eq(f:IsShown(), false); T.eq(released, 1); T.eq(ns.Window.state.model, nil, "model let go")
		_G.PoleSimGear_OnAddonCompartmentClick()
		T.ok(f:IsShown(), "the compartment opens it"); T.eq(ns.Window.Panel("weights"):IsShown(), true, "on the saved tab")
		fx.done()
	end,
	build_error_says_so = function()
		local fx = F.load()
		local ns = fx.ns
		local reported = {}
		_G.geterrorhandler = function() return function(e) reported[#reported + 1] = e end end
		ns.Browser.Build = function(_, yield) yield() error("fatal") end
		fx.open()
		T.eq(#reported, 1); T.eq(ns.Window.state.building, nil)
		T.ok(ns.Window.state.why:find("could not be built", 1, true), ns.Window.state.why)
		fx.done()
	end,
	close_resets_the_route = function()
		local fx = F.load()
		local reads = 0
		_G.Polestar.Engine = { GetGuide = function() reads = reads + 1 return { steps = {} } end }
		fx.open(); local first = reads
		T.ok(first >= 1, "read on open")
		SlashCmdList.POLESIMGEAR(""); fx.open()
		T.ok(reads > first, "read again after closing")
		fx.done()
	end,
	turned_in_quest_rebuilds_once = function()
		local fx = F.load()
		local ns, W = fx.ns, fx.W
		fx.open()
		local builds = 0
		local build = ns.Browser.Build
		ns.Browser.Build = function(...) builds = builds + 1 return build(...) end
		local function event(...) ns._frame.scripts.OnEvent(ns._frame, "QUEST_TURNED_IN", ...) end
		event(100, 50, 0); event(101, 50, 0)
		T.eq(#W.timers, 1, "one rebuild for the burst")
		fx.settle(); T.eq(builds, 1)
		SlashCmdList.POLESIMGEAR("") -- close
		event(102, 50, 0)
		T.eq(#W.timers, 0, "closed: nothing queued")
		fx.done()
	end,
	view_changes_do_not_rebuild = function()
		local fx = F.load()
		local ns = fx.ns
		fx.open()
		local builds = 0
		ns.Browser.Build = function() builds = builds + 1 return { now = {}, coming = {}, counts = {}, level = 20 } end
		ns.Fire("PLAN_CHANGED"); ns.Fire("WISHLIST_CHANGED"); ns.Fire("OPTIONS", "arrows", false)
		ns.Window.SetAhead(3); fx.settle()
		T.eq(builds, 0, "picks, stars, options and look ahead redraw only")
		ns.Fire("SCORES_CHANGED"); fx.settle()
		T.eq(builds, 1, "scores changed: rebuilt")
		fx.done()
	end,
	position_saved = function()
		local fx = F.load()
		local f = fx.open()
		f.points = { { "TOPLEFT", UIParent, "TOPLEFT", 100, -50 } }
		f.bar.scripts.OnDragStop(f.bar)
		T.eq(PoleSimGearDB.window.point, "TOPLEFT"); T.eq(PoleSimGearDB.window.x, 100)
		-- StopMovingOrSizing may anchor to another point of UIParent: the relative point is kept too
		f.points = { { "TOPLEFT", UIParent, "BOTTOMLEFT", 120, 600 } }
		f.bar.scripts.OnDragStop(f.bar)
		local w = PoleSimGearDB.window
		T.eq(w.point, "TOPLEFT"); T.eq(w.relPoint, "BOTTOMLEFT"); T.eq(w.x, 120); T.eq(w.y, 600)
		fx.done()
	end,
	position_restored = function()
		local fx = F.load({ db = { window = { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 120, y = 600 } } })
		local f = fx.open()
		local p = f.points[1]
		T.eq(p[1], "TOPLEFT"); T.eq(p[2], UIParent); T.eq(p[3], "BOTTOMLEFT"); T.eq(p[4], 120); T.eq(p[5], 600)
		fx.done()
		-- the older form (point, x, y): relative to the same point
		fx = F.load({ db = { window = { point = "TOP", x = 5, y = -40 } } })
		f = fx.open()
		p = f.points[1]
		T.eq(p[1], "TOP"); T.eq(p[3], "TOP"); T.eq(p[4], 5); T.eq(p[5], -40)
		T.eq(PoleSimGearDB.window.relPoint, "TOP", "migrated")
		fx.done()
	end,
	header = function()
		local fx = F.load({ worn = { [1] = { inst = { id = 1, name = "Hat", quality = 1 }, score = 1200.5 }, [5] = { inst = { id = 2, name = "Robe", quality = 2 }, score = 454.3 } } })
		local ns, U = fx.ns, fx.U
		T.eq(ns.Window.AheadText(0, 20), "Now"); T.eq(ns.Window.AheadText(1, 20), "+1 level (21)")
		T.eq(ns.Window.AheadText(5, 58), "+5 levels (60)", "capped at 60")
		local f = fx.open()
		local text = U.texts(f)
		T.ok(text:find("Level 20 Priest", 1, true), text); T.ok(text:find("Shadow (auto)", 1, true))
		T.ok(text:find("1,654.8", 1, true), "gear score"); T.ok(text:find("Gear plan progress", 1, true))
		-- 1 px gold frames around the addon icon and the class icon
		local gold = ns.Style.C.gold
		T.eq(f.icon.texture, "Interface\\AddOns\\PoleSimGear\\Media\\polestar", "Polestar icon on main window")
		T.ok(f.iconFrame, "addon icon framed"); T.ok(f.header.classFrame, "class icon framed")
		for _, fr in ipairs({ f.iconFrame, f.header.classFrame }) do
			T.near(fr.border[1].color[1], gold[1]); T.near(fr.border[1].color[3], gold[3])
		end
		T.ok(text:match("%d+ / 16 %(%d+%%%)"), "progress text: main + off hand are one weapon set")
		local items = U.menu(f.header.ahead)
		T.eq(#items, 7); T.eq(items[1].text, "Now"); T.ok(items[1].isSelected())
		T.eq(items[7].text, "Level 60 (Endgame)")
		items[4].select()
		T.eq(ns.Options.View().ahead, 3); T.ok(items[4].isSelected())
		fx.done()
		-- At level 60, the Endgame preview entry is omitted (6 numeric entries only).
		local fx60 = F.load({ level = 60 })
		local f60 = fx60.open()
		local items60 = fx60.U.menu(f60.header.ahead)
		T.eq(#items60, 6); T.eq(items60[1].text, "Now"); T.eq(items60[6].text, "+5 levels (60)")
		fx60.done(); require("wow").level = 20
	end,
	left_panel = function()
		local fx = F.load()
		local ns, U, W = fx.ns, fx.U, fx.W
		local f = fx.open()
		local text = U.texts(f)
		for _, l in ipairs({ "Sources", "Quests", "Dungeons", "Crafting", "Vendor", "BoE / World", "Raids", "Show", "All gear", "Upgrades only", "Wishlist" }) do
			T.ok(text:find(l, 1, true), l)
		end
		local world = U.button(f, "BoE / World")
		T.eq(world.on, false, "off by default")
		world:Click()
		T.eq(ns.Options.View().filters.world, true); T.eq(world.on, true, "redrawn")
		local raids = U.button(f, "Raids")
		T.eq(raids.on, false, "Raids off by default")
		raids:Click()
		T.eq(ns.Options.View().filters.raid, true); T.eq(raids.on, true, "Raids toggled on")
		T.eq(#W.timers, 0, "no rebuild")
		U.button(f, "All gear"):Click()
		T.eq(ns.Options.View().show, "all"); T.eq(U.button(f, "All gear").on, true); T.eq(U.button(f, "Upgrades only").on, false)
		fx.done()
	end,
	bottom_strip = function()
		local fx = F.load()
		local ns, U = fx.ns, fx.U
		U.equipped[1] = "item:999001"
		local f = fx.open()
		local text = U.texts(f)
		T.ok(text:find("Equipped gear (1)", 1, true), text)
		T.ok(text:find("Stat weights (Shadow)", 1, true))
		T.ok(text:find("levels %d+%-%d+, points of"), "band line")
		T.eq(#f.slots, 17)
		local head = f.slots[1]
		head.scripts.OnEnter(head)
		T.eq(U.tip.inventory, 1, "the item's own tooltip")
		T.eq(head.badge.shown, true, "the head has a plan (an upgrade exists at level 20)")
		T.eq(head.badge.w, 10); T.eq(head.badge.h, 10); T.ok(head.badge.mask, "a round dot")
		f.pencil:Click()
		T.eq(ns.Options.View().tab, "weights")
		fx.done()
	end,
	-- Clicking an equipped slot opens Slot Upgrades on that slot (rings and trinkets: both icons).
	strip_click_opens_slot = function()
		local fx = F.load()
		local ns = fx.ns
		local f = fx.open()
		local want = { [1] = "head", [2] = "neck", [3] = "shoulder", [15] = "back", [5] = "chest", [9] = "wrist",
			[10] = "hands", [6] = "waist", [7] = "legs", [8] = "feet", [11] = "finger", [12] = "finger2",
			[13] = "trinket", [14] = "trinket2", [16] = "mainhand", [17] = "offhand", [18] = "ranged" }
		for _, b in ipairs(f.slots) do
			T.eq(ns.Window.SlotKeyOf(b.slot), want[b.slot], "slot " .. b.slot)
		end
		f.slots[5]:Click()
		T.eq(ns.Options.View().tab, "slot"); T.eq(ns.Window.state.slot, "chest")
		f.slots[12]:Click()
		T.eq(ns.Window.state.slot, "finger2")
		fx.done()
	end,
	-- The dots explained: a legend under the icons, and the slot's tooltip names the plan item.
	strip_dots_explained = function()
		local fx = F.load()
		local ns, U = fx.ns, fx.U
		_G.C_PaperDollInfo = { GetInventorySlotInfoForInvSlot = function(slot) return slot, 136500 + slot, false, "SLOT" end }
		U.equipped[1] = "item:999001"
		local f = fx.open()
		local text = U.texts(f)
		T.ok(text:find("suggested upgrade", 1, true), "legend"); T.ok(text:find("your pick", 1, true), "legend")
		local dots = 0
		U.walk(f.eq, function(w) if w.mask and w.vertex and w.parent == f.eq then dots = dots + 1 end end)
		T.eq(dots, 2, "two coloured dots (textures)")
		-- empty slots: their own art
		T.eq(f.slots[2].icon.texture, 136502, "the neck's empty-slot art")
		local head = f.slots[1]
		head.scripts.OnEnter(head)
		local tip = table.concat(U.tip.lines, "\n")
		local plan
		for _, e in ipairs(ns.Window.PlanEntries("upgrades") or {}) do if e.def.key == "head" then plan = e.entry.plan end end
		if not plan then
			ns.Window.Refresh()
			local es = ns.View.PlanEntries(ns.Window.state.model, fx.worn, ns.Window.St())
			for _, e in ipairs(es) do if e.def.key == "head" then plan = e.entry.plan end end
		end
		T.ok(tip:find("Suggested upgrade: " .. plan.c.inst.name .. " " .. ns.Style.Signed(plan.gain), 1, true), tip)
		ns.Plan.Set("shadow", "head", plan.c.inst)
		head.scripts.OnEnter(head)
		tip = table.concat(U.tip.lines, "\n")
		T.ok(tip:find("Your pick: " .. plan.c.inst.name, 1, true), tip)
		-- a slot without a dot
		for _, b in ipairs(f.slots) do
			if not b.badge.shown then
				b.scripts.OnEnter(b)
				tip = table.concat(U.tip.lines, "\n")
				T.ok(tip:find("No upgrade from the ticked sources", 1, true), tip)
				break
			end
		end
		_G.C_PaperDollInfo = nil
		-- closed: the strip lets go of the plan entries (they hold the model)
		f:Hide()
		T.eq(ns.Window.badges, nil, "no model kept after close")
		fx.done()
	end,
	row_tooltip = function()
		local fx = F.load({ char = { wish = { ["9:0"] = true }, plan = { shadow = { chest = "9:0" } } } })
		local ns, U = fx.ns, fx.U
		fx.open()
		local inst = { id = 9, name = "Robe", inv = 5, stats = { int = 5 }, quality = 2 }
		local r = { c = { id = 9, inst = inst, score = 5, sources = {
			{ kind = "quest", text = "Quest: X", where = "Westfall", needs = "First", route = { guide = "Silverpine Forest", step = 87, ahead = 12, active = true, tab = 1 } },
			{ kind = "world", text = "Drop: Ogre (18), 2%", zoneId = 1431 } }, kinds = { quest = true, world = true }, rl = 21 },
			gain = 2, at = 21, slot = ns.Browser.SLOTS[5] }
		local owner = U.new("Button")
		ns.Window.RowTooltip(owner, r, "Click: this slot's upgrades")
		local text = table.concat(U.tip.lines, "\n")
		for _, want in ipairs({ "Score = 5.00", "Gain over what you wear = +2.00", "Quest: X, Westfall", "needs: First first",
			"On your Polestar route: Silverpine Forest, step 87 (12 steps ahead)", "Drop: Ogre (18), 2%, Duskwood", "Your pick", "On your wishlist",
			"Click: this slot's upgrades", "weights of levels" }) do
			T.ok(text:find(want, 1, true), want .. " in\n" .. text)
		end
		ns.Context.At = function() return nil end
		ns.Window.RowTooltip(owner, r)
		text = table.concat(U.tip.lines, "\n")
		T.ok(not text:find(" x ", 1, true), "no band: no how?"); T.ok(not text:find("weights of levels", 1, true))
		fx.done()
	end,
	-- A row's tooltip is the game's own item tooltip (stats, with the row's random suffix in the link's
	-- bonus-ID list), then the window's lines below a blank line.
	row_tooltip_is_the_item_tooltip = function()
		local fx = F.load()
		local ns, U = fx.ns, fx.U
		fx.open()
		local inst = ns.Score.Instance(ns.Items.Get(6540), 12720)
		T.eq(inst.bonus, 12720)
		local r = { c = { id = 6540, inst = inst, score = 5, sources = { { kind = "quest", text = "Quest: X" } } },
			gain = 2, slot = ns.Browser.SLOTS[7] }
		local owner = U.new("Button")
		ns.Window.RowTooltip(owner, r, "Click: this slot's upgrades")
		T.eq(U.tip.link, "item:6540::::::::::::1:12720", "a link carrying the suffix")
		T.eq(ns.Live.Bonus(U.tip.link, ns.Items.Get(6540)), 12720, "read back as the suffix")
		T.eq(U.tip.lines[1], "<item item:6540::::::::::::1:12720>", "the item tooltip first")
		T.eq(U.tip.lines[2], " ", "then a blank line")
		local text = table.concat(U.tip.lines, "\n")
		for _, want in ipairs({ "Score = 5.00", "Gain over what you wear = +2.00", "Quest: X", "Click: this slot's upgrades" }) do
			T.ok(text:find(want, 1, true), want .. " in\n" .. text)
		end
		T.eq(U.tip.shown, true)
		-- no suffix: the plain item; a worn item from the client: its own link
		r.c.inst = ns.Score.Instance(ns.Items.Get(6540))
		ns.Window.RowTooltip(owner, r)
		T.eq(U.tip.link, "item:6540")
		r.c.inst = { id = 6540, link = "|cff1eff00|Hitem:6540::::::::20::::1:12720::::|h[x]|h|r", name = "x", stats = {} }
		ns.Window.RowTooltip(owner, r)
		T.eq(U.tip.link, r.c.inst.link)
		fx.done()
	end,
	-- The item post-call hook adds no second score (nor star) line to a window row's tooltip; it still
	-- adds them to any other item tooltip.
	row_tooltip_no_duplicate_score = function()
		local post
		_G.Enum = { TooltipDataType = { Item = 0 } }
		_G.TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) if kind == 0 then post = fn end end }
		_G.TooltipUtil = { GetDisplayedItem = function(t) return "x", t.link end }
		local fx = F.load({ char = { wish = { ["6540:12720"] = true } } })
		local ns, U = fx.ns, fx.U
		fx.open()
		U.postCall = post
		local inst = ns.Score.Instance(ns.Items.Get(6540), 12720)
		inst.c, inst.sc, inst.cm = 4, 1, 0
		ns.Live.Instance = function() return inst end
		local r = { c = { id = 6540, inst = inst, score = 5, sources = {} }, gain = 2, slot = ns.Browser.SLOTS[7] }
		local owner = U.new("Button")
		ns.Window.RowTooltip(owner, r)
		local scores, stars = 0, 0
		for _, l in ipairs(U.tip.lines) do
			if l:find("^Score") or l:find("PoleSim score", 1, true) then scores = scores + 1 end
			if l:find("wishlist", 1, true) then stars = stars + 1 end
		end
		T.eq(scores, 1, table.concat(U.tip.lines, "\n"))
		T.eq(stars, 1, "one star line")
		-- another owner (a bag item): the hook's lines
		U.tip:SetOwner(U.new("Button"))
		U.tip:SetHyperlink("item:6540::::::::::::1:12720")
		T.ok(table.concat(U.tip.lines, "\n"):find("Score ", 1, true), "the hook still draws elsewhere")
		_G.Enum, _G.TooltipDataProcessor, _G.TooltipUtil = nil, nil, nil
		fx.done()
	end,
	-- An item whose data the server never sends (the game's tooltip stays at "Retrieving item
	-- information"): after Win.TIP_WAIT the row tooltip is our own lines with the item's name and a grey
	-- note; the game's tooltip comes back when the data arrives. A "no such item" answer says so.
	row_tooltip_falls_back_while_loading = function()
		local fx = F.load()
		local ns, U = fx.ns, fx.U
		fx.open()
		local requested, isCached = {}, false
		local saved = _G.C_Item
		_G.C_Item = { IsItemDataCachedByID = function() return isCached end,
			RequestLoadItemDataByID = function(id) requested[#requested + 1] = id end }
		local r = { c = { id = 6540, inst = ns.Score.Instance(ns.Items.Get(6540)), score = 5, sources = {} }, gain = 2,
			slot = ns.Browser.SLOTS[7] }
		local owner = U.new("Button")
		local function event(e, ...) ns._frame.scripts.OnEvent(ns._frame, e, ...) end
		local function text() return table.concat(U.tip.lines, "\n") end
		ns.Window.RowTooltip(owner, r)
		T.eq(U.tip.hyperlinks, 1, "the game's tooltip first")
		T.eq(requested[1], 6540, "the item's data asked for")
		fx.W.flush()
		T.ok(text():find("Willow Pants", 1, true), text())
		T.ok(text():find("Item data not loaded from the server yet", 1, true), "the grey note")
		T.ok(text():find("Score = 5.00", 1, true), "the window's lines")
		T.eq(U.tip.hyperlinks, 1, "no empty item part")
		-- the data arrives: the game's tooltip again
		isCached = true
		event("GET_ITEM_INFO_RECEIVED", 6540, true)
		T.eq(U.tip.hyperlinks, 2, "drawn with the game's tooltip")
		T.ok(not text():find("not loaded", 1, true), "no note")
		-- loaded within the wait: no fallback
		ns.Window.RowTooltip(owner, r)
		fx.W.flush()
		T.eq(U.tip.hyperlinks, 3); T.ok(not text():find("not loaded", 1, true))
		-- still loading but the tooltip moved on: the timer leaves the other owner alone
		isCached = false
		ns.Window.RowTooltip(owner, r)
		U.tip:SetOwner(U.new("Button")); U.tip:AddLine("Bag item")
		fx.W.flush()
		T.eq(U.tip.lines[1], "Bag item")
		-- the server has no such item: remembered (Items) and said on the row
		ns.Window.RowTooltip(owner, r)
		event("ITEM_DATA_LOAD_RESULT", 6540, false)
		T.ok(text():find("Forever's server does not have this item", 1, true), text())
		T.ok(ns.Items.IsMissing(6540))
		_G.C_Item = saved
		fx.done()
	end,
	-- Another addon's tooltip hook (Auctionator: Item:ContinueOnItemLoad) can make the client fire
	-- GET_ITEM_INFO_RECEIVED / ITEM_DATA_LOAD_RESULT for the shown item from inside SetHyperlink: the
	-- tooltip must not redraw from inside its own draw (that recursed until a C stack overflow), and a
	-- loaded item already drawn with the game's tooltip is not redrawn at all.
	item_event_inside_draw_does_not_recurse = function()
		local fx = F.load()
		local ns, U = fx.ns, fx.U
		fx.open()
		local saved = _G.C_Item
		_G.C_Item = { IsItemDataCachedByID = function() return true end, RequestLoadItemDataByID = function() end }
		local r = { c = { id = 6540, inst = ns.Score.Instance(ns.Items.Get(6540)), score = 5, sources = {} }, gain = 2,
			slot = ns.Browser.SLOTS[7] }
		local owner = U.new("Button")
		local depth = 0
		U.postCall = function()
			depth = depth + 1
			if depth > 50 then error("recursion") end
			ns._frame.scripts.OnEvent(ns._frame, "GET_ITEM_INFO_RECEIVED", 6540, true)
			ns._frame.scripts.OnEvent(ns._frame, "ITEM_DATA_LOAD_RESULT", 6540, true)
		end
		local errs = {}
		local savedEH = _G.geterrorhandler
		_G.geterrorhandler = function() return function(e) errs[#errs + 1] = e end end
		ns.Window.RowTooltip(owner, r)
		fx.W.flush()
		_G.geterrorhandler = savedEH
		U.postCall = nil
		T.eq(#errs, 0, table.concat(errs, "\n"))
		T.eq(U.tip.hyperlinks, 1, "drawn once")
		T.ok(table.concat(U.tip.lines, "\n"):find("Score = 5.00", 1, true), "the window's lines")
		_G.C_Item = saved
		fx.done()
	end,
	-- An item marked missing while the window shows: one rebuild a moment later for a burst of them
	-- (its rows go: the table no longer gives the item).
	missing_items_rebuild_the_window = function()
		local fx = F.load()
		local ns = fx.ns
		fx.open()
		local builds = 0
		local build = ns.Window.Build
		ns.Window.Build = function(...) builds = builds + 1 return build(...) end
		ns.Fire("ITEMS_MISSING", 6540)
		ns.Fire("ITEMS_MISSING", 11288)
		T.eq(builds, 0, "not at once")
		fx.settle()
		T.eq(builds, 1, "one rebuild")
		fx.done()
	end,
	-- Item data not cached yet: the client redraws the item part when it arrives; the row tooltip is
	-- drawn again so the window's lines are not lost. Only while that row still owns the tooltip.
	row_tooltip_redrawn_on_item_info = function()
		local fx = F.load()
		local ns, U = fx.ns, fx.U
		fx.open()
		local r = { c = { id = 6540, inst = ns.Score.Instance(ns.Items.Get(6540)), score = 5, sources = {} }, gain = 2,
			slot = ns.Browser.SLOTS[7] }
		local owner = U.new("Button")
		local saved, isCached = _G.C_Item, false
		_G.C_Item = { IsItemDataCachedByID = function() return isCached end, RequestLoadItemDataByID = function() end }
		ns.Window.RowTooltip(owner, r)
		isCached = true
		local function event(...) ns._frame.scripts.OnEvent(ns._frame, "GET_ITEM_INFO_RECEIVED", ...) end
		U.tip.lines = { "Retrieving item information" }
		event(1234, true)
		T.eq(U.tip.hyperlinks, 1, "another item: not redrawn")
		event(6540, true)
		T.eq(U.tip.hyperlinks, 2, "drawn again")
		T.ok(table.concat(U.tip.lines, "\n"):find("Score = 5.00", 1, true), "the window's lines are back")
		U.tip:SetOwner(U.new("Button"))
		event(6540, true)
		T.eq(U.tip.hyperlinks, 2, "another owner now: left alone")
		-- the window closed (the tooltip not hidden): nothing of the row is kept
		isCached = false
		ns.Window.RowTooltip(owner, r)
		isCached = true
		_G.PoleSimGearFrame:Hide()
		event(6540, true)
		T.eq(U.tip.hyperlinks, 3, "let go on close")
		_G.C_Item = saved
		fx.done()
	end,
	-- Shift (COMPAREITEMS): the game's comparison tooltips, also when pressed while hovering (the client
	-- calls the owner's UpdateTooltip a few times a second).
	row_tooltip_compares_with_shift = function()
		local fx = F.load()
		local ns, U = fx.ns, fx.U
		fx.open()
		local compared = 0
		_G.GameTooltip_ShowCompareItem = function(t) if t == _G.GameTooltip then compared = compared + 1 end end
		local r = { c = { id = 6540, inst = ns.Score.Instance(ns.Items.Get(6540)), score = 5, sources = {} }, gain = 2,
			slot = ns.Browser.SLOTS[7] }
		local owner = U.new("Button")
		ns.Window.RowTooltip(owner, r)
		T.eq(compared, 0, "no Shift")
		owner:UpdateTooltip()
		T.eq(U.tip.hyperlinks, 1, "no change: not redrawn")
		_G.IsModifiedClick = function(k) return k == "COMPAREITEMS" end
		owner:UpdateTooltip()
		T.eq(U.tip.hyperlinks, 2, "Shift pressed: drawn again"); T.eq(compared, 1, "compared with what you wear")
		owner:UpdateTooltip()
		T.eq(U.tip.hyperlinks, 2, "held: not redrawn")
		-- hidden, then the same frame owns another (non-item) tooltip: Shift leaves it alone
		GameTooltip_Hide()
		U.tip:SetOwner(owner); U.tip:AddLine("Quest 100")
		_G.IsModifiedClick = function() return false end
		owner:UpdateTooltip()
		ns._frame.scripts.OnEvent(ns._frame, "GET_ITEM_INFO_RECEIVED", 6540, true)
		T.eq(U.tip.hyperlinks, 2, "not drawn over another tooltip"); T.eq(U.tip.lines[1], "Quest 100")
		fx.done()
	end,
	one_plan_pass_per_refresh = function()
		local fx = F.load()
		local ns = fx.ns
		fx.open()
		local calls = 0
		local pe = ns.View.PlanEntries
		ns.View.PlanEntries = function(...) calls = calls + 1 return pe(...) end
		ns.Window.Refresh()
		T.eq(calls, 1, "the strip and the Gear Plan tab share one pass")
		fx.done()
	end,
	open_refreshes_once = function()
		local fx = F.load()
		local ns = fx.ns
		local refreshes = 0
		local tabRefresh = ns.TabPlan.Refresh
		ns.Window.RegisterTab("plan", { create = ns.TabPlan.Create, refresh = function(p) refreshes = refreshes + 1 tabRefresh(p) end,
			release = ns.TabPlan.Release })
		SlashCmdList.POLESIMGEAR("")
		T.eq(refreshes, 1, "opening draws once (\"Scoring items...\")")
		fx.settle()
		T.eq(refreshes, 2, "and once more when built")
		fx.done()
	end,
	no_build_while_the_ui_is_hidden = function()
		local fx = F.load()
		local ns, W = fx.ns, fx.W
		fx.open()
		local builds = 0
		local build = ns.Browser.Build
		ns.Browser.Build = function(...) builds = builds + 1 return build(...) end
		UIParent:Hide() -- Alt+Z: the window is shown but not visible
		ns.Fire("SCORES_CHANGED"); ns.Fire("ROUTE_CHANGED")
		ns._frame.scripts.OnEvent(ns._frame, "QUEST_TURNED_IN", 100, 50, 0)
		fx.settle()
		T.eq(builds, 0, "nothing built while hidden"); T.eq(ns.Window.state.stale, true, "built when shown again")
		T.eq(#W.timers, 0)
		UIParent:Show()
		fx.done()
	end,
	-- A Polestar step change (ROUTE_CHANGED) re-reads each quest source's route in place: no rebuild.
	route_change_updates_in_place = function()
		local fx = F.load()
		local ns, W = fx.ns, fx.W
		fx.open()
		local builds = 0
		local build = ns.Browser.Build
		ns.Browser.Build = function(...) builds = builds + 1 return build(...) end
		local src
		for _, list in pairs(ns.Window.state.model.now) do
			for _, r in ipairs(list) do
				for _, s in ipairs(r.c.sources) do if s.questId then src = src or s end end
			end
		end
		T.ok(src, "a quest source in the model")
		local r = { guide = "G", step = 5, ahead = 2, active = true }
		ns.Route.Upcoming = function(q) return q == src.questId and r or nil end
		ns.Fire("ROUTE_CHANGED")
		fx.settle()
		T.eq(builds, 0, "no rebuild"); T.eq(src.route, r, "the route read again")
		fx.done()
	end,
	pick_outside_the_model_rebuilds = function()
		local fx = F.load()
		local ns = fx.ns
		fx.open()
		local builds, keep = 0, nil
		local build = ns.Browser.Build
		ns.Browser.Build = function(env, ...) builds = builds + 1 keep = env.keep return build(env, ...) end
		local inModel = ns.Window.state.model.now.head[#ns.Window.state.model.now.head]
		ns.Plan.Set("shadow", "head", inModel.c.inst)
		ns.Wishlist.Toggle(inModel.c.inst)
		fx.settle()
		T.eq(builds, 0, "picked or starred from the model: redraw only")
		ns.Plan.Set("shadow", "neck", { id = 424242, bonus = 0 }) -- e.g. a Show all row the trim left out
		T.ok(ns.Window.state.model, "the old model stays shown while scoring again")
		fx.settle()
		T.eq(builds, 1, "a pick the model may not hold: built again"); T.ok(keep["424242:0"], "kept")
		ns.Wishlist.Toggle({ id = 424243, bonus = 0 })
		fx.settle()
		T.eq(builds, 2, "a star the model may not hold")
		ns.Wishlist.Toggle({ id = 424243, bonus = 0 })
		ns.Plan.Clear("shadow", "neck")
		fx.settle()
		T.eq(builds, 2, "unstarring and clearing: redraw only")
		fx.done()
	end,
	-- the first build (no model yet) was started without the pick: built again when it ends
	pick_during_the_first_build_rebuilds_after = function()
		local fx = F.load()
		local ns = fx.ns
		local builds, keep = 0, nil
		local build = ns.Browser.Build
		ns.Browser.Build = function(env, ...) builds = builds + 1 keep = env.keep return build(env, ...) end
		SlashCmdList.POLESIMGEAR("")
		T.ok(ns.Window.state.building and not ns.Window.state.model, "building the first model")
		ns.Plan.Set("shadow", "neck", { id = 424242, bonus = 0 })
		ns.Wishlist.Toggle({ id = 424243, bonus = 0 })
		fx.settle()
		T.eq(builds, 2, "built once more after the first build"); T.ok(keep["424242:0"]); T.ok(keep["424243:0"])
		T.ok(ns.Window.state.model); T.eq(ns.Window.state.stale, false)
		fx.done()
	end,
	-- a tab whose refresh errors: the error still reaches the client, the redraw's plan pass is dropped
	pass_cleared_when_a_tab_errors = function()
		local fx = F.load()
		local ns = fx.ns
		fx.open()
		ns.Window.RegisterTab("settings", { create = function(parent) return CreateFrame("Frame", nil, parent) end,
			refresh = function() error("tab broke") end })
		local ok, err = pcall(ns.Window.SetTab, "settings")
		T.eq(ok, false); T.ok(tostring(err):find("tab broke", 1, true), tostring(err))
		local calls = 0
		local pe = ns.View.PlanEntries
		ns.View.PlanEntries = function(...) calls = calls + 1 return pe(...) end
		ns.Window.PlanEntries("upgrades"); ns.Window.PlanEntries("upgrades")
		T.eq(calls, 2, "no stale pass outside a redraw")
		ns.View.PlanEntries = pe
		fx.done()
	end,
	-- the fixture's options for tools/fullload.lua: a level, the caller's Polestar, the minimap button
	fixture_options = function()
		local mine = { Codex = F.codex(), Compat = { IsQuestCompleted = function() return false end } }
		_G.Polestar = mine
		local fx = F.load({ codex = false, level = 34, minimap = true })
		local ns, U = fx.ns, fx.U
		T.eq(_G.Polestar, mine, "kept"); T.eq(ns.Context.Get().level, 34); T.eq(UnitLevel("player"), 34)
		T.ok(ns.Minimap.button, "the minimap button")
		ns.Minimap.button:Click("LeftButton"); fx.settle()
		T.ok(_G.PoleSimGearFrame:IsShown(), "opened from the minimap button")
		T.ok(U.texts(_G.PoleSimGearFrame):find("Level 34 Priest", 1, true))
		fx.done(); _G.Minimap = nil; require("wow").level = 20
	end,
	frames_made_once = function()
		local fx = F.load()
		local ns, U = fx.ns, fx.U
		local made = 0
		local cf = CreateFrame
		_G.CreateFrame = function(...) made = made + 1 return cf(...) end
		local f = fx.open()
		for _, t in ipairs(ns.Window.TABS) do ns.Window.SetTab(t.key) end
		ns.Window.SetTab("plan")
		local first = made
		T.ok(first > 0)
		for _ = 1, 3 do
			f:Hide(); fx.open()
			for _, t in ipairs(ns.Window.TABS) do ns.Window.SetTab(t.key) end
		end
		T.eq(made, first, "reopening and revisiting tabs makes no frame")
		_G.CreateFrame = cf
		fx.done()
	end,
}
