-- Dual spec: a spec swap schedules a character sheet, as a level-up does, so an upload shows which
-- spec each part of a session was played in.
local T = require("t")
local RF = require("recfix")

return {
	a_sheet_after_a_spec_swap = function()
		local R = RF.setup({ record = true })
		R.login()
		R.play(20)
		T.eq(#R.all("c"), 1, "one sheet after login")
		R.event("ACTIVE_PLAYER_SPECIALIZATION_CHANGED")
		R.wait(4)
		R.tick()
		T.eq(#R.all("c"), 2, "a sheet after the swap")
		R.done()
	end,
}
