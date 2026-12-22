-- The recorder's dialogs and the leveling weights notice share one calm-moment check.
-- All our own frames (Style), never StaticPopup or Blizzard's Menu (taint):
--   * the opt-in question, once per account on the first load of a version with the recorder;
--   * the upload card every 2, 4 or 6 h (Settings, recEvery; default 2) of ACTIVE recorded play since
--     the last confirmed upload (a new choice applies at once), at a calm
--     moment (out of combat, not in an instance, not casting, no other PoleSim popup, not at the
--     auction house, mail, a vendor or a trainer): [Copy export] [Later] (again after 1 h of play)
--     [Stop asking] (recording goes on; /psg export still works; Settings asks again);
--   * the export window: one line of text, focused and highlighted for Ctrl+C, "Part i/n" with Next
--     for big exports, [I uploaded it] -> the website's 6-character code -> the exported records go.
local ADDON, ns = ...
local UI = {}
ns.RecordUI = UI

local format = string.format
UI.OPTIN_DELAY = 8 -- seconds after login before the opt-in question
UI.LATER_SECONDS = 3600
UI.URL = "polesim.petllama.com/upload"
UI.BUSY_FRAMES = { "AuctionHouseFrame", "MailFrame", "MerchantFrame", "ClassTrainerFrame", "TradeFrame", "BankFrame",
	"GossipFrame", "QuestFrame" }

local optIn, card, win, notice

local function shown(f) return f ~= nil and f:IsShown() end
function UI.OptInFrame() return optIn end
function UI.OptInShown() return shown(optIn) end
function UI.UploadFrame() return card end
function UI.UploadShown() return shown(card) end
function UI.ExportFrame() return win end
function UI.WeightNoticeFrame() return notice end

-- Another PoleSim popup open: the equip card, onboarding welcome dialog, or our dropdown/context popup.
function UI.OtherPopup()
	if ns.Prompt and ns.Prompt.Frame and shown(ns.Prompt.Frame()) then return true end
	if ns.BestEquip and ns.BestEquip.BoeDialog and shown(ns.BestEquip.BoeDialog()) then return true end
	if ns.Onboard and ns.Onboard.Shown and ns.Onboard.Shown() then return true end
	if ns.GearExport and shown(ns.GearExport.Frame()) then return true end
	local p = ns.Style and ns.Style.PopupFrame and ns.Style.PopupFrame()
	return shown(p)
end

local function value(fn, ...)
	if type(fn) ~= "function" then return nil end
	local okc, v = pcall(fn, ...)
	if not okc or (issecretvalue and issecretvalue(v)) then return nil end
	return v
end

-- -> calm, why not
function UI.Calm()
	if ns.Record.InCombat() then return false, "combat" end
	if value(IsInInstance) then return false, "instance" end
	if value(UnitCastingInfo, "player") or value(UnitChannelInfo, "player") then return false, "casting" end
	for _, name in ipairs(UI.BUSY_FRAMES) do
		local f = _G[name]
		if type(f) == "table" and type(f.IsShown) == "function" and f:IsShown() then return false, name end
	end
	if UI.OtherPopup and UI.OtherPopup() then return false, "popup" end
	if shown(optIn) or shown(card) or shown(win) or shown(notice) then return false, "ours" end
	return true
end

-- Dialog frame ----------------------------------------------------------------------------------------
local function dialog(w, h)
	local S, C = ns.Style, ns.Style.C
	local f = CreateFrame("Frame", nil, UIParent)
	f:SetSize(w, h)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	if f.RegisterForDrag then f:RegisterForDrag("LeftButton") end
	f:SetScript("OnDragStart", function(self) self:StartMoving() end)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	f.bg = S.Fill(f, C.inner, 0.97)
	f.border = S.Border(f, C.ddBorder)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
	return f
end
UI.Dialog = dialog -- also the gear export's window (GearExport.lua)
local function line(f, y, text, size, colour, w)
	local S = ns.Style
	local t = S.Text(f, size or 12, colour)
	t:SetPoint("TOPLEFT", 16, y)
	t:SetWidth(w or (f:GetWidth() - 32))
	t:SetWordWrap(true)
	t:SetText(text)
	return t
end

-- Size the dialog around its wrapped paragraphs, leaving room for the footer buttons.
local function paragraphs(f, texts)
	local y, width = -42, f:GetWidth() - 32
	for i, text in ipairs(texts) do
		local t = line(f, y, text, 12, i == 1 and ns.Style.C.text or ns.Style.C.label)
		local h = t.GetStringHeight and t:GetStringHeight()
		if type(h) ~= "number" or h <= 0 then h = math.ceil(#text * 12 * 0.62 / width) * 15 end
		y = y - h - 10
	end
	f:SetHeight(-y + 52)
end

-- Leveling weights: only an explicit dismissal or navigation counts, never a combat interruption.
local NOTICE_DELAY = 8
local noticeAfter = 0
local function delayNotice()
	noticeAfter = GetTime() + NOTICE_DELAY
end
function UI.InterruptWeightNotice()
	if shown(notice) then
		notice:Hide()
		delayNotice()
	end
end

-- Only bump WEIGHT_NOTICE_ID when the notice text itself materially changes so routine updates
-- (1.1.1, 1.1.2, 1.2.0, ...) never re-spam players who already dismissed this notice.
UI.WEIGHT_NOTICE_ID = "1.1.0"

local function dismissNotice()
	ns.db.weightNoticeVersion = UI.WEIGHT_NOTICE_ID
	notice:Hide()
end
local function openTab(key)
	dismissNotice()
	local W = ns.Window
	if shown(W.frame) then
		W.SetTab(key)
	else
		ns.Options.View().tab = key -- the window reads this on show
		W.Toggle()
	end
end

local function showNotice()
	if not notice then
		local S, C = ns.Style, ns.Style.C
		local f = dialog(500, 300)
		line(f, -14, "PoleSim Gear 1.1: Updated Leveling Weights", 15, C.gold, 440)
		local close = S.Button(f, "X", 20, 20, dismissNotice, S.CLOSE)
		close:SetPoint("TOPRIGHT", -10, -10)
		paragraphs(f, {
			"Pre-60 leveling weights have been rebuilt across all classes to better match real leveling and dungeon play (Level 60 Dungeon and Raid weights are unchanged).",
			"Dungeon DPS now models sustained multi-pull dungeon runs instead of full-mana single pulls — casters and hunters properly value Intellect, Spirit, and MP5 instead of stacking Stamina and going OOM.",
			"Questing weights now blend solo pace with dungeon capability, fix Warrior and Rogue Stamina vs. Spirit survival, and keep Hunter and Enhancement secondary mana stats behind primary damage stats.",
			"Dungeon Healing now models sustained leveling pulls (MP5 > Intellect > Spirit > +Healing). Questing tooltips also show Dungeon DPS and Dungeon Healing checks, and Equip Best lets you swap bag sets cleanly.",
			"Recording stays optional and local unless you manually copy and upload it. Reopen this notice anytime in Settings > Leveling weights.",
		})
		local learn = S.Button(f, "Learn more", 104, 24, function() openTab("weights") end, S.ACTION)
		learn:SetPoint("BOTTOMLEFT", 16, 14)
		learn.tip = "See the weights and limits for your spec and level."
		local settings = S.Button(f, "Recording settings", 146, 24, function() openTab("settings") end, S.ACTION)
		settings:SetPoint("LEFT", learn, "RIGHT", 8, 0)
		local got = S.Button(f, "Got it", 90, 24, dismissNotice, S.CTA)
		got:SetPoint("BOTTOMRIGHT", -16, 14)
		notice = f
	end
	notice:Show()
end

-- The Settings button skips the one-time and login gates, but never stacks dialogs.
function UI.ShowWeightNotice()
	if shown(notice) or ns.Bands.IsEndgame(ns.Context.Level()) then return end
	if not ns.Options.Get("onboarded") or not ns.Options.Get("recAsked") then
		return ns.Print("Finish setup and answer the recording question first. You can choose not to record.")
	end
	if not UI.Calm() then return ns.Print("Open Leveling weights when out of combat, outside instances and free of other prompts.") end
	showNotice()
end

local function maybeShowNotice()
	if ns.db.weightNoticeVersion == UI.WEIGHT_NOTICE_ID or shown(notice) or shown(ns.Window.frame) then return end
	local at = ns.Record.LoginAt()
	if not at or GetTime() < math.max(noticeAfter, at + NOTICE_DELAY) then return end
	if ns.Bands.IsEndgame(ns.Context.Level()) or not ns.Context.ClassKey() then return end
	if value(IsPlayerMoving) or value(UnitIsAFK, "player") or value(UnitIsDeadOrGhost, "player") then return end
	if UI.Calm() then showNotice() end
end

-- The opt-in question --------------------------------------------------------------------------------
UI.OPTIN_TITLE = "Help improve PoleSim's gear weights?"
UI.OPTIN_TEXT = {
	"PoleSim Gear can record how this character levels, so PoleSim's model (fight lengths, kills per hour, "
		.. "rest, regen) can be checked against real play. It stays in your SavedVariables; every 2-6 hours of play (your choice) it "
		.. "offers a copy-paste export for " .. UI.URL .. ".",
	"Recorded: level, class, race, character stats, regen, worn item ids, talents, item stats that differ from PoleSim's data; each fight's length, the mobs' "
		.. "type and level, kills and XP, your spell casts; meals, deaths, XP and rested, pauses. In dungeon groups: your healing, "
		.. "party damage taken and deaths by role, classes and levels; your readable power, form, buffs, learned spells, weapon skills, ammo, pet family and activity, cast outcomes and target roles.",
	"Never recorded: names, chat, gold, map position or current health. Character stats include maximum health and mana.",
	"You can turn it off any time in Settings.",
}
local function answer(yes)
	ns.Options.Set("record", yes)
	ns.Options.Set("recAsked", true)
	if optIn then optIn:Hide() end
	ns.Print(yes and "Recording leveling data for PoleSim (Settings to turn it off; /psg export)." or "Not recording (Settings to change it).")
end
function UI.ShowOptIn()
	if not optIn then
		local S, C = ns.Style, ns.Style.C
		local f = dialog(460, 262)
		local title = S.Text(f, 14, C.gold)
		title:SetPoint("TOP", 0, -14)
		title:SetText(UI.OPTIN_TITLE)
		paragraphs(f, UI.OPTIN_TEXT)
		f.yes = S.Button(f, "Yes, record", 120, 24, function() answer(true) end, S.TAB_ON)
		f.yes:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 14)
		f.no = S.Button(f, "No thanks", 120, 24, function() answer(false) end, S.ACTION)
		f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 14)
		optIn = f
	end
	optIn:Show()
end

-- The upload card ------------------------------------------------------------------------------------
function UI.CardText()
	local r = ns.Record.Data()
	local h = r and math.floor(r.since / 3600) or 0
	return format("%d h of leveling recorded. Upload it?", math.max(1, h))
end
local function later()
	local r = ns.Record.Data()
	if r then r.askAt = r.since + UI.LATER_SECONDS end
	card:Hide()
end
local function stop()
	ns.Options.Set("recPrompt", false)
	card:Hide()
	ns.Print("Recording goes on; it won't ask again. /psg export any time, or Settings to be asked again.")
end
function UI.ShowCard()
	if not card then
		local S, C = ns.Style, ns.Style.C
		local f = CreateFrame("Frame", nil, UIParent)
		f:SetSize(340, 86)
		f:SetFrameStrata("HIGH")
		f:SetClampedToScreen(true)
		f:EnableMouse(true)
		f.bg = S.Fill(f, C.inner, 0.97)
		f.border = S.Border(f, C.ddBorder)
		f:SetPoint("TOP", UIParent, "TOP", 0, -140)
		f.title = S.Text(f, 12, C.gold)
		f.title:SetPoint("TOPLEFT", 12, -10)
		f.title:SetText("PoleSim Gear")
		f.text = S.Text(f, 12, C.text)
		f.text:SetPoint("TOPLEFT", 12, -30)
		f.copy = S.Button(f, "Copy export", 104, 22, function() card:Hide() UI.OpenExport() end, S.TAB_ON)
		f.copy:SetPoint("BOTTOMLEFT", 12, 10)
		f.later = S.Button(f, "Later", 90, 22, later, S.ACTION)
		f.later:SetPoint("LEFT", f.copy, "RIGHT", 8, 0)
		f.stop = S.Button(f, "Stop asking", 104, 22, stop, S.ACTION)
		f.stop:SetPoint("LEFT", f.later, "RIGHT", 8, 0)
		f.stop.tip = "Keep recording without asking; /psg export still works and Settings can turn asking back on."
		f:SetScript("OnHide", delayNotice)
		card = f
	end
	card.text:SetText(UI.CardText())
	card:Show()
end

-- The export window ----------------------------------------------------------------------------------
local parts, part = nil, 1
local function showPart()
	local f = win
	f.box:SetText(parts[part] or "")
	f.box.want = parts[part] or ""
	f.box:SetFocus()
	f.box:HighlightText()
	f.part:SetText(#parts > 1 and format("Part %d/%d", part, #parts) or "")
	f.next:SetShown(#parts > 1)
	f.next.label:SetText(part < #parts and "Next" or "First")
end
local function confirmMode(on)
	local f = win
	f.codeLabel:SetShown(on)
	f.code:SetShown(on)
	f.confirm:SetShown(on)
	f.uploaded:SetShown(not on)
	f.msg:SetText("")
	if on then f.code:SetText("") f.code:SetFocus() end
end
local function doConfirm()
	local okc, msg = ns.RecordExport.Confirm(win.code:GetText() or "")
	win.msg:SetText(msg)
	if okc then
		ns.Print(msg)
		win:Hide()
		if card then card:Hide() end
	end
end
local function build()
	local S, C = ns.Style, ns.Style.C
	local f = dialog(520, 196)
	local title = S.Text(f, 14, C.gold)
	title:SetPoint("TOPLEFT", 16, -14)
	title:SetText("Export for PoleSim")
	f.part = S.Text(f, 12, C.label)
	f.part:SetPoint("TOPRIGHT", -40, -16)
	f.close = S.Button(f, "X", 18, 18, function() f:Hide() end, S.CLOSE)
	f.close:SetPoint("TOPRIGHT", -8, -8)
	f.help = S.Text(f, 12, C.text)
	f.help:SetPoint("TOPLEFT", 16, -40)
	f.help:SetText("Ctrl+C, then paste at " .. UI.URL)
	local box = CreateFrame("EditBox", nil, f)
	box:SetSize(488, 24)
	box:SetPoint("TOPLEFT", 16, -62)
	box:SetAutoFocus(false)
	box:SetFontObject(ChatFontNormal or "ChatFontNormal")
	box:SetMaxLetters(0)
	box.bg = S.Fill(box, C.card, 1)
	box.border = S.Border(box, C.cardBorder)
	box:SetScript("OnEscapePressed", function() f:Hide() end)
	-- the text is for copying: an edit puts it back
	box:SetScript("OnTextChanged", function(self, user)
		if user and self.want and self:GetText() ~= self.want then
			self:SetText(self.want)
			self:HighlightText()
		end
	end)
	box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
	box:SetScript("OnMouseUp", function(self) self:HighlightText() end)
	f.box = box
	f.next = S.Button(f, "Next", 70, 22, function()
		part = part < #parts and part + 1 or 1
		showPart()
	end, S.ACTION)
	f.next:SetPoint("TOPRIGHT", -16, -94)
	f.uploaded = S.Button(f, "I uploaded it", 120, 22, function() confirmMode(true) end, S.TAB_ON)
	f.uploaded:SetPoint("TOPLEFT", 16, -96)
	f.uploaded.tip = "Enter the confirmation code the website shows: the exported records are then removed here."
	f.codeLabel = S.Text(f, 12, C.text)
	f.codeLabel:SetPoint("TOPLEFT", 16, -100)
	f.codeLabel:SetText("Code from the website:")
	local code = CreateFrame("EditBox", nil, f)
	code:SetSize(90, 22)
	code:SetPoint("TOPLEFT", 170, -96)
	code:SetAutoFocus(false)
	code:SetFontObject(ChatFontNormal or "ChatFontNormal")
	code:SetMaxLetters(8)
	code.bg = S.Fill(code, C.card, 1)
	code.border = S.Border(code, C.cardBorder)
	code:SetScript("OnEnterPressed", doConfirm)
	code:SetScript("OnEscapePressed", function() f:Hide() end)
	f.code = code
	f.confirm = S.Button(f, "Confirm", 80, 22, doConfirm, S.TAB_ON)
	f.confirm:SetPoint("LEFT", code, "RIGHT", 8, 0)
	f.msg = S.Text(f, 11, C.label)
	f.msg:SetPoint("TOPLEFT", 16, -128)
	f.msg:SetWidth(488)
	f.msg:SetWordWrap(true)
	f.note = S.Text(f, 11, C.label)
	f.note:SetPoint("BOTTOMLEFT", 16, 12)
	f.note:SetWidth(488)
	f.note:SetWordWrap(true)
	f:SetScript("OnHide", function()
		delayNotice()
		parts = nil
		box:ClearFocus()
		code:ClearFocus()
	end)
	f:Hide()
	win = f
	return f
end
function UI.OpenExport()
	local p, more = ns.RecordExport.Export()
	if not p then
		if more then ns.Print(more) return end
		ns.Print("Nothing recorded yet." .. (ns.Record.On() and "" or " Recording is off (Settings)."))
		return
	end
	UI.InterruptWeightNotice()
	if not win then build() end
	win.note:SetText(more and "Oldest batch only. Confirm it, then use /psg export again for the rest."
		or "Nothing is deleted until you enter the code. Recording goes on meanwhile.")
	parts, part = p, 1
	win:Show()
	confirmMode(false)
	showPart()
end
-- /psg export = the recorder's export; /psg export gear = the gear string for the website (GearExport.lua)
ns.Slash("export", function(rest)
	if (rest or ""):lower() == "gear" and ns.GearExport then return ns.GearExport.Open() end
	UI.OpenExport()
end)
ns.Slash("record", function()
	local r = ns.Record.Data()
	local status = ns.Record.Status()
	ns.Print(format("Recording %s; %s; %.1f h since the last upload.", ns.Record.On() and "on" or "off", status,
		r and r.since / 3600 or 0))
end)

-- /psg group: is the dungeon recorder on here, and what could the last fight read? (in-game check)
UI.GROUP_FLAGS = { M = "no damage meter data", S = "meter values secret", p = "mana secret", u = "hit sizes secret",
	g = "some mob ids secret", c = "a party member matched by class", x = "ended by leaving" }
function UI.GroupText()
	local on, why, held, last = ns.Record.GroupStatus()
	local out = { format("Dungeon group recording: %s; %d of %d fights held.", on and "ON here" or ("off (" .. (why or "?") .. ")"),
		held, ns.Record.GROUP_MAX) }
	if last then
		local flags = {}
		for c in (last.f or ""):gmatch(".") do flags[#flags + 1] = UI.GROUP_FLAGS[c] or c end
		local tank = type(last.dt) == "table" and last.dt.t
		out[#out + 1] = format("Last fight: pull %d, %.0f s, %d mobs, healing %d (%d spells), tank took %s, mana %s -> %s, tank by %s%s.",
			last.n or 0, last.d or 0, type(last.m) == "table" and #last.m or 0, last.ht or 0, type(last.h) == "table" and #last.h or 0,
			tank and tostring(tank[1]) or "?", (last.mp and last.mp.a or -1) >= 0 and tostring(last.mp.a) or "secret",
			(last.mp and last.mp.z or -1) >= 0 and tostring(last.mp.z) or "secret",
			({ a = "role", d = "damage", c = "earlier fight" })[last.rs or ""] or "unknown",
			#flags > 0 and ("; " .. table.concat(flags, ", ")) or "")
		local obs = last.obs
		if obs then
			local readable = 0
			for _, row in ipairs(obs.power) do if row[6] == 0 then readable = readable + 1 end end
			out[#out + 1] = format("Power readable: %d/%d; cast events: %d; sheet: %s%s.", readable,
				#obs.power, #obs.events, obs.context[2] == 1 and "pending or changed" or "linked",
				(obs.clip[1] == 1 or obs.clip[2] == 1) and "; sample limit reached" or "")
		end
	end
	return out
end
ns.Slash("group", function()
	for _, line in ipairs(UI.GroupText()) do ns.Print(line) end
end)

-- When to ask ----------------------------------------------------------------------------------------
-- From Record.Tick (even with recording off). Setup and recorder prompts take priority.
function UI.Check()
	if not ns.db then return end
	local O = ns.Options
	-- First-time Onboarding handles weight style defaults + recorder opt-in on one screen.
	if ns.Onboard and not O.Get("onboarded") then
		ns.Onboard.MaybeShow()
		return
	end
	if not O.Get("recAsked") then
		local at = ns.Record.LoginAt()
		if at and GetTime() - at >= UI.OPTIN_DELAY and not shown(optIn) and UI.Calm() then UI.ShowOptIn() end
		return
	end
	if shown(card) or shown(win) then return end
	if ns.Record.On() and O.Get("recPrompt") then
		local r = ns.Record.Data()
		if r and r.since >= r.askAt then
			if UI.Calm() then UI.ShowCard() end
			return
		end
	end
	maybeShowNotice()
end

ns.RegisterEvent("PLAYER_REGEN_DISABLED", function()
	if shown(card) then card:Hide() end
	UI.InterruptWeightNotice()
end)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", delayNotice)
ns.RegisterEvent("PLAYER_LEVEL_UP", function(level)
	if ns.Bands.IsEndgame(level) then UI.InterruptWeightNotice() end
end)
ns.On("OPTIONS", function(k, v)
	if k == "onboarded" or k == "recAsked" then delayNotice() end
	if (k == "recPrompt" or k == "record") and v == false and card then card:Hide() end
	if k == "recPrompt" and v == true then
		local r = ns.Record.Data()
		if r and r.askAt > r.since + UI.LATER_SECONDS then r.askAt = r.since end
	end
end)
