local T, wow = require("t"), require("wow")
local function check(state, run)
	local ns = T.addon({ "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua",
		"Score.lua", "Bands.lua", "Spec.lua", "Equip.lua", "Live.lua", "Browser.lua", "Context.lua", "Tooltip.lua", "Arrows.lua" })
	local oldLink, oldID, oldClass, oldLevel = GetInventoryItemLink, GetInventoryItemID, wow.class, wow.level
	wow.class, wow.level = { "Paladin", "PALADIN", 2 }, 38
	ns.char, ns.db = { spec = "protection", mode = "dungeon_tank", offSpec = "holy", offMode = "dungeon_heal" }, {}
	GetInventoryItemID = function(_, slot) if slot == 5 and state ~= "empty" then return 7759 end end
	GetInventoryItemLink = function(_, slot) if slot == 5 and state ~= "empty" and state ~= "link" then return "item:7759" end end
	ns.Live.Client.Info = function(link)
		if link == "item:7759" then
			if state == "info" then return end
			return "INVTYPE_CHEST", 33, 4, 3
		end
		return "INVTYPE_ROBE", 38, 4, 1
	end
	ns.Live.Client.Stats = function(link)
		if link ~= "item:7759" then return { RESISTANCE0_NAME = 62, ITEM_MOD_STAMINA_SHORT = 20 } end
		return { RESISTANCE0_NAME = state ~= "partial" and 245 or nil, ITEM_MOD_STRENGTH_SHORT = 12, ITEM_MOD_STAMINA_SHORT = 12 }
	end
	local ok, err = pcall(run, ns, function() state = "ready" end)
	GetInventoryItemLink, GetInventoryItemID, wow.class, wow.level = oldLink, oldID, oldClass, oldLevel
	if not ok then error(err) end
end
local robe = "item:10762"
local function checkLoadedChest(ns)
	local ctx = ns.Context.Get()
	local chest = ns.Score.Instance(ns.Items.Get(7759))
	T.eq(ctx.worn[5].inst.id, chest.id)
	T.near(ctx.worn[5].score, ns.Score.Score(chest, ctx.w, ctx.cls, "gear"))
	T.eq(ns.Arrows.Verdict(robe), false)
end
return {
	pending_info = function()
		check("info", function(ns, ready)
			local up, _, cmp, waiting = ns.Arrows.Verdict(robe)
			T.eq(up, false); T.ok(waiting); T.eq(cmp, nil)
			T.eq(ns.Arrows.OtherVerdict(robe), false)
			ready(); ns._frame.scripts.OnEvent(ns._frame, "GET_ITEM_INFO_RECEIVED", 7759, true)
			checkLoadedChest(ns)
		end)
	end,
	missing_link = function()
		check("link", function(ns, ready)
			T.eq(ns.Arrows.Verdict(robe), false)
			ready(); wow.flush()
			checkLoadedChest(ns)
		end)
	end,
	partial_stats = function()
		check("partial", function(ns, ready)
			T.eq(ns.Arrows.Verdict(robe), false)
			local inst = ns.Context.Get().worn[5].inst
			T.eq(inst.armor, 245); T.ok(inst.filled.armor)
			ready(); wow.flush(); T.eq(ns.Context.Get().worn[5].inst.filled.armor, nil)
		end)
	end,
	paired_slots_and_bounded_retries = function()
		check("info", function(ns)
			GetInventoryItemLink = function(_, slot) if slot == 12 or slot == 17 then return "item:7759" end end
			GetInventoryItemID = function() end
			local retries = 0
			ns.On("STATE", function(event) if event == "WORN_RETRY" then retries = retries + 1 end end)
			for i = 1, 10 do
				ns.Context.Get()
				T.ok(ns.Context.WornPending(11)); T.ok(ns.Context.WornPending(17))
				T.ok(not ns.Context.WornPending(20)); T.ok(not ns.Context.WornPending(12))
				wow.flush()
			end
			T.ok(retries > 0 and retries < 10)
		end)
	end,
	explicit_armor_wins = function()
		check("ready", function(ns)
			for _, value in ipairs({ 0, 200 }) do
				local _, armor, _, filled = ns.Live.Stats({ RESISTANCE0_NAME = value }, ns.Items.Get(7759))
				T.eq(armor, value); T.eq(filled.armor, nil)
			end
		end)
	end,
	empty_is_an_upgrade = function() check("empty", function(ns) T.ok(ns.Arrows.Verdict(robe)) end) end,
}
