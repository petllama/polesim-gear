-- Dual spec and the equip prompt: a new bag item that is an upgrade only for the other spec asks
-- nothing; one chat line per item says to keep it for the other spec.
local T = require("t")
local F = require("winfix")

local LOC = { [1] = "INVTYPE_HEAD" }
local function setup(withOther)
	local w = { [1] = { inst = { id = 900, inv = 1, name = "w900", stats = {} }, score = 1 } }
	local fx = F.load({ worn = w })
	local ns = fx.ns
	local bags = { [0] = {} }
	_G.C_Container = {
		GetContainerNumSlots = function(bag) return bags[bag] and 16 or 0 end,
		GetContainerItemInfo = function(bag, slot)
			local e = bags[bag] and bags[bag][slot]
			if not e then return nil end
			return { hyperlink = e.link, itemID = tonumber(e.link:match("item:(%d+)")), stackCount = 1 }
		end,
	}
	_G.ItemLocation = {
		CreateFromBagAndSlot = function(_, bag, slot) return { bag = bag, slot = slot } end,
		CreateFromEquipmentSlot = function(_, s) return { equip = s } end,
	}
	_G.C_Item = {
		DoesItemExist = function(loc)
			if loc.equip then return fx.U.equipped[loc.equip] ~= nil end
			return bags[loc.bag] and bags[loc.bag][loc.slot] ~= nil
		end,
		GetItemGUID = function(loc)
			if loc.equip then return "worn-" .. loc.equip end
			return bags[loc.bag][loc.slot].guid
		end,
		GetItemInfoInstant = function(link) return tonumber(link:match("item:(%d+)")), nil, nil, LOC[1], 134400, 4, 1 end,
		EquipItemByName = function() end,
	}
	_G.InCombatLockdown = function() return false end
	-- a healing hat: nothing for Shadow, +30 for the other spec (heal weight 1, nothing owned in the head)
	ns.Live.Instance = function(link)
		return { id = tonumber(link:match("item:(%d+)")), link = link, name = "Healing Hat", inv = 1, c = 4, sc = 1, cm = 0,
			rl = 1, quality = 2, stats = { heal = 30 }, armor = 0, dps = 0 }
	end
	local active = ns.Context.Get()
	local other = { cls = active.cls, spec = "holy", other = true, group = 2, level = active.level, lo = active.lo, band = active.band,
		w = { heal = 1 }, worn = {}, equipped = {}, canDw = false }
	ns.Context.Other = function() return withOther and other or nil end
	local said = {}
	ns.Print = function(s) said[#said + 1] = s end
	local function event(name, ...) ns._frame.scripts.OnEvent(ns._frame, name, ...) fx.settle() end
	_G.IsLoggedIn = function() return true end
	event("PLAYER_LOGIN")
	event("PLAYER_ENTERING_WORLD", true, false)
	local function loot(slot, link)
		bags[0][slot] = { link = link, guid = link .. "-" .. slot }
		event("BAG_UPDATE_DELAYED")
	end
	local function done()
		_G.C_Container, _G.ItemLocation, _G.C_Item = nil, nil, nil
		fx.done()
	end
	return fx, ns, said, loot, done, event
end

return {
	other_spec_upgrade_says_keep_it = function()
		local fx, ns, said, loot, done, event = setup(true)
		T.eq(ns.Arrows.Verdict("item:107"), false, "no upgrade for the active spec")
		loot(1, "item:107")
		local p = ns.Prompt.Frame()
		T.ok(not (p and p:IsShown()), "no equip prompt")
		T.eq(#said, 1, "one chat line")
		T.ok(said[1]:find("item:107", 1, true), said[1])
		T.ok(said[1]:find("is an upgrade for your Holy spec (+30.0)", 1, true), said[1])
		T.ok(said[1]:find("keep it for when you switch", 1, true), said[1])
		event("BAG_UPDATE_DELAYED")
		T.eq(#said, 1, "once per item")
		done()
	end,
	-- The keep-it line is not about equipping: it comes with the equip card switched off too.
	line_with_the_equip_card_off = function()
		local fx, ns, said, loot, done = setup(true)
		ns.Options.Set("askEquip", false)
		loot(1, "item:107")
		T.eq(#said, 1, said[1] or "no line")
		done()
	end,
	no_other_spec_no_line = function()
		local fx, ns, said, loot, done = setup(false)
		loot(1, "item:107")
		T.eq(#said, 0)
		done()
	end,
}
