-- Crafting materials: what a crafted upgrade costs to make. The materials of each craft (and of the crafts
-- that make those materials: Bolt of Silk Cloth <- Silk Cloth) are shipped in Data/Reagents.lua (the client's
-- SpellReagents/SpellEffect tables, gen_addon_data.py); prices are read at runtime, the cheapest of:
--   vendor   Polestar's Codex vendor sources of the material (`cost`, copper per item)
--   AH       Auctionator's last scan (Auctionator.API.v1.GetAuctionPriceByItemID), when installed
--   TSM      TradeSkillMaster's DBMinBuyout (TSM_API.GetCustomPriceValue), when installed
--   scan     this addon's own auction price history (gear only in practice: it records what it scans)
-- A material with none of those is priced from its own materials when a shipped craft makes it ("from
-- materials", REAGENT_DEPTH levels deep, cheapest fully priced craft); else it is unknown and the total is a
-- lower bound. Every outside read is guarded: a missing or changed addon leaves that price out.
local ADDON, ns = ...
local R = {}
ns.Reagents = R
local format = string.format

R.DEPTH = 3       -- crafts followed below a material (the shipped data goes as deep)
R.CALLER = "PoleSimGear" -- Auctionator's API wants the calling addon's name
R.TSM_PRICE = "DBMinBuyout"
R.TAGS = { vendor = "vendor", ah = "AH", tsm = "TSM", scan = "scan", mats = "from materials" }

local function data() return ns.DATA and ns.DATA.reagents, ns.DATA and ns.DATA.makes end

-- The craft spell of an item (a crafted source view, optional): the source's spell when shipped, else the
-- first shipped craft that makes the item | nil
function R.SpellFor(itemId, src)
	local reagents, makes = data()
	if not reagents then return nil end
	if src and src.spell and reagents[src.spell] then return src.spell end
	local m = makes and makes[itemId]
	if m then
		for i = 1, #m, 2 do
			if reagents[m[i]] then return m[i] end
		end
	end
	return nil
end

-- The craft spell behind a candidate's crafted source (c = { inst, sources }) | nil, and that source
function R.CraftOf(c)
	if not (c and c.inst) then return nil end
	for _, s in ipairs(c.sources or {}) do
		if s.kind == "crafted" then
			local spell = R.SpellFor(c.inst.id, s)
			if spell then return spell, s end
		end
	end
	return nil
end

-- price sources --------------------------------------------------------------------------------------------
local function vendorPrice(id)
	local codex = ns.Sources and ns.Sources.Codex and ns.Sources.Codex()
	if type(codex) ~= "table" or type(codex.Item) ~= "function" then return nil end
	local ok, it = pcall(codex.Item, id)
	if not ok or type(it) ~= "table" or type(it.sources) ~= "table" then return nil end
	local best, limited
	for _, s in ipairs(it.sources) do
		if type(s) == "table" and s.type == "vendor" and type(s.cost) == "number" and s.cost > 0 then
			-- an unlimited vendor wins over a limited one (restocks) at the same or any price
			local lim = s.limited and true or false
			if not best or (limited and not lim) or (lim == limited and s.cost < best) then best, limited = s.cost, lim end
		end
	end
	return best, limited
end

function R.Auctionator()
	local A = _G.Auctionator
	local api = type(A) == "table" and type(A.API) == "table" and A.API.v1
	return type(api) == "table" and type(api.GetAuctionPriceByItemID) == "function" and api or nil
end
function R.TSM()
	local api = _G.TSM_API
	return type(api) == "table" and type(api.GetCustomPriceValue) == "function" and api or nil
end
local function positive(ok, v) return ok and type(v) == "number" and v > 0 and v or nil end
local function ahPrice(id)
	local api = R.Auctionator()
	return api and positive(pcall(api.GetAuctionPriceByItemID, R.CALLER, id)) or nil
end
local function tsmPrice(id)
	local api = R.TSM()
	return api and positive(pcall(api.GetCustomPriceValue, R.TSM_PRICE, "i:" .. id)) or nil
end
local function scanPrice(id)
	local st = ns.AH and ns.AH.Store and ns.AH.Store()
	local e = st and type(st.hist) == "table" and st.hist[id .. ":0"]
	local d = type(e) == "table" and type(e.d) == "table" and e.d
	local p = d and d[#d]
	return type(p) == "number" and p > 0 and p or nil
end

-- One material's price per item: each (copper), tag (R.TAGS key), limited (vendor restocks) | nil
local cache = {}
function R.Reset() cache = {} end
function R.Price(id)
	local hit = cache[id]
	if hit then return hit[1], hit[2], hit[3] end
	local each, tag, limited
	local function take(p, t, lim)
		if p and (not each or p < each) then each, tag, limited = p, t, lim end
	end
	local v, lim = vendorPrice(id)
	take(v, "vendor", lim)
	take(ahPrice(id), "ah")
	take(tsmPrice(id), "tsm")
	take(scanPrice(id), "scan")
	cache[id] = { each or false, tag, limited }
	if not each then return nil end
	return each, tag, limited
end

-- cost of a craft ------------------------------------------------------------------------------------------
-- spell -> { spell, total (copper of the priced materials), unknown (materials without a price), lines =
-- { { id, count, each, total, tag, limited, via = the cost of the craft that prices it (tag "mats"), made } } }
-- | nil (no shipped materials). depth/seen: the craft levels below the row and the crafts on the path (a
-- transmute circle never loops).
function R.Cost(spell, depth, seen)
	local reagents, makes = data()
	local list = reagents and reagents[spell]
	if not list then return nil end
	depth, seen = depth or 0, seen or {}
	seen[spell] = true
	local out = { spell = spell, total = 0, unknown = 0, lines = {} }
	for i = 1, #list - 1, 2 do
		local id, n = list[i], list[i + 1]
		local line = { id = id, count = n }
		line.each, line.tag, line.limited = R.Price(id)
		if not line.each and depth < R.DEPTH and makes and makes[id] then
			local m = makes[id]
			for j = 1, #m - 1, 2 do
				local ms, made = m[j], m[j + 1]
				if not seen[ms] then
					local sub = R.Cost(ms, depth + 1, seen)
					if sub and sub.unknown == 0 and sub.total > 0 then
						local each = sub.total / math.max(1, made or 1)
						if not line.each or each < line.each then line.each, line.tag, line.via, line.made = each, "mats", sub, made end
					end
				end
			end
		end
		if line.each then
			line.total = line.each * n
			out.total = out.total + line.total
		else
			out.unknown = out.unknown + 1
		end
		out.lines[#out.lines + 1] = line
	end
	seen[spell] = nil
	return out
end

-- row text ---------------------------------------------------------------------------------------------------
-- Short money for a row: "1g 20s" (silver precision from a gold, whole gold from 100g), "45s 20c", "35c".
function R.MoneyShort(c)
	c = math.floor((c or 0) + 0.5)
	if c >= 1000000 then return format("%dg", math.floor(c / 10000 + 0.5)) end
	if c >= 10000 then
		local s = math.floor(c / 100 + 0.5)
		local g, rest = math.floor(s / 100), s % 100
		return rest > 0 and format("%dg %ds", g, rest) or format("%dg", g)
	end
	local s, cp = math.floor(c / 100), c % 100
	if s > 0 then return cp > 0 and format("%ds %dc", s, cp) or format("%ds", s) end
	return format("%dc", cp)
end

-- A cost's row tags: full ("mats ~1g 20s", "mats 45s+, 1 unknown", "mats: no prices"), short ("~1g 20s",
-- "45s+") | nil, nil (no shipped materials)
function R.Tags(cost)
	if not cost then return nil, nil end
	local n = #cost.lines
	if cost.unknown >= n then return "mats: no prices", nil end
	local money = R.MoneyShort(cost.total)
	if cost.unknown == 0 then return "mats ~" .. money, "~" .. money end
	return format("mats %s+, %d unknown", money, cost.unknown), money .. "+"
end

-- a row tag in the window's gold (AH prices have it too)
function R.Gold(t) return t and (ns.Style.Colour(ns.Style.C.gold) .. t .. "|r") or nil end

-- A candidate's row tags (Sources, Slot Upgrades, Gear Plan): R.Tags of its craft | nil
function R.RowTags(c)
	local spell = R.CraftOf(c)
	if not spell then return nil, nil end
	return R.Tags(R.Cost(spell))
end

-- Set a FontString to base .. sep .. tag .. tail with the longest tag that fits its width (the window's
-- narrow sizes keep the profession and drop the cost; full/short as R.Tags) -> the tag shown | nil
function R.FitText(fs, base, full, short, sep, tail)
	base, tail = base or "", tail or ""
	sep = sep or (base ~= "" and " · " or "")
	if base == "" then sep = "" end
	local w = fs.GetWidth and fs:GetWidth() or 0
	for _, tag in ipairs({ full or false, short or false }) do
		if tag then
			fs:SetText(base .. sep .. tag .. tail)
			if w <= 0 or not fs.GetStringWidth or fs:GetStringWidth() <= w then return tag end
		end
	end
	fs:SetText(base .. tail)
	return nil
end

-- tooltip ------------------------------------------------------------------------------------------------------
local waiting, asked = {}, {}
-- an item whose name the tooltip waits for (its data arrives: the tooltip is drawn again)
function R.IsWaiting(id) return waiting[id] == true end
local function cached(id)
	if C_Item and C_Item.IsItemDataCachedByID then return C_Item.IsItemDataCachedByID(id) and true or false end
	return true
end
function R.Name(id)
	local name
	if C_Item and type(C_Item.GetItemNameByID) == "function" then
		local ok, n = pcall(C_Item.GetItemNameByID, id)
		if ok then name = n end
	end
	if not name and type(GetItemInfo) == "function" then
		local ok, n = pcall(GetItemInfo, id)
		if ok then name = n end
	end
	if type(name) == "string" and name ~= "" then
		waiting[id] = nil
		return name, true
	end
	if not cached(id) or not name then
		waiting[id] = true
		if not asked[id] and C_Item and C_Item.RequestLoadItemDataByID then
			asked[id] = true -- once a session: an item the server never sends must not loop
			pcall(C_Item.RequestLoadItemDataByID, id)
		end
	end
	return format("item %d (loading)", id), false
end
-- How many the character has (bags, and the bank when the client knows it) | nil
function R.Have(id)
	local fn = C_Item and C_Item.GetItemCount or GetItemCount
	if type(fn) ~= "function" then return nil end
	local ok, n = pcall(fn, id, true)
	return ok and type(n) == "number" and n or nil
end
local function money(c) return ns.Style.Money(math.floor(c + 0.5)) end

-- The tooltip's "Materials" block for a cost: { { left, right } | { text } ... } (pure: tests read it)
function R.Lines(cost)
	local out = { { "Materials" } }
	for _, l in ipairs(cost.lines) do
		local name = R.Name(l.id)
		local have = R.Have(l.id)
		local left = format("  %d x %s", l.count, name) .. (have and have > 0 and format(" (have %d)", have) or "")
		local right
		if l.each then
			local tag = R.TAGS[l.tag] .. (l.limited and ", limited" or "")
			right = (l.count > 1 and (money(l.each) .. " each = ") or "") .. money(l.total) .. " " .. tag
		else
			right = "no price"
		end
		out[#out + 1] = { left, right }
		if l.via then
			local parts = {}
			for _, s in ipairs(l.via.lines) do
				parts[#parts + 1] = format("%d %s (%s)", s.count, (R.Name(s.id)), R.TAGS[s.tag])
			end
			out[#out + 1] = { format("    made from %s%s", table.concat(parts, ", "), (l.made or 1) > 1 and format(", makes %d", l.made) or "") }
		end
	end
	local n = #cost.lines
	if cost.unknown >= n then
		out[#out + 1] = { "  Total", "no prices" }
	elseif cost.unknown > 0 then
		out[#out + 1] = { "  Total", format("at least %s (%d without a price)", money(cost.total), cost.unknown) }
	else
		out[#out + 1] = { "  Total", "about " .. money(cost.total) }
	end
	if not R.Auctionator() and not R.TSM() then
		out[#out + 1] = { "Install Auctionator (or TSM) for auction prices of the materials." }
	elseif cost.unknown > 0 then
		out[#out + 1] = { "No price yet: a scan at the auction house (Auctionator/TSM) fills them in." }
	end
	return out
end

-- Add the Materials block of a candidate's craft to GameTooltip (Window.RowLines) | false: not crafted here
function R.AddTooltip(c)
	local spell = R.CraftOf(c)
	local cost = spell and R.Cost(spell)
	if not cost then return false end
	GameTooltip:AddLine(" ")
	for i, l in ipairs(R.Lines(cost)) do
		if i == 1 then GameTooltip:AddLine(l[1], 1, 0.82, 0)
		elseif l[2] then GameTooltip:AddDoubleLine(l[1], l[2], 1, 1, 1, 0.8, 0.8, 0.8)
		else GameTooltip:AddLine(l[1], 0.6, 0.6, 0.6, true) end
	end
	return true
end
