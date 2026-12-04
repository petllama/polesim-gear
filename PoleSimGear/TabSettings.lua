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
local ROW = 20 -- fits switches + Polestar block + Spec + Off-spec/Spec2 + note inside default window height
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
	return p
end

Tab.RECORD_NOTES = { "for this character; about 20 h", "are kept. No names, chat, gold", "or map position." }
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
	local modes = (cls and sk and ns.Bands and ns.Bands.Modes(cls, sk)) or { "questing" }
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
	local prof = cls and sk and ns.Bands and ns.Bands.Profile(cls, sk, m)
	if prof and prof.summary then return prof.summary .. (prof.warning and (" " .. prof.warning) or "") end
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
