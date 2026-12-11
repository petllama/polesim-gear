-- Simulated consumable stat-equivalent weights, bag/buff inspection, and tooltip/AH helpers.
-- Data lives in Data/Consumables.lua (compact per-spec strings decoded lazily on demand).
local ADDON, ns = ...
local Cons = {}
ns.Consumables = Cons

local format = string.format
local tonumber = tonumber

local GREEN, GOLD, GREY, BLUE = { 0.3, 1, 0.3 }, { 1, 0.82, 0 }, { 0.6, 0.6, 0.6 }, { 0.4, 0.7, 1 }
local ORANGE = { 0.98, 0.72, 0.25 }

-- Lazy decode cache: "mode|specKey|upTo" -> { list = { ... }, byId = { [id] = entry } }
local decoded = {}
local metaCache = {}

local function data()
	return ns.DATA and ns.DATA.consumables or nil
end

function Cons.ClearCache()
	decoded = {}
	metaCache = {}
end

function Cons.Categories()
	local D = data()
	return (D and D.cats) or {}
end

function Cons.Meta(id)
	if not id then return nil end
	local hit = metaCache[id]
	if hit ~= nil then return hit or nil end
	local D = data()
	local raw = D and D.catalog and D.catalog[id]
	if not raw then
		metaCache[id] = false
		return nil
	end
	local cdef = D.cats and D.cats[raw.c] or { key = "other", label = "Misc" }
	local out = {
		id = id,
		name = raw.n,
		catId = raw.c,
		cat = cdef.key,
		catLabel = cdef.label,
		lvl = raw.l or 0,
		reqProf = raw.p,
		cd = raw.cd or 0,
		dur = raw.dur or 0,
		group = raw.g,
		zone = raw.z,
		icon = raw.i,
		event = raw.ev and true or false,
	}
	metaCache[id] = out
	return out
end

-- Resolve (mode, specKey, upTo) for a Context (falling back to questing if the active mode has no table).
function Cons.Resolve(ctx, levelOverride, modeOverride)
	local D = data()
	if not (D and D.modes and ctx and ctx.cls and ctx.spec) then return nil end
	local specKey = ctx.cls .. "/" .. ctx.spec
	local mode = modeOverride or ctx.mode or "questing"
	local mtable = D.modes[mode] and D.modes[mode][specKey]
	if not mtable then
		mode = "questing"
		mtable = D.modes[mode] and D.modes[mode][specKey]
	end
	if not mtable then return nil end
	local lv = levelOverride or ctx.level or 60
	local ups = {}
	for u in pairs(mtable) do ups[#ups + 1] = u end
	table.sort(ups)
	local upTo = ups[#ups]
	for _, u in ipairs(ups) do
		if lv <= u then
			upTo = u
			break
		end
	end
	return mode, specKey, upTo, ups
end

local function decodeBand(mode, specKey, upTo)
	local cacheKey = mode .. "|" .. specKey .. "|" .. tostring(upTo)
	local hit = decoded[cacheKey]
	if hit then return hit end
	local D = data()
	local enc = D and D.modes and D.modes[mode] and D.modes[mode][specKey] and D.modes[mode][specKey][upTo]
	if not enc then return nil end
	local list, byId = {}, {}
	local slotRank, bestBySlot = {}, {}
	local rank = 0
	for tok in enc:gmatch("[^,]+") do
		local id, eq, pct, ohEq, ohPct = tok:match("^(%d+):([^:]+):([^:]+):([^:]+):([^:]+)$")
		if not id then
			id, eq, pct = tok:match("^(%d+):([^:]+):([^:]+)$")
		end
		id = tonumber(id)
		eq = tonumber(eq)
		pct = tonumber(pct)
		if id and eq and pct then
			local meta = Cons.Meta(id)
			if meta then
				rank = rank + 1
				local cat = meta.cat
				local srank, best
				if not meta.event then
					slotRank[cat] = (slotRank[cat] or 0) + 1
					srank = slotRank[cat]
					best = bestBySlot[cat]
				end
				local entry = {
					id = id,
					eq = eq,
					pct = pct,
					ohEq = ohEq and tonumber(ohEq) or nil,
					ohPct = ohPct and tonumber(ohPct) or nil,
					rank = rank,
					slotRank = srank,
					bestInSlot = best, -- nil when this entry IS #1 in slot
					meta = meta,
				}
				if not meta.event and not best then bestBySlot[cat] = entry end
				list[#list + 1] = entry
				byId[id] = entry
			end
		end
	end
	hit = { list = list, byId = byId, bestBySlot = bestBySlot, mode = mode, specKey = specKey, upTo = upTo }
	decoded[cacheKey] = hit
	return hit
end

-- List scored consumables for `ctx` (optionally filtered by opts.cat, opts.eng, opts.events,
-- opts.maxLevel, opts.level, opts.mode).
-- Seasonal / holiday event buffs are hidden by default unless opts.events == true.
function Cons.List(ctx, opts)
	opts = opts or {}
	local mode, specKey, upTo, ups = Cons.Resolve(ctx, opts.level, opts.mode)
	if not mode then return {}, nil end
	local band = decodeBand(mode, specKey, upTo)
	if not band then return {}, nil end
	local includeEng = opts.eng ~= false
	local includeEvents = opts.events == true
	local catFilter = opts.cat
	local maxLevel = opts.maxLevel
	local out = {}
	for _, r in ipairs(band.list) do
		if (includeEng or not r.meta.reqProf)
			and (includeEvents or not r.meta.event)
			and (not maxLevel or (r.meta.lvl or 0) <= maxLevel)
			and (not catFilter or r.meta.cat == catFilter) then
			out[#out + 1] = r
		end
	end
	return out, { mode = mode, specKey = specKey, upTo = upTo, ups = ups, ref = ctx.ref, maxLevel = maxLevel }
end

-- #1 pick per category in canonical slot order (for the "Best by Slot" prep checklist).
function Cons.BestBySlot(ctx, opts)
	opts = opts or {}
	local list, info = Cons.List(ctx, { eng = opts.eng, events = opts.events, maxLevel = opts.maxLevel, level = opts.level, mode = opts.mode })
	if not info then return {}, nil end
	local best = {}
	for _, r in ipairs(list) do
		local c = r.meta.cat
		if not best[c] then best[c] = r end
	end
	local out = {}
	for _, cdef in ipairs(Cons.Categories()) do
		if best[cdef.key] then
			out[#out + 1] = best[cdef.key]
		end
	end
	return out, info
end

-- O(1) lookup for a single consumable item ID against the player's active context.
function Cons.Lookup(id, ctx, opts)
	if not (id and ctx) then return nil end
	opts = opts or {}
	local mode, specKey, upTo = Cons.Resolve(ctx, opts.level, opts.mode)
	if not mode then return nil end
	local band = decodeBand(mode, specKey, upTo)
	local r = band and band.byId[id]
	if not r then return nil end
	return {
		id = r.id,
		eq = r.eq,
		pct = r.pct,
		ohEq = r.ohEq,
		ohPct = r.ohPct,
		rank = r.rank,
		slotRank = r.slotRank,
		bestInSlot = r.bestInSlot,
		meta = r.meta,
		mode = mode,
		upTo = upTo,
		ref = ctx.ref,
	}
end

-- Live bag count (safe when called in headless Lua tests).
function Cons.BagCount(id)
	if not id then return 0 end
	if _G.C_Item and _G.C_Item.GetItemCount then
		local ok, n = pcall(_G.C_Item.GetItemCount, id, false)
		if ok and type(n) == "number" then return n end
	elseif _G.GetItemCount then
		local ok, n = pcall(_G.GetItemCount, id, false)
		if ok and type(n) == "number" then return n end
	end
	return 0
end

-- Live buff check (best-effort match against active player auras by consumable/buff name).
function Cons.IsActive(id)
	local meta = Cons.Meta(id)
	if not (meta and meta.name) then return false end
	local needle = meta.name:lower()
	local short = needle:gsub("^flask of the ", ""):gsub("^flask of ", ""):gsub("^elixir of the ", ""):gsub("^elixir of ", "")
	if _G.C_UnitAuras and _G.C_UnitAuras.GetAuraDataByIndex then
		for i = 1, 40 do
			local ok, aura = pcall(_G.C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
			if not ok or not aura then break end
			local an = type(aura.name) == "string" and aura.name:lower() or ""
			if an == needle or (short ~= "" and #short >= 5 and an:find(short, 1, true)) then
				return true
			end
		end
	elseif _G.UnitBuff then
		for i = 1, 40 do
			local ok, name = pcall(_G.UnitBuff, "player", i)
			if not ok or not name then break end
			local an = type(name) == "string" and name:lower() or ""
			if an == needle or (short ~= "" and #short >= 5 and an:find(short, 1, true)) then
				return true
			end
		end
	end
	return false
end

local function statLabel(k)
	return (ns.DATA and ns.DATA.statLabels and ns.DATA.statLabels[k]) or k or "main stat"
end

local function modeLabel(m)
	if ns.Bands and ns.Bands.ModeLabel then return ns.Bands.ModeLabel(m) end
	local map = {
		questing = "Open World Questing",
		dungeon_dps = "Dungeon DPS",
		dungeon_heal = "Dungeon Healing",
		dungeon_tank = "Dungeon Tank",
		raid_dps = "Raid DPS",
		raid_heal = "Raid Healing",
		raid_tank = "Raid Tank",
	}
	return map[m] or m
end

local function fmtEq(v)
	return v >= 1 and format("%+.1f", v) or format("%+.2f", v)
end

-- Tooltip lines for a scored consumable: { { left, right, leftColor, rightColor }, ... }
function Cons.TooltipLines(id, ctx, labelled)
	local r = Cons.Lookup(id, ctx)
	if not r then return nil end
	local m = r.meta
	local refL = statLabel(r.ref)
	local eqStr = fmtEq(r.eq)
	local lines = {}
	local head = (labelled and "PoleSim consumable" or "Consumable") .. " · " .. m.catLabel
	lines[#lines + 1] = { head, eqStr .. " pts", GOLD, GREEN }
	if r.ohEq and r.ohEq > 0.05 then
		lines[#lines + 1] = { "  Off hand", fmtEq(r.ohEq) .. " pts", GREY, BLUE }
	end
	lines[#lines + 1] = { format("Equivalent to %s %s · %s", eqStr, refL, modeLabel(r.mode)), nil, GREY }
	local rankText
	if m.event then
		rankText = "Seasonal / Event"
	elseif r.slotRank == 1 then
		rankText = format("#1 %s", m.catLabel)
	elseif r.bestInSlot and r.bestInSlot.eq > 0 then
		local share = math.floor((r.eq / r.bestInSlot.eq) * 100 + 0.5)
		rankText = format("#%d %s (%d%% of %s)", r.slotRank, m.catLabel, share, r.bestInSlot.meta.name)
	else
		rankText = format("#%d %s", r.slotRank or 1, m.catLabel)
	end
	local extra = { rankText }
	if m.zone then extra[#extra + 1] = m.zone .. " bonus" end
	if m.reqProf then extra[#extra + 1] = "Requires " .. m.reqProf end
	if m.cd >= 30 then
		local cdTxt = (m.cd >= 60 and m.cd % 60 == 0) and format("%dm cooldown", m.cd / 60) or format("%ds cooldown", m.cd)
		extra[#extra + 1] = cdTxt
	end
	if m.dur > 0 then extra[#extra + 1] = format("%d min buff", m.dur) end
	if m.lvl > (ctx.level or 60) then extra[#extra + 1] = format("Requires level %d", m.lvl) end
	local rankColor = (r.slotRank == 1 and not m.event) and GOLD or (m.reqProf and ORANGE or GREY)
	lines[#lines + 1] = { table.concat(extra, " · "), nil, rankColor }
	return lines
end
