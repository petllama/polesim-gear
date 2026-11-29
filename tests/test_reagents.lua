-- Crafting materials (Reagents.lua + Data/Reagents.lua): prices (vendor / Auctionator / TSM / own scan,
-- cheapest wins), intermediates priced from their own materials, unknown prices as a lower bound, the
-- crafted rows' cost tag (fits the row or is shortened/dropped) and the row tooltip's Materials block.
local T = require("t")
local F = require("winfix")

-- client globals a test sets: saved and put back
local KEYS = { "Auctionator", "TSM_API", "GetItemInfo", "C_Item", "GetItemCount" }
local function saveGlobals()
	local s = {}
	for _, k in ipairs(KEYS) do s[k] = _G[k] end
	return function() for _, k in ipairs(KEYS) do _G[k] = s[k] end end
end

-- A fixture whose first crafted item (the Crafting list's first row) is made by spell 9001:
--   9001: 2 x 101 (vendor 150, a limited vendor at 100), 4 x 102 (no price: made by 9002, 2 at a time),
--         1 x 104 (no price anywhere)
--   9002: 4 x 106 (Auctionator 25)  -> 100 a craft, 50 per 102
local function load(opts)
	local restore = saveGlobals()
	local fx = F.load(opts)
	local ns, U = fx.ns, fx.U
	local codex = _G.Polestar.Codex
	local item = codex.Item
	local VENDOR = { [101] = { { type = "vendor", npc = 8, cost = 150 }, { type = "vendor", npc = 9, cost = 100, limited = true } } }
	fx.vendor = VENDOR
	codex.Item = function(id)
		if id >= 100 and id < 200 then return { sources = VENDOR[id] or {} } end
		return item(id)
	end
	fx.ah = { [106] = 25 }
	_G.Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(caller, id)
		assert(caller == "PoleSimGear", "Auctionator wants the caller's name")
		return fx.ah[id]
	end } } }
	_G.TSM_API = nil
	_G.GetItemInfo = function(id) return "Mat" .. id end
	_G.C_Item = nil
	_G.GetItemCount = function(id, bank) return bank and id == 101 and 3 or 0 end
	fx.open()
	ns.Window.SetTab("sources")
	local p = ns.Window.Panel("sources")
	ns.TabSources.view.kind, ns.TabSources.view.group = "crafted", nil
	ns.Window.Refresh()
	local first = U.rows(p.detail)[1]
	fx.craftId = first.d.c.inst.id
	ns.DATA.reagents = { [9001] = { 101, 2, 102, 4, 104, 1 }, [9002] = { 106, 4 } }
	ns.DATA.makes = { [fx.craftId] = { 9001, 1 }, [102] = { 9002, 2 } }
	ns.Window.Refresh()
	fx.p = p
	local done = fx.done
	function fx.done() done() restore() end
	return fx
end

local function resize(f, w, h)
	f:SetSize(w, h)
	f.scripts.OnSizeChanged(f, w, h)
end

return {
	-- the real data: Spidersilk Boots and the bolt it needs
	shipped_data = function()
		local fx = F.load()
		local D = fx.ns.DATA
		local r = D.reagents[3855]
		T.eq(table.concat(r, ","), "4305,2,2319,4,3182,4,5500,1", "Spidersilk Boots: 2 Bolt of Silk Cloth, 4 Medium Leather, 4 Spider's Silk, 1 Iridescent Pearl")
		T.eq(D.makes[4320][1], 3855, "the boots' own craft")
		local bolt = D.makes[4305]
		T.ok(bolt and bolt[1] == 3839 and bolt[2] == 1, "Bolt of Silk Cloth <- spell 3839, one a craft")
		T.eq(table.concat(D.reagents[3839], ","), "4306,4", "4 Silk Cloth")
		T.eq(fx.ns.Reagents.SpellFor(4320, { spell = 3855 }), 3855)
		T.eq(fx.ns.Reagents.SpellFor(4320, {}), 3855, "no spell on the source: by the item")
		T.eq(fx.ns.Reagents.SpellFor(4320, { spell = 1 }), 3855, "a spell we don't ship: by the item")
		fx.done()
	end,
	-- cheapest of vendor / AH / TSM / own scan; an unlimited vendor before a limited one; none: nil
	price_priority = function()
		local fx = load()
		local R, ns = fx.ns.Reagents, fx.ns
		local each, tag, lim = R.Price(101)
		T.eq(each, 150); T.eq(tag, "vendor"); T.eq(lim, false, "the unlimited vendor, not the cheaper limited one")
		fx.vendor[101] = { { type = "vendor", npc = 9, cost = 100, limited = true } }
		R.Reset()
		each, tag, lim = R.Price(101)
		T.eq(each, 100); T.eq(lim, true, "only a limited vendor")
		fx.ah[101] = 90
		R.Reset()
		each, tag = R.Price(101); T.eq(each, 90); T.eq(tag, "ah", "Auctionator cheaper than the vendor")
		_G.TSM_API = { GetCustomPriceValue = function(src, s)
			assert(src == "DBMinBuyout" and s == "i:101", src .. " " .. s)
			return 80
		end }
		R.Reset()
		each, tag = R.Price(101); T.eq(each, 80); T.eq(tag, "tsm")
		local st = ns.AH.Store()
		st.hist["101:0"] = { s = 1, d = { 1, 95, 2, 70 } }
		R.Reset()
		each, tag = R.Price(101); T.eq(each, 70); T.eq(tag, "scan", "the last day of our own history")
		-- broken outside APIs never break the price
		_G.TSM_API = { GetCustomPriceValue = function() error("TSM changed") end }
		_G.Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function() error("changed") end } } }
		st.hist["101:0"] = nil
		R.Reset()
		each, tag = R.Price(101); T.eq(each, 100); T.eq(tag, "vendor")
		T.eq(R.Price(104), nil, "no price anywhere")
		local codex = _G.Polestar.Codex
		codex.Item = function() error("Codex changed") end
		R.Reset()
		T.eq(R.Price(101), nil, "a Codex error: no vendor price")
		fx.done()
	end,
	-- 102 has no price: its craft (4 x 106 at 25 = 100, makes 2) prices it at 50 each; 104 stays unknown
	intermediate_and_unknown = function()
		local fx = load()
		local R = fx.ns.Reagents
		local c = R.Cost(9001)
		T.eq(#c.lines, 3)
		T.eq(c.lines[1].total, 300); T.eq(c.lines[1].tag, "vendor")
		local mid = c.lines[2]
		T.eq(mid.tag, "mats"); T.eq(mid.each, 50); T.eq(mid.total, 200); T.eq(mid.made, 2)
		T.eq(mid.via.spell, 9002); T.eq(mid.via.total, 100)
		T.eq(c.lines[3].each, nil); T.eq(c.unknown, 1); T.eq(c.total, 500)
		local full, short = R.Tags(c)
		T.eq(full, "mats 5s+, 1 unknown"); T.eq(short, "5s+")
		-- every price known
		fx.ah[104] = 1234
		R.Reset()
		c = R.Cost(9001)
		T.eq(c.unknown, 0); T.eq(c.total, 1734)
		T.eq((R.Tags(c)), "mats ~17s 34c")
		-- an AH price for the intermediate wins over its materials (only an unpriced material is crafted)
		fx.ah[102] = 60
		R.Reset()
		c = R.Cost(9001)
		T.eq(c.lines[2].tag, "ah"); T.eq(c.lines[2].via, nil)
		-- nothing priced
		fx.ah, fx.vendor[101] = {}, nil
		R.Reset()
		c = R.Cost(9001)
		T.eq(c.unknown, 3); T.eq((R.Tags(c)), "mats: no prices")
		T.eq(R.Cost(424242), nil, "no shipped materials")
		fx.done()
	end,
	-- a circle of crafts (transmutes) ends; crafts deeper than R.DEPTH are not followed
	circles_and_depth = function()
		local fx = load()
		local R, D = fx.ns.Reagents, fx.ns.DATA
		D.reagents[9003], D.reagents[9004] = { 107, 1 }, { 108, 1 }
		D.makes[107], D.makes[108] = { 9004, 1 }, { 9003, 1 }
		local c = R.Cost(9003)
		T.eq(c.unknown, 1, "a circle: unknown, no endless loop")
		-- 9010 <- 110 <- 9011 <- 111 <- 9012 <- 112 <- 9013 <- 113 <- 9014 <- 114 (priced)
		for i = 0, 4 do D.reagents[9010 + i] = { 110 + i, 1 } end
		for i = 0, 3 do D.makes[110 + i] = { 9011 + i, 1 } end
		fx.ah[114] = 10
		R.Reset()
		T.eq(R.Cost(9014).total, 10)
		T.eq(R.Cost(9011).total, 10, "three crafts down")
		T.eq(R.Cost(9010).unknown, 1, "four crafts down: past the depth")
		fx.done()
	end,
	money_short = function()
		local fx = F.load()
		local m = fx.ns.Reagents.MoneyShort
		T.eq(m(35), "35c"); T.eq(m(4520), "45s 20c"); T.eq(m(4500), "45s"); T.eq(m(12035), "1g 20s")
		T.eq(m(12060), "1g 21s", "silver precision from a gold"); T.eq(m(10020), "1g"); T.eq(m(1234567), "123g")
		T.eq(m(0), "0c"); T.eq(m(49.6), "50c")
		fx.done()
	end,
	-- Sources > Crafting: "Tailoring 50 · mats 5s+, 1 unknown" on the row; the hover's Materials block
	row_and_tooltip = function()
		local fx = load()
		local ns, U = fx.ns, fx.U
		local row = U.rows(fx.p.detail)[1]
		T.eq(row.d.c.inst.id, fx.craftId)
		T.ok(row.item.sub.text:find("Tailoring 50 · ", 1, true), row.item.sub.text)
		T.ok(row.item.sub.text:find("mats 5s+, 1 unknown", 1, true), row.item.sub.text)
		row.scripts.OnEnter(row)
		local tip = table.concat(U.tip.lines, "\n")
		local want = {
			"Materials",
			"  2 x Mat101 (have 3) = 150c each = 300c vendor",
			"  4 x Mat102 = 50c each = 200c from materials",
			"    made from 4 Mat106 (AH), makes 2",
			"  1 x Mat104 = no price",
			"  Total = at least 500c (1 without a price)",
			"No price yet: a scan at the auction house (Auctionator/TSM) fills them in.",
		}
		for _, l in ipairs(want) do T.ok(tip:find(l, 1, true), "missing " .. l .. " in\n" .. tip) end
		T.ok(tip:find("Score", 1, true) < tip:find("Materials", 1, true), "after the PoleSim lines")
		T.ok(tip:find("^<item ", 1) ~= nil, "the game's item tooltip first")
		-- every price: "about"; no price addon: the install hint
		fx.ah[104] = 1234
		_G.Auctionator = nil
		fx.vendor[106] = { { type = "vendor", npc = 8, cost = 25 } }
		fx.vendor[104] = { { type = "vendor", npc = 8, cost = 1234 } }
		ns.Window.Refresh()
		row = U.rows(fx.p.detail)[1]
		T.ok(row.item.sub.text:find("mats ~17s 34c", 1, true), row.item.sub.text)
		row.scripts.OnEnter(row)
		tip = table.concat(U.tip.lines, "\n")
		T.ok(tip:find("  Total = about 1734c", 1, true), tip)
		T.ok(tip:find("Install Auctionator (or TSM) for auction prices of the materials.", 1, true), tip)
		T.ok(tip:find("made from 4 Mat106 (vendor), makes 2", 1, true), tip)
		fx.done()
	end,
	-- a non-crafted row: no Materials block; a crafted item with no shipped materials: none either
	no_block_without_data = function()
		local fx = load()
		local ns, U = fx.ns, fx.U
		ns.TabSources.view.kind, ns.TabSources.view.group = "quest", nil
		ns.Window.Refresh()
		local rows = U.rows(fx.p.detail)
		rows[2].scripts.OnEnter(rows[2])
		T.ok(not table.concat(U.tip.lines, "\n"):find("Materials", 1, true))
		ns.TabSources.view.kind, ns.TabSources.view.group = "crafted", nil
		ns.Window.Refresh()
		rows = U.rows(fx.p.detail)
		T.ok(not rows[2].item.sub.text:find("mats", 1, true), "no shipped materials: no tag")
		rows[2].scripts.OnEnter(rows[2])
		T.ok(not table.concat(U.tip.lines, "\n"):find("Materials", 1, true))
		fx.done()
	end,
	-- a material the client hasn't loaded: asked for once, "item N (loading)", redrawn when it arrives
	loading_names = function()
		local fx = load()
		local ns, U = fx.ns, fx.U
		local loaded, asked = {}, {}
		_G.C_Item = {
			IsItemDataCachedByID = function(id) return id >= 1000 or loaded[id] == true end,
			RequestLoadItemDataByID = function(id) asked[id] = (asked[id] or 0) + 1 end,
			GetItemNameByID = function(id) return (id >= 1000 or loaded[id]) and ("Mat" .. id) or nil end,
		}
		_G.GetItemInfo = function() return nil end
		local row = U.rows(fx.p.detail)[1]
		row.scripts.OnEnter(row)
		local tip = table.concat(U.tip.lines, "\n")
		T.ok(tip:find("2 x item 101 (loading)", 1, true), tip)
		T.eq(asked[101], 1)
		row.scripts.OnEnter(row)
		T.eq(asked[101], 1, "asked once a session")
		loaded[101] = true
		ns._frame.scripts.OnEvent(ns._frame, "GET_ITEM_INFO_RECEIVED", 101, true)
		tip = table.concat(U.tip.lines, "\n")
		T.ok(tip:find("2 x Mat101", 1, true), "redrawn with the name: " .. tip)
		T.eq(ns.Reagents.IsWaiting(101), false)
		fx.done()
	end,
	-- the cost tag fits: whole at the default size, shortened or dropped when narrow; nothing cut anywhere
	layout_fit = function()
		local fx = load()
		local ns, U = fx.ns, fx.U
		fx.ah[104] = 120000 -- a wide total: 12g 5s
		ns.Window.Refresh()
		local f = _G.PoleSimGearFrame
		for _, size in ipairs({ { 980, 600 }, { 780, 500 }, { 1300, 760 } }) do
			resize(f, size[1], size[2])
			ns.Window.Refresh()
			local rows = U.rows(fx.p.detail, 12)
			for _, r in ipairs(rows) do -- (long item names are cut by the client at the least size: not ours)
				T.ok(U.textWidth(r.item.sub.text, 10) <= r.item.sub.w, size[1] .. " cut: " .. r.item.sub.text)
			end
			local sub = rows[1].item.sub.text
			T.ok(sub:find("Tailoring 50", 1, true), "the profession always stays: " .. sub)
			if size[1] >= 980 then T.ok(sub:find("Tailoring 50 · |c%x+mats ~12g 5s|r$"), size[1] .. " whole: " .. sub) end
		end
		fx.done()
	end,
	-- Slot Upgrades and the Gear Plan show the tag on a crafted row too (one helper), and the hover's block
	slot_and_plan_rows = function()
		local fx = load()
		local ns, U = fx.ns, fx.U
		local d = U.rows(fx.p.detail)[1].d
		ns.Window.OpenSlot(d.slot.key)
		fx.settle()
		local p = ns.Window.Panel("slot")
		local found
		for _, r in ipairs(U.rows(p.list, 40)) do
			if r.d and r.d.c and r.d.c.inst.id == fx.craftId then found = r end
		end
		T.ok(found, "the crafted item in Slot Upgrades")
		T.ok(found.item.sub.text:find("Crafted: Tailoring 50  |c%x+mats 5s%+, 1 unknown|r"), found.item.sub.text)
		found.scripts.OnEnter(found)
		T.ok(table.concat(U.tip.lines, "\n"):find("  Total = at least 500c", 1, true))
		ns.Plan.Set(ns.Context.Get().spec, d.slot.key, d.c.inst)
		ns.Window.SetTab("plan")
		fx.settle()
		local plan = ns.Window.Panel("plan")
		local prow
		for _, r in ipairs(U.rows(plan.list, 20)) do
			if r.plan and r.plan.name.text and r.plan.name.text:find(d.c.inst.name, 1, true) then prow = r end
		end
		T.ok(prow, "the pick in the Gear Plan")
		T.ok(prow.plan.sub.text:find("5s+", 1, true), "the tag (short in the narrower column): " .. tostring(prow.plan.sub.text))
		T.ok(U.textWidth(prow.plan.sub.text, 10) <= prow.plan.sub.w, prow.plan.sub.text)
		fx.done()
	end,
}
