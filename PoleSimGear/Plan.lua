-- The gear plan the player sets: per character and spec, a slot's chosen upgrade ("id:bonus", the
-- item and its random suffix). No pick = the suggestion (the slot's best upgrade). A pick stays until
-- the player clears it ("Back to suggestion") or wears it (ClearWorn).
local ADDON, ns = ...
local Plan = {}
ns.Plan = Plan

local function bySpec(spec, create)
	local char = ns.char
	if not char then return nil end
	if type(char.plan) ~= "table" then char.plan = {} end
	local t = char.plan[spec]
	if type(t) ~= "table" then
		if not create then return nil end
		t = {}
		char.plan[spec] = t
	end
	return t
end

function Plan.Get(spec, key)
	local t = bySpec(spec)
	local v = t and t[key]
	return type(v) == "string" and v or nil
end

-- inst: { id, bonus } (a row's c.inst)
function Plan.Set(spec, key, inst)
	local t = bySpec(spec, true)
	if not t then return end
	t[key] = ns.Browser.KeyOf(inst)
	ns.Fire("PLAN_CHANGED", spec, key)
end

-- Fires PLAN_CHANGED only when there was a pick to clear.
function Plan.Clear(spec, key)
	local t = bySpec(spec)
	if not (t and t[key] ~= nil) then return end
	t[key] = nil
	ns.Fire("PLAN_CHANGED", spec, key)
end

-- "id:bonus" -> id, bonus (nil for 0) | nil
function Plan.Parse(k)
	local id, bonus = tostring(k or ""):match("^(%d+):(%d+)$")
	if not id then return nil end
	bonus = tonumber(bonus)
	return tonumber(id), bonus ~= 0 and bonus or nil
end

Plan.NEAR_LEVELS = 2 -- "within 2 levels": quest level and wear level <= the player's level + 2
Plan.NEAR_TIE = 0.05 -- near quests whose gains differ less than this: the fewest steps ahead wins
-- A near quest replaces the best overall only when it is at least half as good (gain >= NEAR_SHARE x the
-- best row's gain; user rule): a +5.9 quest weapon never hides a +124.7 BiS. Under that it stays a hint
-- (Resolve's nearAlt: the row tooltip names it).
Plan.NEAR_SHARE = 0.5

local function endgameLevel()
	return ns.Bands and ns.Bands.ENDGAME_LEVEL or 60
end

-- Whether "Prefer upcoming route quests" may apply: active ONLY while leveling in "questing" mode
-- below level 60 (never at level 60+, in Level 60 endgame preview, or in Dungeon/Raid weight modes).
function Plan.PreferQuestAllowed(level, mode, preview)
	if preview then return false end
	if type(level) ~= "number" or level >= endgameLevel() then return false end
	return (mode or "questing") == "questing"
end

-- A row's quest source that makes it a "near quest" at this level: available (ok: not done, class,
-- faction), on the player's Polestar route (s.route: an upcoming turn-in), quest level (else the
-- item's required level) <= level + 2; the row itself worn by level + 2. Disabled at level 60+.
-- -> the source | nil
function Plan.NearSource(r, level)
	if type(level) ~= "number" or level >= endgameLevel() then return nil end
	if r.at and r.at > level + Plan.NEAR_LEVELS then return nil end
	local best
	for _, s in ipairs(r.c.sources or {}) do
		if s.kind == "quest" and s.ok ~= false and s.route and (s.level or r.c.rl or 0) <= level + Plan.NEAR_LEVELS then
			if not best or (s.route.ahead or math.huge) < (best.route.ahead or math.huge) then best = s end
		end
	end
	return best
end

-- rows (best first), level -> the best-gain near-quest row (ties within NEAR_TIE: fewest steps ahead) | nil
function Plan.NearQuest(rows, level)
	if type(level) ~= "number" or level >= endgameLevel() then return nil end
	local top, topGain
	for _, r in ipairs(rows) do
		local s = Plan.NearSource(r, level)
		if s then
			if not top then
				top, topGain = r, r.gain
			elseif topGain - r.gain < Plan.NEAR_TIE then
				local a = Plan.NearSource(top, level).route.ahead or math.huge
				if (s.route.ahead or math.huge) < a then top = r end
			else
				break -- rows are best first: the rest gain less
			end
		end
	end
	return top
end

-- Whether a near-quest row is good enough to replace the best row: at least NEAR_SHARE of its gain
-- (equal counts; the best itself always is).
function Plan.NearEnough(near, best)
	if not (near and best) or near == best then return near ~= nil end
	return near.gain >= Plan.NEAR_SHARE * best.gain - 1e-9
end

-- rows: the slot's upgrade rows as shown (Browser.SlotRows: filters + look ahead), best first;
-- pick: Plan.Get's "id:bonus" | nil; level (optional): the player's level (< 60), to prefer an upgrade
-- from an upcoming guide quest within 2 levels (Plan.NearQuest) as the suggestion when it is at least
-- half as good as the best (Plan.NearEnough); nil or >= 60 = the best overall.
-- -> { suggestion = row|nil, best = rows[1], near (the suggestion is a near quest), plan = row|nil,
-- isPick, betterBy = best gain - pick gain (when > 0), missing = { id, bonus } (a pick not in rows),
-- nearAlt = the near-quest row that was under half of the best (a hint only) }
function Plan.Resolve(rows, pick, level)
	local near = (type(level) == "number" and level < endgameLevel()) and Plan.NearQuest(rows, level) or nil
	local alt
	if near and not Plan.NearEnough(near, rows[1]) then near, alt = nil, near end
	local e = { suggestion = near or rows[1], best = rows[1], near = near and true or nil, isPick = pick ~= nil, nearAlt = alt }
	if not pick then
		e.plan = e.suggestion
		return e
	end
	for _, r in ipairs(rows) do
		if ns.Browser.KeyOf(r.c.inst) == pick then
			e.plan = r
			if rows[1] and rows[1].gain - r.gain > 1e-6 then e.betterBy = rows[1].gain - r.gain end
			return e
		end
	end
	local id, bonus = Plan.Parse(pick)
	e.missing = { id = id, bonus = bonus }
	return e
end

Plan.KIND_LABEL = { quest = "Quests", dungeon = "Dungeons", crafted = "Crafting", vendor = "Vendors", world = "BoE / World", raid = "Raids" }

-- Why a pick (not among the slot's shown rows) is unavailable: looked up in the whole model.
function Plan.Why(model, key, pick, ahead, filters)
	local baseKey = (ns.Browser.PAIR_BASE and ns.Browser.PAIR_BASE[key]) or key
	local function find(list)
		for _, r in ipairs(list or {}) do
			if ns.Browser.KeyOf(r.c.inst) == pick then return r end
		end
	end
	local r = find(model.now[baseKey]) or find((model.coming or {})[baseKey]) or find((model.under2h or {})[baseKey])
	if not r and (key == "mainhand" or key == "offhand") then
		-- weapon swap: the pick is the owned weapon in the bags the weapons are compared with
		local ctx = ns.Context and ns.Context.View()
		for _, slot in ipairs({ 16, 17 }) do
			local e = ctx and ctx.worn and ctx.worn[slot]
			if e and e.bag and ns.Browser.KeyOf(e.inst) == pick then return "in your bags: your best weapon, the base of the comparisons" end
		end
	end
	if not r then return "not available now (quest done, retired, or no longer an upgrade)" end
	if r.at and r.at > model.level + (ahead or 0) then
		return string.format("needs level %d (look ahead +%d)", r.at, r.at - model.level)
	end
	local off = {}
	for _, k in ipairs(ns.Browser.KINDS) do
		if r.c.kinds[k] and not (filters and filters[k]) then off[#off + 1] = Plan.KIND_LABEL[k] end
	end
	return "its sources are off: " .. table.concat(off, ", ")
end

local WORN_SLOTS = {} -- slotKey -> inventory slots it covers
for _, def in ipairs(ns.Browser.SLOTS) do
	WORN_SLOTS[def.key] = (def.key == "finger" or def.key == "trinket") and { def.slot, def.slot + 1 } or { def.slot }
end
WORN_SLOTS.finger2 = { 11, 12 }
WORN_SLOTS.trinket2 = { 13, 14 }

-- worn: Context's slot -> { inst }. Clears every spec's pick that is worn in its slot -> how many.
function Plan.ClearWorn(worn)
	local char = ns.char
	if not (char and type(char.plan) == "table") then return 0 end
	local n = 0
	for _, picks in pairs(char.plan) do
		if type(picks) == "table" then
			for key, pick in pairs(picks) do
				for _, slot in ipairs(WORN_SLOTS[key] or {}) do
					local e = worn[slot]
					if e and e.inst and ns.Browser.KeyOf(e.inst) == pick then
						picks[key] = nil -- clearing an existing field during pairs() is allowed
						n = n + 1
						break
					end
				end
			end
		end
	end
	if n > 0 then ns.Fire("PLAN_CHANGED") end
	return n
end

-- Equipping a picked item (any score change: Context fires SCORES_CHANGED after STATE) clears its pick.
-- Worn means really worn (ctx.equipped): a picked weapon that is only the owned base in the bags (weapon
-- swap) stays picked until it is put on.
ns.On("SCORES_CHANGED", function()
	local ctx = ns.Context and ns.Context.Get()
	local worn = ctx and (ctx.equipped or ctx.worn)
	if worn then Plan.ClearWorn(worn) end
end)
