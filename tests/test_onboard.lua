-- First-time Onboarding modal (TabSettings.lua / Onboard, Options.lua, Spec.lua, Coexist.lua, RecordUI.lua).
local T = require("t")
local F = require("winfix")

local function fire(ns, e, ...) ns._frame.scripts.OnEvent(ns._frame, e, ...) end

return {
	shows_once_on_login_and_saves_defaults = function()
		local fx = F.load({ level = 25 })
		local ns, U, W = fx.ns, fx.U, fx.W
		local now = 1000
		local oldGetTime = _G.GetTime
		_G.GetTime = function() return now end
		-- Simulate fresh login with Polestar gear scores currently enabled
		local polestarSet = {}
		_G.Polestar = {
			Set = function(path, v) polestarSet[path] = v end,
			Get = function(path) return polestarSet[path] end,
			Gear = { IsEnabled = function() return polestarSet["gear.enabled"] ~= false end },
		}
		fire(ns, "PLAYER_LOGIN")
		now = now + ns.Onboard.DELAY + 1
		W.flush()
		T.eq(ns.Onboard.Shown(), true, "welcome screen opens after login delay when calm")
		local f = ns.Onboard.Frame()
		T.eq(f.strata, "HIGH", "welcome frame sits below DIALOG dropdown popups")
		T.eq(#U.overflows(f), 0, "no text overflows with Polestar shown: " .. table.concat(U.overflows(f), ", "))
		T.eq(f.polestar:IsShown(), true, "Polestar coexistence checkbox shown")
		T.eq(f.offWrap:IsShown(), true, "Off-spec row shown when not Dual Spec")
		-- Select Dungeon DPS weight style card
		f.cards[2]:Click()
		T.eq(f.cards[2].selected, true)
		T.eq(f.cards[1].selected, false)
		-- Pick an off-spec (Holy) + Dungeon Healing
		local offItems = U.menu(f.offSpec)
		local pickHoly
		for _, it in ipairs(offItems) do if it.text == "Holy" then pickHoly = it end end
		T.ok(pickHoly, "Holy listed in off-spec dropdown")
		pickHoly.select()
		local modeItems = U.menu(f.offMode)
		local pickHeal
		for _, it in ipairs(modeItems) do if it.text == "Dungeon Healing" then pickHeal = it end end
		T.ok(pickHeal, "Dungeon Healing listed for off-spec")
		pickHeal.select()
		-- Toggle recorder on & look ahead +2
		f.record:Click()
		U.menu(f.ahead)[3].select() -- +2 levels
		-- Save & Open Gear Plan
		f.saveOpen:Click()
		T.eq(ns.Onboard.Shown(), false, "welcome closed after Save")
		T.eq(ns.Options.Get("onboarded"), true)
		T.eq(ns.Options.Get("defaultMode"), "dungeon_dps", "account default weight style saved")
		T.eq(ns.Spec.Mode(1), "dungeon_dps", "current character weight style updated")
		T.eq(ns.Spec.Chosen("off"), "holy", "off-spec saved")
		T.eq(ns.Spec.Mode("off"), "dungeon_heal", "off-spec weight style saved")
		T.eq(ns.Options.Get("ahead"), 2, "look ahead saved")
		T.eq(ns.Options.View().ahead, 2)
		T.eq(ns.Options.Get("record"), true, "recorder opt-in saved")
		T.eq(ns.Options.Get("recAsked"), true, "recAsked set so separate recorder popup never fires")
		T.eq(polestarSet["gear.enabled"], false, "Polestar gear scores turned off")
		T.eq(ns.db.askedPolestarGear, "yes")
		T.ok(ns.Window.frame and ns.Window.frame:IsShown(), "Main window opened by Save & Open")
		-- Second login on the same account does not re-open onboarding
		T.eq(ns.Onboard.MaybeShow(), false, "not shown again once onboarded")
		_G.Polestar = nil
		_G.GetTime = oldGetTime
		fx.done()
	end,

	new_alt_inherits_default_mode_and_falls_back_cleanly = function()
		local db = { options = { defaultMode = "dungeon_heal", onboarded = true } }
		-- A brand-new Priest alt inherits Dungeon Healing
		local fx1 = F.load({ db = db, cls = "priest", spec = "shadow", level = 25 })
		T.eq(fx1.ns.Spec.Mode(1), "dungeon_heal")
		T.eq(fx1.ns.Spec.EffectiveMode("priest", "shadow", 1), "dungeon_heal")
		fx1.done()
		-- A brand-new Warrior alt inherits defaultMode, and EffectiveMode falls back cleanly to questing
		local fx2 = F.load({ db = db, cls = "warrior", spec = "arms", level = 25 })
		T.eq(fx2.ns.Spec.Mode(1), "dungeon_heal")
		T.eq(fx2.ns.Spec.EffectiveMode("warrior", "arms", 1), "questing")
		fx2.done()
	end,

	waits_for_combat_and_reopens_via_slash_and_settings = function()
		local fx = F.load({ level = 25 })
		local ns, U, W = fx.ns, fx.U, fx.W
		local now = 1000
		local oldGetTime, oldCombat = _G.GetTime, _G.InCombatLockdown
		_G.GetTime = function() return now end
		local inCombat = true
		_G.InCombatLockdown = function() return inCombat end
		fire(ns, "PLAYER_LOGIN")
		now = now + ns.Onboard.DELAY + 1
		W.flush()
		T.eq(ns.Onboard.Shown(), false, "does not pop during combat")
		inCombat = false
		fire(ns, "PLAYER_REGEN_ENABLED")
		T.eq(ns.Onboard.Shown(), true, "shows once combat ends")
		local f = ns.Onboard.Frame()
		T.eq(f.polestar:IsShown(), false, "Polestar row hidden when Polestar is absent")
		T.eq(#U.overflows(f), 0, "no text overflows without Polestar: " .. table.concat(U.overflows(f), ", "))
		-- Save & Close does not open Main Window
		f.saveClose:Click()
		T.eq(ns.Onboard.Shown(), false)
		T.eq(ns.Options.Get("onboarded"), true)
		T.eq(ns.Window.frame and ns.Window.frame:IsShown() or false, false)
		-- /psg welcome re-opens it anytime
		SlashCmdList.POLESIMGEAR("welcome")
		T.eq(ns.Onboard.Shown(), true, "/psg welcome opens it")
		f.close:Click()
		T.eq(ns.Onboard.Shown(), false)
		-- Settings > Setup wizard button opens it too
		fx.open()
		local sp = fx.tab("settings")
		T.ok(sp.welcomeBtn, "Setup wizard button exists in Settings")
		sp.welcomeBtn:Click()
		T.eq(ns.Onboard.Shown(), true, "Settings Setup wizard button opens it")
		_G.GetTime, _G.InCombatLockdown = oldGetTime, oldCombat
		fx.done()
	end,
}
