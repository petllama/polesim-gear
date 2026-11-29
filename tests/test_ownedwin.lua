-- Weapon swap in the window (Settings "Compare weapons with the best weapon I own (bags included)", on by
-- default): a priest wearing a weak staff with a better one in the bags gets every weapon comparison
-- against the bag staff; the gear score stays the worn items'; the option off compares with the worn staff.
local T = require("t")
local F = require("winfix")

local function setup(extra)
	local worn, owned = {}, {}
	local fx = F.load({ worn = worn, owned = owned, char = extra and extra.char })
	local ns = fx.ns
	local w = ns.Bands.For("priest", "shadow", 20).w
	local function staff(id, name, sp, more)
		local i = { id = id, name = name, inv = 17, c = 2, sc = 10, cm = 0, rl = 0, quality = 2, icon = "inv_staff_08",
			stats = { sp = sp }, armor = 0, dps = 0, link = "|Hitem:" .. id .. "::::::::20|h[" .. name .. "]|h" }
		for k, v in pairs(more or {}) do i[k] = v end
		return i
	end
	local old = staff(990101, "Worn Staff", 1)
	worn[16] = { inst = old, score = ns.Score.Score(old, w, "priest", "mh") }
	local good = staff(990102, "Bag Staff", 12)
	owned[1] = good
	owned[2] = staff(990103, "Greatsword", 90, { sc = 8 }) -- priests can't use it: ignored
	return fx, ns, worn, owned, good, w
end
local function mainRow(fx)
	for _, r in ipairs(fx.U.rows(fx.ns.Window.Panel("plan").list)) do
		if r.e.def and r.e.def.key == "mainhand" then return r end
	end
end

return {
	plan_compares_with_the_bag_staff = function()
		local fx, ns, worn, owned, good, w = setup()
		local U = fx.U
		local f = fx.open()
		T.eq(ns.Options.Get("ownedBase"), true, "on by default")
		local ctx = ns.Context.Get()
		T.eq(ctx.worn[16].inst, good); T.eq(ctx.worn[16].bag, true); T.eq(ctx.equipped, worn)
		local goodScore = ns.Score.Score(good, w, "priest", "mh")
		-- every main-hand row of the model is compared with the bag staff (a two-hander: base = its score)
		local m = ns.Window.state.model
		local n = 0
		for _, r in ipairs(m.now.mainhand) do
			if r.c.inst.inv == 17 then
				n = n + 1
				T.near(r.base, goodScore, 1e-9, r.c.inst.name)
			end
			T.ok(r.c.id ~= good.id, "the base itself is no row")
		end
		T.ok(n > 0, "two-hander rows")
		-- the Gear Plan's Current item: the bag staff, "in bags"; hover explains
		local row = mainRow(fx)
		T.ok(row, "a main-hand row")
		T.ok(row.cur.name.text:find("Bag Staff", 1, true), row.cur.name.text)
		T.ok(row.cur.sub.text:find("in bags", 1, true), row.cur.sub.text)
		row.cur.scripts.OnEnter(row.cur)
		local tip = table.concat(U.tip.lines, "\n")
		T.ok(tip:find("In your bags", 1, true), tip); T.ok(tip:find("You wear: Worn Staff", 1, true), tip)
		T.ok(tip:find("Compare weapons with the best weapon I own", 1, true), tip)
		-- the row's own tooltip says what the gain is over
		row.scripts.OnEnter(row)
		tip = table.concat(U.tip.lines, "\n")
		T.ok(tip:find("Gain over your best weapons", 1, true), tip)
		T.ok(tip:find("compared with Bag Staff (in bags)", 1, true), tip)
		-- the gear score is what is worn (the bag staff not in it)
		T.eq(f.header.score.text, ns.Style.Thousands(ns.Browser.GearScore(worn)))
		-- the equipped strip's main hand says what weapons are compared with
		for _, b in ipairs(f.slots) do
			if b.slot == 16 then b.scripts.OnEnter(b) end
		end
		tip = table.concat(U.tip.lines, "\n")
		T.ok(tip:find("compared with Bag Staff (in bags)", 1, true), tip)
		-- the option off (Settings switch): the worn staff again, no "in bags"
		local p = fx.tab("settings")
		local sw = U.button(p, "Compare weapons with the best weapon I own (bags included)")
		T.eq(sw.on, true); T.ok(sw.tip:find("swap weapons", 1, true))
		sw:Click()
		fx.settle()
		T.eq(ns.Options.Get("ownedBase"), false)
		T.eq(ns.Context.Get().worn, worn)
		fx.tab("plan")
		fx.settle()
		m = ns.Window.state.model
		for _, r in ipairs(m.now.mainhand) do
			if r.c.inst.inv == 17 then T.near(r.base, worn[16].score, 1e-9) end
		end
		row = mainRow(fx)
		T.ok(row.cur.name.text:find("Worn Staff", 1, true), row.cur.name.text)
		T.ok(not row.cur.sub.text:find("in bags", 1, true))
		fx.done()
	end,
	-- Tooltip, arrows and the equip prompt: the bag staff is "your best weapon" (no arrow: not an upgrade
	-- over itself); another staff compares with it; asked whether to wear it, the bag staff compares with
	-- the worn one (Arrows.EquipVerdict), so a new better weapon still asks.
	tooltip_arrows_prompt = function()
		local fx, ns, worn, owned, good, w = setup()
		local ctx = ns.Context.Get()
		local c = ns.Equip.Compare(good, ctx.w, ctx.cls, ctx.worn, ctx.canDw, ctx.rules)
		T.eq(c.equipped, true); T.eq(c.owned, true)
		local lines = ns.Tooltip.Lines(c, good, ctx, false, false)
		T.eq(lines[1][2], "your best weapon")
		T.ok(lines[3][1]:find("In your bags", 1, true), lines[3][1])
		T.eq((ns.Arrows.IsUpgrade(good, ctx, c)), false, "no arrow on the base itself")
		-- the worn staff: a loss against the bag staff, and the tooltip says so
		local cw = ns.Equip.Compare(worn[16].inst, ctx.w, ctx.cls, ctx.worn, ctx.canDw, ctx.rules)
		T.ok(cw.gain < 0); T.eq(cw.vsOwned, true)
		local wl = ns.Tooltip.Lines(cw, worn[16].inst, ctx, true, false)
		local all = {}
		for _, l in ipairs(wl) do all[#all + 1] = l[1] end
		all = table.concat(all, "\n")
		T.ok(all:find("compared with Bag Staff (in bags), the best weapons you own", 1, true), all)
		T.ok(all:find("minus best owned", 1, true), all)
		-- the equip prompt's verdict (links through Live.Instance)
		local byLink = { [good.link] = good }
		ns.Live.Instance = function(link) return byLink[link] end
		T.eq((ns.Arrows.Verdict(good.link)), false, "arrow: no")
		local up, gain, cmp = ns.Arrows.EquipVerdict(good.link)
		T.eq(up, true, "wear it: yes"); T.near(gain, c.score - worn[16].score, 1e-9); T.eq(cmp.slot, 16)
		fx.done()
	end,
	-- A picked weapon that is the owned base in the bags: the plan says where it is and the progress
	-- does not count it done until it is worn.
	pick_in_bags = function()
		local fx, ns, worn, owned, good = setup({ char = { plan = { shadow = { mainhand = "990102:0" } } } })
		fx.open()
		local row = mainRow(fx)
		T.ok(row.e.entry.missing, "the pick is no upgrade row")
		T.ok(row.e.why:find("in your bags", 1, true), row.e.why)
		local done, total = ns.View.Progress(ns.Window.state.model, ns.Context.Get().worn, ns.Window.St())
		local before = done
		ns.Plan.Clear("shadow", "mainhand")
		fx.settle()
		done = ns.View.Progress(ns.Window.state.model, ns.Context.Get().worn, ns.Window.St())
		T.ok(total > 0)
		T.ok(done >= before, "no pick: as before")
		fx.done()
	end,
}
