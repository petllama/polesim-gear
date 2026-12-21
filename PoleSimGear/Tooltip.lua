-- The tooltip line: score for the current spec and band, gain over what is worn (points of the spec's
-- reference stat, and %), and with Shift the "how?" sum (stat x weight = points, minus the worn item).
-- A term whose stat the client did not report (an equip bonus filled from the item table, Live) is
-- marked "(item table)".
local ADDON, ns = ...
local Tooltip = {}
ns.Tooltip = Tooltip

local format = string.format
-- Do not label a small real upgrade +0.0 (+0%). Use the arrow's tie tolerance.
local function scoreDelta(gain, base)
	local size = math.abs(gain)
	if size <= 1e-6 then return "0.0" end
	if size < 0.005 then return gain > 0 and "+<0.01" or "-<0.01" end
	local points = format(size < 0.05 and "%+.2f" or "%+.1f", gain)
	if base and base > 0.01 and 100 * size / base >= 0.5 then
		return points .. format(" (%+.0f%%)", 100 * gain / base)
	end
	return points
end
local GREEN, RED, GREY, GOLD = { 0.3, 1, 0.3 }, { 1, 0.4, 0.4 }, { 0.6, 0.6, 0.6 }, { 1, 0.82, 0 }

local function label(k) return ns.DATA.statLabels[k] or k end
local function title(s) return (s:gsub("^%l", string.upper)) end
local function g(x) return format("%g", x) end

-- Show the item stats that change, not a second score. Intellect and Stamina are
-- not flat mana or health, and neither a pull nor a character sheet is simulated.
local SLOT_NAME = { [11] = "Ring 1", [12] = "Ring 2", [13] = "Trinket 1", [14] = "Trinket 2",
	[16] = "main hand", [17] = "off hand" }
local MANA = { "int", "mana", "spi", "mp5" }
local HEALTH = { "sta", "health", "hp5", "armor" }
local SPELLS = { "heal", "sp", "spDmg", "spShadow", "spFrost", "spFire", "spNature", "spHoly", "spArcane" }
local STAT_NAME = { int = "Int", mana = "mana", spi = "Spirit", mp5 = "MP5",
	sta = "Sta", health = "HP", hp5 = "HP5", armor = "armor", heal = "healing", sp = "spell power",
	spDmg = "spell damage", spShadow = "Shadow", spFrost = "Frost", spFire = "Fire",
	spNature = "Nature", spHoly = "Holy", spArcane = "Arcane" }
local function stat(it, key)
	if not it then return 0 end
	if key == "armor" then return it.armor or 0 end
	return it.stats[key] or 0
end

local function statChanges(keys, add, partner, remove, second)
	local parts, attribute, flat
	for _, key in ipairs(keys) do
		local d = stat(add, key) + stat(partner, key) - stat(remove, key) - stat(second, key)
		if key == "sta" or key == "int" then attribute = d end
		if key == "health" or key == "mana" then flat = d end
		if d ~= 0 then
			parts = parts or {}
			local sign = d > 0 and "+" or "|cffff9977"
			parts[#parts + 1] = sign .. d .. " " .. STAT_NAME[key] .. (d < 0 and "|r" or "")
		end
	end
	return parts and table.concat(parts, ", "), attribute, flat
end

-- Fail closed before inspecting any client value. Never read current health, or
-- cache a sheet snapshot with the item: the player's buffs can change on re-hover.
local function publicRead(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, value = pcall(fn, ...)
	if not ok then return nil end
	local checked, hidden = pcall(issecretvalue, value)
	if not checked or hidden ~= false then return nil end
	local accessible, allowed = pcall(canaccessvalue, value)
	if accessible and allowed == true then return value end
end

-- Active Forever talent nodes, not the spec selected for scoring. Attribute
-- multipliers apply before flooring; pool multipliers also affect flat bonuses.
local INT_NODE = { druid = 104958, mage = 105800, paladin = 105332, priest = 105837, shaman = 104756 }
local function purchased(info)
	return info.ranksPurchased
end
local function rank(node, limit)
	local cfg = publicRead(C_ClassTalents and C_ClassTalents.GetActiveConfigID)
	if type(cfg) ~= "number" then return end
	local info = publicRead(C_Traits and C_Traits.GetNodeInfo, cfg, node)
	if type(info) ~= "table" then return end
	local r = publicRead(purchased, info)
	if type(r) == "number" and r >= 0 and r <= limit and r % 1 == 0 then return r end
end

local function formSpell(index)
	return select(4, GetShapeshiftFormInfo(index))
end

local function factors(ctx, mana, changed)
	local cls = ctx.cls
	local attr, pool = 100, 100
	if mana then
		if changed and INT_NODE[cls] then
			local r = rank(INT_NODE[cls], 5)
			if not r then return end
			attr = 100 + 2 * r
		elseif cls == "warlock" then
			local r = rank(105903, 3) -- Fel Vitality
			if not r then return end
			pool = 100 + 5 * r
		end
		if ctx.raceBit == 64 then pool = pool * 1.05 end -- Gnome
	else
		if cls == "hunter" then
			local r = rank(104992, 5) -- Survivalist
			if not r then return end
			pool = 100 + 2 * r
		elseif cls == "warlock" and changed then
			local r = rank(105907, 5) -- Demonic Embrace
			if not r then return end
			attr = 100 + 3 * r
		elseif cls == "shaman" then
			local r = rank(104737, 2) -- Improved Reincarnation
			local t = changed and rank(104746, 5) -- Toughness
			if not r or (changed and not t) then return end
			pool, attr = 100 + 2 * r, 100 + 2 * (t or 0)
		elseif cls == "druid" and changed then
			local form = publicRead(GetShapeshiftForm)
			if type(form) ~= "number" then return end
			if form > 0 then
				local spell = publicRead(formSpell, form)
				if type(spell) ~= "number" then return end
				if spell == 5487 or spell == 9634 then
					local r = rank(104958, 5) -- Heart of the Wild (bear)
					if not r then return end
					attr = 100 + 4 * r
				end
			end
		end
		if ctx.raceBit == 32 then pool = pool * 1.05 end -- Tauren
	end
	return attr, pool
end

-- Forever: the first 20 points add one each, then 15 per point.
local function contribution(points)
	return points + 14 * math.max(0, points - 20)
end

local function poolWarning(ctx, cmp, delta, flat, currentSwap, mana)
	if delta >= 0 and flat >= 0 then return end
	if mana and (ctx.cls == "warrior" or ctx.cls == "rogue") then return end
	local name = mana and "mana" or "health"
	local unknown = "|cffffcc66Check " .. name .. ": item stats only; impact unknown.|r"
	if not currentSwap or not issecretvalue or not canaccessvalue
		or publicRead(InCombatLockdown) ~= false or publicRead(UnitAffectingCombat, "player") ~= false then
		return unknown
	end
	local maximum
	if mana then
		-- The recorder's guarded max-mana getter requests mana even in forms.
		maximum = publicRead(ns.RecordPower.ManaMax)
	else
		if C_Secrets and C_Secrets.ShouldUnitHealthMaxBeSecret
			and publicRead(C_Secrets.ShouldUnitHealthMaxBeSecret, "player") ~= false then return unknown end
		maximum = publicRead(UnitHealthMax, "player")
	end
	if type(maximum) ~= "number" or not (maximum > 0 and maximum < math.huge) then return unknown end
	local attr, pool = factors(ctx, mana, delta ~= 0)
	if not attr then return unknown end
	local loss = -flat
	if delta ~= 0 then
		local before = publicRead(UnitStat, "player", mana and 4 or 3)
		if type(before) ~= "number" or not (before > 0 and before < math.huge) then return unknown end
		-- Invert the floored active attribute, then reapply the talent to the
		-- changed raw stat. Multiplying the item delta alone loses breakpoints.
		local raw = math.ceil(math.floor(before) * 100 / attr)
		if raw + delta < 0 or math.floor(raw * attr / 100) ~= math.floor(before) then return unknown end
		local after = math.floor((raw + delta) * attr / 100)
		loss = loss + contribution(math.floor(before)) - contribution(after)
	end
	loss = loss * pool / 100
	if loss >= maximum then return unknown end
	if loss * 20 <= maximum then return end
	local band = loss * 10 > maximum and ">10%" or ">5%"
	local lead = (cmp.setGain or cmp.gain) * 20 <= (cmp.setBase or cmp.base) and "Small score gain" or "Caution"
	return "|cffff9977Tradeoff — " .. lead .. ": est. loss " .. band .. " of max " .. name .. ".|r"
end

local function roleHint(ctx, modes)
	if modes.dungeon_tank then return "Tanking? Compare Dungeon Tank." end
	if modes.dungeon_heal then return "Healing? Compare Dungeon Healing." end
	if modes.dungeon_dps then
		if ctx.cls == "hunter" then return "Compare Dungeon DPS; check pet skills and ammo." end
		return "Compare Dungeon DPS for group fights."
	end
end

local function incomplete(it)
	return it and (not it.stats or it.statsUnknown)
end
local function tableStats(it)
	return it and (it.fromTable or (it.filled and next(it.filled)))
end
local function setPiece(it)
	return it and ns.Score.SetOf and ns.Score.SetOf(it)
end

local function levelingQuest(ctx)
	return ctx.mode == "questing" and not ctx.preview and not ns.Bands.IsEndgame(ctx.level)
end

-- Reprice the same items shown above, including an explicitly labelled owned
-- weapon base. ForSpec would silently substitute a different outfit from bags.
-- Compare needs only the competing slots; hit and sets need the whole outfit.
local MAIN_HAND, OFF_HAND = { key = "mainhand" }, { key = "offhand" }
local function fitsHand(it, def, band, dw, rules)
	if ns.Equip.RuleWhy(rules, def == MAIN_HAND and "mh" or "oh", it) then return false end
	for _, inv in ipairs(ns.Browser.Invs(def, band.style, dw)) do
		if it.inv == inv then return true end
	end
	return false
end

local function roleSwap(mode, cmp, inst, ctx, counts)
	local cls, slot, base = ctx.cls, cmp.slot, ctx.worn
	local band, _, sd = ns.Bands.For(cls, ctx.spec, ctx.level, mode)
	if not band or not band.w then return end
	local w, rules, dw = band.w, sd.rules, ns.Context.CanDw(cls, ctx.level, band)
	local hand = slot == 16 or slot == 17
	local pair = cmp.partnerInst
	if inst.inv == 22 and not dw then return end
	local hit = { mode = mode, canDw = dw, wornSetCounts = counts }
	hit.wornHit, hit.wornSpellHit = ns.Score.WornHit(base, band)
	if pair then
		local main, off = inst, pair
		if slot == 17 then main, off = pair, inst end
		if main.inv == 17 or (main.id == off.id and (main.unique or off.unique))
			or not fitsHand(main, MAIN_HAND, band, dw, rules)
			or not fitsHand(off, OFF_HAND, band, dw, rules) then return end
		local removed = {}
		local gain = ns.Score.Score(main, w, cls, "mh") + ns.Score.Score(off, w, cls, "oh")
		for sl = 16, 17 do
			local e = base[sl]
			if e then
				removed[#removed + 1] = e.inst
				gain = gain - ns.Score.Score(e.inst, w, cls, ns.Equip.ROLE_OF_SLOT[sl])
				if e.inst.inv == 17 then break end
			end
		end
		return gain + ns.Score.HitCapAdjust(main, removed, w, hit, off)
			+ ns.Score.SetBonusDelta({ main, off }, removed, counts, w)
	end
	local first, last = slot, slot
	if hand then first, last = 16, 17
	elseif inst.inv == 11 then first, last = 11, 12
	elseif inst.inv == 12 then first, last = 13, 14 end
	local worn = {}
	for sl = first, last do
		local e = base[sl]
		if e then
			worn[sl] = { inst = e.inst, score = ns.Score.Score(e.inst, w, cls, ns.Equip.ROLE_OF_SLOT[sl] or "gear") }
		end
	end
	local result = ns.Equip.Compare(inst, w, cls, worn, dw, rules, hit)
	if not result or result.blocked or result.equipped then return end
	if hand and inst.unique then
		local other = worn[result.slot == 16 and 17 or 16]
		if other and other.inst.id == inst.id then
			if not dw or inst.inv ~= 13 then return end
			result = ns.Equip.CompareHand(inst, w, cls, worn, result.slot == 16 and 17 or 16, rules, hit)
			if not result or result.blocked or result.equipped then return end
		end
	end
	return result.gain, result.slot
end

local function roleChecks(lines, cmp, inst, ctx)
	local specs = ns.DATA.specs and ns.DATA.specs[ctx.cls]
	local modes = specs and specs[ctx.spec] and specs[ctx.spec].modes
	if not modes then return end
	local partner = cmp.partnerInst
	if (not modes.dungeon_dps and not modes.dungeon_heal) or cmp.other or ctx.other
		or cmp.future or cmp.reqLevel or (inst.rl or 0) > ctx.level
		or (partner and (partner.rl or 0) > ctx.level)
		or not ns.Equip.CanUse(inst, ctx.cls, ctx.level)
		or (partner and not ns.Equip.CanUse(partner, ctx.cls, ctx.level)) then
		lines[#lines + 1] = roleHint(ctx, modes)
		return
	end
	for _, e in pairs(ctx.worn) do
		if not e.inst or incomplete(e.inst) then
			lines[#lines + 1] = roleHint(ctx, modes)
			return
		end
	end
	local counts = ctx.wornSetCounts or ns.Score.WornSetCounts(ctx.worn)
	for _, mode in ipairs(ns.DATA.weightTypeOrder) do
		if modes[mode] and (mode == "dungeon_dps" or mode == "dungeon_heal") then
			local gain, slot = roleSwap(mode, cmp, inst, ctx, counts)
			local action
			if not gain then action = "can't compare"
			elseif gain > 1e-6 then
				action = partner and "equip pair" or "equip"
				if SLOT_NAME[slot] and not partner and inst.inv ~= 17 then
					action = action .. " in " .. SLOT_NAME[slot] .. (slot ~= cmp.slot and " instead" or "")
				end
			elseif gain < -1e-6 then action = "|cffff9977keep current|r"
			else action = "same score" end
			local label = ns.Bands.ModeLabel(mode)
			if ctx.cls == "hunter" then
				lines[#lines + 1] = action .. " for " .. label .. "; check pet skills and ammo."
			else
				lines[#lines + 1] = "Compare " .. label .. ": " .. action
			end
		end
	end
	if modes.dungeon_tank then lines[#lines + 1] = roleHint(ctx, modes) end
end

local function dungeonCheck(cmp, inst, ctx)
	if not levelingQuest(ctx) or cmp.equipped or cmp.blocked then return end
	local slot, worn, partner = cmp.slot, ctx.worn, cmp.partnerInst
	if not slot or not worn or cmp.unknown or (ns.Context and ns.Context.WornPending and ns.Context.WornPending()) then
		return "Dungeon check: item comparison unavailable."
	end
	local hand = slot == 16 or slot == 17
	local two = hand and worn[16] and worn[16].inst and worn[16].inst.inv == 17
	local both = hand and (inst.inv == 17 or partner)
	local a = worn[(two or both) and 16 or slot]
	local b = both and not two and worn[17]
	local old, second = a and a.inst, b and b.inst
	if (a and not old) or (b and not second) or (not old and not second and (cmp.base or 0) > 0)
		or incomplete(inst) or incomplete(partner) or incomplete(old) or incomplete(second) then
		return "Dungeon check: item stats unavailable."
	end
	local against = two and "two-hander" or (both and second and "both hands") or SLOT_NAME[slot]
	if not old and not second then against = against and ("empty " .. against) or "empty slot" end
	local header = "Dungeon check: item stats only" .. (against and (" vs " .. against) or "")
	if partner then header = header .. " (pair)" end
	local owned = cmp.vsOwned or cmp.other or ctx.other or (a and a.bag) or (b and b.bag)
	if owned then header = header .. " (best owned)" end
	local set = cmp.setParts or cmp.setDelta or setPiece(inst) or setPiece(partner) or setPiece(old) or setPiece(second)
	local lines = { header }
	local mana, int, mp = statChanges(MANA, inst, partner, old, second)
	local health, sta, hp = statChanges(HEALTH, inst, partner, old, second)
	if (cmp.setGain or cmp.gain) > 1e-6 and (health or mana) then
		local currentSwap = not owned and not set and not cmp.future and not cmp.reqLevel
			and (inst.rl or 0) <= ctx.level and (not partner or (partner.rl or 0) <= ctx.level)
			and not (two and slot == 17 and not partner)
		lines[#lines + 1] = poolWarning(ctx, cmp, sta, hp, currentSwap, false)
		lines[#lines + 1] = poolWarning(ctx, cmp, int, mp, currentSwap, true)
	end
	if mana then lines[#lines + 1] = "Mana: " .. mana end
	if health then lines[#lines + 1] = "Health: " .. health end
	if not mana and not health then lines[#lines + 1] = "No listed mana or health stat changes." end
	local spells = statChanges(SPELLS, inst, partner, old, second)
	if spells then lines[#lines + 1] = "Spells: " .. spells end
	if two and not partner and inst.inv ~= 17 then
		lines[#lines + 1] = slot == 17 and "Needs a one-hander; not included." or "Off hand left empty."
	end
	if set then
		lines[#lines + 1] = "Set bonuses excluded from these stats."
	end
	if cmp.previewStats or tableStats(inst) or tableStats(partner) or tableStats(old) or tableStats(second) then
		lines[#lines + 1] = "Includes item-table stats; verify in game."
	end
	if not (two and slot == 17 and not partner) then roleChecks(lines, cmp, inst, ctx) end
	return table.concat(lines, "\n")
end

-- cmp (Equip.Compare), inst, ctx (Context), shift held, label ours "PoleSim" -> { { left, right, color, rightColor }, ... }
function Tooltip.Lines(cmp, inst, ctx, shift, labelled)
	local lines = {}
	local right, color
	if cmp.equipped then
		-- (weapon swap: the owned weapon in the bags the weapons are compared with is no upgrade over itself)
		right, color = cmp.owned and "your best weapon" or "equipped", GREY
	elseif cmp.blocked then
		right, color = "not for " .. title(ctx.spec), RED
	else
		right = scoreDelta(cmp.gain, cmp.base)
		color = cmp.gain > 1e-6 and GREEN or (cmp.gain < -1e-6 and RED or GREY)
	end
	lines[1] = { (labelled and "PoleSim score " or "Score ") .. format("%.1f", cmp.score), right, GOLD, color }
	local specName = ns.Spec and ns.Spec.Display and ns.Spec.Display(ctx.cls, ctx.spec, ctx.mode) or title(ctx.spec)
	if levelingQuest(ctx) then specName = specName .. " (Questing)" end
	lines[2] = { format("%s, levels %d-%d: points of %s", specName, ctx.lo, ctx.band.upTo, label(ctx.ref)), nil, GREY }
	if (inst.rl or 0) > ctx.level then lines[#lines + 1] = { format("requires level %d", inst.rl), nil, GREY } end
	local check = dungeonCheck(cmp, inst, ctx)
	if cmp.note and not (check and cmp.note == "against your weaker one") then
		lines[#lines + 1] = { cmp.note, nil, GREY }
	end
	if check then lines[#lines + 1] = { check, nil, { 0.78, 0.86, 1 } } end
	if cmp.owned then
		lines[#lines + 1] = { "In your bags and better than what you wear: other weapons are compared with it (Settings)", nil, GREY }
	elseif cmp.vsOwned then
		lines[#lines + 1] = { "compared with " .. (ns.Equip.OwnedText(ctx.worn) or "?") .. ", the best weapons you own", nil, GREY }
	end
	if cmp.blocked then lines[#lines + 1] = { cmp.blocked, nil, RED } end
	if cmp.hitCapNote then lines[#lines + 1] = { cmp.hitCapNote, nil, { 0.98, 0.78, 0.28 } } end
	if cmp.setParts and #cmp.setParts > 0 and not cmp.equipped and not cmp.blocked then
		for _, sp in ipairs(cmp.setParts) do
			local sc = (sp[5] or 0) >= 0 and GREEN or { 1, 0.5, 0.25 }
			lines[#lines + 1] = { format("%s (%+.1f)", sp[3], sp[5] or 0), nil, sc }
		end
	end
	local eff, edef = 0, nil
	if ns.Score and ns.Score.EffectBonus then eff, edef = ns.Score.EffectBonus(inst, ctx.w) end
	if eff ~= 0 and edef and edef.note then
		lines[#lines + 1] = { edef.note, nil, GOLD }
	elseif eff == 0 and ns.Score and ns.Score.UnscoredEffect and ns.Score.UnscoredEffect(inst, ctx.w) then
		lines[#lines + 1] = { "Has equip/use effect (not scored)", nil, { 1, 0.65, 0.25 } }
	end
	if not shift then
		lines[#lines + 1] = { "Shift: how?", nil, GREY }
		return lines
	end
	local role = ns.Equip.ROLE_OF_SLOT[cmp.slot] or "gear"
	if inst.inv == 17 then role = "mh" end
	local filled = inst.filled or {}
	for _, p in ipairs(ns.Score.Parts(inst, ctx.w, ctx.cls, role)) do
		if p[1] == "effect" then
			lines[#lines + 1] = { "  " .. p[3], format("%.2f", p[5]), GOLD, GREY }
		else
			local name = label(p[1]) .. (p[1] ~= p[3] and (" as " .. label(p[3])) or "")
			lines[#lines + 1] = { format("  %s %s x %s%s", name, g(p[2]), g(p[4]), filled[p[1]] and " (item table)" or ""),
				format("%.2f", p[5]), GREY, GREY }
		end
	end
	if not cmp.equipped and not cmp.blocked then
		if cmp.hitCapAdj and math.abs(cmp.hitCapAdj) > 1e-4 then
			lines[#lines + 1] = { "  Hit cap adjustment", format("%+.2f", cmp.hitCapAdj), { 0.98, 0.78, 0.28 }, { 0.98, 0.78, 0.28 } }
		end
		if cmp.setParts and #cmp.setParts > 0 then
			for _, sp in ipairs(cmp.setParts) do
				local sc = (sp[5] or 0) >= 0 and GREEN or { 1, 0.5, 0.25 }
				lines[#lines + 1] = { "  " .. sp[3], format("%+.2f", sp[5] or 0), sc, sc }
			end
		end
		lines[#lines + 1] = { cmp.vsOwned and "  minus best owned" or "  minus worn", format("%.2f", cmp.base), GREY, GREY }
		lines[#lines + 1] = { "  gain", format("%+.2f", cmp.gain), GREY, color }
	end
	return lines
end

-- The live hook: every item tooltip (GameTooltip, ItemRefTooltip) gets the lines for items the character
-- can use, up to AHEAD levels above; Shift redraws it with the breakdown.
local AHEAD = 5 -- items up to this many levels above the character still get a line
local secret = issecretvalue or function() return false end
local drawn = setmetatable({}, { __mode = "k" }) -- tooltip -> the item link our lines were drawn for

-- The hover path's results per link ({ inst, cmp }, or false: nothing to show), kept until scores
-- change; a pending item, or one built from the shipped table while the client had no stats yet
-- (inst.fromTable), is not kept. Bounded: emptied when it reaches CACHE_MAX links.
-- The other spec (dual spec, ctx.other) has its own cache: one link, two answers.
local CACHE_MAX = 500
local caches = {}
local function fresh() caches = { [false] = { t = {}, n = 0 }, [true] = { t = {}, n = 0 } } end
fresh()
ns.On("SCORES_CHANGED", fresh)

-- link, ctx -> { inst, cmp } | false, waiting (true: the client has not got the item, or its stats, yet).
-- Shared with the upgrade arrows and the reward pick (one read and one comparison per link).
local function lookup(link, ctx)
	local c = caches[ctx.other == true]
	local hit = c.t[link]
	if hit ~= nil then return hit end
	local inst, pending = ns.Live.Instance(link)
	if pending or (inst and ns.Context.WornPending and ns.Context.WornPending(inst.inv)) then return false, true end
	local cmp = inst and ns.Equip.CanUse(inst, ctx.cls, ctx.level) and (inst.rl or 0) <= ctx.level + AHEAD
		and ns.Equip.Compare(inst, ctx.w, ctx.cls, ctx.worn, ctx.canDw, ctx.rules, ctx)
	hit = cmp and { inst, cmp } or false
	if inst and (inst.fromTable or (inst.filled and inst.filled.armor)) then return hit, true end
	if inst and inst.statsUnknown and levelingQuest(ctx) then return hit end
	if c.n >= CACHE_MAX then c.t, c.n = {}, 0 end
	c.t[link], c.n = hit, c.n + 1
	return hit
end
Tooltip.Lookup = lookup

-- The other spec's line (dual spec / manual off-spec): cmp (Equip.Compare against the other spec's owned base), o
-- (Context.Other) -> { "<Spec> (other spec|off-spec)", gain text, left color, right color }
local BLUE = { 0.4, 0.7, 1 }
function Tooltip.OtherLine(cmp, o)
	local right, color
	if cmp.equipped then
		right, color = "you have it", GREY
	elseif cmp.blocked then
		right, color = "not for " .. ns.Spec.Title(o.cls, o.spec), RED
	else
		right = scoreDelta(cmp.gain, cmp.base)
		color = cmp.gain > 1e-6 and GREEN or (cmp.gain < -1e-6 and RED or GREY)
	end
	local oname = ns.Spec.Display and ns.Spec.Display(o.cls, o.spec, o.mode) or ns.Spec.Title(o.cls, o.spec)
	return { oname .. (o.group == "off" and " (off-spec)" or " (other spec)"), right, BLUE, color }
end

-- Visual tooltip cards (GameTooltip_InsertFrame) ---------------------------------------------------------
-- Native classic WoW icons per spec (and per class for Dungeon Healing mode).
local SPEC_ICON = {
	["priest/discipline"] = "Interface\\Icons\\Spell_Holy_WordFortitude",
	["priest/holy"] = "Interface\\Icons\\Spell_Holy_HolyBolt",
	["priest/shadow"] = "Interface\\Icons\\Spell_Shadow_Shadowform",
	["mage/arcane"] = "Interface\\Icons\\Spell_Holy_MagicalSentry",
	["mage/fire"] = "Interface\\Icons\\Spell_Fire_FireBolt02",
	["mage/frost"] = "Interface\\Icons\\Spell_Frost_FrostBolt02",
	["warlock/affliction"] = "Interface\\Icons\\Spell_Shadow_DeathCoil",
	["warlock/demonology"] = "Interface\\Icons\\Spell_Shadow_SummonVoidWalker",
	["warlock/destruction"] = "Interface\\Icons\\Spell_Shadow_RainOfFire",
	["druid/balance"] = "Interface\\Icons\\Spell_Nature_StarFall",
	["druid/feral"] = "Interface\\Icons\\Ability_Druid_CatForm",
	["druid/bear"] = "Interface\\Icons\\Ability_Racial_BearForm",
	["druid/restoration"] = "Interface\\Icons\\Spell_Nature_HealingTouch",
	["shaman/elemental"] = "Interface\\Icons\\Spell_Nature_Lightning",
	["shaman/enhancement"] = "Interface\\Icons\\Spell_Nature_LightningShield",
	["shaman/restoration"] = "Interface\\Icons\\Spell_Nature_MagicImmunity",
	["paladin/holy"] = "Interface\\Icons\\Spell_Holy_HolyBolt",
	["paladin/protection"] = "Interface\\Icons\\Spell_Holy_DevotionAura",
	["paladin/retribution"] = "Interface\\Icons\\Spell_Holy_AuraOfLight",
	["warrior/arms"] = "Interface\\Icons\\Ability_Warrior_SavageBlow",
	["warrior/fury"] = "Interface\\Icons\\Ability_Warrior_InnerRage",
	["warrior/protection"] = "Interface\\Icons\\Ability_Warrior_DefensiveStance",
	["rogue/assassination"] = "Interface\\Icons\\Ability_Rogue_Eviscerate",
	["rogue/combat"] = "Interface\\Icons\\Ability_BackStab",
	["rogue/subtlety"] = "Interface\\Icons\\Ability_Stealth",
	["hunter/beastmastery"] = "Interface\\Icons\\Ability_Hunter_BeastTaming",
	["hunter/marksmanship"] = "Interface\\Icons\\Ability_Marksmanship",
	["hunter/survival"] = "Interface\\Icons\\Ability_Hunter_SwiftStrike",
}
local HEAL_ICON = {
	priest = "Interface\\Icons\\Spell_Holy_FlashHeal",
	paladin = "Interface\\Icons\\Spell_Holy_HolyBolt",
	shaman = "Interface\\Icons\\Spell_Nature_MagicImmunity",
	druid = "Interface\\Icons\\Spell_Nature_HealingTouch",
}
local function specIcon(cls, spec, mode)
	if (mode == "dungeon_heal" or mode == "raid_heal") and HEAL_ICON[cls] then return HEAL_ICON[cls] end
	return SPEC_ICON[(cls or "") .. "/" .. (spec or "")] or "Interface\\Icons\\INV_Misc_QuestionMark"
end
Tooltip.SpecIcon = specIcon

local function shortName(s, max)
	if type(s) ~= "string" then return "" end
	max = max or 22
	if #s <= max then return s end
	return s:sub(1, max - 3) .. "..."
end

-- What the item is compared against ("vs Catacomb Cloak", "vs both hands", "vs empty slot").
function Tooltip.VsText(cmp, ctx)
	if not cmp or cmp.equipped or cmp.blocked then return "" end
	if cmp.empty then return "vs empty slot" end
	local worn = ctx and ctx.worn
	local mh = worn and worn[16] and worn[16].inst
	if cmp.slot == 17 and mh and mh.inv == 17 and levelingQuest(ctx) then return "vs " .. shortName(mh.name or "two-hander") end
	if cmp.bothHands or cmp.note == "replaces main and off hand" then return "vs both hands" end
	if cmp.vsOwned and ns.Equip and ns.Equip.OwnedText then
		local t = ns.Equip.OwnedText(ctx.worn)
		if t then return "vs " .. shortName(t, 24) end
	end
	local e = ctx and ctx.worn and cmp.slot and ctx.worn[cmp.slot]
	if e and e.inst and e.inst.name then return "vs " .. shortName(e.inst.name, 22) end
	return "vs empty slot"
end

local function makeBox(parent)
	local b = CreateFrame("Frame", nil, parent)
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	b.edges = {}
	local pts = {
		{ "TOPLEFT", "TOPRIGHT", 1, true },
		{ "BOTTOMLEFT", "BOTTOMRIGHT", 1, true },
		{ "TOPLEFT", "BOTTOMLEFT", 1, false },
		{ "TOPRIGHT", "BOTTOMRIGHT", 1, false },
	}
	for i, p in ipairs(pts) do
		local t = b:CreateTexture(nil, "BORDER")
		t:SetPoint(p[1], b, p[1])
		t:SetPoint(p[2], b, p[2])
		if p[4] then t:SetHeight(p[3]) else t:SetWidth(p[3]) end
		b.edges[i] = t
	end
	function b:SetTheme(bg, border)
		self.bg:SetColorTexture(bg[1], bg[2], bg[3], bg[4] or 0.9)
		for _, t in ipairs(self.edges) do t:SetColorTexture(border[1], border[2], border[3], border[4] or 1) end
	end
	return b
end

local function makeText(parent, template, size, r, g_, b)
	local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
	if fs.GetFont and fs.SetFont then
		local f, _, fl = fs:GetFont()
		if f then fs:SetFont(f, size, fl) end
	end
	if r then fs:SetTextColor(r, g_, b) end
	return fs
end

local function setArrow(tex, dir, r, g_, b, desat)
	if not dir then tex:Hide() return end
	if tex.SetAtlas then tex:SetAtlas("bags-greenarrow", false) end
	if tex.SetDesaturated then tex:SetDesaturated(desat and true or false) end
	if tex.SetRotation then
		tex:SetRotation(dir == "down" and math.pi or 0)
	end
	if tex.SetVertexColor then tex:SetVertexColor(r, g_, b, 1) end
	tex:Show()
end

local CARD_W = 296
local THEME_UP = { { 0.07, 0.16, 0.10, 0.92 }, { 0.22, 0.80, 0.44, 0.95 } }
local THEME_EQ = { { 0.08, 0.12, 0.18, 0.90 }, { 0.30, 0.55, 0.82, 0.85 } }
local THEME_BAD = { { 0.16, 0.08, 0.08, 0.90 }, { 0.72, 0.28, 0.28, 0.90 } }
local THEME_NEUTRAL = { { 0.10, 0.10, 0.13, 0.90 }, { 0.32, 0.33, 0.38, 0.85 } }
local THEME_OFF_UP = { { 0.07, 0.13, 0.21, 0.92 }, { 0.32, 0.66, 1.00, 0.95 } }
local THEME_OFF_EQ = { { 0.09, 0.11, 0.15, 0.88 }, { 0.28, 0.36, 0.48, 0.75 } }

local dockCards = setmetatable({}, { __mode = "k" })

local function buildCardInterior(c, host)
	c.brandIcon = host:CreateTexture(nil, "ARTWORK")
	c.brandIcon:SetSize(14, 14)
	c.brandIcon:SetPoint("TOPLEFT", 2, 0)
	c.brandIcon:SetTexture("Interface\\AddOns\\PoleSimGear\\Media\\polestar")

	c.brand = makeText(host, "GameFontNormal", 12, 0.95, 0.79, 0.41)
	c.brand:SetPoint("LEFT", c.brandIcon, "RIGHT", 5, 0)
	c.brand:SetText("PoleSim Gear")

	c.bandTag = makeText(host, "GameFontHighlightSmall", 10, 0.55, 0.60, 0.68)
	c.bandTag:SetPoint("TOPRIGHT", -2, -1)

	-- Primary spec card
	local m = makeBox(host)
	c.main = m
	m:SetPoint("TOPLEFT", 0, -17)
	m:SetPoint("TOPRIGHT", 0, -17)
	m:SetHeight(56)

	m.icon = m:CreateTexture(nil, "ARTWORK")
	m.icon:SetSize(16, 16)
	m.icon:SetPoint("TOPLEFT", 8, -7)
	if m.icon.SetTexCoord then m.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end

	m.score = makeText(m, "GameFontHighlight", 13, 1, 1, 1)
	m.score:SetPoint("TOPRIGHT", -8, -7)

	m.spec = makeText(m, "GameFontNormal", 12, 0.96, 0.82, 0.45)
	m.spec:SetPoint("LEFT", m.icon, "RIGHT", 6, 0)
	m.spec:SetPoint("RIGHT", m.score, "LEFT", -8, 0)
	if m.spec.SetJustifyH then m.spec:SetJustifyH("LEFT") end
	if m.spec.SetWordWrap then m.spec:SetWordWrap(false) end

	m.arrow = m:CreateTexture(nil, "ARTWORK")
	m.arrow:SetSize(12, 12)
	m.arrow:SetPoint("TOPLEFT", 10, -27)

	m.delta = makeText(m, "GameFontNormal", 12, 0.3, 1, 0.45)
	m.delta:SetPoint("LEFT", m.arrow, "RIGHT", 4, 0)

	m.vs = makeText(m, "GameFontHighlightSmall", 11, 0.74, 0.76, 0.80)
	m.vs:SetPoint("TOPRIGHT", -8, -27)
	m.vs:SetPoint("LEFT", m.delta, "RIGHT", 8, 0)
	if m.vs.SetJustifyH then m.vs:SetJustifyH("RIGHT") end
	if m.vs.SetWordWrap then m.vs:SetWordWrap(false) end

	m.hint = makeText(m, "GameFontHighlightSmall", 10, 0.56, 0.58, 0.64)
	m.hint:SetPoint("BOTTOMRIGHT", -8, 6)
	if m.hint.SetJustifyH then m.hint:SetJustifyH("RIGHT") end
	if m.hint.SetWordWrap then m.hint:SetWordWrap(false) end

	m.sub = makeText(m, "GameFontHighlightSmall", 10, 0.64, 0.66, 0.72)
	m.sub:SetPoint("BOTTOMLEFT", 8, 6)
	m.sub:SetPoint("RIGHT", m.hint, "LEFT", -6, 0)
	if m.sub.SetJustifyH then m.sub:SetJustifyH("LEFT") end
	if m.sub.SetWordWrap then m.sub:SetWordWrap(false) end

	c.check = makeText(host, "GameFontHighlightSmall", 11, 0.78, 0.86, 1)
	c.check:SetPoint("TOPLEFT", m, "BOTTOMLEFT", 8, -5)
	c.check:SetWidth(CARD_W - 16)
	c.check:SetJustifyH("LEFT")
	c.check:SetWordWrap(true)

	-- Secondary compact off-spec / other-spec card
	local o = makeBox(host)
	c.off = o
	o:SetPoint("TOPLEFT", m, "BOTTOMLEFT", 0, -4)
	o:SetPoint("TOPRIGHT", m, "BOTTOMRIGHT", 0, -4)
	o:SetHeight(24)

	o.icon = o:CreateTexture(nil, "ARTWORK")
	o.icon:SetSize(14, 14)
	o.icon:SetPoint("LEFT", 8, 0)
	if o.icon.SetTexCoord then o.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end

	o.score = makeText(o, "GameFontHighlightSmall", 11, 0.95, 0.95, 0.98)
	o.score:SetPoint("RIGHT", -8, 0)

	o.delta = makeText(o, "GameFontNormalSmall", 11, 0.4, 0.78, 1)
	o.delta:SetPoint("RIGHT", o.score, "LEFT", -8, 0)

	o.arrow = o:CreateTexture(nil, "ARTWORK")
	o.arrow:SetSize(10, 10)
	o.arrow:SetPoint("RIGHT", o.delta, "LEFT", -3, 0)

	o.spec = makeText(o, "GameFontNormalSmall", 11, 0.92, 0.80, 0.48)
	o.spec:SetPoint("LEFT", o.icon, "RIGHT", 5, 0)
	o.spec:SetPoint("RIGHT", o.arrow, "LEFT", -6, 0)
	if o.spec.SetJustifyH then o.spec:SetJustifyH("LEFT") end
	if o.spec.SetWordWrap then o.spec:SetWordWrap(false) end
end

-- Taint-free docked companion card parented to UIParent (never passed to GameTooltip_InsertFrame,
-- never queries GameTooltip:GetWidth(), and never muted by tooltip-replacing addons like DaylightUI).
local function getDockCard(tooltip)
	local c = dockCards[tooltip]
	if c then return c end
	c = makeBox(UIParent)
	if c.SetFrameStrata then c:SetFrameStrata("TOOLTIP") end
	if c.SetClampedToScreen then c:SetClampedToScreen(true) end
	c:SetTheme({ 0.047, 0.059, 0.082, 0.97 }, { 0.541, 0.427, 0.196, 1 })
	c:SetSize(CARD_W + 16, 94)
	c.body = CreateFrame("Frame", nil, c)
	c.body:SetPoint("TOPLEFT", 8, -8)
	c.body:SetPoint("BOTTOMRIGHT", -8, 8)
	buildCardInterior(c, c.body)
	c.detailBox = makeBox(c.body)
	c.detailBox:SetTheme({ 0.08, 0.10, 0.15, 0.94 }, { 0.22, 0.27, 0.36, 0.92 })
	c.detailBox:Hide()
	c.detailRows = {}
	c.detailDivs = {}
	c.partDiv = c.body:CreateTexture(nil, "ARTWORK")
	c.partDiv:SetHeight(1)
	c.partDiv:SetColorTexture(0.24, 0.28, 0.36, 0.8)
	c.partDiv:Hide()
	c.parts = {}
	c.offPartDiv = c.body:CreateTexture(nil, "ARTWORK")
	c.offPartDiv:SetHeight(1)
	c.offPartDiv:SetColorTexture(0.22, 0.36, 0.56, 0.85)
	c.offPartDiv:Hide()
	c.offParts = {}
	c:Hide()
	dockCards[tooltip] = c
	return c
end

-- Build Shift-breakdown rows for either the primary spec or the off-spec/other spec:
-- { { left, right, rightColor, leftColor? }, ... }
function Tooltip.BreakdownRows(cmp, inst, ctx, isOff)
	local rows = {}
	if not (cmp and inst and ctx and ctx.w and ns.Score) then return rows end
	local role = ns.Equip.ROLE_OF_SLOT[cmp.slot] or "gear"
	if inst.inv == 17 then role = "mh" end
	local filled = inst.filled or {}
	for _, p in ipairs(ns.Score.Parts(inst, ctx.w, ctx.cls, role)) do
		if p[1] == "effect" then
			rows[#rows + 1] = { p[3], format("%.2f", p[5]), { 0.95, 0.80, 0.42 }, { 0.95, 0.80, 0.42 } }
		else
			local name = label(p[1]) .. (p[1] ~= p[3] and (" as " .. label(p[3])) or "")
			rows[#rows + 1] = { format("%s %s x %s%s", name, g(p[2]), g(p[4]), filled[p[1]] and " (table)" or ""),
				format("%.2f", p[5]), { 0.72, 0.76, 0.83 } }
		end
	end
	if isOff then
		local eff, edef = 0, nil
		if ns.Score.EffectBonus then eff, edef = ns.Score.EffectBonus(inst, ctx.w) end
		if cmp.hitCapNote then
			rows[#rows + 1] = { cmp.hitCapNote, "", { 0.98, 0.78, 0.28 }, { 0.98, 0.78, 0.28 } }
		elseif eff ~= 0 and edef and edef.note then
			rows[#rows + 1] = { shortName(edef.note, 42), "", { 0.95, 0.80, 0.42 }, { 0.95, 0.80, 0.42 } }
		elseif eff == 0 and ns.Score.UnscoredEffect and ns.Score.UnscoredEffect(inst, ctx.w) then
			rows[#rows + 1] = { "Has equip/use effect (not scored)", "", { 1, 0.65, 0.25 }, { 1, 0.65, 0.25 } }
		end
	end
	if not cmp.equipped and not cmp.blocked then
		if cmp.hitCapAdj and math.abs(cmp.hitCapAdj) > 1e-4 then
			rows[#rows + 1] = { "Hit cap adjustment", format("%+.2f", cmp.hitCapAdj), { 0.98, 0.78, 0.28 }, { 0.98, 0.78, 0.28 } }
		end
		if cmp.setParts and #cmp.setParts > 0 then
			for _, sp in ipairs(cmp.setParts) do
				local sc = (sp[5] or 0) >= 0 and GREEN or { 1, 0.5, 0.25 }
				rows[#rows + 1] = { sp[3], format("%+.2f", sp[5] or 0), sc, sc }
			end
		end
		rows[#rows + 1] = { (isOff or cmp.vsOwned) and "Minus best owned" or "Minus worn", format("%.2f", cmp.base), { 0.58, 0.63, 0.72 } }
		local upColor = isOff and BLUE or GREEN
		local dc = cmp.gain > 1e-6 and upColor or (cmp.gain < -1e-6 and RED or GREY)
		rows[#rows + 1] = { "Gain", format("%+.2f", cmp.gain), dc }
	end
	return rows
end

local function hideDock(tooltip)
	local c = dockCards[tooltip]
	if c then c:Hide() end
end
Tooltip.HideDock = hideDock

local function populateCard(c, cmp, inst, ctx, ohit, o, shift, topOff)
	c.bandTag:SetText(format("%sLvl %d-%d", levelingQuest(ctx) and "Questing  " or "", ctx.lo, ctx.band.upTo))

	local m = c.main
	local specName = ns.Spec and ns.Spec.Display and ns.Spec.Display(ctx.cls, ctx.spec, ctx.mode) or title(ctx.spec)
	m.icon:SetTexture(specIcon(ctx.cls, ctx.spec, ctx.mode))
	m.spec:SetText(specName)
	m.score:SetText(format("%.1f", cmp.score))

	if cmp.equipped then
		m:SetTheme(THEME_EQ[1], THEME_EQ[2])
		setArrow(m.arrow, nil)
		m.delta:ClearAllPoints()
		m.delta:SetPoint("TOPLEFT", 8, -27)
		m.delta:SetTextColor(0.45, 0.78, 1)
		m.delta:SetText(cmp.owned and "Best you have (in bags)" or "Equipped")
	elseif cmp.blocked then
		m:SetTheme(THEME_BAD[1], THEME_BAD[2])
		setArrow(m.arrow, nil)
		m.delta:ClearAllPoints()
		m.delta:SetPoint("TOPLEFT", 8, -27)
		m.delta:SetTextColor(1, 0.42, 0.42)
		m.delta:SetText("Not for " .. title(ctx.spec))
	elseif cmp.gain > 1e-6 then
		m:SetTheme(THEME_UP[1], THEME_UP[2])
		setArrow(m.arrow, "up", 1, 1, 1, false)
		m.delta:ClearAllPoints()
		m.delta:SetPoint("LEFT", m.arrow, "RIGHT", 4, 0)
		m.delta:SetTextColor(0.30, 1, 0.50)
		m.delta:SetText(scoreDelta(cmp.gain, cmp.base))
	elseif cmp.gain < -1e-6 then
		m:SetTheme(THEME_NEUTRAL[1], THEME_NEUTRAL[2])
		setArrow(m.arrow, "down", 1, 0.22, 0.22, true)
		m.delta:ClearAllPoints()
		m.delta:SetPoint("LEFT", m.arrow, "RIGHT", 4, 0)
		m.delta:SetTextColor(1, 0.44, 0.44)
		m.delta:SetText(scoreDelta(cmp.gain, cmp.base))
	else
		m:SetTheme(THEME_NEUTRAL[1], THEME_NEUTRAL[2])
		setArrow(m.arrow, nil)
		m.delta:ClearAllPoints()
		m.delta:SetPoint("TOPLEFT", 8, -27)
		m.delta:SetTextColor(0.70, 0.72, 0.76)
		m.delta:SetText("Same score (0.0)")
	end

	m.vs:SetText(Tooltip.VsText(cmp, ctx))

	-- Bottom sub-line: requires level / blocked reason / note / modeled or unscored effect / reference stat
	local reqLvl = cmp.reqLevel or ((inst.rl or 0) > (ctx.level or 0) and inst.rl or nil)
	local eff, edef = 0, nil
	if ns.Score and ns.Score.EffectBonus then eff, edef = ns.Score.EffectBonus(inst, ctx.w) end
	local unscored = eff == 0 and ns.Score and ns.Score.UnscoredEffect and ns.Score.UnscoredEffect(inst, ctx.w)
	if cmp.blocked then
		m.sub:SetTextColor(1, 0.45, 0.45)
		m.sub:SetText(shortName(cmp.blocked, 36))
	elseif reqLvl then
		m.sub:SetTextColor(1, 0.82, 0)
		m.sub:SetText(format("Requires level %d", reqLvl))
	elseif cmp.hitCapNote then
		m.sub:SetTextColor(0.98, 0.78, 0.28)
		m.sub:SetText(shortName(cmp.hitCapNote, 36))
	elseif cmp.setParts and #cmp.setParts > 0 and not cmp.equipped then
		local sp = cmp.setParts[1]
		local sc = (sp[5] or 0) >= 0 and GREEN or { 1, 0.5, 0.25 }
		m.sub:SetTextColor(sc[1], sc[2], sc[3])
		m.sub:SetText(shortName(format("%s (%+.1f)", sp[3], sp[5] or 0), 36))
	elseif cmp.note and cmp.note ~= "replaces main and off hand" and not (levelingQuest(ctx) and cmp.note == "against your weaker one") then
		m.sub:SetTextColor(0.70, 0.72, 0.78)
		m.sub:SetText(shortName(cmp.note, 34))
	elseif eff ~= 0 and edef then
		if edef.note then
			m.sub:SetTextColor(0.95, 0.80, 0.42)
			m.sub:SetText(shortName(edef.note, 36))
		else
			m.sub:SetTextColor(0.55, 0.88, 0.78)
			m.sub:SetText(shortName("Includes " .. (edef.label or "effect"), 36))
		end
	elseif unscored then
		m.sub:SetTextColor(1, 0.65, 0.25)
		m.sub:SetText("Has equip/use effect (not scored)")
	else
		m.sub:SetTextColor(0.60, 0.62, 0.68)
		m.sub:SetText("Points of " .. shortName(label(ctx.ref), 26))
	end
	m.hint:SetText(shift and "Shift: breakdown below" or "Shift: how?")

	local totalH = (topOff + 17) + 56
	if ohit and o then
		local ocmp = ohit[2]
		local ob = c.off
		ob:Show()
		ob.icon:SetTexture(specIcon(o.cls, o.spec, o.mode))
		local oname = ns.Spec and ns.Spec.Display and ns.Spec.Display(o.cls, o.spec, o.mode) or title(o.spec)
		ob.spec:SetText(shortName(oname, 22))
		ob.score:SetText(format("%.1f", ocmp.score))
		if ocmp.equipped then
			ob:SetTheme(THEME_OFF_EQ[1], THEME_OFF_EQ[2])
			setArrow(ob.arrow, nil)
			ob.delta:SetTextColor(0.45, 0.78, 1)
			ob.delta:SetText("Best you have")
		elseif ocmp.blocked then
			ob:SetTheme(THEME_BAD[1], THEME_BAD[2])
			setArrow(ob.arrow, nil)
			ob.delta:SetTextColor(1, 0.42, 0.42)
			ob.delta:SetText("Blocked")
		elseif ocmp.gain > 1e-6 then
			ob:SetTheme(THEME_OFF_UP[1], THEME_OFF_UP[2])
			setArrow(ob.arrow, "up", 0.38, 0.80, 1, true)
			ob.delta:SetTextColor(0.40, 0.85, 1)
			ob.delta:SetText(scoreDelta(ocmp.gain))
		else
			ob:SetTheme(THEME_NEUTRAL[1], THEME_NEUTRAL[2])
			local isDown = ocmp.gain < -1e-6
			setArrow(ob.arrow, isDown and "down" or nil, 1, 0.26, 0.26, true)
			if isDown then
				ob.delta:SetTextColor(1, 0.46, 0.46)
			else
				ob.delta:SetTextColor(0.65, 0.67, 0.72)
			end
			ob.delta:SetText(scoreDelta(ocmp.gain))
		end
		totalH = totalH + 4 + 24
	else
		c.off:Hide()
	end
	return totalH
end

local function setFontSize(fs, size)
	if fs.GetFont and fs.SetFont then
		local f, _, fl = fs:GetFont()
		if f then fs:SetFont(f, size, fl) end
	end
end

local function plainLen(s)
	return #(tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "  "):gsub("|A.-|a", "  "))
end

local function renderPartBlock(body, div, pool, rows, yStart)
	if not rows or #rows == 0 then
		div:Hide()
		for i = 1, #pool do pool[i].l:Hide(); pool[i].r:Hide() end
		return yStart
	end
	div:ClearAllPoints()
	div:SetPoint("TOPLEFT", 0, -(yStart + 5))
	div:SetPoint("TOPRIGHT", 0, -(yStart + 5))
	div:Show()
	local y = yStart + 10
	for i, r in ipairs(rows) do
		local pr = pool[i]
		if not pr then
			pr = {
				l = makeText(body, "GameFontHighlightSmall", 10, 0.72, 0.76, 0.83),
				r = makeText(body, "GameFontHighlightSmall", 10, 0.86, 0.89, 0.94),
			}
			if pr.l.SetJustifyH then pr.l:SetJustifyH("LEFT") end
			if pr.l.SetWordWrap then pr.l:SetWordWrap(false) end
			if pr.r.SetJustifyH then pr.r:SetJustifyH("RIGHT") end
			pool[i] = pr
		end
		pr.l:ClearAllPoints(); pr.r:ClearAllPoints()
		pr.r:SetPoint("TOPRIGHT", -2, -y)
		pr.l:SetPoint("TOPLEFT", 2, -y)
		pr.l:SetPoint("RIGHT", pr.r, "LEFT", -8, 0)
		local lc = r[4] or { 0.72, 0.76, 0.83 }
		pr.l:SetTextColor(lc[1], lc[2], lc[3])
		pr.r:SetTextColor(r[3][1], r[3][2], r[3][3])
		pr.l:SetText(r[1])
		pr.r:SetText(r[2])
		pr.l:Show(); pr.r:Show()
		y = y + 14
	end
	for i = #rows + 1, #pool do pool[i].l:Hide(); pool[i].r:Hide() end
	return y
end

-- Both equipped rings compared against a hovered ring (inv == 11), so players can see at a glance
-- how a ring stacks up against Ring 1 and Ring 2 (not only the weaker one).
function Tooltip.RingRows(cmp, inst, ctx)
	local rows = {}
	if not (inst and inst.inv == 11 and cmp and not cmp.equipped and not cmp.blocked and ctx and ctx.worn) then
		return rows
	end
	local uniqueMatch = cmp.note == "unique: replaces the one you wear"
	for idx = 1, 2 do
		local slot = 10 + idx
		local e = ctx.worn[slot]
		local name = (e and e.inst and e.inst.name) or "(empty)"
		local base = e and e.score or 0
		local right, rc
		if uniqueMatch and slot ~= cmp.slot then
			right, rc = "unique", { 0.58, 0.62, 0.70 }
		else
			local adj = 0
			local rep = e and e.inst and { e.inst } or {}
			if ctx.w and ns.Score and ns.Score.HitCapAdjust then
				adj = ns.Score.HitCapAdjust(inst, rep, ctx.w, ctx) or 0
			end
			local sd = 0
			if ctx.w and ns.Score and ns.Score.SetBonusDelta then
				local wc = ctx.wornSetCounts or (ns.Score.WornSetCounts and ns.Score.WornSetCounts(ctx.worn))
				sd = ns.Score.SetBonusDelta(inst, rep, wc, ctx.w) or 0
			end
			local gain = (cmp.score - base) + adj + sd
			if gain > 1e-6 then
				right, rc = scoreDelta(gain, base), { 0.30, 1, 0.50 }
			elseif gain < -1e-6 then
				right, rc = scoreDelta(gain, base), { 1, 0.44, 0.44 }
			else
				right, rc = "0.0", { 0.70, 0.72, 0.76 }
			end
		end
		rows[#rows + 1] = {
			left = format("Ring %d: %s", idx, name),
			right = right,
			lc = slot == cmp.slot and { 0.90, 0.92, 0.96 } or { 0.65, 0.70, 0.78 },
			rc = rc,
			size = 10,
		}
	end
	return rows
end

function Tooltip.DockCard(tooltip) return dockCards[tooltip] end

local function showDockCard(tooltip, cmp, inst, ctx, ohit, o, shift, details)
	if not (type(CreateFrame) == "function" and tooltip and tooltip.GetObjectType and tooltip:GetObjectType() == "GameTooltip") then return false end
	local check = dungeonCheck(cmp, inst, ctx)
	local c = getDockCard(tooltip)
	populateCard(c, cmp, inst, ctx, ohit, o, shift, 0)
	local totalH = 17 + 56 -- header (17) + main spec box (56)
	if check then
		c.check:SetText(check)
		c.check:Show()
		local h = c.check.GetStringHeight and c.check:GetStringHeight()
		if type(h) ~= "number" or secret(h) or h <= 0 then
			h = 0
			for line in check:gmatch("[^\n]+") do h = h + 14 * math.ceil(plainLen(line) / 40) end
		end
		totalH = totalH + math.ceil(h) + 9
	else
		c.check:SetText("")
		c.check:Hide()
	end
	-- 1. Main spec Shift breakdown directly below main spec box
	local mainRows = shift and Tooltip.BreakdownRows(cmp, inst, ctx, false) or {}
	totalH = renderPartBlock(c.body, c.partDiv, c.parts, mainRows, totalH)
	-- 2. Off-spec box directly below main spec (and its Shift breakdown), followed by off-spec's own Shift breakdown
	if ohit and o then
		c.off:ClearAllPoints()
		c.off:SetPoint("TOPLEFT", 0, -(totalH + 4))
		c.off:SetPoint("TOPRIGHT", 0, -(totalH + 4))
		totalH = totalH + 4 + 24
		local offRows = shift and Tooltip.BreakdownRows(ohit[2], ohit[1] or inst, o, true) or {}
		totalH = renderPartBlock(c.body, c.offPartDiv, c.offParts, offRows, totalH)
	else
		c.offPartDiv:Hide()
		for i = 1, #c.offParts do c.offParts[i].l:Hide(); c.offParts[i].r:Hide() end
	end
	local ringRows = Tooltip.RingRows(cmp, inst, ctx)
	if #ringRows > 0 then
		local merged = {}
		for _, rr in ipairs(ringRows) do merged[#merged + 1] = rr end
		if details and #details > 0 then
			merged[#merged + 1] = { divider = true }
			for _, d in ipairs(details) do merged[#merged + 1] = d end
		end
		details = merged
	end
	if details and #details > 0 then
		local box = c.detailBox
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", 0, -(totalH + 4))
		box:SetPoint("TOPRIGHT", 0, -(totalH + 4))
		local y, ri, di = 6, 0, 0
		for _, item in ipairs(details) do
			if item.divider then
				di = di + 1
				local dv = c.detailDivs[di]
				if not dv then
					dv = box:CreateTexture(nil, "ARTWORK")
					dv:SetHeight(1)
					dv:SetColorTexture(0.22, 0.26, 0.35, 0.85)
					c.detailDivs[di] = dv
				end
				dv:ClearAllPoints()
				dv:SetPoint("TOPLEFT", 8, -(y + 2))
				dv:SetPoint("TOPRIGHT", -8, -(y + 2))
				dv:Show()
				y = y + 7
			elseif item.left ~= nil then
				ri = ri + 1
				local dr = c.detailRows[ri]
				if not dr then
					dr = {
						l = makeText(box, "GameFontHighlightSmall", 11, 0.72, 0.76, 0.83),
						r = makeText(box, "GameFontHighlightSmall", 11, 0.92, 0.94, 0.98),
					}
					if dr.l.SetJustifyH then dr.l:SetJustifyH("LEFT") end
					if dr.r.SetJustifyH then dr.r:SetJustifyH("RIGHT") end
					c.detailRows[ri] = dr
				end
				local sz = item.size or 11
				setFontSize(dr.l, sz); setFontSize(dr.r, sz)
				if dr.l.SetWordWrap then dr.l:SetWordWrap(false) end
				dr.l:ClearAllPoints(); dr.r:ClearAllPoints()
				dr.r:SetPoint("TOPRIGHT", -8, -y)
				dr.l:SetPoint("TOPLEFT", 8, -y)
				dr.l:SetPoint("RIGHT", dr.r, "LEFT", -8, 0)
				local lc = item.lc or { 0.65, 0.70, 0.78 }
				local rc = item.rc or { 0.92, 0.94, 0.98 }
				dr.l:SetTextColor(lc[1], lc[2], lc[3])
				dr.r:SetTextColor(rc[1], rc[2], rc[3])
				dr.l:SetText(item.left)
				dr.r:SetText(item.right or "")
				dr.l:Show(); dr.r:Show()
				y = y + sz + 4
			elseif item.text then
				ri = ri + 1
				local dr = c.detailRows[ri]
				if not dr then
					dr = {
						l = makeText(box, "GameFontHighlightSmall", 10, 0.72, 0.76, 0.83),
						r = makeText(box, "GameFontHighlightSmall", 10, 0.92, 0.94, 0.98),
					}
					if dr.l.SetJustifyH then dr.l:SetJustifyH("LEFT") end
					if dr.r.SetJustifyH then dr.r:SetJustifyH("RIGHT") end
					c.detailRows[ri] = dr
				end
				local sz = item.size or 10
				setFontSize(dr.l, sz)
				if dr.l.SetWordWrap then dr.l:SetWordWrap(true) end
				dr.r:Hide()
				dr.l:ClearAllPoints()
				dr.l:SetWidth(CARD_W - 16)
				local tc = item.c or { 0.68, 0.72, 0.80 }
				dr.l:SetTextColor(tc[1], tc[2], tc[3])
				dr.l:SetText(item.text)
				local sh = dr.l.GetStringHeight and dr.l:GetStringHeight()
				local h
				if type(sh) == "number" and not secret(sh) and sh > 0 then
					h = math.ceil(sh)
				else
					h = math.max(1, math.ceil(plainLen(item.text) / 40)) * (sz + 3)
				end
				dr.l:SetPoint("TOPLEFT", 8, -y)
				dr.l:SetPoint("TOPRIGHT", -8, -y)
				dr.l:Show()
				y = y + math.max(sz + 3, h) + 3
			end
		end
		for i = ri + 1, #c.detailRows do c.detailRows[i].l:Hide(); c.detailRows[i].r:Hide() end
		for i = di + 1, #c.detailDivs do c.detailDivs[i]:Hide() end
		local boxH = y + 4
		box:SetHeight(boxH)
		box:Show()
		totalH = totalH + 4 + boxH
	else
		c.detailBox:Hide()
		for i = 1, #c.detailRows do c.detailRows[i].l:Hide(); c.detailRows[i].r:Hide() end
		for i = 1, #c.detailDivs do c.detailDivs[i]:Hide() end
	end
	local frameH = totalH + 16
	c:SetHeight(frameH)
	c:ClearAllPoints()
	local above = false
	if type(GetCursorPosition) == "function" and UIParent and UIParent.GetEffectiveScale then
		local _, cy = GetCursorPosition()
		local sc = UIParent:GetEffectiveScale() or 1
		if type(cy) == "number" and not secret(cy) and sc > 0 and (cy / sc) < (frameH + 60) then above = true end
	end
	if above then
		c:SetPoint("BOTTOMLEFT", tooltip, "TOPLEFT", 0, 2)
		if not check then c:SetPoint("BOTTOMRIGHT", tooltip, "TOPRIGHT", 0, 2) end
	else
		c:SetPoint("TOPLEFT", tooltip, "BOTTOMLEFT", 0, -2)
		if not check then c:SetPoint("TOPRIGHT", tooltip, "BOTTOMRIGHT", 0, -2) end
	end
	c:Show()
	return true
end

-- Show the docked visual score card for Main Window / AH Panel row tooltips (never calls
-- GameTooltip_InsertFrame, so it is 100% immune to WoW 12.0 secret-value taint errors).
function Tooltip.ShowRowCard(tooltip, r, ctx, band, shift, details)
	if not (r and r.c and r.c.inst and ctx) then return false end
	local inst = r.c.inst
	local use = band or ctx
	local quest = levelingQuest(use)
	local slotId = (quest and r.compareSlot) or (r.slot and r.slot.slot)
	local partner = quest and (r.partner or r.pairWith)
	local partnerInst = quest and (r.partnerInst or (partner and partner.c.inst))
	local weapon = r.slot and (r.slot.key == "mainhand" or r.slot.key == "offhand")
	local vsOwned = not ctx.other and weapon and ns.Equip.OwnedText(use.worn or ctx.worn)
	local cmp = {
		score = r.c.score or 0,
		gain = r.gain or 0,
		base = r.base or 0,
		slot = slotId,
		partnerInst = partnerInst,
		setGain = r.setGain, setBase = r.setBase,
		other = ctx.other,
		bothHands = quest and (inst.inv == 17 or partnerInst) and use.worn and use.worn[17] ~= nil,
		unknown = r.anySuffix or (partner and partner.anySuffix) or (r.setPrice and not partnerInst)
			or (r.at and not band) or r.bundlePick,
		previewStats = not inst.link,
		future = r.at and r.at > ctx.level,
		empty = r.empty and true or false,
		note = r.note,
		vsOwned = vsOwned and true or false,
		reqLevel = (inst.rl or 0) > (ctx.level or 0) and inst.rl or nil,
		setDelta = r.setDelta,
		setParts = r.setParts,
		hitCapAdj = r.hitCapAdj,
		hitCapNote = r.hitCapNote,
	}
	local o = not ctx.other and ns.Context.Other and ns.Context.Other()
	local ohit
	if o and inst and ns.Equip and ns.Equip.Compare then
		local oc = ns.Equip.Compare(inst, o.w, o.cls, o.worn, o.canDw, o.rules, o)
		if oc then ohit = { inst, oc } end
	end
	if showDockCard(tooltip, cmp, inst, use, ohit, o, shift, details) then return true end
	return false, dungeonCheck(cmp, inst, use)
end

-- The score card/lines (switch "tooltip"), then the wishlist star line: the player's own mark, shown
-- for any starred item whether or not it is scored and whatever the switch says (one line).
local function scoreLines(tooltip, link)
	hideDock(tooltip)
	if ns.Options and ns.Options.Get("tooltip") == false then return end
	local ctx = ns.Context.Get()
	if not ctx then return end
	local hit = lookup(link, ctx)
	if not hit then
		local id = tonumber(link:match("item:(%d+)"))
		local clines = id and ns.Consumables and ns.Consumables.TooltipLines and ns.Consumables.TooltipLines(id, ctx, ns.Coexist and ns.Coexist.Label() or false)
		if clines then
			for _, l in ipairs(clines) do
				local a, b = l[3] or GREY, l[4] or GREY
				if l[2] then
					tooltip:AddDoubleLine(l[1], l[2], a[1], a[2], a[3], b[1], b[2], b[3])
				else
					tooltip:AddLine(l[1], a[1], a[2], a[3], true)
				end
			end
			drawn[tooltip] = link
		end
		return
	end
	local inst, cmp = hit[1], hit[2]
	local o = ns.Context.Other and ns.Context.Other()
	local ohit = o and lookup(link, o)
	local shift = IsShiftKeyDown()
	if showDockCard(tooltip, cmp, inst, ctx, ohit, o, shift) then
		drawn[tooltip] = link
		return
	end
	local labelled = ns.Coexist and ns.Coexist.Label() or false
	local lines = Tooltip.Lines(cmp, inst, ctx, shift, labelled)
	if ohit then table.insert(lines, 3, Tooltip.OtherLine(ohit[2], o)) end
	for _, l in ipairs(lines) do
		local a, b = l[3] or GREY, l[4] or GREY
		if l[2] then
			tooltip:AddDoubleLine(l[1], l[2], a[1], a[2], a[3], b[1], b[2], b[3])
		else
			tooltip:AddLine(l[1], a[1], a[2], a[3], true)
		end
	end
	drawn[tooltip] = link -- Shift redraws only a tooltip with the score lines (the star line never changes)
end

function Tooltip.Add(tooltip, link)
	if not link then return end
	scoreLines(tooltip, link)
	local id = tonumber(link:match("item:(%d+)"))
	-- an upcoming quest reward on the Polestar route: "Polestar: in 12 steps (Assault on Fenris Isle)"
	local route = id and ns.Route and ns.Route.ItemLine(id)
	if route then tooltip:AddLine(route, 0.3, 0.8, 1, true) end
	if ns.Wishlist and id and ns.Wishlist.HasId(id) then
		tooltip:AddLine("|A:auctionhouse-icon-favorite:12:12|a On your PoleSim wishlist", 1, 0.82, 0)
	end
end

local function forbidden(tooltip)
	if not tooltip.IsForbidden then return false end
	local ok, f = pcall(tooltip.IsForbidden, tooltip)
	return not ok or secret(f) or f
end

local function str(x) return type(x) == "string" and not secret(x) and x ~= "" and x or nil end

-- The item link from the post-call's tooltip data (the GUID of a bag/worn item, or its hyperlink, read
-- as TooltipUtil.GetDisplayedItem reads them), else the tooltip's displayed item.
local function linkOf(tooltip, data)
	if type(data) == "table" then
		local ok, link = pcall(function()
			local guid = str(data.guid) -- the GUID first, as GetDisplayedItem (Shift compares with it)
			if guid then return C_Item and C_Item.GetItemLinkByGUID and C_Item.GetItemLinkByGUID(guid) end
			return data.hyperlink
		end)
		if ok and str(link) then return link end
	end
	local ok, _, link = pcall(TooltipUtil.GetDisplayedItem, tooltip)
	return ok and str(link) or nil
end

-- A window row's item tooltip (Window.ItemTip) draws its own score lines: the hook adds none there.
local function windowRow(tooltip)
	if not tooltip.GetOwner then return false end
	local ok, owner = pcall(tooltip.GetOwner, tooltip)
	return ok and type(owner) == "table" and owner.psgItemTip == true
end

local function onItem(tooltip, data)
	if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end -- not the comparison tooltips
	if forbidden(tooltip) or windowRow(tooltip) then return end
	local link = linkOf(tooltip, data)
	if not link then return end
	local ok2, err = pcall(Tooltip.Add, tooltip, link)
	if not ok2 then ns.ReportOnce(link, err) end -- once per link per session, not on every redraw
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and TooltipUtil and TooltipUtil.GetDisplayedItem
	and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, onItem)
end

-- Shift redraws a tooltip only while it still shows the item we drew lines for (drawn[tooltip] =
-- link, set by Add, cleared on hide), never a unit/spell tooltip, and not in combat (the redraw runs
-- from an insecure event).
local function shownItem(tooltip)
	if forbidden(tooltip) or not (tooltip.IsShown and tooltip:IsShown() and tooltip.RefreshData) then return nil end
	if not tooltip.IsTooltipType then return nil end
	local ok, isItem = pcall(tooltip.IsTooltipType, tooltip, Enum.TooltipDataType.Item)
	if not ok or secret(isItem) or not isItem then return nil end
	local ok2, _, link = pcall(TooltipUtil.GetDisplayedItem, tooltip)
	if ok2 and type(link) == "string" and not secret(link) then return link end
	return nil
end

function Tooltip.OnModifier(key)
	if key ~= "LSHIFT" and key ~= "RSHIFT" then return end
	if InCombatLockdown and InCombatLockdown() then return end
	if not (Enum and Enum.TooltipDataType and TooltipUtil and TooltipUtil.GetDisplayedItem) then return end
	for _, tooltip in ipairs({ GameTooltip or false, ItemRefTooltip or false }) do
		local link = tooltip and drawn[tooltip]
		if link and shownItem(tooltip) == link then tooltip:RefreshData() end
	end
end
ns.RegisterEvent("MODIFIER_STATE_CHANGED", Tooltip.OnModifier)

for _, tooltip in ipairs({ GameTooltip or false, ItemRefTooltip or false }) do
	if tooltip and tooltip.HookScript then
		tooltip:HookScript("OnHide", function(self)
			drawn[self] = nil
			hideDock(self)
		end)
		if tooltip.HasScript and tooltip:HasScript("OnTooltipCleared") then
			tooltip:HookScript("OnTooltipCleared", function(self) hideDock(self) end)
		end
	end
	if tooltip and type(hooksecurefunc) == "function" and tooltip.SetOwner then
		hooksecurefunc(tooltip, "SetOwner", function(self) hideDock(self) end)
	end
end
