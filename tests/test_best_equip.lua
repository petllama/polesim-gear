-- Equip Best from Bags: main spec (any mode), off-spec, BoE confirmation, Window button & Minimap menu.
local T, F, U = require("t"), require("winfix"), require("ui")

local function withBags(items, fn)
	local oldCont = _G.C_Container
	local oldItem = _G.C_Item
	local oldCombat = _G.InCombatLockdown
	local oldAff = _G.UnitAffectingCombat
	local equipped = {}
	_G.C_Container = {
		GetContainerNumSlots = function(b) return b == 0 and #items or 0 end,
		GetContainerItemInfo = function(b, s)
			if b ~= 0 then return nil end
			local it = items[s]
			if not it then return nil end
			return { hyperlink = it.link, itemID = it.id, isBound = it.isBound }
		end,
	}
	local baseItem = oldItem or {}
	_G.C_Item = setmetatable({
		EquipItemByName = function(link, slot)
			equipped[#equipped + 1] = { link = link, slot = slot }
		end,
		GetItemInfo = function(link)
			for _, it in ipairs(items) do
				if it.link == link and it.bindType ~= nil then
					return it.name or "Item", link, it.q or 2, it.il or 30, it.rl or 1, "Armor", "Cloth", 1,
						it.loc or "INVTYPE_HEAD", 0, 0, 4, 1, it.bindType
				end
			end
			if baseItem.GetItemInfo then return baseItem.GetItemInfo(link) end
		end,
		GetItemInfoInstant = function(link)
			for _, it in ipairs(items) do
				if it.link == link and it.loc then return it.id, "Armor", "Cloth", it.loc, 0, 4, 1 end
			end
			if baseItem.GetItemInfoInstant then return baseItem.GetItemInfoInstant(link) end
		end,
		IsBound = function() return false end,
	}, { __index = baseItem })
	_G.InCombatLockdown = function() return false end
	_G.UnitAffectingCombat = function() return false end
	local ok, err = pcall(fn, equipped)
	_G.C_Container, _G.C_Item, _G.InCombatLockdown, _G.UnitAffectingCombat = oldCont, oldItem, oldCombat, oldAff
	if not ok then error(err, 0) end
end

local function loadFx(opts)
	local wow = require("wow")
	local oldLevel, oldClass = wow.level, wow.class
	local fx = F.load(opts)
	local done = fx.done
	function fx.done()
		done()
		wow.level, wow.class = oldLevel, oldClass
	end
	return fx
end

local function makeLink(id) return "item:" .. id end

return {
	equips_bound_and_asks_for_boe = function()
		-- Shadow Priest L38 wearing nothing in head/chest; bags have bound Shadow Hood (4323) and unbound BoE Silk Headband (7050, bd=2)
		-- and bound Robes of the Lich (10762) at level 49? Use L38 items:
		-- 4323 Shadow Hood (bd=2, mark isBound=true -> bound) vs 7050 Silk Headband (bd=2, mark isBound=false -> BoE upgrade!)
		-- plus 7058 Silk Mantle / or chest 4324 (Azure Silk Vest) bound!
		local fx = loadFx({ cls = "priest", spec = "shadow", mode = "questing", level = 38, worn = {} })
		local ns = fx.ns
		ns.BestEquip.STEP_DELAY = 0
		local bagItems = {
			-- 7050 Silk Headband (8 Sta, 9 SP) beats 4323 Shadow Hood; mark 7050 unbound BoE!
			{ id = 7050, link = makeLink(7050), isBound = false, bindType = 2, loc = "INVTYPE_HEAD" },
			-- 4324 Azure Silk Vest (bound)
			{ id = 4324, link = makeLink(4324), isBound = true, bindType = 2, loc = "INVTYPE_CHEST" },
		}
		withBags(bagItems, function(equipped)
			local ctx = ns.Context.Get()
			local plan = ns.BestEquip.Plan(ctx)
			T.eq(#plan.all, 2, "two upgrades found")
			T.eq(#plan.bound, 1, "one bound upgrade")
			T.eq(#plan.boe, 1, "one unbound BoE upgrade")
			T.eq(plan.bound[1].inst.id, 4324)
			T.eq(plan.boe[1].inst.id, 7050)

			-- Apply: bound equips immediately; BoE does NOT auto-equip and opens confirmation dialog
			T.ok(ns.BestEquip.Apply(plan))
			T.eq(#equipped, 1, "only bound item equipped automatically")
			T.eq(equipped[1].link, makeLink(4324))
			T.eq(equipped[1].slot, 5)
			local dlg = ns.BestEquip.BoeDialog()
			T.ok(dlg and dlg:IsShown(), "BoE confirmation dialog shown")
			T.eq(#dlg.swaps, 1)

			-- Confirm equipping the BoE item from the dialog
			dlg.rows[1].btnEquip:Click()
			T.eq(#equipped, 2, "BoE equipped after player confirms")
			T.eq(equipped[2].link, makeLink(7050))
			T.eq(equipped[2].slot, 1)
			T.ok(not dlg:IsShown(), "dialog closes once handled")
		end)
		fx.done()
	end,

	boe_skip_does_not_equip = function()
		local fx = loadFx({ cls = "priest", spec = "shadow", mode = "questing", level = 38, worn = {} })
		local ns = fx.ns
		ns.BestEquip.STEP_DELAY = 0
		local bagItems = {
			{ id = 7050, link = makeLink(7050), isBound = false, bindType = 2, loc = "INVTYPE_HEAD" },
		}
		withBags(bagItems, function(equipped)
			ns.BestEquip.Equip("main")
			T.eq(#equipped, 0, "BoE not equipped automatically")
			local dlg = ns.BestEquip.BoeDialog()
			T.ok(dlg and dlg:IsShown(), "BoE dialog shown")
			dlg.btnSkipAll:Click()
			T.eq(#equipped, 0, "still not equipped after Skip BoE")
			T.ok(not dlg:IsShown(), "dialog closed")
		end)
		fx.done()
	end,

	combat_blocks_equip = function()
		local fx = loadFx({ cls = "priest", spec = "shadow", mode = "questing", level = 38, worn = {} })
		local ns = fx.ns
		ns.BestEquip.STEP_DELAY = 0
		local bagItems = {
			{ id = 7050, link = makeLink(7050), isBound = true, bindType = 2, loc = "INVTYPE_HEAD" },
		}
		withBags(bagItems, function(equipped)
			_G.InCombatLockdown = function() return true end
			T.eq(ns.BestEquip.Equip("main"), false, "blocked in combat")
			T.eq(#equipped, 0, "no item equipped in combat")
		end)
		fx.done()
	end,

	paired_rings_do_not_shuffle = function()
		-- Already wearing two rings (weak in 11, strong in 12): Plan must return 0 swaps!
		local fx = loadFx({ cls = "priest", spec = "shadow", mode = "questing", level = 38, worn = {} })
		local ns = fx.ns
		local r1 = ns.Score.Instance(ns.Items.Get(1156))
		local r2 = ns.Score.Instance(ns.Items.Get(2933))
		local ctx = ns.Context.Get()
		ctx.equipped[11] = { inst = r1, score = ns.Score.Score(r1, ctx.w, ctx.cls, "gear") }
		ctx.equipped[12] = { inst = r2, score = ns.Score.Score(r2, ctx.w, ctx.cls, "gear") }
		withBags({}, function()
			local plan = ns.BestEquip.Plan(ctx)
			T.eq(#plan.all, 0, "already wearing both rings: no pointless Ring 1 <-> Ring 2 shuffle")
		end)
		fx.done()
	end,

	offspec_and_mode_switch_equip = function()
		-- Main: Shadow (Questing), Off-spec: Holy.
		-- Wearing Silk Headband (7050, 8 Sta 9 SP: best for Shadow Questing), bags hold bound Shadow Hood (4323, 11 Int 7 Shadow: best for Dungeon Heal).
		local fx = loadFx({ cls = "priest", spec = "shadow", mode = "questing", level = 38,
			worn = {}, other = "holy" })
		local ns = fx.ns
		local silk = ns.Score.Instance(ns.Items.Get(7050))
		local hood = ns.Score.Instance(ns.Items.Get(4323))
		local ctx = ns.Context.Get()
		ctx.equipped[1] = { inst = silk, score = ns.Score.Score(silk, ctx.w, ctx.cls, "gear") }
		ns.BestEquip.STEP_DELAY = 0
		local bagItems = {
			{ id = 4323, link = makeLink(4323), isBound = true, bindType = 2, loc = "INVTYPE_HEAD" },
		}
		withBags(bagItems, function(equipped)
			-- Questing already wears Silk Headband (11.32 > 8.56) -> 0 swaps
			local qPlan = ns.BestEquip.Plan(ns.BestEquip.ContextFor("main"))
			T.eq(#qPlan.all, 0, "Questing already wears best head")

			-- Dungeon Healing prefers Shadow Hood (23.1 > 11.0) -> equips it!
			T.ok(ns.BestEquip.Equip({ mode = "dungeon_heal", switchMode = true }))
			T.eq(#equipped, 1)
			T.eq(equipped[1].link, makeLink(4323))
			T.eq(equipped[1].slot, 1)
		end)

		-- Now wearing Shadow Hood while bags hold Silk Headband: Off-spec (Holy) prefers Silk Headband (+9 generic SP)
		ctx.equipped[1] = { inst = hood, score = ns.Score.Score(hood, ctx.w, ctx.cls, "gear") }
		withBags({ { id = 7050, link = makeLink(7050), isBound = true, bindType = 2, loc = "INVTYPE_HEAD" } }, function(equipped)
			T.ok(ns.BestEquip.Equip("off"))
			T.eq(#equipped, 1)
			T.eq(equipped[1].link, makeLink(7050))
			T.eq(equipped[1].slot, 1)
		end)
		fx.done()
	end,

	window_button_and_minimap_menu = function()
		local fx = loadFx({ cls = "priest", spec = "shadow", mode = "questing", level = 38,
			worn = {}, other = "holy", minimap = true })
		local ns = fx.ns
		ns.BestEquip.STEP_DELAY = 0
		local bagItems = {
			{ id = 7050, link = makeLink(7050), isBound = true, bindType = 2, loc = "INVTYPE_HEAD" },
		}
		withBags(bagItems, function(equipped)
			local f = fx.open()
			T.ok(f and f.equipBest, "Window has Equip Best button")
			T.eq(f.equipBest.label.text, "Equip Best (1)", "button shows upgrade count")
			-- Left-click equips for current view
			f.equipBest.scripts.OnClick(f.equipBest, "LeftButton")
			T.eq(#equipped, 1, "left-click equips best item")
			T.eq(equipped[1].link, makeLink(7050))
			-- Inspect Minimap right-click menu
			local popup = ns.Minimap.OpenModeMenu(ns.Minimap.button)
			T.ok(popup, "minimap menu opened")
			local texts = {}
			for _, row in ipairs(popup.rows or {}) do
				local txt = (row.label and row.label.text) or (row.text and row.text.text) or ""
				if txt ~= "" then texts[#texts + 1] = txt end
			end
			local joined = table.concat(texts, "\n")
			T.ok(joined:find("Equip Best from Bags", 1, true), "minimap menu has Equip Best header: " .. joined)
			T.ok(joined:find("Main: Open World Questing (1)", 1, true), "minimap menu has Main mode with swap count: " .. joined)
			T.ok(joined:find("Off-spec: Holy (1)", 1, true), "minimap menu has Off-spec with swap count: " .. joined)
			ns.Style.ClosePopup()
		end)
		fx.done()
	end,

	minimap_drawer_hiding_keeps_menu_open_and_equips = function()
		-- Simulates EllesmereUI / HidingBar minimap button drawer hiding the button right after Right-Click.
		local fx = loadFx({ cls = "priest", spec = "shadow", mode = "questing", level = 38,
			worn = {}, minimap = true })
		local ns = fx.ns
		ns.BestEquip.STEP_DELAY = 0
		local bagItems = {
			{ id = 7050, link = makeLink(7050), isBound = true, bindType = 2, loc = "INVTYPE_HEAD" },
		}
		withBags(bagItems, function(equipped)
			local btn = ns.Minimap.button
			local popup = ns.Minimap.OpenModeMenu(btn)
			T.ok(popup and popup:IsShown(), "popup opened")
			T.eq(popup.strata, "FULLSCREEN_DIALOG", "detached popup renders above minimap drawers")
			-- Drawer auto-hides the minimap button before the user clicks the menu row
			btn:Hide()
			if popup.scripts and popup.scripts.OnUpdate then popup.scripts.OnUpdate(popup, 0.05) end
			T.ok(popup:IsShown(), "popup stays open after minimap drawer hides owner")
			-- Click the Main equip row
			local clicked = false
			for _, row in ipairs(popup.rows or {}) do
				local txt = (row.label and row.label.text) or ""
				if txt:find("Main: Open World Questing (1)", 1, true) then
					row.scripts.OnClick(row)
					clicked = true
					break
				end
			end
			T.ok(clicked, "clicked Main equip row")
			T.eq(#equipped, 1, "equipped item even after drawer hid the minimap button")
			T.eq(equipped[1].link, makeLink(7050))
		end)
		fx.done()
	end,

	addon_compartment_right_click_and_slash_equip = function()
		local fx = loadFx({ cls = "priest", spec = "shadow", mode = "questing", level = 38,
			worn = {}, other = "holy", minimap = true })
		local ns = fx.ns
		ns.BestEquip.STEP_DELAY = 0
		local bagItems = {
			{ id = 7050, link = makeLink(7050), isBound = true, bindType = 2, loc = "INVTYPE_HEAD" },
		}
		withBags(bagItems, function(equipped)
			-- Right-click in Addon Compartment opens the detached Weight Type & Equip Best menu
			_G.PoleSimGear_OnAddonCompartmentClick("PoleSimGear", "RightButton")
			local popup = ns.Style.PopupFrame()
			T.ok(popup and popup:IsShown(), "AddonCompartment RightButton opens menu")
			ns.Style.ClosePopup()
			-- /psg equip works cleanly as a macro/slash fallback
			_G.SlashCmdList.POLESIMGEAR("equip")
			T.eq(#equipped, 1, "/psg equip equips best item")
			T.eq(equipped[1].link, makeLink(7050))
		end)
		fx.done()
	end,
}
