-- Dual spec in Settings and the Weights tab: the spec choice is kept per spec group (Spec.Chosen/SetChosen):
-- Settings shows one dropdown per group; the Weights tab's radios set the choice of the spec it shows.
local T = require("t")
local F = require("winfix")

local function dual(active)
	_G.GetNumSpecGroups = function() return 2 end
	_G.C_SpecializationInfo = { GetActiveSpecGroup = function() return active end, GetCombatConfigIDForSpecGroup = function() return nil end }
end

return {
	settings_two_dropdowns = function()
		local fx = F.load({ level = 45, other = "holy" })
		local ns, U = fx.ns, fx.U
		dual(1)
		fx.open()
		local p = fx.tab("settings")
		T.eq(p.specLabel.text, "Spec 1 (active)")
		T.eq(p.spec2Label.text, "Spec 2"); T.eq(p.spec2:IsShown(), true); T.eq(p.spec2Label:IsShown(), true)
		local items = U.menu(p.spec2)
		T.eq(items[1].text, "Automatic (talents)")
		T.eq(items[1].isSelected(), true)
		local fired
		ns.On("STATE", function(e) fired = e end)
		for _, it in ipairs(items) do if it.text == "Discipline" then it.select() end end
		T.eq(ns.char.spec2, "discipline"); T.eq(fired, "SPEC")
		T.eq(ns.char.spec, "auto", "spec 1's choice untouched")
		for _, it in ipairs(U.menu(p.spec)) do if it.text == "Holy" then it.select() end end
		T.eq(ns.char.spec, "holy"); T.eq(ns.char.spec2, "discipline")
		-- in spec 2 the first dropdown is spec 2's
		dual(2)
		ns.TabSettings.Refresh(p)
		T.eq(p.specLabel.text, "Spec 2 (active)"); T.eq(p.spec2Label.text, "Spec 1")
		for _, it in ipairs(U.menu(p.spec)) do if it.text == "Shadow" then it.select() end end
		T.eq(ns.char.spec2, "shadow"); T.eq(ns.char.spec, "holy")
		T.eq(table.concat(U.overflows(p), "; "), "", "nothing runs past the panel")
		fx.done()
	end,
	settings_one_spec_as_before = function()
		local fx = F.load({ level = 45 })
		fx.open()
		local p = fx.tab("settings")
		T.eq(p.specLabel.text, "Spec")
		T.eq(p.spec2:IsShown(), false); T.eq(p.spec2Label:IsShown(), false)
		fx.done()
	end,
	-- The Weights tab while the window shows the other spec: its radios set that group's choice.
	weights_radios_follow_the_view = function()
		local fx = F.load({ level = 45, other = "holy" })
		local ns, U = fx.ns, fx.U
		dual(1)
		fx.open()
		ns.Context.SetViewOther(true)
		fx.settle()
		local p = fx.tab("weights")
		U.button(p, "Discipline").scripts.OnClick(U.button(p, "Discipline"))
		T.eq(ns.char.spec2, "discipline"); T.eq(ns.char.spec, "auto")
		ns.Context.SetViewOther(false)
		fx.settle()
		ns.Window.Refresh()
		U.button(p, "Holy").scripts.OnClick(U.button(p, "Holy"))
		T.eq(ns.char.spec, "holy"); T.eq(ns.char.spec2, "discipline")
		fx.done()
	end,
}
