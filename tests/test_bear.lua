-- PoleSim's Feral bear tank ("bear", website 'Feral Druid (tank)'): a hand-picked druid spec (Spec.EXTRA).
-- It has the same Feral tree as the cat build, so the talents always name "feral"; only Settings > Spec
-- or /psg spec selects it, and the choice sticks. Lit up by its data (like every melee spec, once its
-- bands carry weaponModel); shipped since 0.7.24. The tests remove the shipped bear to check the
-- no-weights path and add a fixture copy (Feral's bands, Stamina doubled) to tell the two specs apart.
local T = require("t")
local F = require("winfix")
local FILES = { "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua", "Score.lua", "Bands.lua",
	"Spec.lua", "Equip.lua", "Live.lua", "Context.lua" }

local function copy(t)
	if type(t) ~= "table" then return t end
	local o = {}
	for k, v in pairs(t) do o[k] = copy(v) end
	return o
end

-- The bear's fixture bands: Feral's with Stamina doubled (any difference tells the two apart).
local function withBear(ns)
	local bear = copy(ns.DATA.specs.druid.feral)
	bear.uncertain = true
	for _, b in ipairs(bear.bands) do b.w.sta = (b.w.sta or 0) * 2 + 1 end
	ns.DATA.specs.druid.bear = bear
	return bear
end

local function addon()
	local ns = T.addon(FILES)
	require("wow").class = { "Druid", "DRUID", 11 }
	_G.GetInventoryItemLink = function() return nil end
	ns.char = { spec = "auto" }
	ns.Print = function() end
	return ns
end

return {
	-- Not in the talent columns; offered after them only when its weights ship.
	keys_and_titles = function()
		local ns = addon()
		local S = ns.Spec
		T.eq(table.concat(S.ORDER.druid, ","), "balance,feral,restoration", "the columns are unchanged")
		T.eq(table.concat(S.EXTRA.druid, ","), "bear")
		local shipped = ns.DATA.specs.druid.bear
		T.ok(shipped and shipped.weaponModel and shipped.uncertain, "the bear ships with weapon-model bands, marked uncertain")
		T.eq(shipped.ref, "str")
		T.eq(table.concat(S.Keys("druid"), ","), "balance,feral,restoration,bear", "shipped: offered after the columns")
		ns.DATA.specs.druid.bear = nil -- an older data file without it
		T.eq(table.concat(S.Keys("druid"), ","), "balance,feral,restoration", "no weights: not offered")
		T.ok(not S.Supported("druid", "bear"))
		withBear(ns)
		T.eq(table.concat(S.Keys("druid"), ","), "balance,feral,restoration,bear")
		T.ok(S.Supported("druid", "bear"))
		ns.DATA.specs.druid.bear.weaponModel = nil -- a melee spec waits for its weapon-model bands
		T.ok(not S.Supported("druid", "bear"))
		T.eq(S.Title("druid", "bear"), "Feral (tank)"); T.eq(S.Title("druid", "feral"), "Feral (cat)")
		T.eq(S.Title("druid", "balance"), "Balance"); T.eq(S.Title("paladin", "protection"), "Protection")
		T.eq(S.Title("priest", nil), "")
	end,
	-- The talents never pick it (any points, any column names); a choice of it sticks over Feral talents.
	never_detected_choice_sticks = function()
		local ns = addon()
		withBear(ns)
		local S = ns.Spec
		T.eq(S.Pick({ 7, 34, 10 }, { "Balance", "Feral Combat", "Restoration" }, "druid"), "feral")
		T.eq(S.Pick({ 0, 0, 0, 51 }, nil, "druid"), nil, "no fourth column")
		S.Detect = function() return "feral", { 7, 34, 10 } end
		T.eq(S.Current("druid"), "feral")
		ns.char.spec = "bear"
		local key, source = S.Current("druid")
		T.eq(key, "bear"); T.eq(source, "chosen")
		local ctx = ns.Context.Get()
		T.eq(ctx.spec, "bear"); T.eq(ctx.specSource, "chosen")
		T.ok(ctx.w.sta ~= select(1, ns.Bands.For("druid", "feral", ctx.level)).w.sta, "the bear's weights, not the cat's")
		-- weights gone (e.g. an older data file): the choice falls back to the talents, no error
		ns.DATA.specs.druid.bear = nil
		T.eq(S.Current("druid"), "feral")
	end,
	-- /psg spec bear picks it (and lists it); refused while it has no weights.
	slash_spec = function()
		local ns = addon()
		ns.Context = { ClassKey = function() return "druid" end, SpecUnsupported = function() return nil end }
		local said
		ns.Print = function(...) said = table.concat({ ... }, " ") end
		ns.DATA.specs.druid.bear = nil -- an older data file without it
		SlashCmdList.POLESIMGEAR("spec bear")
		T.eq(ns.char.spec, "auto", "no bear weights: not chosen")
		withBear(ns)
		SlashCmdList.POLESIMGEAR("spec bear")
		T.eq(ns.char.spec, "bear")
		T.ok(said:find("spec bear (chosen)", 1, true), said)
		T.ok(said:find("auto|balance|feral|restoration|bear", 1, true), said)
	end,
	-- Settings > Spec and the Weights tab offer "Feral (tank)" after "Feral (cat)"; picking it sets the choice.
	settings_dropdown = function()
		local fx = F.load({ cls = "druid" })
		local ns, U = fx.ns, fx.U
		withBear(ns)
		fx.open()
		local p = fx.tab("settings")
		local items = U.menu(p.spec)
		local texts = {}
		for i, it in ipairs(items) do texts[i] = it.text end
		T.eq(table.concat(texts, ","), "Automatic (talents),Balance,Feral (cat),Restoration,Feral (tank)")
		local fired
		ns.On("STATE", function(event) fired = event end)
		items[5].select()
		T.eq(ns.char.spec, "bear"); T.eq(fired, "SPEC")
		T.eq(PoleSimGearCharDB.spec, "bear", "saved per character")
		fx.done()
	end,
	-- Scored as the tank: the header, the Weights tab (radios, uncertain note) fit at every window size.
	weights_tab = function()
		local fx = F.load({ cls = "druid", spec = "bear", char = { spec = "bear" }, setup = withBear })
		local f = fx.open()
		T.ok(f.header.spec.text:find("Feral (tank)", 1, true), f.header.spec.text)
		local p = fx.tab("weights")
		local labels = {}
		for i, b in ipairs(p.radios) do labels[i] = b.spec end
		T.eq(table.concat(labels, ","), "auto,balance,feral,restoration,bear")
		T.ok(fx.U.texts(p):find("Feral (tank)", 1, true), fx.U.texts(p))
		T.ok(p.note.text:find("Tank weights are less certain", 1, true), p.note.text)
		for _, size in ipairs({ { 980, 600 }, { 780, 500 }, { 1300, 760 } }) do
			f:SetSize(size[1], size[2])
			if f.scripts.OnSizeChanged then f.scripts.OnSizeChanged(f, size[1], size[2]) end
			p = fx.tab("weights")
			local cut = fx.U.overflows(p)
			T.eq(#cut, 0, size[1] .. ": " .. table.concat(cut, ", "))
		end
		fx.done()
	end,
}
