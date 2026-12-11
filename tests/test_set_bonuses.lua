-- Set Bonuses Phase 2 (Option A: worn-aware marginal set delta; Option B: from-scratch set-bundle BiS optimizer)
local T = require("t")
local F = require("winfix")

local CORE_FILES = {
	"Core.lua", "Options.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua",
	"Items.lua", "Score.lua", "Bands.lua", "Spec.lua", "Equip.lua", "Live.lua", "Context.lua",
	"Tooltip.lua", "Arrows.lua", "Rewards.lua", "Browser.lua", "Plan.lua", "Wishlist.lua", "View.lua", "AH.lua",
}

local function makeInst(id, inv, stats, opts)
	opts = opts or {}
	return {
		id = id,
		name = opts.name or ("Item " .. tostring(id)),
		inv = inv,
		c = opts.c or (inv == 13 or inv == 17 or inv == 21 or inv == 22) and 2 or 4,
		sc = opts.sc or ((inv == 13 or inv == 17 or inv == 21 or inv == 22) and 7 or 2),
		cm = opts.cm or 0,
		rm = opts.rm or 0,
		rl = opts.rl or 55,
		quality = opts.quality or 3,
		unique = opts.unique or false,
		stats = stats or {},
		armor = opts.armor or 0,
		dps = opts.dps or 0,
		weapon = (opts.dps or 0) > 0,
		speed = opts.speed or 0,
		bonus = opts.bonus,
		link = opts.link or ("item:" .. tostring(id)),
	}
end

local function makeRow(inst, score, slotDef, base, kinds)
	kinds = kinds or { dungeon = true }
	local sources = {}
	for k in pairs(kinds) do
		sources[#sources + 1] = { kind = k, text = k, ok = true }
	end
	return {
		c = { id = inst.id, inst = inst, score = score, sources = sources, kinds = kinds, rl = inst.rl or 60 },
		gain = score - (base or 0),
		base = base or 0,
		slot = slotDef,
	}
end

return {
	-- Option A: Score.SetOf, WornSetCounts, ActiveSetBonuses, SetBonusDelta
	option_a_score_primitives = function()
		local ns = T.addon(CORE_FILES)
		local S = ns.Score
		local wFury = { _effectKey = "warrior/fury:dungeon_dps", str = 1, ap = 0.5, hit = 9 }
		local wRogue = { _effectKey = "rogue/combat:dungeon_dps", agi = 1, ap = 0.5, hit = 7.9 }

		-- SetOf accepts numeric id, inst, or { inst = inst }
		local sid, sdef = S.SetOf(15062)
		T.ok(sid)
		T.eq(sdef.name, "Devilsaur Armor")
		local dLegs = makeInst(15062, 7, { ap = 46 }, { name = "Devilsaur Leggings" })
		local dHands = makeInst(15063, 10, { ap = 28 }, { name = "Devilsaur Gauntlets" })
		local nonSetHands = makeInst(999001, 10, { ap = 40 }, { name = "Plain Gloves" })
		T.eq((S.SetOf(dLegs)), sid)
		T.eq((S.SetOf({ inst = dHands, score = 10 })), sid)
		T.eq((S.SetOf(nonSetHands)), nil)

		-- WornSetCounts handles both Context.Worn shape ({ inst, score }) and raw { [slot] = inst }
		local wornCtx = { [7] = { inst = dLegs, score = 23 }, [10] = { inst = dHands, score = 14 } }
		local wornRaw = { [7] = dLegs, [10] = dHands }
		T.eq(S.WornSetCounts(wornCtx)[sid], 2)
		T.eq(S.WornSetCounts(wornRaw)[sid], 2)

		-- ActiveSetBonuses sums unlocked thresholds
		local total, active = S.ActiveSetBonuses({ [sid] = 2 }, wFury)
		T.near(total, 18, 1e-6)
		T.eq(#active, 1)
		T.eq(active[1].id, sid)
		T.eq(active[1].name, "Devilsaur Armor")
		T.eq(active[1].count, 2)
		T.near(active[1].bonus, 18, 1e-6)
		T.eq(#active[1].thresholds, 1)
		T.eq(active[1].thresholds[1].n, 2)

		-- Completing a 2pc threshold -> +bonus and +2pc breakdown part
		local d, parts = S.SetBonusDelta(dHands, { nonSetHands }, { [sid] = 1 }, wFury)
		T.near(d, 18, 1e-6)
		T.eq(#parts, 1)
		T.eq(parts[1][1], "set")
		T.eq(parts[1][2], 2)
		T.eq(parts[1][3], "+2pc Devilsaur Armor")
		T.near(parts[1][4], 18, 1e-4)
		T.near(parts[1][5], 18, 1e-3)

		-- Completing a 4pc threshold (Darkmantle Armor: 4pc = 25.5 for rogue/combat:dungeon_dps)
		local dm4 = makeInst(226828, 5, { agi = 20 }, { name = "Darkmantle Tunic" })
		local dmSid = S.SetOf(dm4)
		T.ok(dmSid)
		local d4, p4 = S.SetBonusDelta(dm4, {}, { [dmSid] = 3 }, wRogue)
		T.near(d4, 25.5, 1e-6)
		T.eq(#p4, 1)
		T.eq(p4[1][2], 4)
		T.eq(p4[1][3], "+4pc Darkmantle Armor")
		T.near(p4[1][5], 25.5, 1e-3)

		-- Breaking a 2pc threshold -> -bonus and -breaks 2pc breakdown part
		local db, pb = S.SetBonusDelta(nonSetHands, { dHands }, { [sid] = 2 }, wFury)
		T.near(db, -18, 1e-6)
		T.eq(#pb, 1)
		T.eq(pb[1][1], "set")
		T.eq(pb[1][2], -2)
		T.eq(pb[1][3], "-breaks 2pc Devilsaur Armor")
		T.near(pb[1][4], -18, 1e-4)
		T.near(pb[1][5], -18, 1e-3)

		-- Swapping a piece of the same set in the same slot -> 0 delta, empty parts
		local dHandsAlt = makeInst(15063, 10, { ap = 30 }, { name = "Devilsaur Gauntlets (alt)", bonus = 123 })
		local ds, ps = S.SetBonusDelta(dHandsAlt, { dHands }, { [sid] = 2 }, wFury)
		T.eq(ds, 0)
		T.eq(#ps, 0)

		-- 2H weapon replacing MH+OH set pieces breaks Dal'Rend's Arms 2pc (-25 for warrior/fury:dungeon_dps)
		local drMh = makeInst(12939, 21, {}, { name = "Dal'Rend's Sacred Charge", dps = 41.4, speed = 2.8 })
		local drOh = makeInst(12940, 22, {}, { name = "Dal'Rend's Tribal Guardian", dps = 37.2, speed = 1.8 })
		local big2h = makeInst(999002, 17, { str = 20 }, { name = "Big Two-Hander", dps = 60, speed = 3.5, sc = 8 })
		local drSid = S.SetOf(drMh)
		T.ok(drSid)
		local d2h, p2h = S.SetBonusDelta(big2h, { drMh, drOh }, { [drSid] = 2 }, wFury)
		T.near(d2h, -25, 1e-6)
		T.eq(#p2h, 1)
		T.eq(p2h[1][2], -2)
		T.eq(p2h[1][3], "-breaks 2pc Dal'Rend's Arms")

		-- WornSetCounts ignores slot 17 when slot 16 is a 2H weapon
		local worn2h = { [16] = { inst = big2h, score = 100 }, [17] = { inst = drOh, score = 30 } }
		T.eq(S.WornSetCounts(worn2h)[drSid], nil)

		-- Score.Score and Score.Parts stay pure (no set bonus mixed into single-item score)
		T.near(S.Score(dHands, wFury, "warrior", "gear"), 14, 1e-6)
		local pureParts = S.Parts(dHands, wFury, "warrior", "gear")
		for _, p in ipairs(pureParts) do T.ok(p[1] ~= "set", "Parts stays pure") end
	end,

	-- Option A: Equip.Compare integration + backwards compatibility without hitCtx
	option_a_equip_compare = function()
		local ns = T.addon(CORE_FILES)
		local S, E = ns.Score, ns.Equip
		local wFury = { _effectKey = "warrior/fury:dungeon_dps", str = 1, ap = 0.5, dps = 1 }
		local dLegs = makeInst(15062, 7, { ap = 46 }, { name = "Devilsaur Leggings" })
		local dHands = makeInst(15063, 10, { ap = 28 }, { name = "Devilsaur Gauntlets" })
		local strongGloves = makeInst(999010, 10, { ap = 40 }, { name = "Strong Gloves" }) -- score 20 vs dHands 14

		-- Wearing 1pc Devilsaur (legs) + Strong Gloves (20): equipping Devilsaur Gauntlets (14) completes 2pc (+18)
		local worn1 = {
			[7] = { inst = dLegs, score = S.Score(dLegs, wFury, "warrior", "gear") },
			[10] = { inst = strongGloves, score = S.Score(strongGloves, wFury, "warrior", "gear") },
		}
		local hitCtx1 = { mode = "dungeon_dps", worn = worn1, wornSetCounts = S.WornSetCounts(worn1) }
		local cmpComplete = E.Compare(dHands, wFury, "warrior", worn1, true, nil, hitCtx1)
		T.near(cmpComplete.score, 14, 1e-6)
		T.near(cmpComplete.base, 20, 1e-6)
		T.near(cmpComplete.setDelta, 18, 1e-6)
		T.near(cmpComplete.gain, (14 - 20) + 18, 1e-6)
		T.eq(#cmpComplete.setParts, 1)
		T.eq(cmpComplete.setParts[1][3], "+2pc Devilsaur Armor")

		-- Backwards compatibility: calling Equip.Compare WITHOUT hitCtx yields 0 set delta
		local cmpNoCtx = E.Compare(dHands, wFury, "warrior", worn1, true, nil)
		T.near(cmpNoCtx.gain, 14 - 20, 1e-6)
		T.eq(cmpNoCtx.setDelta, nil)

		-- Wearing 2pc Devilsaur: equipping Strong Gloves (+6 raw) breaks 2pc (-18) -> net -12
		local worn2 = {
			[7] = { inst = dLegs, score = S.Score(dLegs, wFury, "warrior", "gear") },
			[10] = { inst = dHands, score = S.Score(dHands, wFury, "warrior", "gear") },
		}
		local hitCtx2 = { mode = "dungeon_dps", worn = worn2, wornSetCounts = S.WornSetCounts(worn2) }
		local cmpBreak = E.Compare(strongGloves, wFury, "warrior", worn2, true, nil, hitCtx2)
		T.near(cmpBreak.setDelta, -18, 1e-6)
		T.near(cmpBreak.gain, (20 - 14) - 18, 1e-6)
		T.eq(cmpBreak.setParts[1][3], "-breaks 2pc Devilsaur Armor")

		-- 2H replacing Dal'Rend's MH+OH breaks 2pc (-25)
		local drMh = makeInst(12939, 21, {}, { name = "Dal'Rend's Sacred Charge", dps = 40 })
		local drOh = makeInst(12940, 22, {}, { name = "Dal'Rend's Tribal Guardian", dps = 30 })
		local big2h = makeInst(999011, 17, {}, { name = "Big 2H", dps = 65, sc = 8 }) -- 65 vs 40+15=55 (+10 raw, -25 set = -15)
		local wornDR = {
			[16] = { inst = drMh, score = S.Score(drMh, wFury, "warrior", "mh") },
			[17] = { inst = drOh, score = S.Score(drOh, wFury, "warrior", "oh") },
		}
		local hitCtxDR = { mode = "dungeon_dps", worn = wornDR, wornSetCounts = S.WornSetCounts(wornDR) }
		local cmp2h = E.Compare(big2h, wFury, "warrior", wornDR, true, nil, hitCtxDR)
		T.near(cmp2h.setDelta, -25, 1e-6)
		T.near(cmp2h.gain, (65 - 55) - 25, 1e-6)
		T.eq(cmp2h.setParts[1][3], "-breaks 2pc Dal'Rend's Arms")
	end,

	-- Option A: Tooltip.Lines and Tooltip.BreakdownRows display set bonus parts cleanly
	option_a_tooltip_rendering = function()
		local ns = T.addon(CORE_FILES)
		local S, E, TT = ns.Score, ns.Equip, ns.Tooltip
		local wFury = { _effectKey = "warrior/fury:dungeon_dps", ap = 0.5 }
		local dLegs = makeInst(15062, 7, { ap = 46 }, { name = "Devilsaur Leggings" })
		local dHands = makeInst(15063, 10, { ap = 28 }, { name = "Devilsaur Gauntlets" })
		local strongGloves = makeInst(999010, 10, { ap = 40 }, { name = "Strong Gloves" })

		local worn1 = {
			[7] = { inst = dLegs, score = S.Score(dLegs, wFury, "warrior", "gear") },
			[10] = { inst = strongGloves, score = S.Score(strongGloves, wFury, "warrior", "gear") },
		}
		local ctx1 = {
			cls = "warrior", spec = "fury", mode = "dungeon_dps", level = 60, lo = 60,
			band = { upTo = 60, w = wFury }, ref = "str", w = wFury, worn = worn1,
			wornSetCounts = S.WornSetCounts(worn1),
		}
		local cmpUp = E.Compare(dHands, wFury, "warrior", worn1, true, nil, ctx1)
		local linesUp = TT.Lines(cmpUp, dHands, ctx1, true, false)
		local foundSummary, foundBreakdown = false, false
		for _, l in ipairs(linesUp) do
			if l[1]:find("%+2pc Devilsaur Armor %(%+18%.0%)") then foundSummary = true end
			if l[1] == "  +2pc Devilsaur Armor" and l[2] == "+18.00" then foundBreakdown = true end
		end
		T.ok(foundSummary, "summary line shows +2pc Devilsaur Armor (+18.0)")
		T.ok(foundBreakdown, "Shift breakdown shows +2pc Devilsaur Armor +18.00")

		local rowsUp = TT.BreakdownRows(cmpUp, dHands, ctx1, false)
		local foundCardRow = false
		for _, r in ipairs(rowsUp) do
			if r[1] == "+2pc Devilsaur Armor" and r[2] == "+18.00" then foundCardRow = true end
		end
		T.ok(foundCardRow, "docked card Shift breakdown includes +2pc Devilsaur Armor")

		-- Breaking a set renders -breaks line
		local worn2 = {
			[7] = { inst = dLegs, score = S.Score(dLegs, wFury, "warrior", "gear") },
			[10] = { inst = dHands, score = S.Score(dHands, wFury, "warrior", "gear") },
		}
		local ctx2 = {
			cls = "warrior", spec = "fury", mode = "dungeon_dps", level = 60, lo = 60,
			band = { upTo = 60, w = wFury }, ref = "str", w = wFury, worn = worn2,
			wornSetCounts = S.WornSetCounts(worn2),
		}
		local cmpDown = E.Compare(strongGloves, wFury, "warrior", worn2, true, nil, ctx2)
		local linesDown = TT.Lines(cmpDown, strongGloves, ctx2, true, false)
		local foundBreak = false
		for _, l in ipairs(linesDown) do
			if l[1] == "  -breaks 2pc Devilsaur Armor" and l[2] == "-18.00" then foundBreak = true end
		end
		T.ok(foundBreak, "Shift breakdown shows -breaks 2pc Devilsaur Armor -18.00")
	end,

	-- Option A: Arrows, Rewards, Prompt, AH, and Browser respect marginal set delta
	option_a_consumers_arrows_rewards_prompt_ah_browser = function()
		local ns = T.addon(CORE_FILES)
		local S = ns.Score
		local wFury = { _effectKey = "warrior/fury:dungeon_dps", ap = 0.5 }
		local dLegs = makeInst(15062, 7, { ap = 46 }, { name = "Devilsaur Leggings" })
		local dHands = makeInst(15063, 10, { ap = 28 }, { name = "Devilsaur Gauntlets" })
		local strongGloves = makeInst(999010, 10, { ap = 40 }, { name = "Strong Gloves" })

		-- 1. Arrows: breaking 2pc suppresses green arrow; completing 2pc triggers green arrow
		local worn2 = {
			[7] = { inst = dLegs, score = S.Score(dLegs, wFury, "warrior", "gear") },
			[10] = { inst = dHands, score = S.Score(dHands, wFury, "warrior", "gear") },
		}
		local ctx2 = {
			cls = "warrior", spec = "fury", mode = "dungeon_dps", level = 60, lo = 60,
			band = { upTo = 60, w = wFury, style = "dw" }, w = wFury, worn = worn2, canDw = true,
			wornSetCounts = S.WornSetCounts(worn2),
		}
		local upBreak = ns.Arrows.IsUpgrade(strongGloves, ctx2)
		T.eq(upBreak, false, "breaking 2pc Devilsaur must not show green upgrade arrow")

		local worn1 = {
			[7] = { inst = dLegs, score = S.Score(dLegs, wFury, "warrior", "gear") },
			[10] = { inst = strongGloves, score = S.Score(strongGloves, wFury, "warrior", "gear") },
		}
		local ctx1 = {
			cls = "warrior", spec = "fury", mode = "dungeon_dps", level = 60, lo = 60,
			band = { upTo = 60, w = wFury, style = "dw" }, w = wFury, worn = worn1, canDw = true,
			wornSetCounts = S.WornSetCounts(worn1),
		}
		local upComplete, gainComplete = ns.Arrows.IsUpgrade(dHands, ctx1)
		T.eq(upComplete, true, "completing 2pc Devilsaur triggers upgrade arrow")
		T.near(gainComplete, 12, 1e-6)

		-- 2. Rewards: chooses set-completing Devilsaur Gauntlets over stronger raw-stat gloves
		local links = { ["item:15063"] = dHands, ["item:999010"] = strongGloves }
		ns.Live.Instance = function(link) return links[link] end
		ns.Context.Get = function() return ctx1 end
		_G.GetNumQuestChoices = function() return 2 end
		_G.GetQuestItemInfoLootType = function() return 0 end
		_G.GetQuestItemLink = function(_, i) return i == 1 and "item:999010" or "item:15063" end
		local choices = ns.Rewards.Choices(ctx1)
		local bestIdx, isUp = ns.Rewards.Pick(choices)
		T.eq(bestIdx, 2, "Rewards picks set-completing piece")
		T.eq(isUp, true)
		T.near(choices[2].gain, 12, 1e-6)
		_G.GetNumQuestChoices, _G.GetQuestItemInfoLootType, _G.GetQuestItemLink = nil, nil, nil

		-- 3. AH.Build: completing 2pc shows up as an upgrade with setDelta & setParts; breaking 2pc is filtered out
		local origPeek = ns.Items.Peek
		local fakeRecs = {
			[15063] = { id = 15063, name = "Devilsaur Gauntlets", q = 3, icon = 1, rl = 53, inv = 10, c = 4, sc = 2, cm = 0, rm = 0, u = false, s = { ap = 28 }, ar = 0, dps = 0, speed = 0, sfx = {} },
			[999010] = { id = 999010, name = "Strong Gloves", q = 3, icon = 1, rl = 55, inv = 10, c = 4, sc = 2, cm = 0, rm = 0, u = false, s = { ap = 40 }, ar = 0, dps = 0, speed = 0, sfx = {} },
		}
		ns.Items.Peek = function(id) return fakeRecs[id] or origPeek(id) end
		local ahFound1 = {
			["15063:0:0"] = { itemKey = { itemID = 15063, itemSuffix = 0, itemLevel = 0 }, minPrice = 50000, totalQuantity = 1 },
		}
		local ahRows1 = ns.AH.Build(ahFound1, ctx1, 0)
		T.eq(#ahRows1, 1, "AH lists set-completing gloves as upgrade")
		T.near(ahRows1[1].gain, 12, 1e-6)
		T.near(ahRows1[1].setDelta, 18, 1e-6)
		T.eq(ahRows1[1].setParts[1][3], "+2pc Devilsaur Armor")

		local ahFound2 = {
			["999010:0:0"] = { itemKey = { itemID = 999010, itemSuffix = 0, itemLevel = 0 }, minPrice = 50000, totalQuantity = 1 },
		}
		local ahRows2 = ns.AH.Build(ahFound2, ctx2, 0)
		T.eq(#ahRows2, 0, "AH filters out gloves that break 2pc Devilsaur for net loss")
		ns.Items.Peek = origPeek

		-- 4. Browser.Gains & Browser.SlotRows include setDelta & setParts
		local handsDef = { key = "hands", label = "Hands", slot = 10, invs = { 10 } }
		local cands1 = {
			hands = {
				{ id = 15063, inst = dHands, score = 14, sources = { { kind = "crafted", ok = true } }, kinds = { crafted = true }, rl = 53 },
			},
		}
		local gains1 = ns.Browser.Gains(cands1, { w = wFury, worn = worn1, wornSetCounts = S.WornSetCounts(worn1) })
		T.eq(#gains1.hands, 1)
		T.near(gains1.hands[1].gain, 12, 1e-6)
		T.near(gains1.hands[1].setDelta, 18, 1e-6)
		T.eq(gains1.hands[1].setParts[1][3], "+2pc Devilsaur Armor")

		local cands2 = {
			hands = {
				{ id = 999010, inst = strongGloves, score = 20, sources = { { kind = "dungeon", ok = true } }, kinds = { dungeon = true }, rl = 55 },
			},
		}
		local gains2 = ns.Browser.Gains(cands2, { w = wFury, worn = worn2, wornSetCounts = S.WornSetCounts(worn2) })
		T.eq(#gains2.hands, 0, "Browser.Gains drops candidate whose net gain is negative after breaking set")
		-- Verify SlotRows preserves setParts
		local slotRows = ns.Browser.SlotRows({ level = 60, now = gains1, coming = {}, w = wFury, worn = worn1 }, "hands", 0, { crafted = true })
		T.eq(#slotRows, 1)
		T.eq(slotRows[1].setParts[1][3], "+2pc Devilsaur Armor")
		T.near(slotRows[1].gain, 12, 1e-6)
		local _ = handsDef
	end,

	-- Option A: Prompt respects marginal set delta (breaking set does not prompt; completing set prompts)
	option_a_prompt = function()
		local fx = F.load({ cls = "WARRIOR", spec = "fury", level = 60, mode = "dungeon_dps" })
		local ns = fx.ns
		local S = ns.Score
		local wFury = { _effectKey = "warrior/fury:dungeon_dps", _setKey = "warrior/fury:dungeon_dps", ap = 0.5 }
		local dLegs = makeInst(15062, 7, { ap = 46 }, { name = "Devilsaur Leggings" })
		local dHands = makeInst(15063, 10, { ap = 28 }, { name = "Devilsaur Gauntlets" })
		local strongGloves = makeInst(999010, 10, { ap = 40 }, { name = "Strong Gloves" })

		local bagItems = {}
		local curWorn = {
			[7] = { inst = dLegs, score = 23 },
			[10] = { inst = dHands, score = 14 },
		}
		local itemsByLink = { ["item:15062"] = dLegs, ["item:15063"] = dHands, ["item:999010"] = strongGloves }
		local LOC = { [7] = "INVTYPE_LEGS", [10] = "INVTYPE_HAND" }

		_G.C_Container = {
			GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end,
			GetContainerItemInfo = function(b, s)
				local e = b == 0 and bagItems[s]
				return e and { hyperlink = e.link, itemID = e.id, stackCount = 1 } or nil
			end,
		}
		_G.ItemLocation = {
			CreateFromBagAndSlot = function(_, b, s) return { bag = b, slot = s } end,
			CreateFromEquipmentSlot = function(_, s) return { equip = s } end,
		}
		_G.C_Item = {
			DoesItemExist = function(loc)
				if loc.equip then return curWorn[loc.equip] ~= nil end
				return loc.bag == 0 and bagItems[loc.slot] ~= nil
			end,
			GetItemGUID = function(loc)
				if loc.equip then return "worn-" .. loc.equip end
				return bagItems[loc.slot].guid
			end,
			GetItemInfoInstant = function(link)
				local it = itemsByLink[link]
				return it and it.id or 0, nil, nil, it and LOC[it.inv] or "", 134400, 4, 2
			end,
		}
		_G.InCombatLockdown = function() return false end
		ns.Live.Instance = function(link) return itemsByLink[link] end
		ns.Context.Get = function()
			return {
				cls = "warrior", spec = "fury", mode = "dungeon_dps", level = 60, lo = 60,
				band = { upTo = 60, w = wFury, style = "dw" }, w = wFury, worn = curWorn, equipped = curWorn,
				canDw = true, wornSetCounts = S.WornSetCounts(curWorn),
			}
		end

		ns.Prompt.Scan() -- baseline learn
		-- Loot Strong Gloves while wearing 2pc Devilsaur -> breaks set (-12 net) -> MUST NOT queue
		bagItems[1] = { link = "item:999010", id = 999010, guid = "g-strong" }
		ns.Prompt.Scan()
		T.eq(#ns.Prompt.Queue(), 0, "Prompt must not ask to equip item that breaks set for net loss")

		-- Switch worn hands to Strong Gloves, clear tooltip cache, loot Devilsaur Gauntlets -> completes 2pc (+12 net) -> MUST queue!
		curWorn[10] = { inst = strongGloves, score = 20 }
		ns.Fire("SCORES_CHANGED")
		bagItems[2] = { link = "item:15063", id = 15063, guid = "g-devil" }
		ns.Prompt.Scan()
		T.eq(#ns.Prompt.Queue(), 1, "Prompt asks to equip item that completes 2pc Devilsaur")
		T.near(ns.Prompt.Queue()[1].gain, 12, 1e-6)

		_G.C_Container, _G.ItemLocation, _G.C_Item = nil, nil, nil
		fx.done()
	end,

	-- Option B: From-scratch set-bundle discovery (two set pieces that individually lose win together!)
	option_b_bundle_discovery = function()
		local ns = T.addon(CORE_FILES)
		ns.char = { plan = {} }
		local wFury = { _effectKey = "warrior/fury:dungeon_dps", _setKey = "warrior/fury:dungeon_dps", ap = 0.5 }
		local handsDef = { key = "hands", label = "Hands", slot = 10, invs = { 10 } }
		local legsDef = { key = "legs", label = "Legs", slot = 7, invs = { 7 } }

		-- Single-slot winners beat Devilsaur individually by 5 points each (total 100+100 = 200).
		-- Devilsaur pair scores 95+95 = 190 raw, +18 2pc = 208 > 200 -> bundle MUST win!
		local dHands = makeInst(15063, 10, {}, { name = "Devilsaur Gauntlets" })
		local dLegs = makeInst(15062, 7, {}, { name = "Devilsaur Leggings" })
		local winHands = makeInst(999101, 10, {}, { name = "Winner Gloves" })
		local winLegs = makeInst(999102, 7, {}, { name = "Winner Legs" })

		local worn = {
			[10] = { inst = makeInst(999001, 10, {}, { name = "Old Gloves" }), score = 50 },
			[7] = { inst = makeInst(999002, 7, {}, { name = "Old Legs" }), score = 50 },
		}
		local model = {
			level = 60,
			w = wFury,
			now = {
				hands = {
					makeRow(winHands, 100, handsDef, 50, { dungeon = true }),
					makeRow(dHands, 95, handsDef, 50, { crafted = true }),
				},
				legs = {
					makeRow(winLegs, 100, legsDef, 50, { dungeon = true }),
					makeRow(dLegs, 95, legsDef, 50, { crafted = true }),
				},
			},
			coming = {},
		}
		local st = { spec = "fury", filters = { dungeon = true, crafted = true, raid = false }, ahead = 0, show = "upgrades", w = wFury }
		local entries = ns.View.PlanEntries(model, worn, st)

		local byKey = {}
		for _, e in ipairs(entries) do byKey[e.def.key] = e end
		T.eq(byKey.hands.entry.plan.c.id, 15063, "Devilsaur Gauntlets chosen by Option B")
		T.eq(byKey.legs.entry.plan.c.id, 15062, "Devilsaur Leggings chosen by Option B")
		T.eq(byKey.hands.setTag, "2pc Devilsaur Armor")
		T.eq(byKey.legs.setTag, "2pc Devilsaur Armor")
		T.eq(byKey.hands.entry.plan.setTag, "2pc Devilsaur Armor")
		T.eq(#entries.activeSets, 1)
		T.eq(entries.activeSets[1].name, "Devilsaur Armor")
		T.eq(entries.activeSets[1].count, 2)
		T.near(entries.setBonusTotal, 18, 1e-6)
		T.eq(ns.View.ActiveSetsText(entries.activeSets), "Active sets: 2pc Devilsaur Armor (+18.0)")

		-- Even when worn gear ALREADY beats each piece individually (worn = 100 each, set pieces = 95 each in setPool),
		-- Option B discovers the 2pc bundle (+18 -> 208 > 200)!
		local wornStrong = {
			[10] = { inst = winHands, score = 100 },
			[7] = { inst = winLegs, score = 100 },
		}
		local modelPool = {
			level = 60,
			w = wFury,
			now = {},
			coming = {},
			setPool = {
				hands = { makeRow(dHands, 95, handsDef, 100, { crafted = true }) },
				legs = { makeRow(dLegs, 95, legsDef, 100, { crafted = true }) },
			},
		}
		local entries2 = ns.View.PlanEntries(modelPool, wornStrong, st)
		local byKey2 = {}
		for _, e in ipairs(entries2) do byKey2[e.def.key] = e end
		T.ok(byKey2.hands and byKey2.hands.entry.plan.c.id == 15063, "setPool discovers bundle over strong worn")
		T.ok(byKey2.legs and byKey2.legs.entry.plan.c.id == 15062, "setPool discovers bundle over strong worn")
		T.near(entries2.setBonusTotal, 18, 1e-6)
	end,

	-- Option B: Multi-set non-overlapping combination (2pc Devilsaur + 4pc Darkmantle)
	option_b_multi_set_combo = function()
		local ns = T.addon(CORE_FILES)
		ns.char = { plan = {} }
		-- rogue/combat:dungeon_dps -> Devilsaur 2pc = 15.8, Darkmantle 4pc = 25.5
		local wRogue = { _effectKey = "rogue/combat:dungeon_dps", _setKey = "rogue/combat:dungeon_dps", agi = 1 }
		local defs = {}
		for _, d in ipairs(ns.Browser.SLOTS) do defs[d.key] = d end

		-- Devilsaur occupies hands (15063) & legs (15062): each loses by 4 to winner (-8 + 15.8 = +7.8)
		-- Darkmantle occupies head (226825), shoulder (226826), chest (226828), feet (226829):
		-- each loses by 4 to winner (-16 + 25.5 = +9.5)
		-- Combined non-overlapping: +7.8 + +9.5 = +17.3!
		local now = {
			hands = { makeRow(makeInst(999201, 10), 100, defs.hands, 10), makeRow(makeInst(15063, 10), 96, defs.hands, 10, { crafted = true }) },
			legs = { makeRow(makeInst(999202, 7), 100, defs.legs, 10), makeRow(makeInst(15062, 7), 96, defs.legs, 10, { crafted = true }) },
			head = { makeRow(makeInst(999203, 1), 100, defs.head, 10), makeRow(makeInst(226825, 1), 96, defs.head, 10) },
			shoulder = { makeRow(makeInst(999204, 3), 100, defs.shoulder, 10), makeRow(makeInst(226826, 3), 96, defs.shoulder, 10) },
			chest = { makeRow(makeInst(999205, 5), 100, defs.chest, 10), makeRow(makeInst(226828, 5), 96, defs.chest, 10) },
			feet = { makeRow(makeInst(999206, 8), 100, defs.feet, 10), makeRow(makeInst(226829, 8), 96, defs.feet, 10) },
		}
		local model = { level = 60, w = wRogue, now = now, coming = {} }
		local st = { spec = "combat", filters = { dungeon = true, crafted = true, raid = false }, ahead = 0, show = "upgrades", w = wRogue }
		local entries = ns.View.PlanEntries(model, {}, st)

		local byKey = {}
		for _, e in ipairs(entries) do byKey[e.def.key] = e end
		T.eq(byKey.hands.entry.plan.c.id, 15063)
		T.eq(byKey.legs.entry.plan.c.id, 15062)
		T.eq(byKey.head.entry.plan.c.id, 226825)
		T.eq(byKey.shoulder.entry.plan.c.id, 226826)
		T.eq(byKey.chest.entry.plan.c.id, 226828)
		T.eq(byKey.feet.entry.plan.c.id, 226829)
		T.eq(#entries.activeSets, 2, "both non-overlapping sets active")
		T.near(entries.setBonusTotal, 15.8 + 25.5, 1e-6)
	end,

	-- Option B: Strict raid = false filter compliance
	option_b_raid_filter_strict = function()
		local ns = T.addon(CORE_FILES)
		ns.char = { plan = {} }
		local wFury = { _effectKey = "warrior/fury:dungeon_dps", _setKey = "warrior/fury:dungeon_dps", ap = 0.5 }
		local handsDef = { key = "hands", label = "Hands", slot = 10, invs = { 10 } }
		local legsDef = { key = "legs", label = "Legs", slot = 7, invs = { 7 } }

		-- Mark set pieces as raid-only!
		local dHands = makeInst(15063, 10, {}, { name = "Raid Set Hands" })
		local dLegs = makeInst(15062, 7, {}, { name = "Raid Set Legs" })
		local dungHands = makeInst(999301, 10, {}, { name = "Dungeon Hands" })
		local dungLegs = makeInst(999302, 7, {}, { name = "Dungeon Legs" })

		local model = {
			level = 60,
			w = wFury,
			now = {
				hands = {
					makeRow(dungHands, 100, handsDef, 10, { dungeon = true }),
					makeRow(dHands, 95, handsDef, 10, { raid = true }),
				},
				legs = {
					makeRow(dungLegs, 100, legsDef, 10, { dungeon = true }),
					makeRow(dLegs, 95, legsDef, 10, { raid = true }),
				},
			},
			setPool = {
				hands = { makeRow(dHands, 95, handsDef, 10, { raid = true }) },
				legs = { makeRow(dLegs, 95, legsDef, 10, { raid = true }) },
			},
			coming = {},
		}

		-- With raid = false: raid-only set pieces MUST NEVER enter the bundle!
		local stNoRaid = { spec = "fury", filters = { dungeon = true, crafted = true, raid = false }, ahead = 0, show = "upgrades", w = wFury }
		local eNoRaid = ns.View.PlanEntries(model, {}, stNoRaid)
		local byNoRaid = {}
		for _, e in ipairs(eNoRaid) do byNoRaid[e.def.key] = e end
		T.eq(byNoRaid.hands.entry.plan.c.id, 999301, "raid=false keeps dungeon hands")
		T.eq(byNoRaid.legs.entry.plan.c.id, 999302, "raid=false keeps dungeon legs")
		T.eq(#eNoRaid.activeSets, 0)
		T.eq(eNoRaid.setBonusTotal, 0)

		-- With raid = true: raid set pieces DO enter the bundle!
		local stRaid = { spec = "fury", filters = { dungeon = true, crafted = true, raid = true }, ahead = 0, show = "upgrades", w = wFury }
		local eRaid = ns.View.PlanEntries(model, {}, stRaid)
		local byRaid = {}
		for _, e in ipairs(eRaid) do byRaid[e.def.key] = e end
		T.eq(byRaid.hands.entry.plan.c.id, 15063, "raid=true unlocks raid set bundle")
		T.eq(byRaid.legs.entry.plan.c.id, 15062, "raid=true unlocks raid set bundle")
		T.near(eRaid.setBonusTotal, 18, 1e-6)
	end,

	-- Option B: Manual Plan.Get picks are never overwritten, and count toward set thresholds
	option_b_manual_picks_respected = function()
		local ns = T.addon(CORE_FILES)
		ns.char = { plan = {} }
		local wFury = { _effectKey = "warrior/fury:dungeon_dps", _setKey = "warrior/fury:dungeon_dps", ap = 0.5 }
		local handsDef = { key = "hands", label = "Hands", slot = 10, invs = { 10 } }
		local legsDef = { key = "legs", label = "Legs", slot = 7, invs = { 7 } }

		local dHands = makeInst(15063, 10, {}, { name = "Devilsaur Gauntlets" })
		local dLegs = makeInst(15062, 7, {}, { name = "Devilsaur Leggings" })
		local winHands = makeInst(999401, 10, {}, { name = "Winner Gloves" })
		local winLegs = makeInst(999402, 7, {}, { name = "Winner Legs" })

		local model = {
			level = 60,
			w = wFury,
			now = {
				hands = {
					makeRow(winHands, 100, handsDef, 10, { dungeon = true }),
					makeRow(dHands, 95, handsDef, 10, { crafted = true }),
				},
				legs = {
					makeRow(winLegs, 100, legsDef, 10, { dungeon = true }),
					makeRow(dLegs, 95, legsDef, 10, { crafted = true }),
				},
			},
			coming = {},
		}
		local st = { spec = "fury", filters = { dungeon = true, crafted = true }, ahead = 0, show = "upgrades", w = wFury }

		-- Case 1: Player manually picks non-set Winner Gloves -> optimizer MUST NOT overwrite hands!
		ns.Plan.Set("fury", "hands", winHands)
		local e1 = ns.View.PlanEntries(model, {}, st)
		local by1 = {}
		for _, e in ipairs(e1) do by1[e.def.key] = e end
		T.eq(by1.hands.entry.plan.c.id, 999401, "manual pick in hands is never overwritten")
		T.eq(by1.legs.entry.plan.c.id, 999402, "without 2pc, legs stays single-slot winner")
		T.eq(#e1.activeSets, 0)

		-- Case 2: Player manually picks Devilsaur Leggings -> optimizer counts that 1pc and picks Devilsaur Gauntlets
		-- even if Devilsaur Gauntlets loses by 12 raw stats (100 - 88 = 12 < 18)!
		ns.Plan.Clear("fury", "hands")
		ns.Plan.Set("fury", "legs", dLegs)
		model.now.hands[2] = makeRow(dHands, 88, handsDef, 10, { crafted = true })
		local e2 = ns.View.PlanEntries(model, {}, st)
		local by2 = {}
		for _, e in ipairs(e2) do by2[e.def.key] = e end
		T.eq(by2.legs.entry.plan.c.id, 15062, "manual set pick kept")
		T.eq(by2.hands.entry.plan.c.id, 15063, "optimizer completes 2pc using locked manual set piece")
		T.near(e2.setBonusTotal, 18, 1e-6)
		T.eq(by2.legs.setTag, "2pc Devilsaur Armor")
		T.eq(by2.hands.setTag, "2pc Devilsaur Armor")
	end,

	-- Option B UI: Window active sets bar and TabPlan row set tags / tooltips render cleanly
	option_b_ui_tabplan_and_window = function()
		local fx = F.load()
		local ns, U = fx.ns, fx.U
		local f = fx.open()
		local p = fx.tab("plan")
		local es = ns.Window.PlanEntries("upgrades")
		T.ok(es.activeSets and #es.activeSets >= 1, "level 60 window discovers active set bundle on real data")
		T.ok(f.eqSetsFull and f.eqSetsFull:find("Active sets:", 1, true), tostring(f.eqSetsFull))
		T.ok(p.activeSetsText and p.activeSetsText:find("Active sets:", 1, true), tostring(p.activeSetsText))
		-- Find a bundle row in TabPlan and verify its sub-line & tooltip include the set tag
		local rows = U.rows(p.list, 20)
		local foundTagRow, foundTip = false, false
		for _, row in ipairs(rows) do
			if row.e and row.e.setTag then
				foundTagRow = row.plan.sub.text:find(row.e.setTag, 1, true) ~= nil
				row.scripts.OnEnter(row)
				local tip = table.concat(U.tip.lines, "\n")
				foundTip = tip:find("Set bonus: " .. row.e.setTag, 1, true) ~= nil
				break
			end
		end
		T.ok(foundTagRow, "TabPlan row sub-line displays concise set tag")
		T.ok(foundTip, "TabPlan row tooltip displays Set bonus line")
		fx.done()
	end,
}
