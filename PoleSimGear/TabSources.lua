-- Sources: where to go for upgrades. Pills choose the kind; the left list its places (a dungeon, a
-- zone's quests, a profession, a zone's vendors; world drops have no places); the right list the
-- chosen place's upgrades. Source filters do not apply here (this tab is about the places).
local ADDON, ns = ...
local Tab = {}
ns.TabSources = Tab
local S = ns.Style
local C = S.C
local format = string.format

Tab.KINDS = { { "dungeon", "Dungeons" }, { "raid", "Raids" }, { "quest", "Quests" }, { "crafted", "Crafting" }, { "vendor", "Vendors" }, { "world", "BoE / World" } }
local view = { kind = "dungeon", group = nil } -- the tab's own selection (not saved)
Tab.view = view

-- The grouping of the shown model (made on the tab's first show; Window drops it with the model,
-- on a look ahead change and on close).
function Tab.Groups()
	local st = ns.Window.state
	if not st.model then return nil end
	if not st.groups then
		local ahead = ns.Window and ns.Window.AheadNum and ns.Window.AheadNum() or (type(ns.Options.View().ahead) == "number" and ns.Options.View().ahead or 0)
		st.groups = ns.Groups.Build(st.model, ahead, st.codex or {})
	end
	return st.groups
end

-- a pill's number: upgrades (dungeons, crafting, vendors, world) or quests (quest zones)
local function count(g, kind)
	local list = g[kind] or {}
	if kind == "world" then return #list end
	local n = 0
	for _, x in ipairs(list) do n = n + x.count end
	return n
end

local function plural(n, word) return format("%d %s%s", n, word, n == 1 and "" or "s") end
local function groupSub(kind, g)
	if kind == "dungeon" or kind == "raid" then return (g.levels and ("levels " .. g.levels .. " · ") or "") .. plural(g.count, "upgrade") end
	if kind == "quest" then return plural(g.count, "quest") end
	if kind == "crafted" then return plural(g.count, "craft") end
	return plural(g.count, "upgrade")
end

local function initGroup(row, d)
	if not row.made then
		row.made = true
		row.name = S.Text(row, 13, C.white)
		row.name:SetPoint("TOPLEFT", 8, -4)
		row.name:SetWidth(190)
		row.sub = S.Text(row, 10, C.label)
		row.sub:SetPoint("TOPLEFT", 8, -19)
		row.sub:SetWidth(190)
		row:SetScript("OnClick", function(self)
			if self.d and self.d.g then
				view.group = self.d.g.key
				ns.Window.Refresh()
			end
		end)
		row:SetScript("OnEnter", function(self) S.Hover(self, true) end)
		row:SetScript("OnLeave", function(self) S.Hover(self, self.d and self.d.selected) end)
	end
	row.d = d
	S.RowBg(row, d.index)
	if d.selected then S.Hover(row, true) end
	row.name:SetText(d.g and d.g.name or (d.text or ""))
	row.sub:SetText(d.g and groupSub(view.kind, d.g) or "")
end

-- the line under an item: where exactly it comes from in this place
local function srcLine(s)
	if not s then return "" end
	if s.kind == "dungeon" or s.kind == "raid" then
		if s.questId then return s.text or ("Quest: " .. (s.title or "?")) end
		return (s.npcName and (s.npcName .. (s.boss and " (boss)" or "")) or s.container or s.text or "?") .. (s.chance and format(", %g%%", s.chance) or "")
	elseif s.kind == "crafted" then
		return (s.profession or "Crafted") .. (s.skill and (" " .. s.skill) or "")
	elseif s.kind == "vendor" then
		return (s.npcName or "Vendor") .. (s.cost and (" · " .. S.Money(s.cost)) or "")
	end
	return s.text or ""
end
Tab.SrcLine = srcLine

-- The place a detail row's Waypoint leads to (a quest's giver, a dungeon's entrance, a vendor, a
-- world drop's mob) | nil: no button. Polestar's Nav API is read at call time (it may load later).
local function spotFor(d)
	if not ns.Waypoint.Available() then return nil end
	local codex = ns.Window.state.codex or {}
	if d.quest then return ns.Waypoint.SpotOf({ kind = "quest", questId = d.quest.questId, title = d.quest.title }, codex) end
	if d.dungeon then return ns.Waypoint.SpotOf({ kind = "dungeon", instanceKey = d.dungeon.key }, codex) end
	if d.c and d.src and (d.src.kind == "vendor" or d.src.kind == "world") then return ns.Waypoint.SpotOf(d.src, codex) end
	return nil
end

-- the hover's lines about this place: its other sources of the item, and a low chance
local function placeLines(d)
	local out = {}
	if d.rare then out[#out + 1] = format("Likeliest drop here is under %g%%: luck, not a plan.", ns.Groups.RARE_CHANCE) end
	for _, o in ipairs(d.others or {}) do out[#out + 1] = "Also here: " .. srcLine(o) end
	local more = (d.otherCount or 0) - #(d.others or {})
	if more > 0 then out[#out + 1] = format("and %d more here", more) end
	return out
end

-- a quest header's title and tags (elite, steps ahead on the Polestar route, needs: X first), coloured
local function questTitle(q) return ns.LevelText(q.level, "[", "] ") .. (q.title or "?") end
local function questTags(q)
	local tags = {}
	if q.elite then tags[#tags + 1] = S.Colour(C.orange) .. "elite|r" end
	if q.route then tags[#tags + 1] = S.Colour(C.blue) .. ns.Route.Tag(q.route) .. "|r" end -- "in 12 steps"
	if q.needs then tags[#tags + 1] = S.Colour(C.orange) .. "needs: " .. q.needs .. " first|r" end
	return tags
end
function Tab.QuestTooltip(owner, q)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:AddLine(questTitle(q), 1, 0.82, 0, true)
	for _, t in ipairs(questTags(q)) do GameTooltip:AddLine(t, 1, 1, 1, true) end
	if q.route then GameTooltip:AddLine(ns.Route.Line(q.route), 0.3, 0.8, 1, true) end
	GameTooltip:AddLine("Its rewards that are upgrades are listed below.", 0.6, 0.6, 0.6, true)
	if q.questId and ns.Lookup.PolestarInstalled() then GameTooltip:AddLine(ns.Lookup.HINT, 0.6, 0.6, 0.6, true) end
	GameTooltip:Show()
end

-- the detail list's columns for its row width w (right-aligned: Waypoint, Set as plan, gain)
function Tab.DetailCols(w)
	local c = { way = w - 4 - 64 }
	c.action = c.way - 4 - 70
	c.delta, c.deltaW = c.action - 4 - 48, 48
	c.nameW = c.delta - 4 - (22 + 26)
	c.titleW = c.way - 4 - 8 -- one line, cut at the Waypoint button (the hover has it whole)
	return c
end
local DCOL = Tab.DetailCols(S.CONTENT.w - 218 - 10)

local function placeDetail(row)
	if row.cols == DCOL then return end
	row.cols = DCOL
	row.item:SetNameWidth(DCOL.nameW)
	row.title:SetWidth(DCOL.titleW)
	row.tags:SetWidth(DCOL.titleW)
	S.Place(row.delta, "LEFT", DCOL.delta, 0, DCOL.deltaW)
	S.Place(row.action, "LEFT", DCOL.action, 0)
	S.Place(row.way, "LEFT", DCOL.way, 0)
end

local function makeDetail(row)
	row.made = true
	row.star = S.Star(row, function() if row.d and row.d.c then ns.Wishlist.Toggle(row.d.c.inst) end end)
	row.star:SetPoint("LEFT", 4, 0)
	row.item = S.ItemCell(row, 22, DCOL.nameW)
	row.item:SetPoint("LEFT", 22, 0)
	row.title = S.Text(row, 12, C.pick)
	row.tags = S.Text(row, 10, C.label)
	row.tags:SetPoint("TOPLEFT", 8, -17)
	row.delta = S.Text(row, 12, C.green)
	row.delta:SetJustifyH("RIGHT")
	row.action = S.Button(row, "", 70, 18, function() ns.Window.PlanAction(row.d) end, S.ACTION)
	row.way = S.Button(row, "Waypoint", 64, 18, function(self)
		if not ns.Waypoint.Go(self.spot) then ns.Print("Could not set the waypoint") end
	end, S.ACTION)
	row.way.tip = ns.Waypoint.Tip() or "Set a waypoint to this place"
	row:SetScript("OnEnter", function(self)
		S.Hover(self, true)
		if self.d and self.d.c then
			ns.Window.RowTooltip(self, self.d, ns.Window.Hints("Set as plan: make it this slot's plan item.", Tab.QuestOf(self.d)), placeLines(self.d))
		end
		if self.d and self.d.quest then Tab.QuestTooltip(self, self.d.quest) end
	end)
	-- Shift-click on a quest (its header or a reward under it): the quest in Polestar's Lookup
	row:SetScript("OnClick", function(self, button)
		local q = Tab.QuestOf(self.d)
		if q then ns.Lookup.Click(q.questId, button) end
	end)
	row:SetScript("OnLeave", function(self) S.Hover(self, false) GameTooltip_Hide() end)
end

-- A detail row's quest to open in Polestar: a quest header's, or the quest a reward row is listed
-- under (its place here) | nil. Other rows (dungeon, vendor, ...) have none.
function Tab.QuestOf(d)
	if not d then return nil end
	if d.quest and d.quest.questId then return d.quest end
	if d.src and (d.src.kind == "quest" or d.src.kind == "raid") and d.src.questId then return d.src end
	return nil
end

local function initDetail(row, d)
	if not row.made then makeDetail(row) end
	placeDetail(row)
	row.d = d
	S.RowBg(row, d.index)
	local item = d.c ~= nil
	row.star:SetShown(item)
	row.item:SetShown(item)
	row.delta:SetShown(item)
	row.action:SetShown(item)
	row.title:SetShown(not item)
	local spot = spotFor(d)
	row.way.spot = spot
	row.way.tip = ns.Waypoint.Tip() or "Set a waypoint to this place"
	row.way:SetShown(spot ~= nil)
	local tags = d.quest and questTags(d.quest) or {}
	row.title:ClearAllPoints()
	if #tags > 0 then row.title:SetPoint("TOPLEFT", 8, -3) else row.title:SetPoint("LEFT", 8, 0) end
	row.tags:SetShown(#tags > 0)
	row.tags:SetText(table.concat(tags, "  "))
	if d.quest then
		row.title:SetText(questTitle(d.quest))
		return
	end
	if d.dungeon then
		row.title:SetText(d.dungeon.name .. (d.dungeon.levels and (" (levels " .. d.dungeon.levels .. ")") or ""))
		return
	end
	if not item then
		row.title:SetText(S.Colour(C.label) .. (d.empty or "") .. "|r")
		return
	end
	local sub = srcLine(d.src)
	if d.src and d.src.kind == "world" and d.src.zoneId and not d.src.where then
		local codex = ns.Window.state.codex
		local ok, z = pcall(function() return codex.Zone(d.src.zoneId) end)
		if ok and type(z) == "table" and z.name then sub = sub .. ", " .. z.name end
	end
	local level = ns.LevelText(d.at, "  (level ", ")")
	row.item:Set(d.c.inst, sub .. level)
	-- a craft: its materials' cost after the profession, as much as the row's width shows (Reagents.lua)
	if d.src and d.src.kind == "crafted" then
		local spell = ns.Reagents.SpellFor(d.c.inst.id, d.src)
		local full, short = ns.Reagents.Tags(spell and ns.Reagents.Cost(spell))
		if full then ns.Reagents.FitText(row.item.sub, sub, ns.Reagents.Gold(full), ns.Reagents.Gold(short), " · ", level) end
	end
	if d.rare then row.item:SetDim(true) end
	row.delta:SetText(S.Signed(d.gain))
	row.star:Set(ns.Wishlist.Has(d.c.inst))
	ns.Window.PlanLabel(row.action, d, false)
end

-- a Groups row -> the detail list's data (world rows have no `rare`: their chance decides)
local function item(r, i)
	local rare = r.rare
	if rare == nil then rare = r.src ~= nil and ns.Groups.Rare(r.src) end
	return { c = r.c, gain = r.gain, base = r.base, at = r.at, slot = r.slot, note = r.note, src = r.src, others = r.others,
		compareSlot = r.compareSlot, partnerInst = r.partnerInst,
		otherCount = r.otherCount, rare = rare, index = i }
end
-- rows (by gain) -> the likely ones first, then the rare ones (each still by gain)
local function addRows(out, rows)
	for pass = 1, 2 do
		for _, r in ipairs(rows) do
			local d = item(r, 0)
			if (pass == 2) == (d.rare == true) then
				d.index = #out + 1
				out[#out + 1] = d
			end
		end
	end
end

function Tab.RefreshDetail(p, g)
	local out = {}
	if view.kind == "world" then
		addRows(out, g.world)
	else
		local grp
		for _, x in ipairs(g[view.kind] or {}) do
			if x.key == view.group then grp = x end
		end
		if grp and grp.quests then
			for _, q in ipairs(grp.quests) do
				out[#out + 1] = { quest = q, index = #out + 1 }
				addRows(out, q.rows)
			end
		elseif grp then
			if view.kind == "dungeon" or view.kind == "raid" then out[1] = { dungeon = grp, index = 1 } end
			addRows(out, grp.rows)
		end
	end
	if #out == 0 then out[1] = { empty = "Nothing here", index = 1 } end
	S.SetList(p.detail, out)
end

function Tab.Create(parent)
	local p = CreateFrame("Frame", nil, parent)
	local topBar = CreateFrame("Frame", nil, p)
	topBar:SetPoint("TOPLEFT")
	topBar:SetPoint("TOPRIGHT")
	topBar:SetHeight(30)
	S.Fill(topBar, C.head)
	p.pills = {}
	for i, k in ipairs(Tab.KINDS) do
		local b = S.Button(topBar, k[2], 95, 22, function()
			view.kind, view.group = k[1], nil
			ns.Window.Refresh()
		end, S.SORT)
		b:SetPoint("TOPLEFT", 6 + (i - 1) * 99, -4)
		b.kind, b.base = k[1], k[2]
		p.pills[i] = b
	end
	p.groups = S.List(p, 0, -30, 210, S.CONTENT.h - 30, 34, initGroup)
	p.split = p:CreateTexture(nil, "BORDER")
	p.split:SetColorTexture(C.cardBorder[1], C.cardBorder[2], C.cardBorder[3], 1)
	p.split:SetPoint("TOPLEFT", 212, -30)
	p.detail = S.List(p, 218, -30, S.CONTENT.w - 218, S.CONTENT.h - 30, S.ROW_H, initDetail)
	Tab.Layout(p, S.CONTENT.w, S.CONTENT.h)
	return p
end

-- the places list keeps its width; the detail list takes the rest; both stretch down
function Tab.Layout(p, w, h)
	local n = #(p.pills or {})
	if n > 0 then
		local gap = 4
		local pw = math.min(116, math.max(82, math.floor((w - 12 - (n - 1) * gap) / n)))
		for i, b in ipairs(p.pills) do
			S.Place(b, "TOPLEFT", 6 + (i - 1) * (pw + gap), -4, pw)
		end
	end
	S.PlaceList(p.groups, 0, -30, 210, h - 30)
	p.split:SetSize(1, h - 30)
	S.PlaceList(p.detail, 218, -30, w - 218, h - 30)
	DCOL = Tab.DetailCols(w - 218 - 10)
	S.EachRow(p.detail, function(row) if row.made then placeDetail(row) end end)
end

function Tab.RefreshLists(p, g)
	if not g then
		local st = ns.Window.state
		S.SetList(p.groups, { { text = st.building and "Scoring items..." or (st.why or "Nothing to show"), index = 1 } })
		if p.detail then S.SetList(p.detail, {}) end
		return
	end
	local list = {}
	if view.kind == "world" then
		list[1] = { text = "World drops: luck, no place", index = 1 }
	else
		local found = false
		for i, x in ipairs(g[view.kind] or {}) do
			list[i] = { g = x, index = i }
			found = found or x.key == view.group
		end
		-- the first place unless the chosen one is still there (a regroup may drop it)
		if not found then view.group = list[1] and list[1].g.key or nil end
		for _, d in ipairs(list) do d.selected = d.g.key == view.group end
		if #list == 0 then list[1] = { text = "No upgrades here", index = 1 } end
	end
	S.SetList(p.groups, list)
	if Tab.RefreshDetail then Tab.RefreshDetail(p, g) end
end
function Tab.ReleaseLists(p)
	S.SetList(p.groups, {})
	if p.detail then S.SetList(p.detail, {}) end
end

function Tab.Refresh(p)
	local g = Tab.Groups()
	for _, b in ipairs(p.pills) do
		b.label:SetText(g and format("%s %d", b.base, count(g, b.kind)) or b.base)
		S.SetColours(b, b.kind == view.kind and S.SORT_ON or S.SORT)
	end
	if Tab.RefreshLists then Tab.RefreshLists(p, g) end
end
function Tab.Release(p)
	view.group = nil
	if Tab.ReleaseLists then Tab.ReleaseLists(p) end
end

ns.Window.RegisterTab("sources", { create = Tab.Create, refresh = Tab.Refresh, release = Tab.Release, layout = Tab.Layout })
