-- Spec switching on the AH scan screen (AH.lua, AHPanel.lua, Context.lua):
-- AH-only dropdown of all supported specs for the class (active first, dual-spec other spec second,
-- rest in class order). Non-active specs compare against the best items owned (worn or bags), rescore
-- the existing scan without re-searching the AH, leave Settings > Spec and the main window untouched,
-- and reset to the active spec when the AH closes.
local T = require("t")
local F = require("winfix")
local A = require("ahstub")

local function fire(ns, e, ...) ns._frame.scripts.OnEvent(ns._frame, e, ...) end
local function answerAll(ns, log)
	for _ = 1, 50 do
		local p = log.pending
		if not p then break end
		log.pending = nil
		fire(ns, p == "updated" and "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or "AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
	end
end

local function setupAH(results, opts)
	local fx = F.load(opts)
	local U = fx.U
	local api, log = A.stub(results or {}, 50)
	_G.C_AuctionHouse = api
	_G.AuctionHouseFrameDisplayMode = { Buy = { "BrowseResultsFrame" }, ItemBuy = { "ItemBuyFrame" } }
	_G.AuctionHouseSearchContext = { BuyItems = 9 }
	local ahf = U.new("Frame", _G.UIParent, "AuctionHouseFrame")
	ahf:SetSize(800, 540)
	ahf.BrowseResultsFrame, ahf.ItemBuyFrame = false, false
	ahf.mode = AuctionHouseFrameDisplayMode.Buy
	function ahf:GetDisplayMode() return self.mode end
	function ahf:SelectBrowseResult(r) self.selected = r self.mode = AuctionHouseFrameDisplayMode.ItemBuy end
	function ahf:RefreshSearchResults(ctx, key) self.refreshed = key end
	fx.api, fx.log, fx.ahf = api, log, ahf
	function fx.loadAH() fire(fx.ns, "ADDON_LOADED", "Blizzard_AuctionHouseUI") end
	function fx.scan()
		U.button(fx.ns.AHPanel.frame, "Scan for upgrades"):Click()
		answerAll(fx.ns, log)
		fx.settle()
	end
	function fx.cleanup()
		_G.C_AuctionHouse, _G.AuctionHouseFrame, _G.AuctionHouseFrameDisplayMode, _G.AuctionHouseSearchContext = nil, nil, nil, nil
		fx.done()
	end
	return fx
end

-- Real Context setup for a dual-spec priest (Shadow active in group 1, Holy other in group 2).
local function dualTalents(active)
	local GROUPS = { { 11, "Discipline", 1 }, { 22, "Holy", 2 }, { 33, "Shadow", 3 } }
	local ranks = { [7] = { 0, 0, 25 }, [8] = { 0, 25, 0 } }
	_G.GetNumSpecGroups = function() return 2 end
	_G.C_SpecializationInfo = {
		GetActiveSpecGroup = function() return active end,
		GetCombatConfigIDForSpecGroup = function(g) return ({ 7, 8 })[g] end,
	}
	_G.C_ClassTalents = { GetActiveConfigID = function() return active == 2 and 8 or 7 end }
	_G.C_Traits = {
		GetConfigInfo = function(cfg) return (cfg == 7 or cfg == 8) and { treeIDs = { 70 } } or nil end,
		GetTreeNodes = function() return { 1, 2, 3 } end,
		GetNodeInfo = function(cfg, id)
			return { ID = id, posX = id * 2000, ranksPurchased = (ranks[cfg] or {})[id] or 0, groupIDs = { GROUPS[id][1] }, isVisible = true }
		end,
		GetGroupDisplayInfoByTreeID = function()
			local out = {}
			for _, g in ipairs(GROUPS) do out[#out + 1] = { groupID = g[1], displayName = g[2], orderIndex = g[3] } end
			return out
		end,
	}
end

return {
	-- Dropdown lists all supported specs for the class: active first, dual-spec other second, rest in class order.
	spec_dropdown_entries = function()
		local fx = setupAH({}, { level = 45, other = "holy" })
		fx.loadAH()
		local P, U = fx.ns.AHPanel, fx.U
		local items = U.menu(P.frame.spec)
		local texts = {}
		for i, it in ipairs(items) do texts[i] = it.text end
		T.eq(table.concat(texts, "|"), "Shadow (active)|Holy (other spec)|Discipline|Shadow (Dungeon DPS)|Shadow (Dungeon Heal)")
		T.eq(items[1].isSelected(), true)
		T.eq(P.frame.spec.label.text, "Shadow (active)")
		T.eq(#U.overflows(P.frame), 0, table.concat(U.overflows(P.frame), "; "))
		fx.cleanup()
		-- single spec: active first, then remaining specs in class order, then active spec's dungeon modes
		local fx2 = setupAH({}, { level = 20 })
		fx2.loadAH()
		texts = {}
		for i, it in ipairs(fx2.U.menu(fx2.ns.AHPanel.frame.spec)) do texts[i] = it.text end
		T.eq(table.concat(texts, "|"), "Shadow (active)|Discipline|Holy|Shadow (Dungeon DPS)|Shadow (Dungeon Heal)")
		fx2.cleanup()
		-- druid (4 specs including Feral (tank)): active, other spec, then the rest
		local fx3 = setupAH({}, { cls = "druid", spec = "balance", level = 45, other = "bear" })
		fx3.loadAH()
		texts = {}
		for i, it in ipairs(fx3.U.menu(fx3.ns.AHPanel.frame.spec)) do texts[i] = it.text end
		T.eq(table.concat(texts, "|"), "Balance (active)|Feral (tank) (other spec)|Feral (cat)|Restoration|Balance (Dungeon DPS)|Balance (Dungeon Heal)")
		T.eq(#fx3.U.overflows(fx3.ns.AHPanel.frame), 0, table.concat(fx3.U.overflows(fx3.ns.AHPanel.frame), "; "))
		fx3.cleanup()
	end,

	-- Switching spec on the AH panel rescores cached results without sending new AH queries,
	-- leaves Settings > Spec and the main window untouched, and resets when the AH closes.
	switch_rescores_ah_only_and_resets_on_close = function()
		local fx = setupAH({ A.result(2292, 20000), A.result(789, 30000, 12718) }, { level = 45, other = "holy", char = { spec = "auto" } })
		fx.loadAH()
		local ns, P, U = fx.ns, fx.ns.AHPanel, fx.U
		fx.scan()
		local queriesAfterScan = #fx.log.sent
		local shadowRows = U.rows(P.list)
		local shadowGain
		for _, r in ipairs(shadowRows) do if r.d.c.id == 2292 then shadowGain = r.d.gain end end
		T.ok(shadowGain and shadowGain > 0, "Shadow upgrade listed")
		-- switch to Holy (other spec)
		local items = U.menu(P.frame.spec)
		items[2].select()
		fx.settle()
		T.eq(#fx.log.sent, queriesAfterScan, "no new AH queries sent")
		T.eq(P.frame.spec.label.text, "Holy (other spec)")
		T.eq(ns.AH.SpecOverride(), "holy")
		T.eq(ns.AH.ScoredSpec(), "holy")
		-- Settings, Context.Get, and main window view are untouched
		T.eq(ns.char.spec, "auto", "Settings > Spec untouched")
		T.eq(ns.Context.Get().spec, "shadow", "active spec untouched")
		T.eq(ns.Context.Viewing(), false, "main window view untouched")
		-- gains are rescored with Holy's weights
		local holyRows = U.rows(P.list)
		local holyRow
		for _, r in ipairs(holyRows) do if r.d.c.id == 2292 then holyRow = r end end
		T.ok(holyRow, "Necrology Robes listed for Holy")
		local wantHoly = ns.Score.Score(holyRow.d.c.inst, ns.Bands.For("priest", "holy", 45).w, "priest", "gear")
		T.near(holyRow.d.gain, wantHoly, 1e-6, "scored with Holy weights")
		-- row tooltip explains the owned-gear comparison
		holyRow.scripts.OnEnter(holyRow)
		local tip = table.concat(U.tip.lines, "\n")
		T.ok(tip:find("Gain over your best owned", 1, true), tip)
		T.ok(tip:find("Scored for Holy: compared with the best items you own for it, bags included", 1, true), tip)
		-- dropdown tooltip explains the AH-only other-spec view
		T.ok(P.frame.spec.tip:find("Holy (your other spec)", 1, true), P.frame.spec.tip)
		T.ok(P.frame.spec.tip:find("resets when the auction house closes", 1, true), P.frame.spec.tip)
		T.eq(#U.overflows(P.frame), 0, table.concat(U.overflows(P.frame), "; "))
		-- closing the AH resets back to active spec
		fire(ns, "AUCTION_HOUSE_CLOSED")
		T.eq(ns.AH.SpecOverride(), nil, "override cleared on AH close")
		T.eq(P.frame.spec.label.text, "Shadow (active)", "dropdown back to active spec")
		fx.cleanup()
	end,

	-- Weapon-style gate updates immediately on spec switch from the same scan (Paladin Ret 2H -> Prot 1H+shield).
	weapon_style_updates_without_rescan = function()
		-- 287015 = Supreme Smasher (2H mace), 789 = Stout Battlehammer (1H mace)
		local fx = setupAH({ A.result(287015, 10000), A.result(789, 10000) },
			{ cls = "paladin", spec = "retribution", level = 45, other = "protection" })
		fx.loadAH()
		local ns, P, U = fx.ns, fx.ns.AHPanel, fx.U
		fx.scan()
		local sent = #fx.log.sent
		local function ids()
			local by = {}
			for _, r in ipairs(ns.AH.Rows()) do by[r.c.id] = true end
			return by
		end
		local ret = ids()
		T.ok(ret[287015] and not ret[789], "Retribution: 2H only")
		-- switch AH panel to Protection (other spec)
		local items = U.menu(P.frame.spec)
		T.eq(items[2].text, "Protection (other spec)")
		items[2].select()
		fx.settle()
		T.eq(#fx.log.sent, sent, "no new AH queries")
		local prot = ids()
		T.ok(prot[789] and not prot[287015], "Protection: 1H only")
		-- switch back to Retribution (active) clears the override
		U.menu(P.frame.spec)[1].select()
		fx.settle()
		T.eq(ns.AH.SpecOverride(), nil, "active choice clears override")
		local back = ids()
		T.ok(back[287015] and not back[789], "back to Retribution")
		fx.cleanup()
	end,

	-- Switching spec BEFORE scanning scores the scan for the chosen spec; also works on a restored scan.
	switch_before_scan_and_on_restored_scan = function()
		local fx = setupAH({ A.result(287015, 10000), A.result(789, 10000) },
			{ cls = "paladin", spec = "retribution", level = 45, other = "protection" })
		fx.loadAH()
		local ns, P, U = fx.ns, fx.ns.AHPanel, fx.U
		-- pick Protection before scanning
		U.menu(P.frame.spec)[2].select()
		T.eq(P.frame.spec.label.text, "Protection (other spec)")
		fx.scan()
		local by = {}
		for _, r in ipairs(ns.AH.Rows()) do by[r.c.id] = true end
		T.ok(by[789] and not by[287015], "scanned and scored directly for Protection")
		-- close AH (saves scan, resets spec to Retribution), reopen -> restored for Retribution
		fire(ns, "AUCTION_HOUSE_CLOSED")
		T.eq(ns.AH.SpecOverride(), nil)
		fire(ns, "AUCTION_HOUSE_SHOW")
		fx.settle()
		T.eq(P.frame.spec.label.text, "Retribution (active)")
		by = {}
		for _, r in ipairs(ns.AH.Rows()) do by[r.c.id] = true end
		T.ok(by[287015] and not by[789], "restored scan scored for active Retribution")
		-- switch restored scan to Protection without re-scanning
		local sent = #fx.log.sent
		U.menu(P.frame.spec)[2].select()
		fx.settle()
		T.eq(#fx.log.sent, sent)
		by = {}
		for _, r in ipairs(ns.AH.Rows()) do by[r.c.id] = true end
		T.ok(by[789] and not by[287015], "restored scan rescored for Protection")
		fx.cleanup()
	end,

	-- Real Context: non-active specs (both dual-spec other spec and a 3rd class spec) compare against
	-- the best items owned in bags + worn, and a bag change moves the owned base and rescores the AH.
	real_context_owned_base_and_bag_updates = function()
		local ns = T.addon(F.files())
		local W = require("wow")
		W.level = 45
		W.class = F.CLASS.priest
		_G.UnitRace = function() return "Undead", "Scourge", 5 end
		_G.UnitFactionGroup = function() return "Horde" end
		_G.GetInventoryItemLink = function() return nil end
		_G.PoleSimGearDB, _G.PoleSimGearCharDB = {}, { spec = "auto" }
		ns._frame.scripts.OnEvent(ns._frame, "ADDON_LOADED", "PoleSimGear")
		ns.Print = function() end
		dualTalents(1) -- Shadow active, Holy other
		-- bags hold Necrology Robes (id 2292): already owned for Holy & Discipline, not worn for Shadow
		local robe = ns.Score.Instance(ns.Items.Get(2292))
		robe.link = "item:2292"
		local bags = { robe }
		ns.Context.ReadOwned = function() local out = {} for i, v in ipairs(bags) do out[i] = v end return out end
		local api, log = A.stub({ A.result(2292, 10000), A.result(2800, 10000) }, 50) -- Necrology Robes (2292) & Black Velvet Robes (2800)
		_G.C_AuctionHouse = api
		assert(ns.AH.Scan())
		answerAll(ns, log)
		while #W.timers > 0 do W.flush() end
		local by = {}
		for _, r in ipairs(ns.AH.Rows()) do by[r.c.id] = r end
		T.ok(by[2292], "active Shadow wears nothing: Necrology Robes is an upgrade")
		-- switch AH to Holy (dual-spec other): Necrology Robes is in bags, so not an upgrade over itself
		ns.AH.SetSpec("holy")
		while #W.timers > 0 do W.flush() end
		by = {}
		for _, r in ipairs(ns.AH.Rows()) do by[r.c.id] = r end
		T.eq(by[2292], nil, "Holy owns Necrology Robes in bags: not an upgrade")
		-- switch AH to Discipline (3rd spec, neither active nor dual-spec other): also uses owned base
		ns.AH.SetSpec("discipline")
		while #W.timers > 0 do W.flush() end
		by = {}
		for _, r in ipairs(ns.AH.Rows()) do by[r.c.id] = r end
		T.eq(by[2292], nil, "Discipline owns Necrology Robes in bags: not an upgrade")
		-- loot a much stronger chest into bags -> BAG_UPDATE_DELAYED moves Discipline's owned base -> AH rescores
		local mega = { id = 999111, name = "Mega Chest", inv = 5, c = 4, sc = 1, cm = 0, rl = 40,
			stats = { int = 100, sp = 100, spi = 100, sta = 100 }, armor = 100, dps = 0, link = "item:999111" }
		bags[2] = mega
		fire(ns, "BAG_UPDATE_DELAYED")
		while #W.timers > 0 do W.flush() end
		T.eq(#ns.AH.Rows(), 0, "bag upgrade moved Discipline's owned base and rescored AH")
		-- closing AH resets override and clears ForSpec cache
		fire(ns, "AUCTION_HOUSE_CLOSED")
		T.eq(ns.AH.SpecOverride(), nil)
		_G.C_AuctionHouse = nil
	end,

	-- Switching AH spec hides the weapon-set Next button, uses the chosen spec's plan picks, and
	-- prevents Window.AHLine from showing another spec's AH gain on the active spec's equipped strip.
	next_button_plan_and_window_ahline = function()
		local fx = setupAH({ A.result(789, 4000), A.result(4838, 1000), A.result(2292, 20000) },
			{ level = 21, other = "holy", char = { plan = { holy = { chest = "2292:0" } } } })
		local ns, U = fx.ns, fx.U
		local staff = ns.Score.Instance(ns.Items.Get(1405))
		fx.worn[16] = { inst = staff, score = ns.Score.Score(staff, ns.Context.Get().w, "priest", ns.Equip.ROLE_OF_SLOT[16]) }
		fx.loadAH()
		local P = ns.AHPanel
		fx.scan()
		local by = {}
		for _, r in ipairs(U.rows(P.list)) do by[r.d.c.id] = r end
		T.ok(not by[2292].item.sub.text:find("plan", 1, true), "not a Shadow pick")
		by[789]:Click("LeftButton")
		T.eq(P.frame.next:IsShown(), true, "Next shown for weapon-set row")
		-- switch AH to Holy
		U.menu(P.frame.spec)[2].select()
		fx.settle()
		T.eq(P.frame.next:IsShown(), false, "Next hidden on spec switch")
		by = {}
		for _, r in ipairs(U.rows(P.list)) do by[r.d.c.id] = r end
		T.ok(by[2292].item.sub.text:find("plan", 1, true), "Holy's own plan pick marked")
		-- Window.AHLine stays quiet when Window views Shadow while AH is scored for Holy
		fx.open()
		T.eq(ns.Window.AHLine(5), nil, "no cross-spec AH line on Shadow's strip")
		-- when Window switches to Holy (matching AH), AHLine can report Holy's AH upgrade
		ns.Context.SetViewOther(true)
		fx.settle()
		T.eq(ns.AH.ScoredSpec(), ns.Context.View().spec)
		fx.cleanup()
	end,

	-- Look-ahead items (> player level) use the selected AH spec's band at r.at, not the active spec's.
	look_ahead_uses_selected_spec_band = function()
		local fx = setupAH({ A.result(2292, 10000) }, { level = 18, other = "holy" }) -- Necrology Robes rl 20
		fx.ns.Options.View().ahead = 2
		fx.loadAH()
		local ns, P, U = fx.ns, fx.ns.AHPanel, fx.U
		fx.scan()
		U.menu(P.frame.spec)[2].select()
		fx.settle()
		local r = ns.AH.Rows()[1]
		T.ok(r and r.at == 20, "look-ahead row at 20")
		local holy20 = ns.Bands.For("priest", "holy", 20).w
		T.near(r.c.score, ns.Score.Score(r.c.inst, holy20, "priest", "gear"), 1e-6, "scored with Holy's level-20 band")
		fx.cleanup()
	end,

	-- Switching spec mid-scan does not interrupt browse queries and scores the finished scan for the chosen spec.
	switch_mid_scan_scores_for_chosen_spec = function()
		local fx = setupAH({ A.result(287015, 10000), A.result(789, 10000) },
			{ cls = "paladin", spec = "retribution", level = 45, other = "protection" })
		fx.loadAH()
		local ns, P, U = fx.ns, fx.ns.AHPanel, fx.U
		fx.api.ready = false
		U.button(P.frame, "Scan for upgrades"):Click()
		T.eq(ns.AH.Scanning(), true)
		U.menu(P.frame.spec)[2].select()
		T.eq(P.frame.spec.label.text, "Protection (other spec)")
		T.eq(ns.AH.Scanning(), true, "scan still running")
		fx.api.ready = true
		fire(ns, "AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
		answerAll(ns, fx.log)
		fx.settle()
		local by = {}
		for _, r in ipairs(ns.AH.Rows()) do by[r.c.id] = true end
		T.ok(by[789] and not by[287015], "finished scan scored for Protection")
		fx.cleanup()
	end,

	-- Real Context: when active spec is in a non-questing mode (e.g. Shadow Dungeon Heal), selecting
	-- plain "Shadow" (Open World Questing) or "Shadow (Dungeon DPS)" in the AH dropdown switches cleanly.
	switch_between_active_dungeon_mode_and_questing = function()
		local ns = T.addon(F.files())
		local W = require("wow")
		local U = require("ui")
		U.install()
		W.level = 25
		W.class = F.CLASS.priest
		_G.UnitRace = function() return "Undead", "Scourge", 5 end
		_G.UnitFactionGroup = function() return "Horde" end
		_G.GetInventoryItemLink = function() return nil end
		_G.PoleSimGearDB, _G.PoleSimGearCharDB = {}, { spec = "shadow", mode = "dungeon_heal" }
		ns._frame.scripts.OnEvent(ns._frame, "ADDON_LOADED", "PoleSimGear")
		ns.Print = function() end
		ns.Context.ReadOwned = function() return {} end
		local api, log = A.stub({ A.result(2292, 10000) }, 50)
		_G.C_AuctionHouse = api
		local ahf = U.new("Frame", _G.UIParent, "AuctionHouseFrame")
		ahf:SetSize(800, 540)
		ahf.BrowseResultsFrame, ahf.ItemBuyFrame = false, false
		fire(ns, "ADDON_LOADED", "Blizzard_AuctionHouseUI")
		local P = ns.AHPanel
		U.button(P.frame, "Scan for upgrades"):Click()
		answerAll(ns, log)
		while #W.timers > 0 do W.flush() end
		T.eq(ns.AH.Context().mode, "dungeon_heal")
		-- Select plain "Shadow" (Open World Questing)
		local items = U.menu(P.frame.spec)
		local pickQ, pickDps, pickAct
		for _, it in ipairs(items) do
			if it.text == "Shadow" then pickQ = it end
			if it.text == "Shadow (Dungeon DPS)" then pickDps = it end
			if it.text == "Shadow (Dungeon Heal) (active)" then pickAct = it end
		end
		T.ok(pickQ and pickDps and pickAct, "all Shadow modes listed")
		pickQ.select()
		while #W.timers > 0 do W.flush() end
		T.eq(ns.AH.Context().spec, "shadow")
		T.eq(ns.AH.Context().mode, "questing", "switched from active Dungeon Heal to Questing")
		T.eq(P.frame.spec.label.text, "Shadow")
		-- Select "Shadow (Dungeon DPS)"
		pickDps.select()
		while #W.timers > 0 do W.flush() end
		T.eq(ns.AH.Context().mode, "dungeon_dps", "switched to Dungeon DPS")
		T.eq(P.frame.spec.label.text, "Shadow (Dungeon DPS)")
		-- Back to active "Shadow (Dungeon Heal)"
		pickAct.select()
		while #W.timers > 0 do W.flush() end
		T.eq(ns.AH.Context().mode, "dungeon_heal", "back to active Dungeon Heal")
		T.eq(ns.AH.SpecOverride(), nil)
		_G.C_AuctionHouse, _G.AuctionHouseFrame = nil, nil
	end,
}
