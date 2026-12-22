-- The PoleSim Gear window (the "Upgrade Command" design): frame, title bar, tabs, header cards, left
-- panel, bottom strip and the model's build lifecycle. Tabs (Tab*.lua) register a panel each and
-- draw from Window.state; nothing here scores items.
local ADDON, ns = ...
local Win = {}
ns.Window = Win
local S = ns.Style
local C = S.C
local format = string.format

Win.TABS = {
	{ key = "plan", label = "Gear Plan", icon = S.LOGO },
	{ key = "slot", label = "Slot Upgrades", icon = "Interface\\Icons\\INV_Sword_04" },
	{ key = "sources", label = "Sources", icon = "Interface\\Icons\\INV_Misc_Map_01" },
	{ key = "consumables", label = "Consumables", icon = "Interface\\Icons\\INV_Potion_97" },
	{ key = "weights", label = "Weights", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01" },
	{ key = "settings", label = "Settings", icon = "Interface\\Icons\\Trade_Engineering" },
}
local tabDefs, panels = {}, {}
-- def = { create = fn(parent) -> panel, refresh = fn(panel), release = fn(panel) (optional) }
function Win.RegisterTab(key, def) tabDefs[key] = def end

-- model: Browser.Build's; groups: Groups.Build's (Sources tab, made on demand); slot: Slot Upgrades'
-- slot; all: { key, rows } every upgrade of that slot (Show all)
-- keep: the items the model was built to keep (Win.Keep at build time, plus kept rows found in it)
-- pending: picks/stars made while the first model was building (its keep lacks them): checked when it ends
local state = { model = nil, building = nil, stale = true, why = nil, groups = nil, slot = "head", all = nil,
	allBuilding = nil, allWhy = nil, codex = nil, keep = nil, pending = nil }
Win.state = state
local frame

-- Prefer live Polestar.Codex when Polestar + Polestar_Codex load cleanly; else fall back to our
-- bundled LocalCodex (Data/Sources.lua) so the planner works 100% standalone without Polestar.
local function codex()
	local C = ns.Sources.PolestarCodex and ns.Sources.PolestarCodex()
	if C then
		if type(C.Load) ~= "function" then return C end
		local ok, loaded = pcall(C.Load)
		if ok and loaded then return C end
	end
	local L = ns.LocalCodex
	if type(L) == "table" and type(L.IsLoaded) == "function" and L.IsLoaded() then return L end
	return nil, "Item source data is not available."
end


-- Plan storage key for a context: plain spec key for questing (backward compatible), "spec:mode" for
-- dungeon weight types so Questing, Dungeon Healing, and Dungeon DPS keep independent gear plans.
function Win.PlanKey(ctx)
	if not ctx then return nil end
	return ns.Spec and ns.Spec.MakeKey and ns.Spec.MakeKey(ctx.spec, ctx.mode) or ctx.spec
end

-- The items the build keeps whatever the trim: this spec's picks and the wishlist.
function Win.Keep(spec)
	local keep = {}
	local char = ns.char or {}
	local picks = type(char.plan) == "table" and char.plan[spec]
	for _, k in pairs(type(picks) == "table" and picks or {}) do keep[k] = true end
	for _, k in ipairs(ns.Wishlist.Keys()) do keep[k] = true end
	return keep
end

-- professions -> a comparable key ("?" unknown, else the sorted skill lines)
function Win.ProfKey(profs)
	if not profs then return "?" end
	local ls = {}
	for l in pairs(profs.lines) do ls[#ls + 1] = l end
	table.sort(ls)
	return table.concat(ls, ",")
end

function Win.Env()
	local ctx = ns.Context.View()
	if not ctx then
		return nil, (ns.Context.SpecUnsupported and ns.Context.SpecUnsupported()) or "no weights for this character"
	end
	local C, why = codex()
	if not C then return nil, why end
	-- Polestar.Compat.IsQuestCompleted (docs/API.md), else the client's own answer.
	local function completed(q)
		local P = _G.Polestar
		local Compat = type(P) == "table" and P.Compat
		if type(Compat) == "table" and type(Compat.IsQuestCompleted) == "function" then
			local ok, done = pcall(Compat.IsQuestCompleted, q)
			if ok then return done == true end
		end
		return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(q) and true or false
	end
	local Items = ns.Items
	state.codex = C
	-- primary professions: BoP crafts of other professions go once there are two (Sources.CraftBlocked)
	local profs = ns.Sources.Professions()
	state.profKey = Win.ProfKey(profs)
	return {
		cls = ctx.cls, level = ctx.level, ahead = ctx.preview and 0 or ns.Browser.AHEAD, codex = C, rules = ctx.rules,
		-- decoded on demand, nothing kept (Items.Peek; the index is released when the window closes)
		items = { Get = Items.Peek, ByInv = Items.ByInv, Rl = Items.Rl },
		player = { faction = ctx.faction, classBit = ctx.classBit, raceBit = ctx.raceBit, completed = completed, profs = profs },
		routeStep = ns.Route.StepOf, keep = Win.Keep(Win.PlanKey(ctx)),
		at = function(L)
			local a = ns.Context.ViewAt(L)
			if not a then return { w = {}, worn = {}, style = "any" } end
			return { w = a.w, worn = a.worn, style = a.band.style, canDw = a.canDw, wornSetCounts = a.wornSetCounts }
		end,
	}
end

function Win.AheadNum()
	return (ns.Options and ns.Options.NumericAhead and ns.Options.NumericAhead()) or 0
end

-- The view state for View/Plan: { spec, mode, preview, filters, ahead, show, preferQuest }
-- preferQuest is active only while leveling in "questing" mode below level 60 (never at level 60+,
-- in Level 60 endgame preview, or in Dungeon/Raid weight modes).
function Win.St()
	local ctx = ns.Context.View()
	local v = ns.Options.View()
	local endgamePreview = (ctx and ctx.preview == true)
		or (ns.Context and ns.Context.IsEndgamePreview and ns.Context.IsEndgamePreview())
		or (ns.Options and ns.Options.IsEndgamePreview and ns.Options.IsEndgamePreview())
		or false
	local preferQuest = ns.Options.Get("preferQuest") == true
		and ctx ~= nil
		and (ns.Plan and ns.Plan.PreferQuestAllowed
			and ns.Plan.PreferQuestAllowed(ctx.level or 1, ctx.mode, endgamePreview)
			or (not endgamePreview and (ctx.level or 1) < (ns.Bands and ns.Bands.ENDGAME_LEVEL or 60)
				and (ctx.mode or "questing") == "questing"))
	return {
		spec = Win.PlanKey(ctx),
		mode = ctx and ctx.mode or nil,
		preview = endgamePreview,
		filters = v.filters,
		ahead = Win.AheadNum(),
		show = v.show,
		preferQuest = preferQuest,
	}
end

function Win.Panel(key) return panels[key] end

-- the tab's buttons and panel (made on its first show), no redraw
local function showTab(key)
	if not Win.TABS_BY[key] then return false end
	ns.Options.View().tab = key
	if not frame then return false end
	for k, b in pairs(frame.tabs) do S.SetColours(b, k == key and S.TAB_ON or S.TAB) end
	if not panels[key] then
		-- a tab whose file is not there yet (a later phase) gets an empty panel
		panels[key] = tabDefs[key] and tabDefs[key].create(frame.content) or CreateFrame("Frame", nil, frame.content)
		panels[key]:SetAllPoints(frame.content)
		local def = tabDefs[key]
		if def and def.layout then def.layout(panels[key], frame.content:GetWidth(), frame.content:GetHeight()) end
	end
	for k, p in pairs(panels) do p:SetShown(k == key) end
	-- Context-aware left filters: shown only on Gear Plan and Slot Upgrades (hidden on Sources, Weights & Settings)
	if frame.filterGroup then
		frame.filterGroup:SetShown(key == "plan" or key == "slot")
	end
	Win.Layout(frame:GetWidth(), frame:GetHeight())
	return true
end
function Win.SetTab(key)
	if showTab(key) then Win.Refresh() end
end
Win.TABS_BY = {}
for _, t in ipairs(Win.TABS) do Win.TABS_BY[t.key] = t end

-- Slot Upgrades on one slot (a Gear Plan row, a "Choose").
-- An equipped slot (inventory id) -> its Slot Upgrades key (ring 1: "finger", ring 2: "finger2", trinkets: "trinket"/"trinket2")
function Win.SlotKeyOf(inv)
	for _, def in ipairs(ns.Browser.PLAN_SLOTS or ns.Browser.SLOTS) do
		if def.slot == inv then return def.key end
	end
	return nil
end

function Win.OpenSlot(key)
	if state.slot ~= key then Win.DropAll() end
	state.slot = key
	Win.SetTab("slot")
end

local function release()
	if state.building then state.building:Cancel() end
	Win.DropAll()
	state.building, state.model, state.stale, state.groups, state.codex, state.keep, state.pending = nil, nil, true, nil, nil, nil, nil
	Win.badges = nil -- the strip's plan entries (they hold the model)
	Win.ReleaseItemTip() -- a row tooltip's redraw (it holds the row's data)
	for key, p in pairs(panels) do
		local def = tabDefs[key]
		if def and def.release then def.release(p) end
	end
	ns.Items.ReleaseIndex()
	if ns.LocalCodex and ns.LocalCodex.Release then ns.LocalCodex.Release() end
	ns.Route.Reset()
end

function Win.DropAll()
	if state.allBuilding then state.allBuilding:Cancel() end
	state.all, state.allBuilding, state.allWhy = nil, nil, nil
end

-- The largest size: the screen (UIParent), when the client says it.
function Win.MaxSize()
	local w, h = UIParent:GetWidth(), UIParent:GetHeight()
	if not (type(w) == "number" and w > 0 and type(h) == "number" and h > 0) then return nil, nil end
	return math.max(S.MIN_W, math.floor(w)), math.max(S.MIN_H, math.floor(h))
end
-- a size within the bounds (the saved one may come from a larger screen or an older save)
function Win.ClampSize(w, h)
	local mw, mh = Win.MaxSize()
	w = math.max(S.MIN_W, tonumber(w) or S.W)
	h = math.max(S.MIN_H, tonumber(h) or S.H)
	if mw then w, h = math.min(w, mw), math.min(h, mh) end
	return math.floor(w + 0.5), math.floor(h + 0.5)
end
-- Save the window's place and size per account: { point, relPoint, x, y, w, h }.
function Win.SavePlace()
	if not (ns.db and frame) then return end
	local p, _, rel, x, y = frame:GetPoint(1)
	local old = type(ns.db.window) == "table" and ns.db.window or {}
	local w, h = frame:GetWidth(), frame:GetHeight()
	ns.db.window = { point = p or old.point, relPoint = rel or p or old.relPoint, x = p and x or old.x, y = p and y or old.y,
		w = (w and w > 0) and math.floor(w + 0.5) or old.w, h = (h and h > 0) and math.floor(h + 0.5) or old.h }
end

local function create()
	frame = CreateFrame("Frame", "PoleSimGearFrame", UIParent)
	-- saved { point, relPoint, x, y, w, h } (an older save has no relPoint: relative to the same point;
	-- no size: the default)
	local pos = ns.db and type(ns.db.window) == "table" and ns.db.window
	frame:SetSize(Win.ClampSize(pos and pos.w or S.W, pos and pos.h or S.H))
	if pos and type(pos.point) == "string" then
		if type(pos.relPoint) ~= "string" then pos.relPoint = pos.point end
		frame:SetPoint(pos.point, UIParent, pos.relPoint, pos.x or 0, pos.y or 0)
	else
		frame:SetPoint("CENTER")
	end
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:SetResizable(true)
	frame:SetResizeBounds(S.MIN_W, S.MIN_H, Win.MaxSize())
	frame:SetClampedToScreen(true)
	tinsert(UISpecialFrames, "PoleSimGearFrame")
	S.Fill(frame, C.body, 0.98)
	S.Border(frame, C.border)
	local bar = S.Panel(frame, 0, 0, S.W, 48, C.titleBg, C.titleLine)
	frame.bar = bar
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function() frame:StartMoving() end)
	bar:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		Win.SavePlace()
	end)
	local icon = bar:CreateTexture(nil, "ARTWORK")
	icon:SetSize(30, 30)
	icon:SetPoint("TOPLEFT", 12, -9)
	icon:SetTexture(S.LOGO)
	frame.icon = icon
	frame.iconFrame = S.Frame(bar, icon, C.gold)
	frame.title = S.Text(bar, 16, C.title)
	frame.title:SetPoint("TOPLEFT", 50, -10)
	frame.title:SetText("PoleSim Gear")
	-- "Update available: 0.7.9" under the title when another player's PoleSim Gear told us (Update.lua)
	frame.update = S.Text(bar, 10, C.green)
	frame.update:SetPoint("TOPLEFT", 50, -30)
	frame.updateHit = CreateFrame("Frame", nil, bar)
	frame.updateHit:SetPoint("TOPLEFT", 50, -29)
	frame.updateHit:SetSize(116, 14)
	frame.updateHit:EnableMouse(true)
	frame.updateHit:SetScript("OnEnter", function(self)
		local U = ns.Update
		if not (U and U.Known()) then return end
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
		GameTooltip:AddLine(U.Line(), 1, 1, 1)
		GameTooltip:AddLine("Another player runs a newer PoleSim Gear. Update it in the CurseForge app or from " .. U.RELEASES
			.. " (a new version may need a full game restart). /psg version says more.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	frame.updateHit:SetScript("OnLeave", GameTooltip_Hide)
	frame.updateHit:Hide()
	frame.close = S.Button(bar, "X", 24, 24, function() frame:Hide() end, S.CLOSE)
	frame.close:SetPoint("TOPRIGHT", -10, -12)

	-- Left vertical navigation rail (Obsidian surface + right divider)
	local rail = CreateFrame("Frame", nil, frame)
	rail:SetPoint("TOPLEFT", 1, -48)
	rail:SetSize(156, S.H - 49)
	S.Fill(rail, C.railBg)
	local railSep = rail:CreateTexture(nil, "BORDER")
	railSep:SetPoint("TOPRIGHT")
	railSep:SetPoint("BOTTOMRIGHT")
	railSep:SetWidth(1)
	railSep:SetColorTexture(C.railLine[1], C.railLine[2], C.railLine[3], 1)
	frame.rail = rail

	frame.tabs = {}
	for i, t in ipairs(Win.TABS) do
		local b = S.NavButton(rail, t.icon, t.label, 140, 25, function() Win.SetTab(t.key) end)
		b:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 26)
		frame.tabs[t.key] = b
	end
	local A = S.CONTENT
	frame.content = S.Panel(frame, A.x, A.y, A.w, A.h, C.table, C.cardBorder)
	if Win.CreateHeader then Win.CreateHeader(frame) end -- compact integrated top bar + bottom-left score card
	if Win.CreateLeft then Win.CreateLeft(frame) end -- context-aware Sources/Show filters inside the left rail
	if Win.CreateBottom then Win.CreateBottom(frame) end -- sleek bottom equipped gear dock + top weights card
	-- the resize grip (the chat frame's size grabber), bottom right
	local grip = CreateFrame("Button", nil, frame)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -2, 2)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then frame:StartSizing("BOTTOMRIGHT") end
	end)
	grip:SetScript("OnMouseUp", function()
		frame:StopMovingOrSizing()
		Win.SavePlace()
	end)
	frame.grip = grip
	frame:SetScript("OnSizeChanged", function(_, w, h) Win.Layout(w, h) end)
	Win.Layout(frame:GetWidth(), frame:GetHeight())
	frame:Hide() -- a new frame is shown: hidden first, so the first toggle shows it (and OnShow runs)
	frame:SetScript("OnShow", function()
		showTab(ns.Options.View().tab) -- one redraw: Build's (or Refresh's)
		if state.stale then Win.Build() else Win.Refresh() end
	end)
	frame:SetScript("OnHide", release)
	Win.frame = frame
end

-- This redraw's View.PlanEntries by show mode (the strip and the Gear Plan tab share one pass).
local pass
function Win.PlanEntries(show)
	local ctx = ns.Context.View()
	if not (ctx and state.model) then return nil end
	if pass and pass[show] then return pass[show] end
	local st = Win.St()
	st.show = show
	local es = ns.View.PlanEntries(state.model, ctx.worn, st)
	if pass then pass[show] = es end
	return es
end

-- shown and visible (Alt+Z hides UIParent: no work then; OnShow builds again)
local function visible() return frame ~= nil and frame:IsVisible() end

-- the update line under the title (empty when no newer release is known)
function Win.UpdateTitle(f)
	local line = ns.Update and ns.Update.Line() or nil
	f.update:SetText(line or "")
	f.updateHit:SetShown(line ~= nil)
end

local function redrawAll()
	local ctx = ns.Context.View()
	Win.UpdateTitle(frame)
	if Win.UpdateHeader then Win.UpdateHeader(frame, ctx) end
	if Win.UpdateLeft then Win.UpdateLeft(frame) end
	if Win.UpdateBottom then Win.UpdateBottom(frame, ctx) end
	local key = ns.Options.View().tab
	local p, def = panels[key], tabDefs[key]
	if p and def and def.refresh then def.refresh(p) end
end
-- One redraw; the plan pass lives only during it (dropped even when a part errors; the error goes on).
function Win.Refresh()
	if not visible() then return end
	pass = {}
	if ns.Reagents then ns.Reagents.Reset() end -- material prices read again (an Auctionator scan since)
	local ok, err = pcall(redrawAll)
	pass = nil
	if not ok then error(err, 0) end
end

-- Build/ShowAll: the 0.1.0 browser window's Build and ShowAll (Build also drops the Sources grouping).
-- ShowAll(key) is used by Slot Upgrades.
-- soft: the scores did not change (a pick or star the model lacks): the old model, its grouping and
-- Show all stay shown until the new model is there.
function Win.Build(soft)
	if state.building then state.building:Cancel() end
	if not soft then
		Win.DropAll()
		state.model, state.groups = nil, nil
	end
	state.building, state.pending = nil, nil -- (this build's keep has every pick and star made so far)
	ns.Sources.lastError = nil
	local env, why = Win.Env()
	state.why = why
	if not env then
		state.model, state.groups = nil, nil
		return Win.Refresh()
	end
	local handle, ended -- ended: done or failed (perhaps at once, inside Start)
	handle = ns.Browser.Start(env, function(model)
		ended = true
		if state.building ~= handle then return end
		state.model, state.building, state.stale, state.groups, state.keep = model, nil, false, nil, env.keep
		if Win.KeepPending() then return end
		Win.Refresh()
	end, nil, function()
		ended = true
		if state.building ~= handle then return end
		state.building = nil -- stale stays true: reopening tries again
		state.why = "The upgrade list could not be built (the error was reported); close and reopen to try again."
		Win.Refresh()
	end)
	if ended then return end -- done or failed at once: already redrawn
	state.building = handle
	Win.Refresh()
end

function Win.ShowAll(key)
	Win.DropAll()
	local env, why = Win.Env()
	if not env then
		state.allWhy = why
		return Win.Refresh()
	end
	local handle, ended -- ended: done or failed (perhaps at once, inside Start)
	handle = ns.Browser.Start(env, function(rows)
		ended = true
		if state.allBuilding ~= handle then return end
		state.all, state.allBuilding = { key = key, rows = rows }, nil
		Win.Refresh()
	end, function(e, yield) return ns.Browser.SlotAll(e, key, yield) end, function()
		ended = true
		if state.allBuilding ~= handle then return end
		state.allBuilding = nil -- "Show all (N)" again: the error went to the client's handler
		state.allWhy = "could not be scored (error reported)"
		Win.Refresh()
	end)
	if not ended then state.allBuilding = handle end
	Win.Refresh()
end


function Win.SetAhead(a)
	local v = ns.Options.View()
	local wasEndgame = v.ahead == ns.Options.AHEAD_ENDGAME
	local isEndgame = a == ns.Options.AHEAD_ENDGAME
	local endLvl = ns.Bands and ns.Bands.ENDGAME_LEVEL or 60
	if isEndgame and ns.Context and ns.Context.Level and ns.Context.Level() >= endLvl then
		a, isEndgame = 0, false
	end
	v.ahead = a
	state.groups = nil -- the Sources tab regroups for the new look ahead
	if wasEndgame ~= isEndgame then
		if not isEndgame and ns.Context and ns.Context.SetPreviewMode then
			ns.Context.SetPreviewMode(nil, true)
		end
		if ns.TabWeights and ns.TabWeights.view then ns.TabWeights.view.band = nil end
		if ns.TabConsumables and ns.TabConsumables.view then ns.TabConsumables.view.bandIdx = nil end
		state.stale = true
		if visible() then Win.Build() else Win.Refresh() end
		return
	end
	Win.Refresh()
end

function Win.AheadText(a, level)
	if ns.Options and a == ns.Options.AHEAD_ENDGAME then return "Level 60 (Endgame)" end
	if a == 0 then return "Now" end
	return format("+%d level%s (%d)", a, a == 1 and "" or "s", math.min(60, level + a))
end
-- Standard numeric look-ahead offsets (used by TabSettings new-character default & setup wizard).
function Win.AheadList()
	local lvl = (ns.Context and ns.Context.Level and ns.Context.Level()) or 1
	local out = {}
	for a = 0, ns.Options.AHEAD_MAX do out[#out + 1] = { value = a, text = Win.AheadText(a, lvl) } end
	return out
end
-- Top-bar Look Ahead choices: includes "Level 60 (Endgame)" preview when the character is below 60.
function Win.WindowAheadList()
	local out = Win.AheadList()
	local lvl = (ns.Context and ns.Context.Level and ns.Context.Level()) or 1
	if lvl < (ns.Bands and ns.Bands.ENDGAME_LEVEL or 60) then
		out[#out + 1] = { value = ns.Options.AHEAD_ENDGAME, text = Win.AheadText(ns.Options.AHEAD_ENDGAME, lvl) }
	end
	return out
end

-- Everything at the window's size W x H (on create and OnSizeChanged): the integrated top bar,
-- left navigation rail, content stage and its tabs, and the bottom equipped dock + weights card.
function Win.Layout(W, H)
	local f = frame
	if not (f and W and H and W > 0 and H > 0) then return end
	f.bar:SetWidth(W)
	if f.rail then f.rail:SetSize(156, math.max(200, H - 49)) end
	local h = f.header
	if h then
		local specW = math.min(256, math.max(206, math.floor((W - 350) * 0.45)))
		S.Place(h.specCard, "TOPLEFT", 166, -7)
		h.specCard:SetSize(specW, 34)
		h.who:SetWidth(specW - 56)
		h.spec:SetWidth(specW - 56)
		local aheadX = W - 190
		S.Place(h.c4, "TOPLEFT", aheadX, -11)
		local c3x = 166 + specW + 8
		local w3 = math.max(120, aheadX - c3x - 8)
		S.Place(h.c3, "TOPLEFT", c3x, -7)
		h.c3:SetSize(w3, 34)
		h.trackW = math.max(36, w3 - 16)
		h.track:SetWidth(h.trackW)
		if h.fill:IsShown() and h.done then h.fill:SetWidth(math.max(1, h.trackW * h.done)) end
	end
	local A = S.Content(W, H)
	S.Place(f.content, "TOPLEFT", A.x, A.y)
	f.content:SetSize(A.w, A.h)
	for key, p in pairs(panels) do
		local def = tabDefs[key]
		if def and def.layout then def.layout(p, A.w, A.h) end
	end
	if f.eq then
		local y = -(H - 86)
		local tab = ns.Options and ns.Options.View and ns.Options.View().tab
		local showWc = tab ~= "weights" and tab ~= "settings" and (W >= 820)
		if f.wc then f.wc:SetShown(showWc) end
		local eqW = showWc and (W - A.x - 10 - 8 - Win.WEIGHTS_W) or (W - A.x - 10)
		S.Place(f.eq, "TOPLEFT", A.x, y)
		f.eq:SetSize(eqW, 78)
		if showWc and f.wc then
			S.Place(f.wc, "TOPLEFT", W - 10 - Win.WEIGHTS_W, y)
			f.wc:SetSize(Win.WEIGHTS_W, 78)
		end
		local step = math.floor((eqW - 16) / #f.slots)
		local size = math.min(30, math.max(18, step - 2))
		for i, b in ipairs(f.slots) do
			S.Place(b, "TOPLEFT", 8 + (i - 1) * step, -24)
			b:SetSize(size, size)
		end
		if f.eqSets then
			local sw = math.max(40, eqW - 220)
			f.eqSets:SetWidth(sw)
			if f.eqSetsFull then S.SetFitText(f.eqSets, f.eqSetsFull, sw) end
		end
		if f.eqHint then
			f.eqHint:SetShown(eqW >= 460)
		end
	end
end

function Win.CreateHeader(f)
	local h = {}
	f.header = h
	-- Compact clickable Character + Spec pill inside the top bar
	local c1 = S.Panel(f.bar, 166, -7, 256, 34, C.card, C.cardBorder)
	h.classIcon = c1:CreateTexture(nil, "ARTWORK")
	h.classIcon:SetSize(24, 24)
	h.classIcon:SetPoint("TOPLEFT", 6, -5)
	h.classIcon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
	h.classFrame = S.Frame(c1, h.classIcon, C.gold)
	h.who = S.Text(c1, 12, C.white)
	h.who:SetPoint("TOPLEFT", 36, -4)
	h.who:SetWidth(200)
	h.spec = S.Text(c1, 11, C.gold)
	h.spec:SetPoint("TOPLEFT", 36, -18)
	h.spec:SetWidth(200)
	h.specArrow = c1:CreateTexture(nil, "OVERLAY")
	h.specArrow:SetAtlas("common-dropdown-c-button-hover-arrow", true)
	h.specArrow:SetPoint("RIGHT", -6, 0)
	-- Clicking opens the quick-switcher popup for weight type, spec, and dual-spec / off-spec view
	h.specCard = c1
	c1:EnableMouse(true)
	c1:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" then return Win.ToggleSpecView() end
		Win.OpenSpecMenu(self)
	end)
	c1:SetScript("OnEnter", function(self)
		S.SetBorder(self.border, C.gold)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		local line = Win.SpecViewTip()
		local ctx = ns.Context and ns.Context.View and ns.Context.View()
		local endgame = ctx and ns.Bands and ns.Bands.IsEndgame and ns.Bands.IsEndgame(ctx.level)
		GameTooltip:AddLine("Spec & weight type", 1, 1, 1)
		if endgame then
			GameTooltip:AddLine("Level 60 uses endgame weights (Dungeon / Raid). Click to switch weight type, spec or view.", 0.8, 0.8, 0.8, true)
		else
			GameTooltip:AddLine("Click: switch weight type (Open World Questing, Dungeon Healing, Dungeon DPS) or spec.", 0.8, 0.8, 0.8, true)
		end
		if line then GameTooltip:AddLine(line, 0.7, 0.85, 1, true) end
		GameTooltip:Show()
	end)
	c1:SetScript("OnLeave", function(self)
		S.SetBorder(self.border, C.cardBorder)
		GameTooltip_Hide()
	end)

	-- Gear Score card anchored at the bottom of the left navigation rail
	local c2 = CreateFrame("Frame", nil, f.rail)
	c2:SetPoint("BOTTOMLEFT", 8, 8)
	c2:SetSize(140, 58)
	c2.bg = S.Fill(c2, C.card)
	c2.border = S.Border(c2, C.gold)
	h.scoreCard = c2
	local l2 = S.Text(c2, 10, C.label)
	l2:SetPoint("TOP", 0, -8)
	l2:SetJustifyH("CENTER")
	l2:SetText("Gear score")
	h.scoreLabel = l2
	h.score = S.Text(c2, 20, C.green)
	h.score:SetPoint("TOP", 0, -24)
	h.score:SetJustifyH("CENTER")
	c2:EnableMouse(true)
	c2:SetScript("OnEnter", function(self)
		local ctx = ns.Context.View()
		if not ctx then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(ctx.other and "Owned set" or "Gear score", 1, 1, 1)
		GameTooltip:AddLine(format(ctx.other and "The sum of your best items for %s, worn or in the bags, in points of %s (weights of levels %d-%d)."
			or "%sThe sum of what you wear, in points of %s (weights of levels %d-%d).", ctx.other and ns.Spec.Title(ctx.cls, ctx.spec) or "",
			ns.DATA.statLabels[ctx.ref] or ctx.ref, ctx.lo, ctx.band.upTo), 0.8, 0.8, 0.8, true)
		if ns.Score and ns.Score.WornSetCounts and ns.Score.ActiveSetBonuses and ns.View and ns.View.ActiveSetsText then
			local _, activeWorn = ns.Score.ActiveSetBonuses(ns.Score.WornSetCounts(ctx.equipped or ctx.worn), ctx.w)
			local setLine = ns.View.ActiveSetsText(activeWorn)
			if setLine then GameTooltip:AddLine(setLine, 0.3, 1, 0.3, true) end
		end
		GameTooltip:Show()
	end)
	c2:SetScript("OnLeave", GameTooltip_Hide)

	-- Compact Plan Progress pill inside the top bar
	local c3 = S.Panel(f.bar, 430, -7, 368, 34, C.card, C.cardBorder)
	h.c3 = c3
	local l3 = S.Text(c3, 10, C.label)
	l3:SetPoint("TOPLEFT", 8, -4)
	l3:SetWidth(116)
	l3:SetText("Gear plan progress")
	h.progress = S.Text(c3, 10, C.white)
	h.progress:SetPoint("TOPRIGHT", -8, -4)
	h.progress:SetWidth(86)
	h.progress:SetJustifyH("RIGHT")
	h.track = CreateFrame("Frame", nil, c3)
	h.track:SetPoint("TOPLEFT", 8, -20)
	h.track:SetSize(352, 7)
	S.Fill(h.track, C.barTrack)
	S.Border(h.track, C.inner)
	h.fill = h.track:CreateTexture(nil, "ARTWORK")
	h.fill:SetPoint("TOPLEFT")
	h.fill:SetHeight(7)
	S.ApplyGradient(h.fill, C.barFill, C.barEnd)
	h.trackW = 352
	c3:EnableMouse(true)
	c3:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine("Gear plan progress", 1, 1, 1)
		GameTooltip:AddLine("A slot is done when you wear its plan item or nothing from the ticked sources is better now.", 0.8, 0.8, 0.8, true)
		if f.eqSetsFull then GameTooltip:AddLine(f.eqSetsFull, 0.3, 1, 0.3, true) end
		GameTooltip:Show()
	end)
	c3:SetScript("OnLeave", GameTooltip_Hide)

	-- Look Ahead dropdown pill right next to the close button inside the top bar
	local c4 = CreateFrame("Frame", nil, f.bar)
	c4:SetPoint("TOPLEFT", S.W - 190, -11)
	c4:SetSize(148, 26)
	h.c4 = c4
	h.ahead = S.Dropdown(c4, 148, 26, Win.WindowAheadList, function(a) return ns.Options.View().ahead == a end, Win.SetAhead)
	h.ahead:SetPoint("TOPLEFT", 0, 0)
	h.ahead.tip = "Look ahead: also show gear up to this many levels above yours, or preview Level 60 (Endgame)"
end

-- Dual spec: the header's spec line. One spec: "<Spec>" (+ " (auto)" unless chosen). Two: "<Active> / <Other>",
-- the one the window shows in white, the other grey.
local WHITE, DIM = "|cffffffff", "|cff8c8c8c"
local function dispSpec(cls, sp, md)
	return ns.Spec.Display and ns.Spec.Display(cls, sp, md) or ns.Spec.Title(cls, sp)
end
function Win.SpecText(ctx)
	local o = ns.Context.Other and ns.Context.Other()
	if not o then return dispSpec(ctx.cls, ctx.spec, ctx.mode) .. (ctx.specSource == "chosen" and "" or " (auto)") end
	local active = ns.Context.Get()
	local aMode = (not ctx.other and ctx.preview) and ctx.mode or (active and active.mode or ctx.mode)
	local bMode = (ctx.other and ctx.preview) and ctx.mode or o.mode
	local a = dispSpec(o.cls, active and active.spec or ctx.spec, aMode)
	local b = dispSpec(o.cls, o.spec, bMode)
	if ctx.other then return DIM .. a .. "|r / " .. WHITE .. b .. "|r" end
	return WHITE .. a .. "|r / " .. DIM .. b .. "|r"
end
-- The spec card's hover line (nil without an other spec).
function Win.SpecViewTip()
	local o = ns.Context.Other and ns.Context.Other()
	if not o then return nil end
	local active = ns.Context.Get()
	local a = dispSpec(o.cls, active and active.spec or "", active and active.mode)
	local b = dispSpec(o.cls, o.spec, o.mode)
	local kind = o.group == "off" and "off-spec" or "other spec"
	if ns.Context.Viewing() then
		return format("Showing %s (your %s): compared with the best items you own for it, bags included. Click: back to %s.", b, kind, a)
	end
	return format("Showing %s (the spec you are in). Click: show %s, your %s.", a, b, kind)
end
function Win.ToggleSpecView()
	if not (ns.Context.Other and ns.Context.Other()) then return end
	ns.Context.SetViewOther(not ns.Context.Viewing())
end
-- Quick-switcher popup anchored under the top-bar Character/Spec pill: Weight type first, then
-- Active/Off-spec view (when dual-spec or off-spec is configured), then Spec choice.
function Win.OpenSpecMenu(card)
	local p = S.PopupFrame and S.PopupFrame()
	if p and p:IsShown() and p.owner == card then p:Hide() return end
	local ctx = ns.Context.View()
	local cls = (ctx and ctx.cls) or (ns.Context.ClassKey and ns.Context.ClassKey())
	if not cls then return end
	local group = (ctx and ctx.group) or (ns.Spec.ActiveGroup and ns.Spec.ActiveGroup()) or 1
	local items = {}

	local modes = (ctx and ns.Bands and ns.Bands.Modes and ns.Bands.Modes(cls, ctx.spec, ctx.level)) or {}
	if #modes > 1 then
		local curMode = ctx.mode or "questing"
		items[#items + 1] = { text = "Weight type", isTitle = true }
		for _, m in ipairs(modes) do
			items[#items + 1] = {
				text = ns.Bands.ModeLabel(m),
				checked = (m == curMode),
				onClick = function()
					if ctx and ctx.preview then
						if ns.TabWeights and ns.TabWeights.view then ns.TabWeights.view.band = nil end
						if ns.TabConsumables and ns.TabConsumables.view then ns.TabConsumables.view.bandIdx = nil end
						ns.Context.SetPreviewMode(m)
						Win.Refresh()
						return
					end
					if not ns.char then return end
					ns.Spec.SetMode(group, m)
					if ns.TabWeights and ns.TabWeights.view then ns.TabWeights.view.band = nil end
					ns.Fire("STATE", "MODE")
					Win.Refresh()
				end,
			}
		end
	end

	local o = ns.Context.Other and ns.Context.Other()
	local active = ns.Context.Get and ns.Context.Get()
	if o and active then
		local kind = o.group == "off" and " (off-spec)" or " (other spec)"
		items[#items + 1] = { text = "View", isTitle = true }
		items[#items + 1] = {
			text = dispSpec(cls, active.spec, active.mode) .. " (active)",
			checked = not (ns.Context.Viewing and ns.Context.Viewing()),
			onClick = function() ns.Context.SetViewOther(false) end,
		}
		items[#items + 1] = {
			text = dispSpec(cls, o.spec, o.mode) .. kind,
			checked = (ns.Context.Viewing and ns.Context.Viewing()) == true,
			onClick = function() ns.Context.SetViewOther(true) end,
		}
	end

	local chosen = (ns.Spec.Chosen and ns.Spec.Chosen(group)) or "auto"
	items[#items + 1] = { text = "Spec", isTitle = true }
	local specKeys = { { "auto", "Automatic (talents)" } }
	for _, k in ipairs(ns.Spec.Keys(cls)) do specKeys[#specKeys + 1] = { k, ns.Spec.Title(cls, k) } end
	for _, k in ipairs(specKeys) do
		items[#items + 1] = {
			text = k[2],
			checked = (k[1] == chosen),
			onClick = function()
				if not ns.char then return end
				ns.Spec.SetChosen(group, k[1])
				if ns.TabWeights and ns.TabWeights.view then ns.TabWeights.view.band = nil end
				ns.Fire("STATE", "SPEC")
				Win.Refresh()
			end,
		}
	end

	S.OpenPopup(card, items, { "TOPLEFT", card, "BOTTOMLEFT", 0, -2 }, card:GetWidth())
end

function Win.UpdateHeader(f, ctx)
	local h = f.header
	if not ctx then
		h.who:SetText(""); h.spec:SetText(""); h.score:SetText(""); h.progress:SetText(""); h.fill:Hide()
		-- a spec with no weights (Feral, Enhancement, ...): say which, Settings offers the others
		local key
		if ns.Context.SpecUnsupported then key = select(2, ns.Context.SpecUnsupported()) end
		if key then
			local className = UnitClass("player")
			h.who:SetText(format("Level %d %s", ns.Context.Level and ns.Context.Level() or UnitLevel("player") or 1, className or ""))
			h.spec:SetText(S.Title(key) .. " (not supported)")
		end
		return
	end
	local className, file = UnitClass("player")
	local tc = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[file or ""]
	if tc then h.classIcon:SetTexCoord(tc[1], tc[2], tc[3], tc[4]) end
	h.who:SetText(ctx.preview and format("L%d->60 %s", ctx.realLevel or 1, className or "")
		or format("Level %d %s", ctx.level, className or ""))
	h.spec:SetText(Win.SpecText(ctx))
	if h.scoreLabel then h.scoreLabel:SetText(ctx.other and "Owned set" or "Gear score") end
	-- gear score = the items really worn (ctx.equipped), not the owned weapons the upgrades are compared
	-- with (weapon swap): it describes the character as it stands
	h.score:SetText(S.Thousands(ns.Browser.GearScore(ctx.equipped or ctx.worn, ctx.w)))
	if state.model then
		local done, total = ns.View.Progress(state.model, ctx.worn, Win.St())
		h.fill:SetShown(done > 0)
		h.done = done / total
		h.fill:SetWidth(math.max(1, h.trackW * h.done))
		h.progress:SetText(format("%d / %d (%d%%)", done, total, math.floor(100 * done / total + 0.5)))
	else
		h.fill:Hide()
		h.progress:SetText(state.building and "scoring..." or "")
	end
	h.ahead:Update()
end

Win.KIND_ROWS = { { "quest", "Quests" }, { "dungeon", "Dungeons" }, { "crafted", "Crafting" }, { "vendor", "Vendor" }, { "world", "BoE / World" }, { "raid", "Raids" } }
Win.SHOW_ROWS = { { "all", "All gear" }, { "upgrades", "Upgrades only" }, { "wishlist", "Wishlist" } }
function Win.CreateLeft(f)
	-- Context-aware Sources + Show filters tucked cleanly inside the left rail (hidden on Weights & Settings)
	local fg = CreateFrame("Frame", nil, f.rail)
	fg:SetPoint("TOPLEFT", 0, -168)
	fg:SetSize(154, 212)
	f.filterGroup = fg

	local sep1 = fg:CreateTexture(nil, "BORDER")
	sep1:SetPoint("TOPLEFT", 10, 0)
	sep1:SetPoint("TOPRIGHT", -10, 0)
	sep1:SetHeight(1)
	sep1:SetColorTexture(C.railLine[1], C.railLine[2], C.railLine[3], 1)

	local t = S.Text(fg, 11, C.gold)
	t:SetPoint("TOPLEFT", 12, -7)
	t:SetText("Sources")
	f.checks = {}
	for i, k in ipairs(Win.KIND_ROWS) do
		local b = S.Check(fg, k[2], function(on)
			ns.Options.View().filters[k[1]] = on
			Win.Refresh()
		end)
		b:SetSize(134, 17)
		b:SetPoint("TOPLEFT", 12, -22 - (i - 1) * 18)
		b.kind = k[1]
		f.checks[i] = b
	end

	local sep2 = fg:CreateTexture(nil, "BORDER")
	sep2:SetPoint("TOPLEFT", 10, -134)
	sep2:SetPoint("TOPRIGHT", -10, -134)
	sep2:SetHeight(1)
	sep2:SetColorTexture(C.railLine[1], C.railLine[2], C.railLine[3], 1)

	local t2 = S.Text(fg, 11, C.gold)
	t2:SetPoint("TOPLEFT", 12, -141)
	t2:SetText("Show")
	f.radios = {}
	for i, k in ipairs(Win.SHOW_ROWS) do
		local b = S.Radio(fg, k[2], function()
			ns.Options.View().show = k[1]
			Win.Refresh()
		end)
		b:SetSize(136, 17)
		b:SetPoint("TOPLEFT", 8, -156 - (i - 1) * 18)
		b.show = k[1]
		f.radios[i] = b
	end
end
function Win.UpdateLeft(f)
	local v = ns.Options.View()
	for _, b in ipairs(f.checks) do b:Set(v.filters[b.kind]) end
	for _, b in ipairs(f.radios) do b:Set(v.show == b.show) end
end

Win.EQUIP_SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
Win.WEIGHTS_W = 280 -- the compact top-weights card; hidden on the Weights tab so the gear dock spans full width
-- An empty slot's own art (C_PaperDollInfo.GetInventorySlotInfoForInvSlot's slotTexture, a fileID),
-- else the backpack's empty slot.
function Win.EmptySlotArt(slot)
	local P = C_PaperDollInfo
	if P and P.GetInventorySlotInfoForInvSlot then
		local ok, _, tex = pcall(P.GetInventorySlotInfoForInvSlot, slot)
		if ok and tex then return tex end
	end
	return "Interface\\PaperDoll\\UI-Backpack-EmptySlot"
end
-- The equipped-slot tooltip's plan line: -> text, r, g, b | nil (no model yet)
function Win.SlotPlanLine(slot)
	local info = Win.badges and Win.badges[slot]
	if not Win.badges then return nil end
	if not info and slot == 17 and state.model then
		local ctx = ns.Context.View()
		local st = Win.St()
		local _, oh = ns.View.Weapons(state.model, ctx and ctx.worn or {}, st, st.ahead)
		if oh.twoHander then return "Uses the two-hander: nothing to plan for the off hand", 0.6, 0.6, 0.6 end
	end
	if not info then return "No upgrade from the ticked sources", 0.6, 0.6, 0.6 end
	local entry = info.entry
	local r = entry.plan
	local setTag = (r and r.setTag) or info.setTag or entry.setTag
	local what = r and (r.c.inst.name or "?") .. " " .. S.Signed(r.gain)
		.. (r.setGain and format(" (weapon set %s)", S.Signed(r.setGain)) or "")
		.. (setTag and (" [" .. setTag .. "]") or "")
		or ((entry.missing and ns.View.Inst(entry.missing.id, entry.missing.bonus).name or "?") .. " (not available now)")
	if entry.isPick then return "Your pick: " .. what, C.pick[1], C.pick[2], C.pick[3] end
	return "Suggested upgrade: " .. what, C.green[1], C.green[2], C.green[3]
end
-- Weapon swap (Settings "Compare weapons with the best weapon I own"): for a weapon slot whose
-- comparison base comes from the bags -> "Weapons are compared with <set> ...", else nil.
function Win.OwnedLine(slot)
	if slot ~= 16 and slot ~= 17 then return nil end
	local ctx = ns.Context.View()
	local text = ctx and ns.Equip.OwnedText(ctx.worn)
	if not text then return nil end
	return "Weapon upgrades are compared with " .. text .. ", the best weapons you own (Settings: "
		.. Win.OWNED_SWITCH .. ")"
end
Win.OWNED_SWITCH = "Compare weapons with the best weapon I own (bags included)"
-- While the auction house is open with scan results (AH.lua, session only): the scan's best upgrade
-- for the equipped slot's plan slot when it gains more than the plan -> "AH: <item> +N (<price>)" | nil
function Win.AHLine(slot)
	local AH = ns.AH
	local key = Win.SlotKeyOf(slot)
	local ctx = ns.Context.View()
	if not (AH and key and ctx and not ctx.preview and (not AH.ScoredSpec or AH.ScoredSpec() == ctx.spec)) then return nil end
	local r = AH.BestFor(key)
	if not r then return nil end
	local info = Win.badges and Win.badges[slot]
	local plan = info and info.entry and info.entry.plan
	local planGain = plan and (plan.setGain or plan.gain) or 0
	if r.gain <= planGain + 1e-6 then return nil end
	return format("AH: %s %s (%s)", r.c.inst.name or "?", S.Signed(r.gain), S.Money(r.price))
end
function Win.CreateBottom(f)
	local eq = S.Panel(f, S.CONTENT.x, -(S.H - 86), 510, 78)
	f.eq = eq
	f.eqTitle = S.Text(eq, 11, C.gold)
	f.eqTitle:SetPoint("TOPLEFT", 10, -6)
	-- the legend of the dots on the icons (right of title / bottom strip)
	f.legend = {}
	local x = 10
	for _, l in ipairs({ { C.green, "suggested upgrade" }, { C.pick, "your pick" } }) do
		local dot = S.Dot(eq, 7, l[1])
		dot:SetPoint("TOPLEFT", x, -62)
		local t = S.Text(eq, 10, C.label)
		t:SetPoint("TOPLEFT", x + 10, -60)
		t:SetText(l[2])
		f.legend[#f.legend + 1] = t
		x = x + 10 + (l[2] == "your pick" and 58 or 102) + 10
	end
	local eqBest = S.Button(eq, "Equip Best", 96, 18, function(self, button)
		if not ns.BestEquip then return end
		if button == "RightButton" then
			ns.BestEquip.OpenMenu(self)
		else
			ns.BestEquip.Equip("view")
		end
	end, S.ACTION)
	eqBest:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	eqBest:SetPoint("TOPRIGHT", -8, -4)
	eqBest:SetScript("OnEnter", function(self)
		local hv = self.colours[4]
		if self:IsEnabled() then self.bg:SetColorTexture(hv[1], hv[2], hv[3], 1) end
		if ns.BestEquip and ns.BestEquip.Tooltip then
			ns.BestEquip.Tooltip(self, ns.Context and ns.Context.View and ns.Context.View())
		end
	end)
	eqBest:SetScript("OnLeave", function(self)
		local fill = self.colours[1]
		self.bg:SetColorTexture(fill[1], fill[2], fill[3], 1)
		GameTooltip_Hide()
	end)
	f.equipBest = eqBest
	local eqHint = S.Text(eq, 10, C.dim)
	eqHint:SetPoint("RIGHT", eqBest, "LEFT", -8, 0)
	eqHint:SetJustifyH("RIGHT")
	eqHint:SetText("Click any slot for upgrades")
	f.eqHint = eqHint
	local eqSets = S.Text(eq, 10, C.green)
	eqSets:SetPoint("TOPRIGHT", -10, -60)
	eqSets:SetWidth(280)
	eqSets:SetJustifyH("RIGHT")
	f.eqSets = eqSets
	local eqSetsHit = CreateFrame("Frame", nil, eq)
	eqSetsHit:SetPoint("TOPRIGHT", -10, -58)
	eqSetsHit:SetSize(280, 16)
	eqSetsHit:EnableMouse(true)
	eqSetsHit:SetScript("OnEnter", function(self)
		if not (f.activeSets and #f.activeSets > 0) then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("Active plan set bonuses", 1, 1, 1)
		for _, s in ipairs(f.activeSets) do
			GameTooltip:AddDoubleLine(format("%dpc %s", s.count, s.name), format("%+.1f", s.bonus or 0), 0.3, 1, 0.3, 0.3, 1, 0.3)
			for _, th in ipairs(s.thresholds or {}) do
				if th.desc and th.desc ~= "" then
					GameTooltip:AddDoubleLine(format("  (%d) %s", th.n, th.desc), format("%+.1f", th.bonus or 0), 0.75, 0.78, 0.82, 0.75, 0.78, 0.82)
				end
			end
		end
		GameTooltip:Show()
	end)
	eqSetsHit:SetScript("OnLeave", GameTooltip_Hide)
	eqSetsHit:Hide()
	f.eqSetsHit = eqSetsHit
	f.slots = {}
	for i, slot in ipairs(Win.EQUIP_SLOTS) do
		local b = CreateFrame("Button", nil, eq)
		b:SetSize(28, 28)
		b:SetPoint("TOPLEFT", 8 + (i - 1) * 30, -24)
		b.slot = slot
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetAllPoints()
		if b.icon.SetTexCoord then b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
		b.border = S.Border(b, C.cardBorder)
		b.badge = S.Dot(b, 10)
		b.badge:SetPoint("TOPRIGHT", 3, 3)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetInventoryItem("player", self.slot)
			local line, r, g, bl = Win.SlotPlanLine(self.slot)
			if line then GameTooltip:AddLine(line, r, g, bl, true) end
			local owned = Win.OwnedLine(self.slot)
			if owned then GameTooltip:AddLine(owned, 0.6, 0.6, 0.6, true) end
			local ah = Win.AHLine(self.slot)
			if ah then GameTooltip:AddLine(ah, C.gold[1], C.gold[2], C.gold[3], true) end
			GameTooltip:AddLine("Click: this slot's upgrades", 0.6, 0.6, 0.6)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", GameTooltip_Hide)
		b:SetScript("OnClick", function(self)
			local key = Win.SlotKeyOf(self.slot)
			if key then Win.OpenSlot(key) end
		end)
		f.slots[i] = b
	end
	local wc = S.Panel(f, S.W - 10 - Win.WEIGHTS_W, -(S.H - 86), Win.WEIGHTS_W, 78)
	f.wc = wc
	f.wTitle = S.Text(wc, 11, C.gold)
	f.wTitle:SetPoint("TOPLEFT", 10, -6)
	-- the top four weights, two a line: name (short) and value
	f.wCells = {}
	local cw = (Win.WEIGHTS_W - 26) / 2
	for i = 1, 4 do
		local col, line = (i - 1) % 2, math.floor((i - 1) / 2)
		local cx, cy = 10 + col * (cw + 6), -24 - line * 16
		local name = S.Text(wc, 11, C.text)
		name:SetPoint("TOPLEFT", cx, cy)
		name:SetWidth(cw - 36)
		local value = S.Text(wc, 11, C.green)
		value:SetPoint("TOPLEFT", cx + cw - 34, cy)
		value:SetWidth(34)
		value:SetJustifyH("RIGHT")
		f.wCells[i] = { name = name, value = value }
	end
	f.wSub = S.Text(wc, 10, C.label)
	f.wSub:SetPoint("TOPLEFT", 10, -60)
	f.wSub:SetWidth(Win.WEIGHTS_W - 20)
	f.pencil = S.Button(wc, "", 20, 18, function() Win.SetTab("weights") end, S.ACTION)
	f.pencil:SetPoint("TOPRIGHT", -6, -4)
	f.pencil.tip = "Weights and spec"
	local pen = f.pencil:CreateTexture(nil, "OVERLAY")
	pen:SetTexture("Interface\\Buttons\\UI-GuildButton-PublicNote-Up")
	pen:SetSize(13, 13)
	pen:SetPoint("CENTER")
end

function Win.RefreshEquipBest(ctx)
	local f = frame
	if not (f and f.equipBest and f:IsShown()) then return end
	ctx = ctx or (ns.Context and ns.Context.View and ns.Context.View())
	if ctx and not ctx.preview and ns.BestEquip and ns.BestEquip.Plan then
		local plan = ns.BestEquip.Plan(ctx)
		local cnt = plan and #plan.all or 0
		f.equipBest.label:SetText(cnt > 0 and format("Equip Best (%d)", cnt) or "Equip Best")
		S.SetColours(f.equipBest, cnt > 0 and S.CTA or S.ACTION)
		f.equipBest:Show()
	else
		f.equipBest:Hide()
	end
end

function Win.UpdateBottom(f, ctx)
	local n = 0
	local badges = {}
	Win.badges = nil
	local planEntries
	if ctx and state.model then
		-- the Gear Plan's own pass (All gear adds only slots without a plan); Wishlist lists stars
		local show = ns.Options.View().show
		planEntries = Win.PlanEntries(show == "all" and "all" or "upgrades")
		local entries
		badges, entries = ns.View.BadgeSlots(planEntries, ctx.worn)
		Win.badges = entries
	end
	if f.eqSets then
		f.activeSets = planEntries and planEntries.activeSets or nil
		local setLine = f.activeSets and ns.View and ns.View.ActiveSetsText and ns.View.ActiveSetsText(f.activeSets) or nil
		f.eqSetsFull = setLine
		if setLine then
			local sw = math.max(40, (f.eq and f.eq.GetWidth and f.eq:GetWidth() or 510) - 220)
			f.eqSets:SetWidth(sw)
			S.SetFitText(f.eqSets, setLine, sw)
			if f.eqSetsHit then f.eqSetsHit:SetWidth(sw); f.eqSetsHit:Show() end
		else
			f.eqSets:SetText("")
			if f.eqSetsHit then f.eqSetsHit:Hide() end
		end
	end
	for _, b in ipairs(f.slots) do
		local link = GetInventoryItemLink("player", b.slot)
		if link then n = n + 1 end
		b.icon:SetTexture(link and GetInventoryItemTexture("player", b.slot) or Win.EmptySlotArt(b.slot))
		local q = link and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[GetInventoryItemQuality("player", b.slot) or 1]
		S.SetBorder(b.border, q and q.r and { q.r, q.g, q.b } or C.cardBorder)
		local kind = badges[b.slot]
		local c = kind == "pick" and C.pick or C.green
		b.badge:SetVertexColor(c[1], c[2], c[3], 1)
		b.badge:SetShown(kind ~= nil)
	end
	f.eqTitle:SetText(format("Equipped gear (%d)", n))
	Win.RefreshEquipBest(ctx)
	for _, cell in ipairs(f.wCells) do cell.name:SetText(""); cell.value:SetText("") end
	if not ctx then
		f.wTitle:SetText("Stat weights"); f.wSub:SetText("")
		return
	end
	f.wTitle:SetText("Stat weights (" .. ns.Spec.Title(ctx.cls, ctx.spec) .. ")")
	for i, w in ipairs(ns.View.WeightRows(ctx.w, 4)) do
		f.wCells[i].name:SetText(S.STAT_SHORT[w.key] or w.label)
		f.wCells[i].value:SetText(format("%.2f", w.value))
	end
	f.wSub:SetText(format("levels %d-%d, points of %s", ctx.lo, ctx.band.upTo, ns.DATA.statLabels[ctx.ref] or ctx.ref))
end

-- The link the game's tooltip shows for an item row's instance: a worn item's own link, else the item
-- with its random suffix. Forever's suffixes are item bonus lists (ItemBonusListID, armory data), so the
-- suffix goes in the link's bonus-ID list: count (field 13 after "item:") 1, then the id (Live.Bonus).
function Win.ItemLink(inst)
	if type(inst.link) == "string" and inst.link ~= "" then return inst.link end
	if inst.bonus then return "item:" .. inst.id .. string.rep(":", 12) .. "1:" .. inst.bonus end
	return "item:" .. inst.id
end

-- Shift (COMPAREITEMS) held: the client's comparison tooltips, as on its own item tooltips.
local function comparing() return IsModifiedClick and IsModifiedClick("COMPAREITEMS") and true or false end

-- An item tooltip owned by a window row: the game's tooltip for the item, then draw() adds the
-- window's lines. How to draw it again is kept while it shows (tip; let go when the tooltip hides or
-- the window closes, as it holds the row's model data): when the item's data arrives
-- (GET_ITEM_INFO_RECEIVED) and when Shift changes (the client calls owner:UpdateTooltip while shown;
-- having one also keeps the client from rebuilding the tooltip without our lines). owner.psgItemTip
-- tells the item post-call hook (Tooltip.lua) not to add its own score lines.
local tip, hookedTip = nil, nil
function Win.ReleaseItemTip() tip = nil end
-- Seconds a row's item may take to load before its tooltip shows our own lines instead of the game's
-- empty "Retrieving item information" (an item the server never sends stays at that forever).
Win.TIP_WAIT = 2
local GREY = { 0.6, 0.6, 0.6 }
local function itemCached(id)
	if C_Item and C_Item.IsItemDataCachedByID then return C_Item.IsItemDataCachedByID(id) and true or false end
	return true -- the client can't say: its own tooltip
end
local drawing = false -- inside drawTip: another addon's tooltip hook can fire the item events from SetHyperlink
local function shiftHeld() return IsShiftKeyDown and IsShiftKeyDown() and true or false end
local function drawTip(t)
	if drawing then return end
	drawing = true
	local ok, err = pcall(function()
		t.compare = comparing()
		t.shift = shiftHeld()
		t.drawnCached = itemCached(t.id)
		GameTooltip:SetOwner(t.owner, "ANCHOR_RIGHT")
		tip = t -- after SetOwner (it may hide the tooltip)
		if t.fallback then -- the item's name and why the game's part is missing, then the window's lines
			local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[t.quality or 1]
			GameTooltip:AddLine(t.name or ("item " .. t.id), q and q.r or 1, q and q.g or 1, q and q.b or 1)
			GameTooltip:AddLine(ns.Items.IsMissing(t.id)
				and "Forever's server does not have this item: PoleSim Gear no longer lists it"
				or "Item data not loaded from the server yet", GREY[1], GREY[2], GREY[3], true)
		else
			GameTooltip:SetHyperlink(t.link)
		end
		GameTooltip:AddLine(" ")
		t.draw()
		GameTooltip:Show()
		if t.compare and not t.fallback and GameTooltip_ShowCompareItem then GameTooltip_ShowCompareItem(GameTooltip) end
	end)
	drawing = false
	if not ok then error(err, 0) end
end
-- the kept tooltip when the owner still shows it
local function shown(owner)
	if tip and owner ~= nil and tip.owner == owner and GameTooltip.GetOwner and GameTooltip:GetOwner() == owner then return tip end
end
function Win.ItemTip(owner, inst, draw)
	if hookedTip ~= GameTooltip and GameTooltip.HookScript then
		hookedTip = GameTooltip
		GameTooltip:HookScript("OnHide", Win.ReleaseItemTip)
	end
	owner.psgItemTip = true
	owner.UpdateTooltip = Win.UpdateItemTip
	local t = { owner = owner, id = inst.id, link = Win.ItemLink(inst), draw = draw, name = inst.name,
		quality = inst.quality, fallback = ns.Items.IsMissing(inst.id) }
	drawTip(t)
	if t.fallback or itemCached(t.id) then return end
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, t.id) end
	C_Timer.After(Win.TIP_WAIT, function()
		if tip == t and shown(t.owner) == t and not t.fallback and not itemCached(t.id) then
			t.fallback = true
			drawTip(t)
		end
	end)
end
function Win.UpdateItemTip(owner)
	local t = shown(owner)
	if t and (t.compare ~= comparing() or t.shift ~= shiftHeld()) then drawTip(t) end
end
ns.RegisterEvent("MODIFIER_STATE_CHANGED", function(key)
	if key ~= "LSHIFT" and key ~= "RSHIFT" then return end
	if tip and shown(tip.owner) == tip and tip.shift ~= shiftHeld() then drawTip(tip) end
end)
-- The item's data arrived (the game's tooltip again) or the server has no such item (Items marks it
-- first: our lines say so).
local function itemLoaded(id, success)
	local t = shown(GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner())
	if not t then return end
	if t.id ~= id then
		-- a material's name the Materials block waits for (Reagents.Name asked for it once)
		if ns.Reagents and ns.Reagents.IsWaiting(id) then
			if drawing then C_Timer.After(0, function() if shown(t.owner) == t then drawTip(t) end end)
			else drawTip(t) end
		end
		return
	end
	local fallback = success == false or ns.Items.IsMissing(id)
	-- already the game's tooltip of a loaded item: nothing to redraw (Auctionator's hook fires these
	-- events from inside SetHyperlink for every item shown)
	if fallback == t.fallback and not fallback and t.drawnCached then return end
	t.fallback = fallback
	if drawing then -- from inside our own draw: once, after it
		C_Timer.After(0, function() if shown(t.owner) == t then drawTip(t) end end)
		return
	end
	drawTip(t)
end
ns.RegisterEvent("GET_ITEM_INFO_RECEIVED", itemLoaded)
ns.RegisterEvent("ITEM_DATA_LOAD_RESULT", itemLoaded)

-- extra (optional): a line or a list of lines in gold above the hint (Gear Plan: "Better: <item> +N"
-- on a pick; Sources: the place's other sources)
function Win.RowTooltip(owner, r, hint, extra)
	if not (r and r.c) then return end
	local ctx = ns.Context.View()
	if not ctx then return end
	-- a coming level's band; none (no weights there): no "how?" rather than another band's weights
	local band
	if r.at then band = ns.Context.ViewAt(r.at) else band = ctx end
	local inst = r.c.inst
	Win.ItemTip(owner, inst, function() Win.RowLines(r, ctx, band, hint, extra) end)
end

-- The window's lines of an item row's tooltip (below the game's item tooltip).
-- Docks the Obsidian & Gold visual score card directly below GameTooltip (parented to UIParent,
-- never GameTooltip_InsertFrame, so it never triggers WoW 12.0 secret-value taint errors).
-- When `cardDetails` is supplied (e.g. AH panel rows) and the docked card is shown, all extra
-- details and hints render inside the docked card instead of raw GameTooltip:AddLine text.
function Win.RowLines(r, ctx, band, hint, extra, cardDetails)
	local inst = r.c.inst
	local cardShown, check
	if ns.Tooltip and ns.Tooltip.ShowRowCard then
		cardShown, check = ns.Tooltip.ShowRowCard(GameTooltip, r, ctx, band, shiftHeld(), cardDetails)
	end
	if cardShown and cardDetails then return end
	-- (an auction row whose suffix is known is the auction's own: r.suffixKnown)
	if inst.suffix and not r.suffixKnown then GameTooltip:AddLine("scored with its best suffix for this spec: " .. inst.suffix, C.label[1], C.label[2], C.label[3]) end
	if not cardShown then
		local scoreLabel = check and "Questing Score" or "Score"
		GameTooltip:AddDoubleLine(scoreLabel, format("%.2f", r.c.score), C.gold[1], C.gold[2], C.gold[3], C.white[1], C.white[2], C.white[3])
		if check then GameTooltip:AddLine(check, 0.78, 0.86, 1, true) end
		local role = inst.inv == 17 and "mh" or (ns.Equip.ROLE_OF_SLOT[r.slot.slot] or "gear")
		for _, p in ipairs(band and ns.Score.Parts(inst, band.w, ctx.cls, role) or {}) do
			if p[1] == "effect" then
				GameTooltip:AddDoubleLine("  " .. p[3], format("%.2f", p[5]), C.gold[1], C.gold[2], C.gold[3], C.sub[1], C.sub[2], C.sub[3])
			else
				local name = (ns.DATA.statLabels[p[1]] or p[1]) .. (p[1] ~= p[3] and (" as " .. (ns.DATA.statLabels[p[3]] or p[3])) or "")
				GameTooltip:AddDoubleLine(format("  %s %g x %g", name, p[2], p[4]), format("%.2f", p[5]), C.sub[1], C.sub[2], C.sub[3], C.sub[1], C.sub[2], C.sub[3])
			end
		end
		for _, sp in ipairs(r.setParts or {}) do
			local sc = (sp[5] or 0) >= 0 and C.green or C.orange
			GameTooltip:AddDoubleLine("  " .. sp[3], format("%+.2f", sp[5] or 0), sc[1], sc[2], sc[3], sc[1], sc[2], sc[3])
		end
		local weapon = r.slot and (r.slot.key == "mainhand" or r.slot.key == "offhand")
		local vsOwned = not ctx.other and weapon and ns.Equip.OwnedText(band and band.worn or ctx.worn)
		local gainLabel = ctx.other and "Gain over your best owned" or (vsOwned and "Gain over your best weapons" or "Gain over what you wear")
		local gc = (r.gain or 0) > 1e-6 and C.green or ((r.gain or 0) < -1e-6 and C.red or C.label)
		GameTooltip:AddDoubleLine(gainLabel, format("%+.2f", r.gain) .. (r.base and r.base > 0.01
			and format(" (%s)", ns.Style.Pct(r.gain, r.base)) or ""), C.white[1], C.white[2], C.white[3], gc[1], gc[2], gc[3])
		if (r.at or 0) > 0 and band then GameTooltip:AddLine(format("level %d item: scored with the weights of levels %d-%d", r.at, band.lo, band.band.upTo), C.label[1], C.label[2], C.label[3], true) end
		if r.note then GameTooltip:AddLine(r.note, C.label[1], C.label[2], C.label[3], true) end
		if vsOwned then GameTooltip:AddLine("compared with " .. vsOwned .. " (Settings: " .. Win.OWNED_SWITCH .. ")", C.label[1], C.label[2], C.label[3], true) end
	end
	local pick = ns.Plan.Get(ctx.spec, r.slot.key)
	if pick and pick == ns.Browser.KeyOf(r.c.inst) then GameTooltip:AddLine("Your pick for " .. r.slot.label, C.gold[1], C.gold[2], C.gold[3]) end
	if ns.Wishlist.Has(r.c.inst) then GameTooltip:AddLine("|A:auctionhouse-icon-favorite:12:12|a On your wishlist", C.gold[1], C.gold[2], C.gold[3]) end
	if not cardShown then GameTooltip:AddLine(" ") end
	for _, s in ipairs(r.c.sources) do
		local where = s.where
		if not where and s.zoneId and state.codex and type(state.codex.Zone) == "function" then
			local ok, z = pcall(state.codex.Zone, s.zoneId)
			where = ok and type(z) == "table" and z.name or nil
		end
		GameTooltip:AddLine(s.text .. (where and where ~= s.text and (", " .. where) or ""), 1, 1, 1, true)
		if s.cost then GameTooltip:AddLine("  " .. ns.Style.Money(s.cost), 0.8, 0.8, 0.8) end
		if s.needs then GameTooltip:AddLine("  needs: " .. s.needs .. " first", 1, 0.5, 0.3, true) end
		if s.route then GameTooltip:AddLine("  " .. ns.Route.Line(s.route), 0.3, 0.8, 1, true) end
	end
	if type(extra) == "string" then extra = { extra } end
	for _, line in ipairs(extra or {}) do GameTooltip:AddLine(line, 1, 0.82, 0, true) end
	-- a crafted item: its materials with prices (Reagents.lua); an error there never costs the tooltip
	if ns.Reagents then
		local ok, err = pcall(ns.Reagents.AddTooltip, r.c)
		if not ok then ns.ReportOnce("reagents:" .. tostring(inst.id), err) end
	end
	if type(hint) == "table" then
		for _, line in ipairs(hint) do GameTooltip:AddLine(line, 0.6, 0.6, 0.6, true) end
	elseif hint then GameTooltip:AddLine(hint, 0.6, 0.6, 0.6, true) end
end

-- A row's click hints: hint, plus the Shift-click line when Polestar is installed and the row has a quest
function Win.Hints(hint, questSrc)
	if not (questSrc and ns.Lookup and ns.Lookup.PolestarInstalled()) then return hint end
	local out = {}
	if hint then out[1] = hint end
	out[#out + 1] = ns.Lookup.HINT
	return out
end

-- The Gear Plan's suggestion for a slot ("id:bonus") | nil (no model, nothing better)
-- (one slot only: Slot Upgrades rows ask it as they scroll in), and whether it is a near quest
function Win.SuggestedKey(key)
	local m = state.model
	if not m then return nil end
	local st = Win.St()
	local e
	if key == "mainhand" or key == "offhand" then
		-- the weapon set's hand (an off hand under a two-hander set: none)
		local ctx = ns.Context.View()
		local mh, oh = ns.View.Weapons(m, ctx and ctx.worn or {}, st, st.ahead)
		e = key == "mainhand" and mh or oh
		local r = e.isPick and e.suggestion or e.plan
		return r and ns.Browser.KeyOf(r.c.inst) or nil, e.near
	end
	local baseKey = ns.Browser.PAIR_BASE and ns.Browser.PAIR_BASE[key]
	if baseKey and ns.View and ns.View.PairedSlots then
		local ctx = ns.Context.View()
		local e1, e2 = ns.View.PairedSlots(m, ctx and ctx.worn or {}, st, baseKey, st.ahead)
		local picked = (key == baseKey) and e1 or e2
		local ent = picked and picked.entry
		local r = ent and (ent.isPick and ent.suggestion or ent.plan)
		return r and ns.Browser.KeyOf(r.c.inst) or nil, ent and ent.near
	end
	local level = ns.View and ns.View.PreferQuestLevel and ns.View.PreferQuestLevel(m, st)
		or (st.preferQuest and m.level or nil)
	e = ns.Plan.Resolve(ns.Browser.SlotRows(m, key, st.ahead, st.filters), nil, level)
	return e.suggestion and ns.Browser.KeyOf(e.suggestion.c.inst) or nil, e.near
end

-- The "Set as plan" button of an upgrade row d ({ c, slot }) in Slot Upgrades and Sources: its label
-- (the pick's own row says "Your pick", the Gear Plan's suggestion "Suggested") and its click.
-- slotList: Slot Upgrades (marks the suggestion; its first row when there is no plan pass); Sources: no mark.
function Win.PlanLabel(btn, d, slotList)
	local ctx = ns.Context.View()
	local pick = ctx and ns.Plan.Get(ctx.spec, d.slot.key)
	local key = ns.Browser.KeyOf(d.c.inst)
	local suggested, near = false, nil
	if slotList and not pick then
		local sk
		sk, near = Win.SuggestedKey(d.slot.key)
		if sk then
			suggested = sk == key
		elseif d.slot.key ~= "mainhand" and d.slot.key ~= "offhand" then
			suggested = d.index == 1 -- (weapons: no planned hand, nothing suggested)
		end
	end
	if pick and pick == key then
		btn.label:SetText(S.Colour(C.pick) .. "Your pick|r")
		btn.tip = "Click: back to the suggestion"
	elseif not pick and suggested then
		btn.label:SetText("Suggested")
		btn.tip = near and "An upgrade from an upcoming guide quest within 2 levels, at least half as good as the best: the plan unless you pick another"
			or "The best upgrade: the plan unless you pick another"
	else
		btn.label:SetText("Set as plan")
		btn.tip = nil
	end
end
-- Set an upgrade row d ({ c, slot }) as the slot's plan, or back to the suggestion when it already is
-- (Gear Plan's wishlist rows, Slot Upgrades, Sources).
function Win.PlanAction(d)
	local ctx = ns.Context.View()
	if not (d and d.c and ctx) then return end
	if ns.Plan.Get(ctx.spec, d.slot.key) == ns.Browser.KeyOf(d.c.inst) then
		ns.Plan.Clear(ctx.spec, d.slot.key)
	else
		ns.Plan.Set(ctx.spec, d.slot.key, d.c.inst)
	end
end

function Win.Toggle()
	if not ns.Context.ClassKey() then return ns.Print(ns.Context.Unsupported() or "no weights for this class yet") end
	if not frame then create() end
	frame:SetShown(not frame:IsShown())
end

local function rebuild()
	state.stale = true
	if visible() then Win.Build() end
end
ns.On("SCORES_CHANGED", rebuild)
ns.On("VIEW_SPEC", rebuild) -- dual spec: the window switched to the other spec (other weights and base)
-- Polestar moved on (a step, a tab, a guide): each quest source's route is read again in place
-- (Route.Upcoming, cached per quest) and the rows redrawn; the scores did not change, so no rebuild.
local function reroute()
	local m = state.model
	if not (visible() and m and not state.building) then return rebuild() end
	local seen = {}
	local function each(rows)
		for _, r in ipairs(rows or {}) do
			local c = r.c
			if c and not seen[c] then
				seen[c] = true
				for _, s in ipairs(c.sources or {}) do
					if s.questId then s.route = ns.Route.Upcoming(s.questId) end
				end
			end
		end
	end
	for _, def in ipairs(ns.Browser.SLOTS) do
		each(m.now and m.now[def.key])
		each(m.coming and m.coming[def.key])
		each(m.under2h and m.under2h[def.key]) -- weapons paired under a worn two-hander (View.Weapons)
	end
	each(state.all and state.all.rows)
	state.groups = nil -- the Sources tab's quest headers copy the route
	Win.Refresh()
end
ns.On("ROUTE_CHANGED", reroute)
local function redraw() Win.Refresh() end

-- Whether the model holds item key k (any slot, now or coming).
local function modelHas(k)
	local m = state.model
	for _, def in ipairs(ns.Browser.SLOTS) do
		for _, list in ipairs({ m.now[def.key] or {}, (m.coming or {})[def.key] or {}, (m.under2h or {})[def.key] or {} }) do
			for _, r in ipairs(list) do
				if ns.Browser.KeyOf(r.c.inst) == k then return true end
			end
		end
	end
	return false
end
-- A pick or star the model was not built to keep: in it anyway (redraw), else build again keeping it
-- (a Show all row the trim left out would show as "not available").
local function kept(k)
	if k and state.building and not state.model then
		-- the first build started without it: checked when that build ends (Win.KeepPending)
		state.pending = state.pending or {}
		state.pending[k] = true
		return redraw()
	end
	if not (k and state.model and state.keep) or state.keep[k] then return redraw() end
	if modelHas(k) then
		state.keep[k] = true
		return redraw()
	end
	state.stale = true
	if visible() then Win.Build(true) end
end
-- After a build: a pick or star made during it that is still wanted and not in the model marks the
-- model stale and builds again (the new model stays shown meanwhile) -> true when building again.
function Win.KeepPending()
	local pending = state.pending
	state.pending = nil
	if not (pending and state.model) then return false end
	local ctx = ns.Context.View()
	local want = ctx and Win.Keep(ctx.spec) or {}
	for k in pairs(pending) do
		if want[k] and not state.keep[k] then
			if not modelHas(k) then
				state.stale = true
				Win.Build(true)
				return true
			end
			state.keep[k] = true
		end
	end
	return false
end
ns.On("PLAN_CHANGED", function(spec, key)
	local ctx = ns.Context.View()
	if spec and key and ctx and spec == ctx.spec then return kept(ns.Plan.Get(spec, key)) end
	redraw()
end)
ns.On("WISHLIST_CHANGED", function(k)
	local id, bonus = ns.Plan.Parse(k)
	if id and ns.Wishlist.Has({ id = id, bonus = bonus }) then return kept(k) end
	redraw()
end)
ns.On("OPTIONS", redraw)
-- an auction house scan's prices and upgrades show on the Gear Plan (session only; gone on close)
ns.On("AH_CHANGED", function() if visible() then redraw() end end)
ns.On("UPDATE_KNOWN", function() if visible() then redraw() end end)
-- A quest turned in (QUEST_TURNED_IN, QuestLogDocumentation in the Forever 1.60.1 UI source) takes its
-- rewards off the list: one rebuild a moment later for a burst of turn-ins (the completion flag is set
-- by then), only while the window is shown (closed, it builds again when opened).
Win.TURNIN_DELAY = 1
local turninQueued = false
ns.RegisterEvent("QUEST_TURNED_IN", function()
	if turninQueued or not visible() then return end
	turninQueued = true
	C_Timer.After(Win.TURNIN_DELAY, function()
		turninQueued = false
		if visible() then Win.Build() else state.stale = true end
	end)
end)
-- A primary profession learned or dropped (SKILL_LINES_CHANGED, which also fires on every skill-up:
-- only a changed set counts) changes which BoP crafts are sources: rebuild like a turn-in.
ns.RegisterEvent("SKILL_LINES_CHANGED", function()
	if not state.profKey or Win.ProfKey(ns.Sources.Professions()) == state.profKey then return end
	state.stale = true
	if turninQueued or not visible() then return end
	turninQueued = true
	C_Timer.After(Win.TURNIN_DELAY, function()
		turninQueued = false
		if visible() then Win.Build() end
	end)
end)
ns.Slash("", Win.Toggle)
-- Items the server does not have (Items.MarkMissing, e.g. found while hovering rows): their rows go
-- with one rebuild a moment later for a burst; closed, the window builds without them when opened.
local missingQueued = false
ns.On("ITEMS_MISSING", function()
	state.stale = true
	if missingQueued or not visible() then return end
	missingQueued = true
	C_Timer.After(Win.TURNIN_DELAY, function()
		missingQueued = false
		if visible() then Win.Build() end
	end)
end)
function PoleSimGear_OnAddonCompartmentClick(_, buttonName)
	if buttonName == "RightButton" and ns.Minimap and ns.Minimap.OpenModeMenu then
		ns.Minimap.OpenModeMenu(UIParent, true)
		return
	end
	Win.Toggle()
end
