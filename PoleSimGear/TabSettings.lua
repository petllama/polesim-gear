-- Settings: the account-wide switches (minimap button, tooltip line, upgrade arrows, reward mark, the
-- equip prompt), the look ahead a new character starts with, the equip prompt's minimum gain and never
-- list, Polestar's gear-score question, the character's spec (Automatic or a spec with weights: the
-- way out when the talents land on one without, e.g. Feral), recording for PoleSim and update notices
-- (the hidden channel switch; a newer release heard of). Recording: on/off, asking to upload on/off and
-- its interval (2/4/6 h of active play).
local ADDON, ns = ...
local Tab = {}
ns.TabSettings = Tab
local S = ns.Style
local C = S.C

local function minimapShown()
	local db = ns.db or {}
	return not (type(db.minimap) == "table" and db.minimap.hide)
end

Tab.PREFER_QUEST = "Prefer upcoming guide quests (within 2 levels, when at least half as good)"
-- { label, get, set(on), tip (optional hover text), polestar (true: only shown when Polestar is installed) }
Tab.SWITCHES = {
	{ "Minimap button", minimapShown, function(on) if ns.Minimap then ns.Minimap.SetHidden(not on) end end },
	{ "Score line in item tooltips", function() return ns.Options.Get("tooltip") end, function(on) ns.Options.Set("tooltip", on) end },
	{ "Upgrade arrows on bags, merchants, mail and the auction house", function() return ns.Options.Get("arrows") end,
		function(on) ns.Options.Set("arrows", on) end },
	{ "Mark the best quest reward", function() return ns.Options.Get("rewardMark") end, function(on) ns.Options.Set("rewardMark", on) end },
	{ Tab.PREFER_QUEST, function() return ns.Options.Get("preferQuest") end,
		function(on) ns.Options.Set("preferQuest", on) end,
		"A slot's suggestion is an upgrade from a quest coming up on your Polestar guide (quest and item within 2 levels of yours) instead of the best overall, when it gains at least half as much as the best.",
		true },
	-- weapon swap (Context.BaseAt, Options ownedBase, on by default)
	{ ns.Window.OWNED_SWITCH, function() return ns.Options.Get("ownedBase") end, function(on) ns.Options.Set("ownedBase", on) end,
		"For players who swap weapons (a healing staff out of form, a mace in forms): weapon upgrades, arrows and tooltips are compared with the best weapon set you own, worn or in your bags (not the bank), instead of only the one you wear. Gear score and progress still count what you wear." },
	{ "Ask to equip upgrades I pick up", function() return ns.Options.Get("askEquip") end, function(on) ns.Options.Set("askEquip", on) end },
	-- Update.lua: off = leave the channel, send nothing
	{ "Update notices (joins a hidden PoleSimGear channel)", function() return ns.Options.Get("shareVersion") end,
		function(on) ns.Options.Set("shareVersion", on) end },
}
local ROW = 24 -- roomy rows inside the taller 452 px content stage
Tab.SWITCH_W = 520 -- the left column's switches: box + label (the right column starts at 590)

-- the minimum gain choices: { { value, text } }
function Tab.MinGainList()
	local out = {}
	for _, v in ipairs(ns.Prompt.MIN_CHOICES) do out[#out + 1] = { value = v, text = v == 0 and "Any gain" or ("+" .. v .. "% or more") } end
	return out
end

local function layoutLeft(p, hasPolestar)
	local shown = 0
	for _, b in ipairs(p.checks) do
		local vis = (not b.polestar) or hasPolestar
		b:SetShown(vis)
		if vis then
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", 16, -12 - shown * ROW)
			shown = shown + 1
		end
	end
	local y = -12 - shown * ROW - 4
	p.aheadLabel:ClearAllPoints(); p.aheadLabel:SetPoint("TOPLEFT", 16, y)
	p.ahead:ClearAllPoints(); p.ahead:SetPoint("TOPLEFT", 240, y + 5)
	p.weightsBtn:ClearAllPoints(); p.weightsBtn:SetPoint("TOPLEFT", 400, y + 4)
	y = y - 30
	p.minGainLabel:ClearAllPoints(); p.minGainLabel:SetPoint("TOPLEFT", 16, y)
	p.minGain:ClearAllPoints(); p.minGain:SetPoint("TOPLEFT", 240, y + 5)
	p.never:ClearAllPoints(); p.never:SetPoint("TOPLEFT", 400, y)
	p.clearNever:ClearAllPoints(); p.clearNever:SetPoint("TOPLEFT", 520, y + 4)
	y = y - 22
	p.promptNote:ClearAllPoints(); p.promptNote:SetPoint("TOPLEFT", 16, y)
	p.polestarTitle:SetShown(hasPolestar)
	p.answer:SetShown(hasPolestar)
	p.ask:SetShown(hasPolestar)
	if hasPolestar then
		y = y - 22
		p.polestarTitle:ClearAllPoints(); p.polestarTitle:SetPoint("TOPLEFT", 16, y)
		p.answer:ClearAllPoints(); p.answer:SetPoint("TOPLEFT", 16, y - 18)
		p.ask:ClearAllPoints(); p.ask:SetPoint("TOPLEFT", 440, y - 14)
		y = y - 50
	else
		y = y - 28
	end
	p.specLabel:ClearAllPoints(); p.specLabel:SetPoint("TOPLEFT", 16, y)
	p.spec:ClearAllPoints(); p.spec:SetPoint("TOPLEFT", 240, y + 5)
	p.mode:ClearAllPoints(); p.mode:SetPoint("TOPLEFT", 394, y + 5)
	-- dual spec: Spec 1 + Spec 2; without dual spec: Spec + manual Off-spec (works from level 1)
	local dual = ns.Spec.Groups() > 1
	local g = ns.Spec.ActiveGroup()
	p.specLabel:SetText(dual and string.format("Spec %d (active)", g) or "Spec")
	p.spec2Label:SetShown(dual)
	p.spec2:SetShown(dual)
	p.mode2:SetShown(dual)
	p.offLabel:SetShown(not dual)
	p.offSpec:SetShown(not dual)
	p.offMode:SetShown(not dual)
	y = y - 26
	if dual then
		p.spec2Label:SetText(string.format("Spec %d", 3 - g))
		p.spec2Label:ClearAllPoints(); p.spec2Label:SetPoint("TOPLEFT", 16, y)
		p.spec2:ClearAllPoints(); p.spec2:SetPoint("TOPLEFT", 240, y + 5)
		p.mode2:ClearAllPoints(); p.mode2:SetPoint("TOPLEFT", 394, y + 5)
	else
		p.offLabel:ClearAllPoints(); p.offLabel:SetPoint("TOPLEFT", 16, y)
		p.offSpec:ClearAllPoints(); p.offSpec:SetPoint("TOPLEFT", 240, y + 5)
		p.offMode:ClearAllPoints(); p.offMode:SetPoint("TOPLEFT", 394, y + 5)
	end
	p.healer:ClearAllPoints(); p.healer:SetPoint("TOPLEFT", 16, y - 22)
end

function Tab.Create(parent)
	local p = CreateFrame("Frame", nil, parent)
	p.checks = {}
	for i, sw in ipairs(Tab.SWITCHES) do
		local b = S.Check(p, sw[1], function(on)
			sw[3](on)
			ns.Window.Refresh()
		end)
		b:SetSize(Tab.SWITCH_W, 20)
		b.get = sw[2]
		b.tip = sw[4]
		b.polestar = sw[5] == true
		p.checks[i] = b
	end
	local l = S.Text(p, 12, C.text)
	l:SetText("Look ahead for a new character")
	p.aheadLabel = l
	p.ahead = S.Dropdown(p, 146, 24, ns.Window.AheadList, function(a) return ns.Options.Get("ahead") == a end,
		function(a) ns.Options.Set("ahead", a) ns.Window.Refresh() end)
	p.weightsBtn = S.Button(p, "Leveling weights", 168, 22, ns.RecordUI.ShowWeightNotice, S.ACTION)
	p.weightsBtn.tip = "When to choose Questing, Dungeon DPS, Dungeon Tank or Dungeon Healing."
	-- the upgrade prompt: minimum gain, the never list, and Polestar's own prompt
	local g = S.Text(p, 12, C.text)
	g:SetText("Minimum gain to ask to equip")
	p.minGainLabel = g
	p.minGain = S.Dropdown(p, 146, 24, Tab.MinGainList, function(v) return ns.Options.Get("askMinPct") == v end,
		function(v) ns.Options.Set("askMinPct", v) ns.Window.Refresh() end)
	p.never = S.Text(p, 11, C.label)
	p.clearNever = S.Button(p, "Clear", 50, 20, function()
		ns.Prompt.ClearNever()
		ns.Window.Refresh()
	end, S.ACTION)
	p.clearNever.tip = "Ask again about the items you right-clicked Never for"
	p.promptNote = S.Text(p, 11, C.label)
	local t = S.Text(p, 13, C.white)
	t:SetText("Polestar's gear scores")
	p.polestarTitle = t
	p.answer = S.Text(p, 12, C.label)
	p.answer:SetWidth(420)
	p.ask = S.Button(p, "Ask again", 90, 20, function()
		if ns.Coexist then ns.Coexist.AskAgain() end
		ns.Window.Refresh()
	end, S.ACTION)
	-- the spec + weight type (as the Weights tab, /psg spec and /psg mode)
	local sl = S.Text(p, 12, C.text)
	sl:SetText("Spec")
	p.specLabel = sl
	p.spec = S.Dropdown(p, 146, 24, Tab.SpecList, function(v) return (ns.Spec.Chosen(ns.Spec.ActiveGroup()) or "auto") == v end, Tab.SetSpec)
	p.mode = S.Dropdown(p, 174, 24, function() return Tab.ModeList(ns.Spec.ActiveGroup()) end,
		function(v) return Tab.CurrentMode(ns.Spec.ActiveGroup()) == v end, Tab.SetMode)
	p.spec2Label = S.Text(p, 12, C.text)
	p.spec2 = S.Dropdown(p, 146, 24, Tab.SpecList, function(v) return (ns.Spec.Chosen(3 - ns.Spec.ActiveGroup()) or "auto") == v end, Tab.SetSpec2)
	p.mode2 = S.Dropdown(p, 174, 24, function() return Tab.ModeList(3 - ns.Spec.ActiveGroup()) end,
		function(v) return Tab.CurrentMode(3 - ns.Spec.ActiveGroup()) == v end, Tab.SetMode2)
	-- manual off-spec (shown when dual spec is not purchased): drives blue tooltips, arrows, quest rewards & window toggle
	p.offLabel = S.Text(p, 12, C.text)
	p.offLabel:SetText("Off-spec")
	p.offSpec = S.Dropdown(p, 146, 24, Tab.OffSpecList, function(v) return (ns.Spec.Chosen("off") or "none") == v end, Tab.SetOffSpec)
	p.offSpec.tip = "Optional second spec/role to track even without Dual Spec: adds a blue tooltip line, blue upgrade arrows, a second quest reward icon, and lets you flip the window spec card to it."
	p.offMode = S.Dropdown(p, 174, 24, function() return Tab.ModeList("off") end,
		function(v) return Tab.CurrentMode("off") == v end, Tab.SetOffMode)
	p.healer = S.Text(p, 11, C.label)
	p.healer:SetWidth(552)
	p.healer:SetWordWrap(true)
	p.healer:SetText(Tab.HEALER_NOTE)
	layoutLeft(p, ns.Coexist and ns.Coexist.PolestarInstalled() or false)
	-- recording for PoleSim (Record.lua): the account-wide answer and asking to upload (right column)
	local X, CW = 590, 230
	local rt = S.Text(p, 13, C.white)
	rt:SetPoint("TOPLEFT", X, -12)
	rt:SetText("Recording for PoleSim")
	p.recChecks = {}
	for i, sw in ipairs(Tab.RECORD_SWITCHES) do
		local b = S.Check(p, sw[1], function(on)
			sw[3](on)
			ns.Window.Refresh()
		end)
		b:SetSize(CW, 20)
		b:SetPoint("TOPLEFT", X, -34 - (i - 1) * ROW)
		b.get = sw[2]
		p.recChecks[i] = b
	end
	-- "Ask me to upload every [2 h]" of active play: our own dropdown right of the switch's label
	local DW = 52
	p.recChecks[2]:SetSize(CW - DW - 4, 20) -- the switch's click area ends before the dropdown
	p.recEvery = S.Dropdown(p, DW, 22, Tab.RecEveryList, function(h) return ns.Options.Get("recEvery") == h end,
		function(h) ns.Options.Set("recEvery", h) ns.Window.Refresh() end)
	p.recEvery:SetPoint("TOPLEFT", X + CW - DW, -34 - ROW + 1)
	p.recEvery.tip = "Hours of active play between upload reminders, counted from your last upload"
	local ry = -34 - #Tab.RECORD_SWITCHES * ROW - 2
	p.recStatus = S.Text(p, 11, C.label)
	p.recStatus:SetPoint("TOPLEFT", X, ry)
	p.recStatus:SetWidth(CW)
	for i, text in ipairs(Tab.RECORD_NOTES) do
		local t = S.Text(p, 11, C.label)
		t:SetPoint("TOPLEFT", X, ry - 16 * i)
		t:SetWidth(CW)
		t:SetText(text)
	end
	p.recExport = S.Button(p, "Export now", 90, 20, function() ns.RecordUI.OpenExport() end, S.ACTION)
	p.recExport:SetPoint("TOPLEFT", X, ry - 16 * (#Tab.RECORD_NOTES + 1) - 4)
	p.recExport.tip = "The copy-paste export for polesim.petllama.com/upload (also /psg export)"
	-- update notices (Update.lua): sharing our version, and what is known (right column, under recording)
	local uy = ry - 16 * (#Tab.RECORD_NOTES + 1) - 36
	local ut = S.Text(p, 13, C.white)
	ut:SetPoint("TOPLEFT", X, uy)
	ut:SetText("Update notices")
	p.updateStatus = S.Text(p, 11, C.label)
	p.updateStatus:SetPoint("TOPLEFT", X, uy - 22)
	p.updateStatus:SetWidth(CW)
	for i, text in ipairs(Tab.SHARE_NOTES) do
		local t = S.Text(p, 11, C.label)
		t:SetPoint("TOPLEFT", X, uy - 22 - 16 * i)
		t:SetWidth(CW)
		t:SetText(text)
	end
	local wy = uy - 22 - 16 * (#Tab.SHARE_NOTES + 1) - 10
	p.welcomeBtn = S.Button(p, "Setup wizard", 110, 22, function()
		if ns.Onboard then ns.Onboard.Show() end
	end, S.ACTION)
	p.welcomeBtn:SetPoint("TOPLEFT", X, wy)
	p.welcomeBtn.tip = "Re-open the welcome setup screen to choose default weight style and quick options (/psg welcome)"
	local support = S.Button(p, "Support / Discord", 114, 22, ns.OpenDiscord, S.ACTION)
	support:SetPoint("TOPLEFT", X + 116, wy)
	support.tip = "Copy the Polestar Discord invite for PoleSim Gear support"
	return p
end

Tab.RECORD_NOTES = { "Local: gear, talents, fights, casts;", "dungeon roles, power, pets, buffs,", "skills and ammo. No names or chat." }
-- { label, get, set(on) }
Tab.RECORD_SWITCHES = {
	{ "Record leveling data for PoleSim", function() return ns.Options.Get("record") end, function(on)
		ns.Options.Set("record", on)
		ns.Options.Set("recAsked", true)
	end },
	{ "Ask me to upload every", function() return ns.Options.Get("recPrompt") end,
		function(on) ns.Options.Set("recPrompt", on) end },
}
-- the upload interval choices (Record.ASK_HOURS): { { value, text } }
function Tab.RecEveryList()
	local out = {}
	for _, h in ipairs(ns.Record.ASK_HOURS) do out[#out + 1] = { value = h, text = h .. " h" } end
	return out
end

-- Update notices (Options shareVersion, on by default; the switch is in Tab.SWITCHES): what is known.
Tab.SHARE_NOTES = { "Only the version number is sent,", "on a hidden channel. /psg version" }
function Tab.UpdateText()
	local line = ns.Update and ns.Update.Line()
	if line then return line end
	return "No newer version heard of"
end

-- The spec choices: Automatic (talents), then the class's specs with weights (Spec.Keys).
function Tab.SpecList()
	local out = { { value = "auto", text = "Automatic (talents)" } }
	local cls = ns.Context.ClassKey()
	for _, k in ipairs(cls and ns.Spec.Keys(cls) or {}) do out[#out + 1] = { value = k, text = ns.Spec.Title(cls, k) } end
	return out
end
-- group: the spec group whose choice it is (default: the active one; dual spec)
function Tab.SetSpec(v, group)
	if not ns.char then return end
	ns.Spec.SetChosen(group or ns.Spec.ActiveGroup(), v)
	if ns.TabWeights and ns.TabWeights.view then ns.TabWeights.view.band = nil end
	ns.Fire("STATE", "SPEC") -- as /psg spec: read the spec again, rescore, rebuild
	ns.Window.Refresh()
end
-- The other group's dropdown (dual spec).
function Tab.SetSpec2(v) Tab.SetSpec(v, 3 - ns.Spec.ActiveGroup()) end

-- Manual Off-spec dropdown (available without Dual Spec): None, then the class's supported specs.
function Tab.OffSpecList()
	local out = { { value = "none", text = "None" } }
	local cls = ns.Context.ClassKey()
	for _, k in ipairs(cls and ns.Spec.Keys(cls) or {}) do out[#out + 1] = { value = k, text = ns.Spec.Title(cls, k) } end
	return out
end
function Tab.SetOffSpec(v)
	if not ns.char then return end
	ns.Spec.SetChosen("off", v)
	if ns.TabWeights and ns.TabWeights.view then ns.TabWeights.view.band = nil end
	ns.Fire("STATE", "SPEC")
	ns.Window.Refresh()
end
function Tab.SetOffMode(v) Tab.SetMode(v, "off") end

local function playerLevel()
	if ns.Context then
		if ns.Context.Level then return ns.Context.Level() end
		if ns.Context.Get then local c = ns.Context.Get(); if c and c.level then return c.level end end
	end
	return type(UnitLevel) == "function" and UnitLevel("player") or nil
end

-- Weight type choices for a spec group (1, 2, or "off"): Open World Questing, Dungeon Healing, Dungeon DPS.
local function specForGroup(cls, group)
	if group == "off" then return ns.Spec.Chosen("off") end
	return ns.Spec.Current(cls, group)
end
function Tab.CurrentMode(group)
	local cls = ns.Context.ClassKey()
	if not cls then return "questing" end
	local g = group or ns.Spec.ActiveGroup()
	local sk = specForGroup(cls, g)
	return sk and ns.Spec.EffectiveMode(cls, sk, g) or "questing"
end
function Tab.ModeList(group)
	local cls = ns.Context.ClassKey()
	local g = group or ns.Spec.ActiveGroup()
	local sk = cls and specForGroup(cls, g)
	local lvl = playerLevel()
	local modes = (cls and sk and ns.Bands and ns.Bands.Modes(cls, sk, lvl)) or { "questing" }
	local out = {}
	for _, m in ipairs(modes) do out[#out + 1] = { value = m, text = ns.Bands.ModeLabel(m) } end
	return out
end
function Tab.ModeTip(group)
	local cls = ns.Context.ClassKey()
	local g = group or ns.Spec.ActiveGroup()
	local sk = cls and specForGroup(cls, g)
	if group == "off" and not sk then
		return "Pick an Off-spec first, then choose its weight type (e.g., Dungeon Healing)."
	end
	local m = Tab.CurrentMode(g)
	local lvl = ns.Context.Level and ns.Context.Level() or nil
	local prof = cls and sk and ns.Bands and ns.Bands.Profile(cls, sk, m, lvl)
	if prof and prof.summary then
		local txt = prof.summary .. (prof.warning and (" " .. prof.warning) or "")
		local tr = cls and sk and ns.Bands and ns.Bands.TransitionNote and ns.Bands.TransitionNote(cls, sk, m, lvl)
		if tr then txt = txt .. " " .. tr end
		return txt
	end
	return "Pick which weights to use: Open World Questing, Dungeon Healing, or Dungeon DPS."
end
function Tab.SetMode(v, group)
	if not ns.char then return end
	ns.Spec.SetMode(group or ns.Spec.ActiveGroup(), v)
	if ns.TabWeights and ns.TabWeights.view then ns.TabWeights.view.band = nil end
	ns.Fire("STATE", "MODE")
	ns.Window.Refresh()
end
function Tab.SetMode2(v) Tab.SetMode(v, 3 - ns.Spec.ActiveGroup()) end

Tab.HEALER_NOTE = "Pick a Weight type (Open World Questing, Dungeon Healing, or Dungeon DPS) per spec; hover or open Weights for details."

-- The never list's count, and whose prompt asks (ours, or Polestar's while its Gear is on).
function Tab.NeverText(n)
	if n == 0 then return "No item never asked" end
	return n .. (n == 1 and " item never asked" or " items never asked")
end
function Tab.PromptNote()
	local Co = ns.Coexist
	if Co and Co.PolestarGearOn() then return "Polestar's Gear is on: its own \"Wear it\" asks, ours stays quiet." end
	return "Right-click the equip prompt: Never for this item. /psg ask: every upgrade in your bags."
end

function Tab.AnswerText()
	local Co = ns.Coexist
	if not (Co and Co.PolestarGearOn()) then return "Polestar's gear scores are off: only PoleSim's show." end
	local a = ns.db and ns.db.askedPolestarGear
	if a == "yes" then return "You answered: Yes" end
	if a == "no" then return "You answered: No (both show; ours says PoleSim)" end
	return "Not asked yet"
end

function Tab.Refresh(p)
	local hasPolestar = ns.Coexist and ns.Coexist.PolestarInstalled() or false
	layoutLeft(p, hasPolestar)
	for _, b in ipairs(p.checks) do b:Set(b.get()) end
	p.ahead:Update()
	p.weightsBtn:SetShown(not ns.Bands.IsEndgame(playerLevel()))
	p.answer:SetText(hasPolestar and Tab.AnswerText() or "")
	local n = ns.Prompt.NeverCount()
	p.never:SetText(Tab.NeverText(n))
	p.clearNever:SetShown(n > 0)
	p.promptNote:SetText(Tab.PromptNote())
	p.minGain:Update()
	p.spec:Update()
	p.spec2:Update()
	p.offSpec:Update()
	p.mode:Update()
	p.mode2:Update()
	p.offMode:Update()
	local g = ns.Spec.ActiveGroup()
	p.mode.tip = Tab.ModeTip(g)
	p.mode2.tip = Tab.ModeTip(3 - g)
	p.offMode.tip = Tab.ModeTip("off")
	local m1 = Tab.ModeList(g)
	S.SetEnabled(p.mode, #m1 > 1)
	local m2 = Tab.ModeList(3 - g)
	S.SetEnabled(p.mode2, #m2 > 1)
	local moff = Tab.ModeList("off")
	S.SetEnabled(p.offMode, ns.Spec.Chosen("off") ~= nil and #moff > 1)
	p.healer:SetText(Tab.ModeTip(g) or Tab.HEALER_NOTE)
	for _, b in ipairs(p.recChecks) do b:Set(b.get()) end
	p.recEvery:Update()
	p.recStatus:SetText(ns.Record.Status())
	p.updateStatus:SetText(Tab.UpdateText())
end

ns.Window.RegisterTab("settings", { create = Tab.Create, refresh = Tab.Refresh })

-- First-time Onboarding modal (Obsidian & Gold) --------------------------------------------------------
-- Shows once per account at a calm moment after login (and anytime via /psg welcome or Settings > Setup
-- wizard). Explains Weight Styles, lets players pick their account default (+ current character style),
-- optionally track an off-spec, and consolidates Polestar coexistence + leveling recorder opt-in into
-- one clean screen instead of stacked first-login popups.
local Onboard = {}
ns.Onboard = Onboard

Onboard.DELAY = 3 -- seconds after login before showing when calm
Onboard.CARDS = {
	{
		key = "questing",
		title = "Open World Questing",
		tag = "Recommended",
		icon = "Interface\\Icons\\INV_Sword_04",
		desc = "Solo leveling speed, survivability, wand & weapon speed, and low downtime. Stamina & Spirit count.",
	},
	{
		key = "dungeon_dps",
		title = "Dungeon DPS",
		tag = nil,
		icon = "Interface\\Icons\\Spell_Fire_FlameBolt",
		desc = "Group boss & pack damage. Focuses on Spell Power, AP, Crit, Hit, and weapon DPS with light Stamina.",
	},
	{
		key = "dungeon_heal",
		title = "Dungeon Healing",
		tag = nil,
		icon = "Interface\\Icons\\Spell_Holy_FlashHeal",
		desc = "Group healing throughput & mana regen (+Healing, Intellect, Spirit, mp5). Ignores Wand DPS.",
	},
}

local obFrame, obState
local loginAt = nil

function Onboard.Frame() return obFrame end
function Onboard.Shown() return obFrame ~= nil and obFrame:IsShown() end

local function modeChoicesFor(specKey)
	local cls = ns.Context and ns.Context.ClassKey and ns.Context.ClassKey()
	local lvl = playerLevel()
	local modes = (cls and specKey and specKey ~= "none" and ns.Bands and ns.Bands.Modes(cls, specKey, lvl)) or { "questing" }
	local out = {}
	for _, m in ipairs(modes) do out[#out + 1] = { value = m, text = ns.Bands.ModeLabel(m) } end
	return out
end

local function isEndgameOnboard()
	local lvl = playerLevel()
	return ns.Bands and ns.Bands.IsEndgame and ns.Bands.IsEndgame(lvl) == true
end

local function styleCard(card, selected, disabled)
	card.disabled = disabled == true
	if card.disabled then
		card.selected = false
		card.bg:SetColorTexture(C.card[1], C.card[2], C.card[3], 0.5)
		S.SetBorder(card.border, C.cardBorder)
		card.title:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
		card.accent:Hide()
		if card.SetAlpha then card:SetAlpha(0.45) end
		return
	end
	if card.SetAlpha then card:SetAlpha(1) end
	local fill = selected and C.tabOn or C.card
	local bdr = selected and C.gold or C.cardBorder
	local tc = selected and C.title or C.white
	card.selected = selected
	card.bg:SetColorTexture(fill[1], fill[2], fill[3], 1)
	S.SetBorder(card.border, bdr)
	card.title:SetTextColor(tc[1], tc[2], tc[3])
	card.accent:SetShown(selected)
end

local function refreshModal()
	local f, st = obFrame, obState
	if not (f and st) then return end
	local endgame = isEndgameOnboard()
	for _, card in ipairs(f.cards) do
		local dis = endgame and card.key == "questing"
		styleCard(card, card.key == st.mode, dis)
	end
	if f.modeNote then
		f.modeNote:SetText(endgame
			and "Level 60 characters use endgame weights only (Open World Questing is disabled at 60)."
			or "Applies to this character now and new alts (non-healers fall back to Questing).")
	end

	local dual = ns.Spec and ns.Spec.Groups and ns.Spec.Groups() > 1
	local showOff = not dual
	local showPolestar = ns.Coexist and ns.Coexist.PolestarGearOn and ns.Coexist.PolestarGearOn() or false

	f.offWrap:SetShown(showOff)
	local y = -10
	if showOff then
		f.offSpec:Update()
		local mList = modeChoicesFor(st.offSpec)
		local valid = false
		for _, o in ipairs(mList) do if o.value == st.offMode then valid = true end end
		if not valid then st.offMode = (mList[1] and mList[1].value) or "questing" end
		f.offMode:Update()
		S.SetEnabled(f.offMode, st.offSpec ~= "none" and #mList > 1)
		y = y - 54
	end

	S.Place(f.askEquip, "TOPLEFT", 12, y)
	S.Place(f.aheadLabel, "TOPLEFT", 316, y - 4)
	S.Place(f.ahead, "TOPLEFT", 390, y + 1)
	f.askEquip:Set(st.askEquip)
	f.ahead:Update()
	y = y - 30

	S.Place(f.record, "TOPLEFT", 12, y)
	S.Place(f.recordSub, "TOPLEFT", 32, y - 19)
	f.record:Set(st.record)
	y = y - 40

	f.polestar:SetShown(showPolestar)
	if showPolestar then
		S.Place(f.polestar, "TOPLEFT", 12, y)
		f.polestar:Set(st.turnOffPolestar)
		y = y - 26
	end

	local setupH = math.max(96, -y + 6)
	f.setupCard:SetSize(570, setupH)
	local tipsY = -218 - setupH - 10
	S.Place(f.tipsCard, "TOPLEFT", 16, tipsY)
	f:SetHeight(-tipsY + 64 + 52)
end

local function applyChoices(openWindow)
	local st = obState
	if not st then return end
	ns.Options.Set("defaultMode", st.mode)
	local g = ns.Spec and ns.Spec.ActiveGroup and ns.Spec.ActiveGroup() or 1
	if ns.char and ns.Spec and ns.Spec.SetMode then
		ns.Spec.SetMode(g, st.mode)
	end
	if ns.char and not (ns.Spec and ns.Spec.Groups and ns.Spec.Groups() > 1) then
		ns.Spec.SetChosen("off", st.offSpec)
		if st.offSpec and st.offSpec ~= "none" then
			ns.Spec.SetMode("off", st.offMode)
		end
	end
	ns.Options.Set("askEquip", st.askEquip)
	ns.Options.Set("ahead", st.ahead)
	ns.Options.View().ahead = st.ahead
	ns.Options.Set("record", st.record)
	ns.Options.Set("recAsked", true)
	if ns.Coexist and ns.Coexist.PolestarGearOn and ns.Coexist.PolestarGearOn() and ns.db then
		if st.turnOffPolestar then
			ns.db.askedPolestarGear = "yes"
			ns.Coexist.TurnOff()
		else
			ns.db.askedPolestarGear = "no"
		end
	end
	ns.Options.Set("onboarded", true)
	if ns.TabWeights and ns.TabWeights.view then ns.TabWeights.view.band = nil end
	ns.Fire("STATE", "ONBOARD")
	if obFrame then obFrame:Hide() end
	if ns.Window and ns.Window.Refresh then ns.Window.Refresh() end
	if openWindow and ns.Window and ns.Window.Toggle then
		if not (ns.Window.frame and ns.Window.frame:IsShown()) then ns.Window.Toggle() end
	end
end

local function buildModal()
	local W = 602
	local f = CreateFrame("Frame", "PoleSimGearWelcomeFrame", UIParent)
	f:SetSize(W, 470)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
	f:SetFrameStrata("HIGH")
	f:SetFrameLevel(40)
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	if f.RegisterForDrag then f:RegisterForDrag("LeftButton") end
	f:SetScript("OnDragStart", function(self) self:StartMoving() end)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	if tinsert and UISpecialFrames then tinsert(UISpecialFrames, "PoleSimGearWelcomeFrame") end
	f.bg = S.Fill(f, C.body, 0.98)
	f.border = S.Border(f, C.border)

	-- Header bar
	local hdr = S.Panel(f, 0, 0, W, 48, C.titleBg, C.titleLine)
	local icon = hdr:CreateTexture(nil, "ARTWORK")
	icon:SetSize(28, 28)
	icon:SetPoint("TOPLEFT", 12, -10)
	icon:SetTexture(S.LOGO)
	S.Frame(hdr, icon, C.gold)
	f.title = S.Text(hdr, 16, C.title)
	f.title:SetPoint("TOPLEFT", 48, -7)
	f.title:SetWidth(494)
	f.title:SetText("Welcome to PoleSim Gear")
	f.subtitle = S.Text(hdr, 11, C.sub)
	f.subtitle:SetPoint("TOPLEFT", 48, -28)
	f.subtitle:SetWidth(494)
	f.subtitle:SetText("Pick your default weight style — you can switch anytime in 1 click.")
	f.close = S.Button(hdr, "X", 24, 24, function()
		ns.Options.Set("onboarded", true)
		f:Hide()
	end, S.CLOSE)
	f.close:SetPoint("TOPRIGHT", -10, -12)

	-- Section 1: 3 Weight Style Cards
	local s1 = S.Text(f, 11, C.gold)
	s1:SetPoint("TOPLEFT", 16, -58)
	s1:SetText("Default weight style")

	f.cards = {}
	local cardW, cardH, gap = 184, 114, 9
	for i, def in ipairs(Onboard.CARDS) do
		local c = CreateFrame("Button", nil, f)
		c:SetSize(cardW, cardH)
		c:SetPoint("TOPLEFT", 16 + (i - 1) * (cardW + gap), -76)
		c.key = def.key
		c.bg = S.Fill(c, C.card)
		c.border = S.Border(c, C.cardBorder)
		c.accent = c:CreateTexture(nil, "OVERLAY")
		c.accent:SetPoint("TOPLEFT", 1, -1)
		c.accent:SetPoint("TOPRIGHT", -1, -1)
		c.accent:SetHeight(3)
		c.accent:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 1)
		c.accent:Hide()

		c.icon = c:CreateTexture(nil, "ARTWORK")
		c.icon:SetSize(20, 20)
		c.icon:SetPoint("TOPLEFT", 10, -10)
		c.icon:SetTexture(def.icon)
		if c.icon.SetTexCoord then c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
		S.Frame(c, c.icon, C.gold)

		c.title = S.Text(c, 12, C.white)
		c.title:SetPoint("TOPLEFT", 36, -10)
		c.title:SetWidth(cardW - 42)
		c.title:SetText(def.title)

		if def.tag then
			c.tag = S.Text(c, 10, C.green)
			c.tag:SetPoint("TOPLEFT", 36, -24)
			c.tag:SetText(def.tag)
		end

		c.desc = S.Text(c, 10, C.sub)
		c.desc:SetPoint("TOPLEFT", 10, -40)
		c.desc:SetWidth(cardW - 20)
		c.desc:SetHeight(66)
		c.desc:SetWordWrap(true)
		c.desc:SetJustifyV("TOP")
		c.desc:SetText(def.desc)

		c:SetScript("OnEnter", function(self)
			if not self.selected and not self.disabled then
				self.bg:SetColorTexture(C.tabHover[1], C.tabHover[2], C.tabHover[3], 1)
				S.SetBorder(self.border, C.gold)
			end
		end)
		c:SetScript("OnLeave", function(self)
			styleCard(self, self.selected, self.disabled)
		end)
		c:SetScript("OnClick", function(self)
			if self.disabled then return end
			if obState then obState.mode = self.key end
			refreshModal()
		end)
		f.cards[i] = c
	end

	f.modeNote = S.Text(f, 10, C.label)
	f.modeNote:SetPoint("TOPLEFT", 16, -196)
	f.modeNote:SetWidth(570)
	f.modeNote:SetText("Applies to this character now and new alts (non-healers fall back to Questing).")

	-- Section 2: Quick Setup Card
	f.setupCard = S.Panel(f, 16, -218, 570, 132, C.card, C.cardBorder)

	-- Off-spec row (hidden when Dual Spec is active)
	local ow = CreateFrame("Frame", nil, f.setupCard)
	ow:SetPoint("TOPLEFT", 0, 0)
	ow:SetSize(570, 54)
	f.offWrap = ow
	local ol = S.Text(ow, 11, C.text)
	ol:SetPoint("TOPLEFT", 12, -14)
	ol:SetWidth(164)
	ol:SetText("Track an off-spec in bags:")
	f.offSpec = S.Dropdown(ow, 150, 22, Tab.OffSpecList, function(v) return obState and obState.offSpec == v end, function(v)
		if not obState then return end
		obState.offSpec = v
		if v == "none" then obState.offMode = "questing" end
		refreshModal()
	end)
	f.offSpec:SetPoint("TOPLEFT", 180, -10)
	f.offMode = S.Dropdown(ow, 174, 22, function() return modeChoicesFor(obState and obState.offSpec) end,
		function(v) return obState and obState.offMode == v end, function(v)
			if obState then obState.offMode = v end
			refreshModal()
		end)
	f.offMode:SetPoint("TOPLEFT", 338, -10)
	local osub = S.Text(ow, 10, C.label)
	osub:SetPoint("TOPLEFT", 12, -36)
	osub:SetWidth(546)
	osub:SetText("Adds blue upgrade arrows and a compact blue off-spec bar in tooltips (works from level 1).")

	-- Equip prompt + Look ahead
	f.askEquip = S.Check(f.setupCard, "Ask to equip upgrades I pick up", function(on)
		if obState then obState.askEquip = on end
		refreshModal()
	end)
	f.askEquip:SetSize(250, 20)
	f.aheadLabel = S.Text(f.setupCard, 11, C.text)
	f.aheadLabel:SetText("Look ahead:")
	f.ahead = S.Dropdown(f.setupCard, 120, 22, ns.Window.AheadList, function(v) return obState and obState.ahead == v end, function(v)
		if obState then obState.ahead = v end
		refreshModal()
	end)

	-- Leveling recorder opt-in
	f.record = S.Check(f.setupCard, "Help improve PoleSim's weights (anonymous leveling recorder)", function(on)
		if obState then obState.record = on end
		refreshModal()
	end)
	f.record:SetSize(542, 20)
	f.recordSub = S.Text(f.setupCard, 10, C.label)
	f.recordSub:SetWidth(526)
	f.recordSub:SetText("Local: gear, talents, fights, casts, dungeon roles, power, pets, buffs, skills & ammo. No names.")

	-- Polestar coexistence (shown only if Polestar Gear is currently on)
	f.polestar = S.Check(f.setupCard, "Turn off Polestar's built-in gear scores so only PoleSim's card shows", function(on)
		if obState then obState.turnOffPolestar = on end
		refreshModal()
	end)
	f.polestar:SetSize(542, 20)

	-- Section 3: Quick Tips strip
	f.tipsCard = S.Panel(f, 16, -360, 570, 62, C.inner, C.cardBorder)
	local tips = {
		"• Open anytime with /psg or the minimap button.",
		"• Switch weight styles in 1 click from the top-bar Spec pill (or /psg mode).",
		"• Hold Shift over any item tooltip to expand the stat x weight breakdown.",
	}
	for i, text in ipairs(tips) do
		local t = S.Text(f.tipsCard, 10, C.sub)
		t:SetPoint("TOPLEFT", 12, -8 - (i - 1) * 16)
		t:SetWidth(546)
		t:SetText(text)
	end

	-- Footer
	f.reopenNote = S.Text(f, 10, C.label)
	f.reopenNote:SetPoint("BOTTOMLEFT", 16, 18)
	f.reopenNote:SetText("Re-open anytime: /psg welcome or Settings")
	f.saveClose = S.Button(f, "Save & Close", 104, 26, function() applyChoices(false) end, S.ACTION)
	f.saveClose:SetPoint("BOTTOMRIGHT", -198, 12)
	f.saveOpen = S.Button(f, "Save & Open Gear Plan", 174, 26, function() applyChoices(true) end, S.CTA)
	f.saveOpen:SetPoint("BOTTOMRIGHT", -16, 12)

	f:Hide()
	obFrame = f
	return f
end

function Onboard.Show()
	ns.RecordUI.InterruptWeightNotice()
	local g = ns.Spec and ns.Spec.ActiveGroup and ns.Spec.ActiveGroup() or 1
	local cls = ns.Context and ns.Context.ClassKey and ns.Context.ClassKey()
	local lvl = playerLevel()
	local sk = cls and ns.Spec and ns.Spec.Current and ns.Spec.Current(cls, g)
	local curMode = (cls and sk and ns.Spec and ns.Spec.EffectiveMode and ns.Spec.EffectiveMode(cls, sk, g, lvl))
		or (ns.Spec and ns.Spec.Mode and ns.Spec.Mode(g))
		or ns.Options.Get("defaultMode") or "questing"
	local offSpec = (ns.Spec and ns.Spec.Chosen and ns.Spec.Chosen("off")) or "none"
	local offMode = (cls and offSpec ~= "none" and ns.Spec and ns.Spec.EffectiveMode and ns.Spec.EffectiveMode(cls, offSpec, "off", lvl))
		or (ns.Spec and ns.Spec.Mode and ns.Spec.Mode("off")) or "questing"
	obState = {
		mode = curMode,
		offSpec = offSpec,
		offMode = offMode,
		askEquip = ns.Options.Get("askEquip"),
		ahead = ns.Options.Get("ahead") or 0,
		record = ns.Options.Get("record") == true,
		turnOffPolestar = true,
	}
	if not obFrame then buildModal() end
	refreshModal()
	obFrame:Show()
	return obFrame
end

function Onboard.MaybeShow()
	if not (ns.db and ns.Options and not ns.Options.Get("onboarded")) then return false end
	if not (ns.Context and ns.Context.ClassKey and ns.Context.ClassKey()) then return false end
	if Onboard.Shown() then return false end
	if loginAt and type(GetTime) == "function" and GetTime() - loginAt < Onboard.DELAY then return false end
	if ns.RecordUI and ns.RecordUI.Calm and not ns.RecordUI.Calm() then return false end
	if InCombatLockdown and InCombatLockdown() then return false end
	Onboard.Show()
	return true
end

ns.RegisterEvent("PLAYER_LOGIN", function()
	loginAt = type(GetTime) == "function" and GetTime() or 0
	if C_Timer and C_Timer.After then C_Timer.After(Onboard.DELAY, Onboard.MaybeShow) end
end)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
	if ns.db and ns.Options and not ns.Options.Get("onboarded") then Onboard.MaybeShow() end
end)

ns.Slash("welcome", function() Onboard.Show() end)
ns.Slash("setup", function() Onboard.Show() end)
