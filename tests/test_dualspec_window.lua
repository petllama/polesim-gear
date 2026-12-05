-- Dual spec in the window: the header's spec card switches the whole window between the active spec and
-- the other one (its weights, its base = the best items owned for it, its own picks).
local T = require("t")
local F = require("winfix")

local function plain(s) return (s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end

return {
	spec_card_switches_the_view = function()
		local fx = F.load({ level = 45, other = "holy" })
		local ns, U = fx.ns, fx.U
		local f = fx.open()
		local h = f.header
		T.eq(plain(h.spec.text), "Shadow / Holy")
		T.ok(h.spec.text:find("|cffffffffShadow|r", 1, true), "the active spec in white: " .. h.spec.text)
		T.eq(h.scoreLabel.text, "Gear score")
		T.eq(ns.Window.St().spec, "shadow")
		-- Left-click opens the quick-switcher popup (Weight type + View + Spec)
		h.specCard.scripts.OnMouseUp(h.specCard, "LeftButton")
		local rows = U.popup()
		T.ok(rows, "popup opened")
		local pickHoly, pickHeal
		for _, r in ipairs(rows) do
			if r.text == "Holy (other spec)" then pickHoly = r end
			if r.text == "Dungeon Healing" then pickHeal = r end
		end
		T.ok(pickHoly and pickHeal, "popup offers both other spec and weight types")
		pickHoly.click()
		fx.settle()
		T.eq(ns.Context.Viewing(), true)
		T.ok(h.spec.text:find("|cffffffffHoly|r", 1, true), "the other spec in white now: " .. h.spec.text)
		T.eq(h.scoreLabel.text, "Owned set")
		T.eq(ns.Window.St().spec, "holy", "the plan's picks are Holy's")
		T.ok(f.wTitle.text:find("Holy", 1, true), "the weights card: " .. tostring(f.wTitle.text))
		local m = ns.Window.state.model
		T.ok(m, "a model built for the other spec")
		T.eq(m.level, 45)
		-- Right-click still toggles directly back to active spec
		h.specCard.scripts.OnMouseUp(h.specCard, "RightButton")
		fx.settle()
		T.eq(ns.Context.Viewing(), false)
		T.eq(ns.Window.St().spec, "shadow")
		fx.done()
	end,
	-- The hover line says what is shown and what a click does.
	spec_card_tip = function()
		local fx = F.load({ level = 45, other = "holy" })
		local ns = fx.ns
		fx.open()
		T.ok(ns.Window.SpecViewTip():find("Click: show Holy, your other spec", 1, true), ns.Window.SpecViewTip())
		ns.Window.ToggleSpecView()
		fx.settle()
		T.ok(ns.Window.SpecViewTip():find("bags included. Click: back to Shadow", 1, true), ns.Window.SpecViewTip())
		fx.done()
	end,
	-- One spec: left-clicking the spec pill opens the weight-type & spec quick-switcher from any tab.
	single_spec_quick_switch = function()
		local fx = F.load({ level = 25 })
		local ns, U = fx.ns, fx.U
		local f = fx.open()
		local h = f.header
		T.eq(h.spec.text, "Shadow (auto)")
		T.eq(ns.Window.SpecViewTip(), nil)
		h.specCard.scripts.OnMouseUp(h.specCard, "LeftButton")
		local rows = U.popup()
		T.ok(rows, "popup opened even with a single spec")
		local pickHeal, pickQuest
		for _, r in ipairs(rows) do
			if r.text == "Dungeon Healing" then pickHeal = r end
			if r.text == "Open World Questing" then pickQuest = r end
		end
		T.ok(pickHeal and pickQuest, "weight types available from Gear Plan")
		pickHeal.click()
		T.eq(ns.Spec.Mode(1), "dungeon_heal")
		T.eq(ns.Context.Viewing(), false)
		fx.done()
	end,
}
