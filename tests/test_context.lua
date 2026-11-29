local T = require("t")
local FILES = { "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua", "Score.lua", "Bands.lua",
	"Spec.lua", "Equip.lua", "Context.lua" }
-- Context is client glue (checked in game); offline only its shape with nothing worn.
return {
	mage = function()
		local ns = T.addon(FILES)
		require("wow").class = { "Mage", "MAGE", 8 }
		_G.GetInventoryItemLink = function() return nil end
		ns.char = { spec = "auto" }
		local ctx = ns.Context.Get()
		T.eq(ctx.cls, "mage"); T.eq(ctx.spec, "frost"); T.eq(ctx.specSource, "default")
		T.eq(ctx.ref, "spFrost"); T.eq(ctx.classBit, 128)
		ns.char.spec = "arcane"
		ns.Fire("STATE", "SPEC")
		T.eq(ns.Context.Get().ref, "spArcane")
	end,
	-- A class with no shipped weights: one chat line at login, then nothing (no context, no errors).
	-- (Every class has a ready spec since 0.7.0: warriors without their weapon-model bands stand in.)
	unsupported_class = function()
		local ns = T.addon(FILES)
		for _, s in pairs(ns.DATA.specs.warrior) do s.weaponModel = nil end
		require("wow").class = { "Warrior", "WARRIOR", 1 }
		local said = {}
		ns.Print = function(...) said[#said + 1] = table.concat({ ... }, " ") end
		T.eq(ns.Context.ClassKey(), nil)
		T.eq(ns.Context.Get(), nil)
		ns._frame.scripts.OnEvent(ns._frame, "PLAYER_LOGIN")
		ns._frame.scripts.OnEvent(ns._frame, "PLAYER_LOGIN")
		T.eq(#said, 1)
		T.eq(said[1], "Warrior isn't supported yet")
		T.eq(ns.Context.Unsupported(), "Warrior isn't supported yet")
	end,
	supported_class_says_nothing = function()
		local ns = T.addon(FILES)
		local said = 0
		ns.Print = function() said = said + 1 end
		ns._frame.scripts.OnEvent(ns._frame, "PLAYER_LOGIN")
		T.eq(said, 0)
		T.eq(ns.Context.Unsupported(), nil)
	end,
	-- No weights or no band for this class/spec/level: the outcome is kept until STATE too.
	no_band_cached = function()
		local ns = T.addon(FILES)
		_G.GetInventoryItemLink = function() return nil end
		ns.char = { spec = "auto" }
		local calls = 0
		ns.Bands.For = function() calls = calls + 1 return nil end
		T.eq(ns.Context.Get(), nil); T.eq(ns.Context.Get(), nil)
		T.eq(calls, 1)
		ns.Fire("STATE", "PLAYER_LEVEL_UP", 21)
		T.eq(ns.Context.Get(), nil)
		T.eq(calls, 2)
	end,
	get = function()
		local ns = T.addon(FILES)
		_G.GetInventoryItemLink = function() return nil end
		ns.char = { spec = "auto" }
		local ctx = ns.Context.Get()
		T.eq(ctx.cls, "priest"); T.eq(ctx.spec, "shadow"); T.eq(ctx.specSource, "default")
		T.eq(ctx.level, 20); T.eq(ctx.lo, 20); T.eq(ctx.band.upTo, 29); T.eq(ctx.ref, "spShadow")
		T.eq(ctx.faction, "H"); T.eq(ctx.classBit, 16); T.eq(ctx.raceBit, 16)
		T.eq(next(ctx.worn), nil)
		T.eq(ns.Context.Get(), ctx, "cached")
		local changed = false
		ns.On("SCORES_CHANGED", function() changed = true end)
		ns.Fire("STATE", "PLAYER_LEVEL_UP", 30)
		T.ok(changed)
		T.eq(ns.Context.Get().band.upTo, 39)
		T.eq(ns.Context.At(60).band.upTo, 60)
		T.eq(ns.Context.At(nil), nil)
	end,
	-- Skyborne (ChrRaces 95 High Order, Alliance; 96 Windshaper, Horde) has the Codex's race-mask bits
	-- 2^32 / 2^33, not 1 << (id - 1) (which overflows); a race with no known bit gets none (never excluded).
	race_bits = function()
		local ns = T.addon(FILES)
		_G.GetInventoryItemLink = function() return nil end
		ns.char = { spec = "auto" }
		local R = ns.Context.RaceBit
		T.eq(R(5, "Scourge", "Horde"), 16); T.eq(R(1, "Human", "Alliance"), 1); T.eq(R(8, "Troll", "Horde"), 128)
		T.eq(R(95, "Skyborne", "Alliance"), 2 ^ 32); T.eq(R(96, "Skyborne", "Horde"), 2 ^ 33)
		T.eq(R(nil, "Skyborne", "Horde"), 2 ^ 33, "by the race file and faction")
		T.eq(R(70, "Dracthyr", "Alliance"), nil, "unknown race: no bit")
		_G.UnitRace = function() return "Windshaper Skyborne", "Skyborne", 96 end
		T.eq(ns.Context.Get().raceBit, 2 ^ 33)
	end,
	-- GET_ITEM_INFO_RECEIVED fires for every item the client loads: only a worn item that was not
	-- loaded yet scores again.
	item_info_for_pending_items_only = function()
		local ns = T.addon(FILES)
		ns.char = { spec = "auto" }
		_G.GetInventoryItemLink = function(_, slot) return slot == 7 and "|Hitem:6540::::::::18|h[x]|h" or nil end
		local loaded = false
		ns.Live = { Instance = function(link)
			if not loaded then return nil, "pending" end
			return ns.Score.Instance(ns.Items.Get(tonumber(link:match("item:(%d+)"))))
		end }
		local ctx = ns.Context.Get()
		T.eq(ctx.worn[7], nil)
		local fired = 0
		ns.On("SCORES_CHANGED", function() fired = fired + 1 end)
		ns._frame.scripts.OnEvent(ns._frame, "GET_ITEM_INFO_RECEIVED", 1234, true)
		T.eq(fired, 0, "another item"); T.eq(ns.Context.Get(), ctx)
		loaded = true
		ns._frame.scripts.OnEvent(ns._frame, "GET_ITEM_INFO_RECEIVED", 6540, true)
		T.eq(fired, 1)
		T.ok(ns.Context.Get().worn[7], "scored once loaded")
		ns._frame.scripts.OnEvent(ns._frame, "GET_ITEM_INFO_RECEIVED", 6540, true)
		T.eq(fired, 1, "no longer pending")
	end,
	-- The spec is read from the talents again only when talents change (or the player picks one).
	spec_cached_until_talents_change = function()
		local ns = T.addon(FILES)
		ns.char = { spec = "auto" }
		_G.GetInventoryItemLink = function() return nil end
		local detect, calls = ns.Spec.Detect, 0
		ns.Spec.Detect = function(...) calls = calls + 1 return detect(...) end
		ns.Context.Get()
		T.eq(calls, 1)
		ns.Fire("STATE", "PLAYER_EQUIPMENT_CHANGED")
		ns.Fire("STATE", "PLAYER_LEVEL_UP", 21)
		ns.Context.Get()
		T.eq(calls, 1, "equipment and level keep the spec")
		for i, e in ipairs({ "TRAIT_CONFIG_UPDATED", "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "SPEC" }) do
			ns.Fire("STATE", e)
			ns.Context.Get()
			T.eq(calls, 1 + i, e)
		end
		ns.char.spec = "holy"
		ns.Fire("STATE", "SPEC")
		T.eq(ns.Context.Get().spec, "holy")
	end,
	-- Talents not readable yet at the first read after login: the default is not kept; a short timer
	-- reads them again (a few times at most) and rescoring follows once a spec is found.
	spec_retried_when_talents_unreadable = function()
		local W = require("wow")
		local ns = T.addon(FILES)
		ns.char = { spec = "auto" }
		_G.GetInventoryItemLink = function() return nil end
		local found, calls = nil, 0
		ns.Spec.Detect = function() calls = calls + 1 return found end
		T.eq(ns.Context.Get().specSource, "default")
		T.eq(#W.timers, 1, "a retry is queued")
		ns.Context.Get()
		T.eq(#W.timers, 1, "only one at a time")
		local changed = 0
		ns.On("SCORES_CHANGED", function() changed = changed + 1 end)
		W.flush()
		T.eq(changed, 0, "still nothing: no rescoring")
		T.eq(#W.timers, 1, "tries again")
		found = "holy"
		W.flush()
		T.eq(changed, 1, "found: scores change")
		local ctx = ns.Context.Get()
		T.eq(ctx.spec, "holy"); T.eq(ctx.specSource, "talents")
		T.eq(#W.timers, 0, "no more retries")
	end,
	spec_retries_are_bounded = function()
		local W = require("wow")
		local ns = T.addon(FILES)
		ns.char = { spec = "auto" }
		_G.GetInventoryItemLink = function() return nil end
		ns.Spec.Detect = function() return nil end -- a character with no talent points
		ns.Context.Get()
		for _ = 1, 10 do W.flush() end
		T.eq(#W.timers, 0, "gives up")
		T.eq(ns.Context.Get().specSource, "default")
		ns.Fire("STATE", "PLAYER_ENTERING_WORLD")
		ns.Context.Get()
		T.eq(#W.timers, 1, "entering the world tries again")
	end,
	-- Weapon swap (Options ownedBase, on by default): ctx.worn's weapons are the best set owned, bags
	-- included (a druid wearing a healing staff with a better mace in the bags: the mace); ctx.equipped
	-- keeps what is worn. Off -> the worn staff. Bag changes are checked once per burst, after
	-- OWNED_DELAY, and rescore only when the owned base's weapons change.
	owned_weapons = function()
		local W = require("wow")
		local ns = T.addon({ "Core.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua", "Score.lua",
			"Bands.lua", "Spec.lua", "Equip.lua", "Live.lua", "Context.lua", "Options.lua", "Sources.lua", "Browser.lua" })
		local savedItem, savedContainer = _G.C_Item, _G.C_Container
		W.class = { "Druid", "DRUID", 11 }
		W.level = 30
		_G.PoleSimGearDB, _G.PoleSimGearCharDB = {}, {}
		ns._frame.scripts.OnEvent(ns._frame, "ADDON_LOADED", "PoleSimGear")
		-- items: id -> { name, equipLoc, classID, subclassID, sp, minLevel }
		local ITEMS = {
			[990001] = { "Staff of Lore", "INVTYPE_2HWEAPON", 2, 10, 5 },
			[990002] = { "Mace", "INVTYPE_2HWEAPON", 2, 5, 30 },
			[990003] = { "Greatsword", "INVTYPE_2HWEAPON", 2, 8, 90 }, -- druids can't use swords
			[990004] = { "Cloth Belt", "INVTYPE_WAIST", 4, 1, 3 },
			[990005] = { "Big Mace", "INVTYPE_2HWEAPON", 2, 5, 90, 31 }, -- required level 31
		}
		local function link(id) return "|cff1eff00|Hitem:" .. id .. "::::::::30|h[" .. ITEMS[id][1] .. "]|h|r" end
		_G.C_Item = {
			GetItemInfo = function(l)
				local d = ITEMS[tonumber(l:match("item:(%d+)"))]
				return d[1], l, 2, 30, d[6] or 25, "", "", 1, d[2], 134, 0, d[3], d[4]
			end,
			GetItemStats = function(l) return { ITEM_MOD_SPELL_POWER_SHORT = ITEMS[tonumber(l:match("item:(%d+)"))][5] } end,
			GetItemInfoInstant = function(l)
				local id = tonumber(l:match("item:(%d+)"))
				return id, "", "", ITEMS[id][2]
			end,
		}
		_G.GetInventoryItemLink = function(_, slot) return slot == 16 and link(990001) or nil end
		local bag = { link(990002), link(990004) }
		_G.C_Container = {
			GetContainerNumSlots = function(b) return b == 0 and 6 or 0 end,
			GetContainerItemInfo = function(b, s) return b == 0 and bag[s] and { hyperlink = bag[s] } or nil end,
		}
		local C = ns.Context
		T.eq(ns.Options.Get("ownedBase"), true, "on by default")
		local ctx = C.Get()
		T.eq(ctx.cls, "druid")
		T.eq(ctx.equipped[16].inst.name, "Staff of Lore", "equipped: what is worn")
		T.eq(ctx.worn[16].inst.name, "Mace", "the comparison base: the mace in the bags"); T.eq(ctx.worn[16].bag, true)
		T.eq(ctx.baseKey, "990002:0b/-")
		T.eq(C.At(32).worn[16].inst.name, "Mace", "coming levels too")
		T.eq(C.At(32).equipped[16].inst.name, "Staff of Lore")
		T.eq(C.BaseWithout(link(990002))[16].inst.name, "Staff of Lore", "the mace itself is compared with the staff")
		-- the option off: the worn staff (a STATE on the switch)
		local changed = 0
		ns.On("SCORES_CHANGED", function() changed = changed + 1 end)
		ns.Options.Set("ownedBase", false)
		T.eq(changed, 1)
		T.eq(C.Get().worn[16].inst.name, "Staff of Lore"); T.eq(C.Get().worn, C.Get().equipped)
		ns.Options.Set("ownedBase", true)
		T.eq(C.Get().worn[16].inst.name, "Mace")
		changed = 0
		-- bag bursts: one check after the delay; an unrelated change (a belt moved) does not rescore
		W.timers = {}
		bag[3] = link(990004)
		for _ = 1, 4 do ns._frame.scripts.OnEvent(ns._frame, "BAG_UPDATE_DELAYED") end
		T.eq(#W.timers, 1, "one check per burst")
		W.flush()
		T.eq(changed, 0, "the base did not change")
		-- unusable weapons in the bags change nothing: a sword, a mace for level 31
		bag[4], bag[5] = link(990003), link(990005)
		ns._frame.scripts.OnEvent(ns._frame, "BAG_UPDATE_DELAYED")
		W.flush()
		T.eq(changed, 0, "unusable: ignored")
		-- the mace leaves the bags (sold, banked): one rescore, back to the staff
		bag[1] = nil
		ns._frame.scripts.OnEvent(ns._frame, "BAG_UPDATE_DELAYED")
		W.flush()
		T.eq(changed, 1, "the base changed: rescore")
		T.eq(C.Get().worn[16].inst.name, "Staff of Lore")
		-- the option off: bag events are not even checked
		ns.Options.Set("ownedBase", false)
		W.timers = {}
		ns._frame.scripts.OnEvent(ns._frame, "BAG_UPDATE_DELAYED")
		T.eq(#W.timers, 0)
		_G.C_Item, _G.C_Container, W.level = savedItem, savedContainer, 20
	end,
	-- Best suffixes are kept per item and band until the scores change.
	best_suffix_cached = function()
		local ns = T.addon(FILES)
		local w = ns.DATA.specs.priest.shadow.bands[1].w
		local it = ns.Items.Get(6540)
		local a = ns.Score.BestSuffix(it, w, "priest", "gear")
		T.eq(ns.Score.BestSuffix(it, w, "priest", "gear"), a, "cached")
		local w2 = ns.DATA.specs.priest.shadow.bands[2].w
		T.ok(ns.Score.BestSuffix(it, w2, "priest", "gear") ~= a, "per band")
		ns.Fire("STATE", "PLAYER_LEVEL_UP", 30)
		T.ok(ns.Score.BestSuffix(it, w, "priest", "gear") ~= a, "cleared with the scores")
	end,
}
