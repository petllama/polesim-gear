-- Level 60 (Endgame) Look Ahead preview: WindowAheadList vs AheadList, Context.View() previewing
-- level 60 and enabling raid modes (raid_dps/raid_tank/raid_heal) in Window/TabWeights/TabConsumables,
-- while Context.Get() / Tooltip / Arrows / Rewards / AH stay at the character's real level and mode.
local T = require("t")
local F = require("winfix")
local U = require("ui")
local A = require("ahstub")

-- Load the full addon keeping the REAL Context.lua (winfix.load replaces ns.Context).
local function loadReal(opts)
	opts = opts or {}
	local W = require("wow")
	local cls = opts.cls or "priest"
	local lvl = opts.level or 20
	_G.Polestar = {
		Codex = F.codex(),
		Compat = { IsQuestCompleted = function() return false end },
	}
	local ns = T.addon(F.files())
	W.level = lvl
	W.class = F.CLASS[cls]
	U.install()
	_G.Minimap = nil
	_G.GetInventoryItemLink = function() return nil end
	_G.PoleSimGearDB = opts.db or {}
	_G.PoleSimGearCharDB = opts.char or {}
	ns._frame.scripts.OnEvent(ns._frame, "ADDON_LOADED", "PoleSimGear")
	ns.Print = function() end
	local function settle()
		local n = 0
		while #W.timers > 0 and n < 100000 do
			W.flush()
			n = n + 1
		end
	end
	local function open()
		SlashCmdList.POLESIMGEAR("")
		settle()
		return _G.PoleSimGearFrame
	end
	local function done()
		_G.Polestar, _G.PoleSimGearFrame = nil, nil
		_G.C_AuctionHouse, _G.AuctionHouseFrame = nil, nil
		_G.QuestInfoRewardsFrame, _G.QuestFrameRewardPanel, _G.QuestInfoFrame = nil, nil, nil
		_G.GetNumQuestChoices, _G.GetQuestItemLink = nil, nil
		W.level = 20
		W.class = F.CLASS.priest
	end
	return { ns = ns, W = W, U = U, settle = settle, open = open, done = done }
end

local function hasValue(list, val)
	for _, entry in ipairs(list or {}) do
		if entry.value == val then return true end
	end
	return false
end

return {
	ahead_lists_below_60_and_at_60 = function()
		local fx = loadReal({ cls = "priest", level = 20 })
		local ns = fx.ns
		local std = ns.Window.AheadList()
		local win = ns.Window.WindowAheadList()
		T.eq(#std, 6, "AheadList has 6 numeric entries")
		T.eq(hasValue(std, ns.Options.AHEAD_ENDGAME), false, "AheadList omits endgame")
		T.eq(#win, 7, "WindowAheadList has 7 entries below 60")
		T.eq(win[7].value, "endgame")
		T.eq(win[7].text, "Level 60 (Endgame)")
		fx.done()

		local fx60 = loadReal({ cls = "priest", level = 60, char = { view = { ahead = "endgame" } } })
		local ns60 = fx60.ns
		local std60 = ns60.Window.AheadList()
		local win60 = ns60.Window.WindowAheadList()
		T.eq(#std60, 6)
		T.eq(#win60, 6, "WindowAheadList omits endgame at 60")
		T.eq(hasValue(win60, "endgame"), false)
		T.eq(ns60.Options.View().ahead, 0, "saved endgame resets to 0 at level 60")
		ns60.Window.SetAhead("endgame")
		T.eq(ns60.Options.View().ahead, 0, "SetAhead('endgame') clamped to 0 at level 60")
		fx60.done()
	end,

	preview_enables_raid_modes_in_window_weights_and_consumables = function()
		-- Shadow Priest at level 20: raid_dps and raid_heal become available in Level 60 preview.
		local fx = loadReal({ cls = "priest", level = 20, char = { spec = "shadow" } })
		local ns = fx.ns
		local f = fx.open()
		T.eq(ns.Context.IsEndgamePreview(), false)
		T.eq(ns.Context.View().level, 20)
		T.eq(ns.Context.View().preview, nil)
		T.eq(hasValue(ns.TabWeights.ModeList(), "raid_dps"), false, "no raid_dps before preview")

		ns.Window.SetAhead("endgame")
		fx.settle()
		T.eq(ns.Context.IsEndgamePreview(), true)
		local v = ns.Context.View()
		T.eq(v.preview, true)
		T.eq(v.level, 60)
		T.eq(v.realLevel, 20)
		T.eq(v.band.upTo, 60)
		T.ok(f.header.who:GetText():find("L20->60", 1, true), f.header.who:GetText())
		T.eq(ns.Window.state.model.level, 60, "window model built at preview level 60")

		-- TabWeights exposes raid_dps & raid_heal and switching preview mode updates Context.View() only.
		ns.Window.SetTab("weights")
		local modes = ns.TabWeights.ModeList()
		T.eq(hasValue(modes, "raid_dps"), true, "TabWeights lists raid_dps in preview")
		T.eq(hasValue(modes, "raid_heal"), true, "TabWeights lists raid_heal in preview")
		ns.TabWeights.SetMode("raid_dps")
		T.eq(ns.Context.View().mode, "raid_dps")
		T.eq(ns.Context.Get().mode, "questing", "real Context.Get mode unchanged")
		T.ok(ns.Window.SpecText(ns.Context.View()):find("Raid DPS", 1, true), ns.Window.SpecText(ns.Context.View()))

		-- TabConsumables switches to Level 60 Raid DPS consumables in preview.
		ns.Window.SetTab("consumables")
		local cp = ns.Window.Panel("consumables")
		T.ok(cp.sub:GetText():find("Raid DPS", 1, true), cp.sub:GetText())
		T.eq(cp.sub:GetText():find("<= L20", 1, true), nil, "no L20 cap during L60 preview")

		-- Switching to raid_heal updates preview mode cleanly.
		ns.TabWeights.SetMode("raid_heal")
		T.eq(ns.Context.View().mode, "raid_heal")
		T.ok(ns.Window.SpecText(ns.Context.View()):find("Raid Heal", 1, true), ns.Window.SpecText(ns.Context.View()))

		-- Leaving endgame preview restores level 20 and clears previewMode.
		ns.Window.SetAhead(0)
		fx.settle()
		T.eq(ns.Context.IsEndgamePreview(), false)
		T.eq(ns.Context.PreviewMode(), nil)
		T.eq(ns.Context.View().level, 20)
		T.eq(ns.Context.View().preview, nil)
		fx.done()

		-- Protection Warrior at level 20: raid_tank becomes available in Level 60 preview.
		local fxw = loadReal({ cls = "warrior", level = 20, char = { spec = "protection" } })
		local nsw = fxw.ns
		fxw.open()
		T.eq(hasValue(nsw.TabWeights.ModeList(), "raid_tank"), false, "no raid_tank before preview")
		nsw.Window.SetAhead("endgame")
		fxw.settle()
		local wmodes = nsw.TabWeights.ModeList()
		T.eq(hasValue(wmodes, "raid_tank"), true, "TabWeights lists raid_tank in preview")
		nsw.TabWeights.SetMode("raid_tank")
		T.eq(nsw.Context.View().mode, "raid_tank")
		T.eq(nsw.Context.View().level, 60)
		T.eq(nsw.Context.Get().mode, "questing")
		T.eq(nsw.Context.Get().level, 20)
		nsw.Window.SetTab("consumables")
		T.ok(nsw.Window.Panel("consumables").sub:GetText():find("Raid Tank", 1, true),
			nsw.Window.Panel("consumables").sub:GetText())
		fxw.done()
	end,

	real_level_preserved_for_get_tooltip_arrows_rewards_and_ah = function()
		local fx = loadReal({ cls = "priest", level = 20, char = { spec = "shadow" } })
		local ns = fx.ns
		fx.open()
		ns.Window.SetAhead("endgame")
		fx.settle()
		ns.Context.SetPreviewMode("raid_dps")

		-- Context.View() is previewing L60 raid_dps, while Context.Get() remains L20 questing.
		local viewCtx = ns.Context.View()
		local realCtx = ns.Context.Get()
		T.eq(viewCtx.preview, true); T.eq(viewCtx.level, 60); T.eq(viewCtx.mode, "raid_dps")
		T.eq(realCtx.preview, nil); T.eq(realCtx.level, 20); T.eq(realCtx.mode, "questing")
		T.eq(realCtx.band.upTo, 29)

		-- Tooltip: uses Context.Get() (level 20 questing, not level 60 raid_dps).
		-- An rl 60 item (> 20 + 5) gets no tooltip score at real level 20, while an rl 14 item
		-- scores under real level 20 questing (20-29), never preview Raid DPS (60).
		local epicInst = ns.Score.Instance(ns.Items.Get(279484)) -- Shawl of the Seventh Vision, rl 60
		local pantsInst = ns.Score.Instance(ns.Items.Get(6540), 12720) -- Willow Pants, rl 14
		local origLive = ns.Live.Instance
		ns.Live.Instance = function(link)
			if link == "item:279484" then return epicInst end
			if link == "item:6540" then return pantsInst end
			return origLive(link)
		end
		local tip60 = U.new("Frame")
		tip60.lines = {}
		function tip60:AddLine(t) self.lines[#self.lines + 1] = t end
		function tip60:AddDoubleLine(a, b) self.lines[#self.lines + 1] = a .. " | " .. b end
		ns.Tooltip.Add(tip60, "item:279484")
		T.eq(#tip60.lines, 0, "tooltip ignores rl 60 item at real level 20 during L60 preview")

		local tip14 = U.new("Frame")
		tip14.lines = {}
		function tip14:AddLine(t) self.lines[#self.lines + 1] = t end
		function tip14:AddDoubleLine(a, b) self.lines[#self.lines + 1] = a .. " | " .. b end
		ns.Tooltip.Add(tip14, "item:6540")
		local tipText = table.concat(tip14.lines, "\n")
		T.ok(#tip14.lines > 0, "tooltip scores rl 14 item")
		T.ok(tipText:find("levels 20-29", 1, true), "tooltip uses real 20-29 band: " .. tipText)
		T.eq(tipText:find("Raid DPS", 1, true), nil, "tooltip never uses preview Raid DPS mode")

		-- Arrows: rl 60 item is NOT an upgrade at real level 20, while rl 14 Willow Pants IS.
		local up60 = ns.Arrows.Verdict("item:279484")
		T.eq(up60, false, "Arrows rejects rl 60 item during L60 preview at real level 20")
		local up14, gain14 = ns.Arrows.Verdict("item:6540")
		T.eq(up14, true, "Arrows accepts usable L14 upgrade")
		T.ok(gain14 and gain14 > 0)

		-- Rewards: Rewards.Mark() passes Context.Get() (real level 20, non-preview) to Rewards.Choices.
		local rewardCtx
		local origChoices = ns.Rewards.Choices
		ns.Rewards.Choices = function(ctx)
			rewardCtx = ctx
			return {}
		end
		_G.QuestFrameRewardPanel = { IsShown = function() return true end }
		_G.QuestInfoRewardsFrame = { RewardButtons = {} }
		_G.QuestInfoFrame = { questLog = false, rewardsFrame = _G.QuestInfoRewardsFrame }
		ns.Rewards.Mark()
		ns.Rewards.Choices = origChoices
		T.ok(rewardCtx, "Rewards.Mark called Rewards.Choices")
		T.eq(rewardCtx.level, 20, "Rewards uses real level 20")
		T.eq(rewardCtx.preview, nil, "Rewards never uses preview context")
		T.eq(rewardCtx.mode, "questing")

		-- AH: AH.Context() stays at real level 20 questing, and Window.AHLine suppresses AH line in preview.
		local ahCtx = ns.AH.Context()
		T.eq(ahCtx.level, 20, "AH.Context uses real level 20")
		T.eq(ahCtx.preview, nil, "AH.Context is not preview")
		T.eq(ahCtx.mode, "questing")
		local api = A.stub({}, 50)
		_G.C_AuctionHouse = api
		local ahf = U.new("Frame", _G.UIParent, "AuctionHouseFrame")
		ahf:SetSize(800, 540)
		ahf.BrowseResultsFrame, ahf.ItemBuyFrame = false, false
		ns._frame.scripts.OnEvent(ns._frame, "ADDON_LOADED", "Blizzard_AuctionHouseUI")
		local ahMenu = U.menu(ns.AHPanel.frame.spec)
		local hasRaidInAH = false
		for _, item in ipairs(ahMenu) do
			if item.text:find("Raid", 1, true) then hasRaidInAH = true end
		end
		T.eq(hasRaidInAH, false, "AH spec dropdown stays at real level 20 (no Raid modes)")
		T.eq(ns.Window.AHLine(1), nil, "Window.AHLine disabled during L60 preview")

		ns.Live.Instance = origLive
		fx.done()
	end,

	-- preferQuest ("Prefer upcoming route quests") stays active while leveling in questing mode (< 60),
	-- and is suppressed at level 60, in "Level 60 (Endgame)" preview (L26->60), and in Dungeon/Raid modes,
	-- without mutating Options.Get("preferQuest").
	prefer_quest_suppressed_at_60_in_preview_and_in_non_questing_modes = function()
		-- Find a single slot in the built model whose #1 BiS is non-quest and that has a quest row;
		-- attach a Polestar route to that quest and bump its gain to 75% of BiS so preferQuest would
		-- definitely trigger if not suppressed.
		local function setupNearQuestSlot(ns)
			local m = ns.Window.state.model
			local filters = ns.Options.View().filters
			-- A set can beat the best individual item even with quest preference off.
			local bundled = {}
			for _, e in ipairs(ns.Window.PlanEntries("upgrades") or {}) do
				local pick = e.entry and e.entry.plan
				bundled[e.def.key] = pick and pick.bundlePick
			end
			for _, def in ipairs(ns.Browser.SLOTS) do
				if not bundled[def.key] and def.key ~= "mainhand" and def.key ~= "offhand" and def.key ~= "finger" and def.key ~= "trinket" then
					local rows = ns.Browser.SlotRows(m, def.key, ns.Window.AheadNum(), filters)
					if #rows >= 2 and not rows[1].c.kinds.quest then
						for i = 2, #rows do
							local s = rows[i].c.sources[1]
							if s and s.kind == "quest" then
								local q = rows[i]
								s.route = { guide = "TestGuide", step = 12, ahead = 3, active = true }
								s.level = m.level
								q.gain = rows[1].gain * 0.75
								return def.key, rows[1], q
							end
						end
					end
				end
			end
			return nil
		end

		local function planEntryFor(ns, key)
			for _, e in ipairs(ns.Window.PlanEntries("upgrades") or {}) do
				if e.def.key == key then return e end
			end
		end

		local function slotLabels(ns, key)
			ns.Window.OpenSlot(key)
			local labels = {}
			for _, r in ipairs(U.rows(ns.Window.Panel("slot").list)) do
				if r.d and r.d.c then labels[r.d.c.id] = U.ownText(r.action) end
			end
			return labels
		end

		-- 1) Level 26 questing (not preview): preferQuest active in Gear Plan and Slot Upgrades
		local fx = loadReal({ cls = "priest", level = 26, char = { spec = "shadow" } })
		local ns = fx.ns
		fx.open()
		T.eq(ns.Options.Get("preferQuest"), false, "default preferQuest setting is false")
		T.eq(ns.Window.St().preferQuest, false, "effective preferQuest is false by default")
		ns.Options.Set("preferQuest", true)
		T.eq(ns.Options.Get("preferQuest"), true, "opt-in preferQuest setting is true")
		T.eq(ns.Window.St().preferQuest, true, "L26 questing enables effective preferQuest when opted in")
		local key26, bis26, q26 = setupNearQuestSlot(ns)
		T.ok(key26, "found L26 slot with non-quest BiS and quest candidate")
		ns.Window.Refresh()
		local pe26 = planEntryFor(ns, key26)
		T.eq(pe26.entry.plan.c.id, q26.c.id, "L26 questing Gear Plan prefers route quest")
		T.eq(pe26.entry.near, true)
		local sk26, near26 = ns.Window.SuggestedKey(key26)
		T.eq(sk26, ns.Browser.KeyOf(q26.c.inst), "L26 questing SuggestedKey returns route quest")
		T.eq(near26, true)
		local labels26 = slotLabels(ns, key26)
		T.eq(labels26[q26.c.id], "Suggested", "L26 questing Slot Upgrades marks quest Suggested")
		T.eq(labels26[bis26.c.id], "Set as plan")

		-- 2) Level 26 in Dungeon DPS mode (ctx.mode ~= "questing"): preferQuest suppressed
		ns.Spec.SetMode(1, "dungeon_dps")
		ns.Fire("STATE", "MODE")
		fx.settle()
		T.eq(ns.Context.View().level, 26)
		T.eq(ns.Context.View().mode, "dungeon_dps")
		T.eq(ns.Options.Get("preferQuest"), true, "stored preferQuest option unchanged in dungeon_dps")
		T.eq(ns.Window.St().preferQuest, false, "effective preferQuest suppressed in dungeon_dps")
		local keyD, bisD, qD = setupNearQuestSlot(ns)
		T.ok(keyD, "found L26 dungeon_dps slot")
		ns.Window.SetTab("plan")
		ns.Window.Refresh()
		local peD = planEntryFor(ns, keyD)
		T.eq(peD.entry.plan.c.id, bisD.c.id, "dungeon_dps Gear Plan keeps true BiS")
		T.eq(peD.entry.near, nil)
		local skD, nearD = ns.Window.SuggestedKey(keyD)
		T.eq(skD, ns.Browser.KeyOf(bisD.c.inst), "dungeon_dps SuggestedKey returns true BiS")
		T.eq(nearD, nil)
		local labelsD = slotLabels(ns, keyD)
		T.eq(labelsD[bisD.c.id], "Suggested", "dungeon_dps Slot Upgrades marks BiS Suggested")
		T.eq(labelsD[qD.c.id], "Set as plan")
		-- Direct View.PlanEntries call with preferQuest = true also suppressed under dungeon_dps context
		local directD = ns.View.PlanEntries(ns.Window.state.model, ns.Context.View().worn, {
			spec = ns.Window.PlanKey(ns.Context.View()), filters = ns.Options.View().filters,
			ahead = 0, show = "upgrades", preferQuest = true,
		})
		for _, e in ipairs(directD) do
			if e.def.key == keyD then
				T.eq(e.entry.plan.c.id, bisD.c.id, "direct View.PlanEntries suppresses preferQuest in dungeon_dps")
				T.eq(e.entry.near, nil)
			end
		end

		-- Restore questing mode before entering endgame preview
		ns.Spec.SetMode(1, "questing")
		ns.Fire("STATE", "MODE")
		fx.settle()
		T.eq(ns.Window.St().preferQuest, true, "returning to questing re-enables preferQuest")

		-- 3) Level 26 -> 60 ("endgame") Look Ahead preview (L26->60): preferQuest suppressed
		ns.Window.SetAhead("endgame")
		fx.settle()
		T.eq(ns.Context.IsEndgamePreview(), true)
		T.eq(ns.Context.View().level, 60)
		T.eq(ns.Context.View().realLevel, 26)
		T.eq(ns.Options.Get("preferQuest"), true, "stored preferQuest option unchanged in L26->60 preview")
		T.eq(ns.Window.St().preferQuest, false, "effective preferQuest suppressed in L26->60 preview")
		T.eq(ns.Window.St().preview, true)
		local keyP, bisP, qP = setupNearQuestSlot(ns)
		T.ok(keyP, "found L26->60 preview slot")
		ns.Window.SetTab("plan")
		ns.Window.Refresh()
		local peP = planEntryFor(ns, keyP)
		T.eq(peP.entry.plan.c.id, bisP.c.id, "L26->60 preview Gear Plan keeps true BiS")
		T.eq(peP.entry.near, nil)
		local skP, nearP = ns.Window.SuggestedKey(keyP)
		T.eq(skP, ns.Browser.KeyOf(bisP.c.inst), "L26->60 preview SuggestedKey returns true BiS")
		T.eq(nearP, nil)
		local labelsP = slotLabels(ns, keyP)
		T.eq(labelsP[bisP.c.id], "Suggested", "L26->60 preview Slot Upgrades marks BiS Suggested")
		T.eq(labelsP[qP.c.id], "Set as plan")
		-- Raid DPS inside L26->60 preview also keeps preferQuest suppressed
		ns.TabWeights.SetMode("raid_dps")
		fx.settle()
		T.eq(ns.Context.View().mode, "raid_dps")
		T.eq(ns.Window.St().preferQuest, false, "raid_dps in preview keeps preferQuest suppressed")
		-- Leaving endgame preview restores effective preferQuest at level 26 questing
		ns.Window.SetAhead(0)
		fx.settle()
		T.eq(ns.Window.St().preferQuest, true, "leaving preview restores preferQuest at L26 questing")
		fx.done()

		-- 4) Actual Level 60 character (Dungeon DPS and Raid DPS): preferQuest suppressed everywhere
		local fx60 = loadReal({ cls = "priest", level = 60, char = { spec = "shadow" } })
		local ns60 = fx60.ns
		fx60.open()
		T.eq(ns60.Options.Get("preferQuest"), false, "default preferQuest setting is false at L60")
		T.eq(ns60.Window.St().preferQuest, false, "effective preferQuest is false by default at L60")
		ns60.Options.Set("preferQuest", true)
		T.eq(ns60.Options.Get("preferQuest"), true, "stored preferQuest option still true at L60")
		T.eq(ns60.Window.St().preferQuest, false, "effective preferQuest suppressed at L60")
		local key60, bis60, q60 = setupNearQuestSlot(ns60)
		T.ok(key60, "found L60 slot")
		ns60.Window.Refresh()
		local pe60 = planEntryFor(ns60, key60)
		T.eq(pe60.entry.plan.c.id, bis60.c.id, "L60 Gear Plan keeps true BiS")
		T.eq(pe60.entry.near, nil); T.eq(pe60.entry.nearAlt, nil)
		local sk60, near60 = ns60.Window.SuggestedKey(key60)
		T.eq(sk60, ns60.Browser.KeyOf(bis60.c.inst), "L60 SuggestedKey returns true BiS")
		T.eq(near60, nil)
		local labels60 = slotLabels(ns60, key60)
		T.eq(labels60[bis60.c.id], "Suggested", "L60 Slot Upgrades marks BiS Suggested")
		T.eq(labels60[q60.c.id], "Set as plan")
		-- Switch to raid_dps at L60 and confirm BiS remains suggested
		ns60.Spec.SetMode(1, "raid_dps")
		ns60.Fire("STATE", "MODE")
		fx60.settle()
		T.eq(ns60.Context.View().mode, "raid_dps")
		T.eq(ns60.Window.St().preferQuest, false, "L60 raid_dps keeps preferQuest suppressed")
		local keyR60, bisR60, qR60 = setupNearQuestSlot(ns60)
		T.ok(keyR60, "found L60 raid_dps slot")
		ns60.Window.SetTab("plan")
		ns60.Window.Refresh()
		local peR60 = planEntryFor(ns60, keyR60)
		T.eq(peR60.entry.plan.c.id, bisR60.c.id, "L60 raid_dps Gear Plan keeps true BiS")
		T.eq(peR60.entry.near, nil)
		local labelsR60 = slotLabels(ns60, keyR60)
		T.eq(labelsR60[bisR60.c.id], "Suggested")
		T.eq(labelsR60[qR60.c.id], "Set as plan")
		fx60.done()
	end,
}
