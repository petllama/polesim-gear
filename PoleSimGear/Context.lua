-- The character now: class, spec, level, band and worn items' scores, built on demand and kept until
-- something that changes scores happens (Core's STATE: level, talents, equipment, a setting).
local ADDON, ns = ...
local Context = {}
ns.Context = Context

local SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
-- The spec (key, source) is kept apart: only talents, entering the world or the player's choice change it.
local current, worn, spec, pendingItems = nil, {}, nil, {}
-- Weapon swap (Options ownedBase): the weapons in the bags (Live instances; nil = not read since the last
-- STATE) and the comparison base per band (Equip.OwnedBase over the worn items)
local owned, bases = nil, {}
local none = false -- Get found no weights or no band: kept like current (until STATE)
-- Dual spec: the other spec's context (Context.Other), its nothing-found mark, every gear item in the bags,
-- and whether the window shows the other spec (cleared with everything else, before SCORES_CHANGED)
local other, otherNone, ownedAll = nil, false, nil
local forSpec = {} -- AH spec picker: contexts for other class specs, cleared on STATE / ClearForSpec
local viewOther = false
local previewMode, previewCtx = nil, nil -- window-only Level 60 (Endgame) Look Ahead preview
local SPEC_EVENTS = { TRAIT_CONFIG_UPDATED = true, CHARACTER_POINTS_CHANGED = true, PLAYER_TALENT_UPDATE = true,
	PLAYER_ENTERING_WORLD = true, SPEC = true, MODE = true, ACTIVE_PLAYER_SPECIALIZATION_CHANGED = true,
	ACTIVE_TALENT_GROUP_CHANGED = true }
-- Right after login the talents may not be readable yet (Detect finds no points): the default spec is
-- then read again after a short wait, a few times, instead of being kept until the talents change.
local RETRY_DELAY, RETRY_MAX = 2, 5
local retries, retryQueued = 0, false
local WEAPON_INV = { [13] = true, [14] = true, [17] = true, [21] = true, [22] = true, [23] = true }
local pendingSlots, wornRetries, wornQueued = {}, 0, false

-- A slot can have an item ID before its link is readable. No item-info event is
-- guaranteed when the link or a partial stat table becomes available.
local function retryWorn(id)
	if id then pendingItems[id] = true end
	if wornQueued or wornRetries >= RETRY_MAX or not (C_Timer and C_Timer.After) then return end
	wornQueued = true
	local generation = pendingSlots
	C_Timer.After(0.5, function()
		if generation ~= pendingSlots then return end
		wornRetries = wornRetries + 1
		ns.Fire("STATE", "WORN_RETRY")
	end)
end

-- With no inventory type, check the whole outfit (hit caps and set bonuses).
function Context.WornPending(inv)
	if not next(pendingSlots) then return false end
	if inv == nil then
		if pendingSlots.hidden then retryWorn() end
		return true
	end
	if inv == 11 then return pendingSlots[11] or pendingSlots[12] end
	if inv == 12 then return pendingSlots[13] or pendingSlots[14] end
	if WEAPON_INV[inv] then return pendingSlots[16] or pendingSlots[17] end
	return pendingSlots[ns.Equip.SLOT_OF_INV[inv]]
end

ns.On("STATE", function(event, arg)
	pendingSlots, wornQueued = {}, false
	if event ~= "WORN_RETRY" and event ~= "ITEM_INFO" then wornRetries = 0 end
	if event == "PLAYER_LEVEL_UP" then ns.level = arg end
	if event == "PLAYER_ENTERING_WORLD" then ns.level, retries = nil, 0 end
	if SPEC_EVENTS[event] then spec = nil end
	current, worn, pendingItems, none = nil, {}, {}, false
	owned, bases = nil, {}
	other, otherNone, ownedAll = nil, false, nil
	forSpec = {}
	previewCtx = nil
	if SPEC_EVENTS[event] or (event == "PLAYER_LEVEL_UP" and type(arg) == "number" and arg >= (ns.Bands and ns.Bands.ENDGAME_LEVEL or 60)) then
		previewMode = nil
	end
	-- the window shows the other spec: check now that one still exists (Other clears the view when not), so
	-- a spec that goes and comes back while nothing asked never brings the old view back
	if viewOther then Context.Other() end
	ns.Score.ClearCache()
	ns.Fire("SCORES_CHANGED")
end)
ns.On("DB_READY", function() spec, current, none, other, otherNone, forSpec, previewMode, previewCtx = nil, nil, false, nil, false, {}, nil, nil end) -- the saved spec choice is known now

-- A worn item the client had not loaded yet: score again once it has (this event fires for every
-- item the client loads, so only for those).
ns.RegisterEvent("GET_ITEM_INFO_RECEIVED", function(itemID)
	if itemID and pendingItems[itemID] then ns.Fire("STATE", "ITEM_INFO") end
end)

-- The class key when the addon can score at least one of its specs (melee/hunter specs wait for their
-- weapon-model data: a class with none ready is "not supported yet").
function Context.ClassKey()
	local _, file = UnitClass("player")
	local key = file and file:lower()
	return key and ns.DATA.specs[key] and #ns.Spec.Keys(key) > 0 and key or nil
end

-- Whether a one-hander may go into the off hand at this band: the class has learned Dual Wield and the
-- sim plays the spec dual wielding there (band style "dw"; casters' "any" never dual wield).
function Context.CanDw(cls, level, band)
	local p = ns.DATA.proficiency[cls]
	return p ~= nil and p.dw ~= nil and level >= p.dw and band ~= nil and band.style == "dw"
end

-- A class with no shipped weights -> "<Class> isn't supported yet" (said once at login; the window and
-- /psg say it again on demand), else nil.
function Context.Unsupported()
	if Context.ClassKey() then return nil end
	local name, file = UnitClass("player")
	if not (name or file) then return nil end
	return (name or file) .. " isn't supported yet"
end
-- The class is supported but the spec in use has no weights (Feral, Enhancement, Protection,
-- Retribution from the talents): "<Class> <Spec> isn't supported yet. ...", spec key (Get says it once
-- per spec in chat; the window shows it), else nil. Nothing is scored with another spec's weights.
local unsupportedSpec, toldSpec = nil, {}
function Context.SpecUnsupported()
	if not unsupportedSpec then return nil end
	local name, file = UnitClass("player")
	local key = unsupportedSpec
	return string.format("%s %s isn't supported yet. Pick a supported spec in Settings to use its weights.",
		name or file or "", key:sub(1, 1):upper() .. key:sub(2)), key
end
local toldUnsupported = false
ns.RegisterEvent("PLAYER_LOGIN", function()
	local msg = not toldUnsupported and Context.Unsupported()
	if msg then
		toldUnsupported = true
		ns.Print(msg)
	end
end)

function Context.Level()
	return ns.level or UnitLevel("player") or 1
end

-- The worn items scored with a band's weights: slot -> { inst, score } (cached per band).
function Context.WornAt(cls, band)
	local hit = worn[band]
	if hit then return hit end
	local out = {}
	for _, slot in ipairs(SLOTS) do
		local link = GetInventoryItemLink("player", slot)
		if issecretvalue and issecretvalue(link) then
			pendingSlots.hidden = true
		elseif link then
			local inst, pending = ns.Live.Instance(link)
			if inst then
				out[slot] = { inst = inst, score = ns.Score.Score(inst, band.w, cls, ns.Equip.ROLE_OF_SLOT[slot] or "gear") }
				if inst.statsUnknown then pendingSlots.hidden = true end
				if inst.fromTable or (inst.filled and inst.filled.armor) then retryWorn(inst.id) end
			elseif pending then
				pendingSlots[slot] = true
				retryWorn(tonumber(link:match("item:(%d+)")))
			end
		elseif GetInventoryItemID then
			local id = GetInventoryItemID("player", slot)
			if issecretvalue and issecretvalue(id) then
				pendingSlots.hidden = true
			elseif id and id > 0 then
				pendingSlots[slot] = true
				retryWorn(id)
			end
		end
	end
	worn[band] = out
	return out
end

-- The weapons in the bags (bank not read: only open at a banker): Live instances with their link, of
-- the equip locations a weapon set uses (Equip.OwnedBase). An item the client has not loaded yet is
-- read again when it has (GET_ITEM_INFO_RECEIVED -> STATE, as for worn items).
-- all: every gear item, not only weapons (the other spec's base, dual spec)
function Context.ReadOwned(all)
	local out = {}
	local C = C_Container
	if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return out end
	local last = NUM_BAG_SLOTS or (Constants and Constants.InventoryConstants and Constants.InventoryConstants.NumBagSlots) or 4
	local instant = C_Item and C_Item.GetItemInfoInstant
	for bag = 0, last do
		for slot = 1, C.GetContainerNumSlots(bag) or 0 do
			local info = C.GetContainerItemInfo(bag, slot)
			local link = type(info) == "table" and info.hyperlink
			if type(link) == "string" then
				local maybe = true
				if instant then -- cheap: works uncached, no stats read for non-weapons
					local ok, _, _, _, loc = pcall(instant, link)
					maybe = not ok or type(loc) ~= "string" or (all and ns.Live.EQUIP_LOC[loc] ~= nil) or WEAPON_INV[ns.Live.EQUIP_LOC[loc] or 0] == true
				end
				if maybe then
					local inst, pending = ns.Live.Instance(link)
					if inst and (all or WEAPON_INV[inst.inv]) then
						out[#out + 1] = inst
					elseif pending then
						local id = tonumber(link:match("item:(%d+)"))
						if id then pendingItems[id] = true end
					end
				end
			end
		end
	end
	return out
end
function Context.Owned()
	if not owned then owned = Context.ReadOwned() end
	return owned
end

-- Equip.OwnedBase's options for a band at the character's level (items usable NOW, whatever band).
local function ownedOpts(cls, band, canDw, rules, level)
	local B = ns.Browser
	return { w = band.w, cls = cls, level = level, rules = rules,
		mhInvs = B.Invs({ key = "mainhand" }, band.style, canDw), ohInvs = B.Invs({ key = "offhand" }, band.style, canDw) }
end
-- The items every comparison is made against at this band: the worn items, with the weapons replaced
-- by the best weapon set owned (bags included) while the option ownedBase is on (default). The gear
-- score and the plan's "worn" (progress, a pick cleared once worn) keep the worn items (ctx.equipped).
function Context.BaseAt(cls, band, canDw, rules)
	local equipped = Context.WornAt(cls, band)
	if not (ns.Options and ns.Options.Get("ownedBase")) or not ns.Browser then return equipped end
	local hit = bases[band]
	if hit then return hit end
	local b = ns.Equip.OwnedBase(equipped, Context.Owned(), ownedOpts(cls, band, canDw, rules, Context.Level()))
	bases[band] = b
	return b
end
-- What a base's weapons are, as one string ("" = nothing in the weapon slots): a change rebuilds.
function Context.BaseKey(base)
	local parts = {}
	for _, slot in ipairs({ 16, 17 }) do
		local e = base and base[slot]
		parts[#parts + 1] = e and (e.inst.id .. ":" .. (e.inst.bonus or 0) .. (e.bag and "b" or "w")) or "-"
	end
	return table.concat(parts, "/")
end
-- Every slot of a base as one string (the other spec's owned set, dual spec): a change rescores.
function Context.OwnedKey(base)
	local parts = {}
	for _, slot in ipairs(SLOTS) do
		local e = base and base[slot]
		parts[#parts + 1] = e and (e.inst.id .. ":" .. (e.inst.bonus or 0) .. (e.bag and "b" or "w")) or "-"
	end
	return table.concat(parts, "/")
end

-- The base without one item of the bags (link): what the item itself is compared with when it is the
-- owned base (the equip prompt asks to wear a new weapon even though it became the base). -> worn table | nil
function Context.BaseWithout(link)
	local ctx = Context.Get()
	if not ctx then return nil end
	if not (ns.Options and ns.Options.Get("ownedBase")) then return ctx.worn end
	local list, skipped = {}, false
	for _, inst in ipairs(Context.Owned()) do
		if not skipped and inst.link == link then skipped = true else list[#list + 1] = inst end
	end
	return ns.Equip.OwnedBase(ctx.equipped, list, ownedOpts(ctx.cls, ctx.band, ctx.canDw, ctx.rules, ctx.level))
end

-- Bags change: once they settle (OWNED_DELAY s after the last BAG_UPDATE_DELAYED, one check per burst),
-- read the weapons again; only a change of the owned base's weapons rescores (STATE), not every loot.
Context.OWNED_DELAY = 1
local ownedQueued = false
local function hasForSpec()
	for _, c in pairs(forSpec) do if c then return true end end
	return false
end
local function ownedMoved(c, fresh)
	local b = ns.Equip.BestOwned(Context.WornAt(c.cls, c.band), fresh,
		ownedOpts(c.cls, c.band, c.canDw, c.rules, Context.Level()))
	return Context.OwnedKey(b) ~= Context.OwnedKey(c.worn)
end
function Context.CheckOwned()
	ownedQueued = false
	-- dual spec / AH other spec: the owned base covers every slot, so any gear change in the bags may move it
	if other or hasForSpec() then
		local fresh = Context.ReadOwned(true)
		if other and ownedMoved(other, fresh) then return ns.Fire("STATE", "OWNED_GEAR") end
		for _, c in pairs(forSpec) do
			if c and ownedMoved(c, fresh) then return ns.Fire("STATE", "OWNED_GEAR") end
		end
		ownedAll = fresh
	end
	if not (ns.Options and ns.Options.Get("ownedBase")) then return end
	if not current then owned, bases = nil, {} return end -- read fresh by the next Get
	local fresh = Context.ReadOwned()
	local b = ns.Equip.OwnedBase(current.equipped, fresh,
		ownedOpts(current.cls, current.band, current.canDw, current.rules, current.level))
	owned = fresh
	if Context.BaseKey(b) ~= current.baseKey then ns.Fire("STATE", "OWNED_WEAPONS") end
end
ns.RegisterEvent("BAG_UPDATE_DELAYED", function()
	if ownedQueued or not (other or hasForSpec() or (ns.Options and ns.Options.Get("ownedBase"))) then return end
	if not (C_Timer and C_Timer.After) then return end
	ownedQueued = true
	C_Timer.After(Context.OWNED_DELAY, Context.CheckOwned)
end)
ns.On("OPTIONS", function(key)
	if key == "ownedBase" then ns.Fire("STATE", "OWNED_BASE") end
end)

function Context.RetrySpec(cls)
	if retryQueued or retries >= RETRY_MAX or not (C_Timer and C_Timer.After) then return end
	retryQueued = true
	C_Timer.After(RETRY_DELAY, function()
		retryQueued, retries = false, retries + 1
		if ns.Spec.Detect(cls) then
			retries = 0
			ns.Fire("STATE", "SPEC") -- read the spec again and rescore
		else
			Context.RetrySpec(cls)
		end
	end)
end

-- A race's bit in the Codex's race masks (numbers, not 32-bit ints): Era races 1 << (ChrRaces id - 1);
-- Skyborne 2^32 (High Order, Alliance, id 95) and 2^33 (Windshaper, Horde, id 96), as Polestar reads
-- them (QuestDB raceHigh). nil for a race with no known bit: a mask never excludes it (Polestar's rule).
local SKYBORNE = { [95] = 2 ^ 32, [96] = 2 ^ 33, Alliance = 2 ^ 32, Horde = 2 ^ 33 }
function Context.RaceBit(raceID, raceFile, faction)
	if raceID and raceID >= 1 and raceID <= 8 then return 2 ^ (raceID - 1) end
	if raceID and SKYBORNE[raceID] then return SKYBORNE[raceID] end
	if raceFile == "Skyborne" and faction then return SKYBORNE[faction] end
	return nil
end

-- -> { cls, spec, specSource, level, band, lo, ref, w, worn, equipped, baseKey, faction, classBit, raceBit } | nil
-- (no weights). worn = what every comparison is made against (Context.BaseAt: the weapons may be the best
-- owned set from the bags, entries with bag = true); equipped = the items really worn.
function Context.Get()
	if current then return current end
	if none then return nil end
	local cls = Context.ClassKey()
	if not cls then none = true return nil end
	local level = Context.Level()
	if not spec then
		spec = { ns.Spec.Current(cls) }
		if spec[2] == "default" and ns.Spec.ORDER[cls] then Context.RetrySpec(cls) end
	end
	local key, source = spec[1], spec[2]
	unsupportedSpec = nil
	if not ns.Spec.Supported(cls, key) then
		unsupportedSpec = key
		none = true
		if key and not toldSpec[key] then
			toldSpec[key] = true
			ns.Print((Context.SpecUnsupported()))
		end
		return nil
	end
	local group = ns.Spec.ActiveGroup()
	local mode = ns.Spec.EffectiveMode and ns.Spec.EffectiveMode(cls, key, group, level) or "questing"
	local band, lo, sd = ns.Bands.For(cls, key, level, mode)
	if not band then none = true return nil end
	local _, raceFile, raceID = UnitRace("player")
	local factionName = UnitFactionGroup("player")
	current = {
		cls = cls, spec = key, specSource = source, group = group, mode = mode,
		modeLabel = ns.Spec.ModeLabel and ns.Spec.ModeLabel(mode) or "Open World Questing",
		profile = ns.Bands.Profile(cls, key, mode, level),
		level = level, band = band, lo = lo, ref = sd.ref, w = band.w,
		faction = ({ Alliance = "A", Horde = "H" })[factionName or ""],
		classBit = ns.DATA.proficiency[cls].bit, raceBit = Context.RaceBit(raceID, raceFile, factionName),
		canDw = Context.CanDw(cls, level, band), rules = sd.rules,
	}
	current.equipped = Context.WornAt(cls, band)
	current.worn = Context.BaseAt(cls, band, current.canDw, sd.rules)
	current.baseKey = Context.BaseKey(current.worn)
	if ns.Score and ns.Score.WornHit then
		current.wornHit, current.wornSpellHit = ns.Score.WornHit(current.worn, band)
	end
	if ns.Score and ns.Score.WornSetCounts then
		current.wornSetCounts = ns.Score.WornSetCounts(current.worn)
	end
	return current
end

-- Dual spec ---------------------------------------------------------------------------------------------
-- The other spec (Spec.Other: the inactive group's spec) scored at the character's level, compared with
-- the best items the character owns for it, worn or in the bags (Equip.BestOwned): its gear usually sits in
-- the bags. Built on demand, kept until STATE (like Get). -> a context like Get's plus other = true, group | nil
-- Every gear item in the bags (Context.ReadOwned(true)), read once until STATE.
function Context.OwnedAll()
	if not ownedAll then ownedAll = Context.ReadOwned(true) end
	return ownedAll
end

-- The other spec's base at a band: the best owned items (Context.Level(): items usable now).
local function otherBase(cls, band, canDw, rules)
	return ns.Equip.BestOwned(Context.WornAt(cls, band), Context.OwnedAll(), ownedOpts(cls, band, canDw, rules, Context.Level()))
end

function Context.Other()
	if other then return other end
	if otherNone then return nil end
	local ctx = Context.Get()
	local key, source, group
	if ctx then key, source, group = ns.Spec.Other(ctx.cls) end
	local mode = key and (ns.Spec.EffectiveMode and ns.Spec.EffectiveMode(ctx.cls, key, group, ctx.level) or "questing") or "questing"
	local band, lo, sd
	if key then band, lo, sd = ns.Bands.For(ctx.cls, key, ctx.level, mode) end
	if not band then
		otherNone = true
		viewOther = false -- the other spec is gone: the window is back on the active spec for good
		return nil
	end
	local canDw = Context.CanDw(ctx.cls, ctx.level, band)
	local base = otherBase(ctx.cls, band, canDw, sd.rules)
	other = {
		cls = ctx.cls, spec = key, specSource = source, group = group, other = true, mode = mode,
		modeLabel = ns.Spec.ModeLabel and ns.Spec.ModeLabel(mode) or "Open World Questing",
		profile = ns.Bands.Profile(ctx.cls, key, mode, ctx.level),
		level = ctx.level, band = band, lo = lo,
		ref = sd.ref, w = band.w, faction = ctx.faction, classBit = ctx.classBit, raceBit = ctx.raceBit,
		canDw = canDw, rules = sd.rules, worn = base, equipped = base,
	}
	other.baseKey = Context.BaseKey(base)
	if ns.Score and ns.Score.WornHit then
		other.wornHit, other.wornSpellHit = ns.Score.WornHit(base, band)
	end
	if ns.Score and ns.Score.WornSetCounts then
		other.wornSetCounts = ns.Score.WornSetCounts(base)
	end
	return other
end

-- Any supported spec (and optional weight type/mode) of the character's class (the AH spec picker):
-- `key` may be "spec" or "spec:mode" (or `key, mode`). Matches active -> Get(); matches dual-spec
-- other -> Other(); any other supported spec/mode -> built on demand (cached until STATE or
-- ClearForSpec), compared with the best items owned for it (worn or bags, other = true).
function Context.ForSpec(key, mode)
	local active = Context.Get()
	if not key then return active end
	local sk, sm = key, nil
	if ns.Spec and ns.Spec.ParseKey then sk, sm = ns.Spec.ParseKey(key) end
	local cls = Context.ClassKey()
	local level = Context.Level()
	local effMode = mode or sm or (cls and ns.Bands and ns.Bands.DefaultMode and ns.Bands.DefaultMode(cls, sk, level)) or "questing"
	if cls and ns.Bands and ns.Bands.IsEndgame and ns.Bands.IsEndgame(level) and effMode == "questing" then
		effMode = ns.Bands.DefaultMode(cls, sk, level)
	end
	if active and sk == active.spec and effMode == (active.mode or "questing") then return active end
	local o = Context.Other()
	if o and sk == o.spec and effMode == (o.mode or "questing") then return o end
	local cacheKey = sk .. ":" .. effMode
	if forSpec[cacheKey] ~= nil then return forSpec[cacheKey] or nil end
	if not (cls and ns.Spec.Supported(cls, sk)) then forSpec[cacheKey] = false return nil end
	local band, lo, sd = ns.Bands.For(cls, sk, level, effMode)
	if not band then forSpec[cacheKey] = false return nil end
	local _, actualMode = ns.Bands.SpecData(cls, sk, effMode)
	local canDw = Context.CanDw(cls, level, band)
	local base = otherBase(cls, band, canDw, sd.rules)
	local faction, classBit, raceBit
	if active then
		faction, classBit, raceBit = active.faction, active.classBit, active.raceBit
	else
		local _, raceFile, raceID = UnitRace("player")
		local factionName = UnitFactionGroup("player")
		faction = ({ Alliance = "A", Horde = "H" })[factionName or ""]
		classBit = ns.DATA.proficiency[cls].bit
		raceBit = Context.RaceBit(raceID, raceFile, factionName)
	end
	local c = {
		cls = cls, spec = sk, specSource = "chosen", other = true, mode = actualMode,
		modeLabel = ns.Spec.ModeLabel and ns.Spec.ModeLabel(actualMode) or "Open World Questing",
		profile = ns.Bands.Profile(cls, sk, actualMode, level),
		level = level, band = band, lo = lo,
		ref = sd.ref, w = band.w, faction = faction, classBit = classBit, raceBit = raceBit,
		canDw = canDw, rules = sd.rules, worn = base, equipped = base,
	}
	c.baseKey = Context.BaseKey(base)
	if ns.Score and ns.Score.WornHit then
		c.wornHit, c.wornSpellHit = ns.Score.WornHit(base, band)
	end
	if ns.Score and ns.Score.WornSetCounts then
		c.wornSetCounts = ns.Score.WornSetCounts(base)
	end
	forSpec[cacheKey] = c
	return c
end
function Context.ClearForSpec() forSpec = {} end

-- The other spec's base without one item of the bags (link): what that item itself is compared with when it
-- became part of the owned set (a new loot read into the bags). -> base | nil (no other spec)
function Context.OtherWithout(link)
	local o = Context.Other()
	if not o then return nil end
	local list, skipped = {}, false
	for _, inst in ipairs(Context.OwnedAll()) do
		if not skipped and inst.link == link then skipped = true else list[#list + 1] = inst end
	end
	return ns.Equip.BestOwned(Context.WornAt(o.cls, o.band), list, ownedOpts(o.cls, o.band, o.canDw, o.rules, Context.Level()))
end

-- Window-only Level 60 (Endgame) Look Ahead preview: active only below level 60 when the window's
-- Look Ahead is set to Options.AHEAD_ENDGAME. Never affects Context.Get / Other / ForSpec.
function Context.IsEndgamePreview()
	local endLvl = ns.Bands and ns.Bands.ENDGAME_LEVEL or 60
	return ns.Options and ns.Options.IsEndgamePreview and ns.Options.IsEndgamePreview()
		and Context.Level() < endLvl or false
end
function Context.PreviewMode() return previewMode end
function Context.SetPreviewMode(mode, silent)
	previewMode = mode
	previewCtx = nil
	if not silent then ns.Fire("VIEW_SPEC") end
end

local function inList(list, val)
	for _, v in ipairs(list or {}) do
		if v == val then return true end
	end
	return false
end

function Context.EndgameView(base)
	if not base then return nil end
	local lvl = ns.Bands and ns.Bands.ENDGAME_LEVEL or 60
	local avail = (ns.Bands and ns.Bands.Modes and ns.Bands.Modes(base.cls, base.spec, lvl)) or { "questing" }
	local mode = (previewMode and inList(avail, previewMode)) and previewMode
		or (base.mode and inList(avail, base.mode) and base.mode)
		or avail[1] or "questing"
	if previewCtx and previewCtx._base == base and previewCtx.mode == mode then return previewCtx end
	local band, lo, sd = ns.Bands.For(base.cls, base.spec, lvl, mode)
	if not band then return base end
	local canDw = Context.CanDw(base.cls, lvl, band)
	local equipped = Context.WornAt(base.cls, band)
	local worn = base.other and otherBase(base.cls, band, canDw, sd.rules)
		or Context.BaseAt(base.cls, band, canDw, sd.rules)
	local c = {
		_base = base, preview = true, realLevel = base.level,
		cls = base.cls, spec = base.spec, specSource = base.specSource, group = base.group, other = base.other,
		mode = mode, modeLabel = ns.Spec.ModeLabel and ns.Spec.ModeLabel(mode) or "Open World Questing",
		profile = ns.Bands.Profile(base.cls, base.spec, mode, lvl),
		level = lvl, band = band, lo = lo, ref = sd.ref, w = band.w,
		faction = base.faction, classBit = base.classBit, raceBit = base.raceBit,
		canDw = canDw, rules = sd.rules, worn = worn, equipped = equipped,
		baseKey = Context.BaseKey(worn),
	}
	if ns.Score and ns.Score.WornHit then
		c.wornHit, c.wornSpellHit = ns.Score.WornHit(worn, band)
	end
	if ns.Score and ns.Score.WornSetCounts then
		c.wornSetCounts = ns.Score.WornSetCounts(worn)
	end
	previewCtx = c
	return c
end

-- What the window shows: the other spec while the player switched to it (SetViewOther) and it exists, else
-- the active spec, wrapped in the Level 60 endgame preview when Look Ahead is set to "endgame".
-- Tooltips, arrows, rewards, the prompt and the AH always use Get / Other / ForSpec.
function Context.View()
	local base
	if viewOther then
		base = Context.Other()
	end
	base = base or Context.Get()
	if not base or not Context.IsEndgamePreview() then return base end
	return Context.EndgameView(base)
end
function Context.Viewing() return viewOther and Context.Other() ~= nil or false end
function Context.SetViewOther(on)
	viewOther = on and true or false
	previewMode, previewCtx = nil, nil
	ns.Fire("VIEW_SPEC")
end
function Context.ViewAt(level) return Context.At(level, Context.View()) end

-- The band's weights and worn scores at another level (the browser's "coming up") of a context: base =
-- Get's (default) or Other's (the other spec: compared with the best items owned for it).
function Context.At(level, base)
	local ctx = base or Context.Get()
	if not ctx then return nil end
	local band, lo = ns.Bands.For(ctx.cls, ctx.spec, level, ctx.mode)
	if not band then return nil end
	local canDw = Context.CanDw(ctx.cls, level, band)
	if ctx.other then
		local worn = otherBase(ctx.cls, band, canDw, ctx.rules)
		local wh, wsh = ns.Score and ns.Score.WornHit and ns.Score.WornHit(worn, band) or nil, nil
		local wsc = ns.Score and ns.Score.WornSetCounts and ns.Score.WornSetCounts(worn) or nil
		return { cls = ctx.cls, spec = ctx.spec, mode = ctx.mode, level = level, band = band, lo = lo, w = band.w,
			worn = worn, equipped = worn, canDw = canDw, rules = ctx.rules, wornHit = wh, wornSpellHit = wsh, wornSetCounts = wsc }
	end
	local worn = Context.BaseAt(ctx.cls, band, canDw, ctx.rules)
	local wh, wsh = ns.Score and ns.Score.WornHit and ns.Score.WornHit(worn, band) or nil, nil
	local wsc = ns.Score and ns.Score.WornSetCounts and ns.Score.WornSetCounts(worn) or nil
	return { cls = ctx.cls, spec = ctx.spec, mode = ctx.mode, level = level, band = band, lo = lo, w = band.w,
		worn = worn, equipped = Context.WornAt(ctx.cls, band),
		canDw = canDw, rules = ctx.rules, wornHit = wh, wornSpellHit = wsh, wornSetCounts = wsc }
end
