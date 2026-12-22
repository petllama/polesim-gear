-- Exercise the notice through the normal login, recorder clock and window controls.
local T = require("t")
local RF = require("recfix")
local F = require("winfix")

local function login(opts, version)
	local R = RF.setup(opts)
	if version then R.ns.version = version end
	R.login()
	return R
end
local function advance(R)
	R.wait(15)
	R.tick()
end
local function visible(R)
	local f = R.ns.RecordUI.WeightNoticeFrame()
	return f ~= nil and f:IsShown()
end
local function click(R, label)
	R.U.button(R.ns.RecordUI.WeightNoticeFrame(), label):Click()
	R.fx.settle()
	T.eq(visible(R), false, label .. " closes the notice")
end

return {
	level_60_skips_guide_without_dismissing_for_an_alt = function()
		local R = login({ record = false, level = 60 })
		advance(R)
		T.eq(visible(R), false)
		R.fx.open()
		T.ok(not R.fx.tab("settings").weightsBtn:IsVisible(), "no leveling button at 60")
		local db = R.db
		R.done()
		local alt = login({ db = db, level = 59 })
		advance(alt)
		T.ok(visible(alt))
		alt.event("PLAYER_LEVEL_UP", 60)
		T.eq(visible(alt), false)
		alt.done()
	end,

	setup_first_then_a_quiet_moment = function()
		local R = login({ onboarded = false })
		advance(R)
		T.ok(R.ns.Onboard.Shown())
		T.eq(visible(R), false)
		R.ns.Onboard.Frame().saveOpen:Click()
		R.tick()
		T.eq(visible(R), false, "no second prompt on Save")
		advance(R)
		T.eq(visible(R), false, "does not cover the gear plan")
		R.ns.Window.Toggle()
		for _, busy in ipairs({ "instance", "casting", "afk", "moving", "combat" }) do
			R[busy] = true
			advance(R)
			T.eq(visible(R), false, busy)
			R[busy] = false
		end
		R.frames.MerchantFrame = true
		advance(R)
		T.eq(visible(R), false)
		R.frames.MerchantFrame = false
		advance(R)
		T.ok(visible(R))
		R.pullStart()
		T.eq(visible(R), false, "hidden immediately in combat")
		R.pullEnd()
		R.tick()
		T.eq(visible(R), false, "not between consecutive pulls")
		advance(R)
		T.ok(visible(R), "combat did not count as dismissal")
		click(R, "Got it")
		advance(R)
		T.eq(visible(R), false)
		T.eq(R.ns.Options.Get("record"), false)
		R.done()
	end,

	dismissal_is_per_account_and_version = function()
		local R = login({ record = false }, "1.1.0-rc11")
		R.tick()
		T.eq(visible(R), false, "not at login")
		advance(R)
		local f = R.ns.RecordUI.WeightNoticeFrame()
		local text = R.U.texts(f)
		for _, phrase in ipairs({ "Pre-60 leveling weights have been rebuilt", "sustained multi-pull dungeon runs",
			"blend solo pace with dungeon capability", "MP5 > Intellect > Spirit > +Healing", "Equip Best" }) do
			T.ok(text:find(phrase, 1, true), text)
		end
		T.ok(text:find("Dungeon Healing", 1, true) and text:find("Dungeon DPS", 1, true), text)
		T.ok(text:find("manually copy and upload", 1, true), text)
		T.eq(#R.U.overflows(f), 0, table.concat(R.U.overflows(f), ", "))
		click(R, "X")
		local db = R.db
		R.done()
		local alt = login({ db = db }, "1.1.0-rc11")
		advance(alt)
		T.eq(visible(alt), false, "dismissed on another character")
		alt.done()
		local sameRelease = login({ db = db }, "1.1.1")
		advance(sameRelease)
		T.eq(visible(sameRelease), false, "dismissal holds across patch versions (1.1.1)")
		sameRelease.done()
		local laterRelease = login({ db = db }, "1.2.0")
		advance(laterRelease)
		T.eq(visible(laterRelease), false, "dismissal holds across future versions while notice id is unchanged")
		laterRelease.done()
		local updatedNotice = login({ db = db }, "1.2.0")
		updatedNotice.ns.RecordUI.WEIGHT_NOTICE_ID = "1.2.0"
		advance(updatedNotice)
		T.ok(visible(updatedNotice), "bumping WEIGHT_NOTICE_ID shows an updated notice once")
		updatedNotice.done()
	end,

	recorder_questions_and_export_take_precedence = function()
		local R = login({ db = { options = { record = true, recAsked = true } } })
		local ui = R.ns.RecordUI
		R.fx.open()
		R.U.button(R.fx.tab("settings"), "Leveling weights"):Click()
		T.eq(visible(R), false, "Settings cannot get ahead of the consent question")
		R.ns.Window.Toggle()
		advance(R)
		T.ok(ui.OptInShown(), "expanded recording needs fresh consent")
		T.eq(visible(R), false)
		R.U.button(ui.OptInFrame(), "No thanks"):Click()
		R.tick()
		T.eq(visible(R), false)
		advance(R)
		T.ok(visible(R))
		click(R, "Recording settings")
		T.ok(R.ns.Window.Panel("settings"):IsVisible())
		T.eq(R.ns.Options.Get("record"), false, "navigation does not consent")
		R.done()

		R = login({ record = true })
		ui = R.ns.RecordUI
		R.rec().since = R.rec().askAt
		advance(R)
		T.ok(ui.UploadShown())
		T.eq(visible(R), false)
		R.U.button(ui.UploadFrame(), "Later"):Click()
		R.tick()
		T.eq(visible(R), false, "does not replace the upload prompt immediately")
		advance(R)
		T.ok(visible(R))
		SlashCmdList.POLESIMGEAR("export")
		T.ok(ui.ExportFrame():IsShown())
		advance(R)
		T.eq(visible(R), false, "export remains unobstructed")
		ui.ExportFrame().close:Click()
		advance(R)
		T.ok(visible(R))
		R.rec().since = R.rec().askAt
		R.tick()
		T.eq(ui.UploadShown(), false, "newly due prompt waits while reading")
		click(R, "Got it")
		R.tick()
		T.ok(ui.UploadShown(), "the reminder was not lost")
		R.done()
	end,

	learn_more_and_reopen_from_settings = function()
		local R = login({ record = false })
		advance(R)
		click(R, "Learn more")
		local W = R.ns.Window
		T.ok(W.Panel("weights"):IsVisible())
		T.ok(R.U.texts(W.Panel("weights")):find("solo pace", 1, true))
		local settings = R.fx.tab("settings")
		local reopen = R.U.button(settings, "Leveling weights")
		R.pullStart()
		reopen:Click()
		T.eq(visible(R), false, "manual reopen is also safe")
		R.pullEnd()
		reopen:Click()
		T.ok(visible(R))
		click(R, "Learn more")
		T.ok(W.Panel("weights"):IsVisible(), "already-open window switches tabs")
		W.SetTab("settings")
		reopen:Click()
		click(R, "Recording settings")
		T.ok(settings:IsVisible())
		T.eq(R.ns.Options.Get("record"), false)
		W.Toggle()
		advance(R)
		T.eq(visible(R), false)
		R.done()
	end,

	dungeon_damage_is_not_healing = function()
		local fx = F.load({ cls = "priest", spec = "holy", mode = "dungeon_dps" })
		local f = fx.open()
		local p = fx.tab("weights")
		f:SetSize(780, 500)
		f.scripts.OnSizeChanged(f, 780, 500)
		T.ok(fx.U.texts(p):find("group damage, not healing", 1, true))
		T.eq(#fx.U.overflows(p), 0, table.concat(fx.U.overflows(p), ", "))
		fx.done()
	end,
}
