-- Quest reward pick: at turn-in, mark the choice that is best for the character (our arrow and the
-- gain on the icon). Choices it cannot use are never picked. A choice up to 5 levels above the
-- character (the tooltip's range) can be picked (the reward is kept until usable), but its mark shows
-- "lvl N" and no arrow: it is not an upgrade now.
local ADDON, ns = ...
local Rewards = {}
ns.Rewards = Rewards

-- choices = { { index, usable, gain, score, pending }, ... } -> best index | nil, is an upgrade
-- Best: the largest gain; ties: the higher score, then the earlier choice. Nothing while any choice's
-- item data is still pending.
function Rewards.Pick(choices)
	local best
	for _, c in ipairs(choices) do
		if c.pending then return nil end
		if c.usable then
			if not best or c.gain > best.gain + 1e-9 or (math.abs(c.gain - best.gain) <= 1e-9 and c.score > best.score + 1e-9) then
				best = c
			end
		end
	end
	if not best then return nil end
	return best.index, best.gain > 1e-6
end

-- The mark: the client's green bag arrow at the left edge of the icon and the gain at its bottom
-- (green for an upgrade, grey otherwise), on a frame of our own over the button. Polestar's reward
-- marks use the icon's corners (its arrow top-left, its coin top-right) and a ring around the icon;
-- ours keeps clear of all three.
local marks = {}
local GREEN, GREY, GOLD, BLUE = "|cff4cff4c", "|cffcccccc", "|cffffd100", "|cff66b3ff"
-- rl: the level the choice needs when above the character's (then no arrow and a "lvl N" note; the
-- gain in gold when it will be an upgrade, grey otherwise). other: the other spec's name (dual spec):
-- arrow, gain and the name as the note in blue.
local function mark(button, gain, upgrade, rl, other)
	local m = marks[button]
	if not m then
		local icon = button.Icon or button
		m = CreateFrame("Frame", nil, button)
		m:SetAllPoints(icon)
		m:SetFrameLevel(button:GetFrameLevel() + 5)
		m.arrow = m:CreateTexture(nil, "OVERLAY")
		m.arrow:SetAtlas("bags-greenarrow", true)
		m.arrow:SetPoint("RIGHT", m, "LEFT", 6, 0)
		m.text = m:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		m.text:SetPoint("BOTTOM", m, "BOTTOM", 0, 1)
		m.note = m:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		m.note:SetPoint("TOP", m, "TOP", 0, -1)
		marks[button] = m
	end
	m.arrow:SetShown(upgrade and not rl)
	if m.arrow.SetVertexColor then
		if other then m.arrow:SetVertexColor(0.4, 0.7, 1) else m.arrow:SetVertexColor(1, 1, 1) end
	end
	if other then
		m.text:SetText(BLUE .. string.format("%+.1f", gain) .. "|r")
		m.note:SetText(BLUE .. other .. ((rl or 0) > 0 and (" lvl " .. rl) or "") .. "|r")
		m.note:SetShown(true)
	else
		m.text:SetText((not upgrade and GREY or rl and GOLD or GREEN) .. string.format("%+.1f", gain) .. "|r")
		m.note:SetText((rl or 0) > 0 and (GOLD .. "lvl " .. rl .. "|r") or "")
		m.note:SetShown(rl and true or false)
	end
	m:Show()
end
local function markConsumable(button, eq)
	local m = marks[button]
	if not m then
		local icon = button.Icon or button
		m = CreateFrame("Frame", nil, button)
		m:SetAllPoints(icon)
		m:SetFrameLevel(button:GetFrameLevel() + 5)
		m.arrow = m:CreateTexture(nil, "OVERLAY")
		m.arrow:SetAtlas("bags-greenarrow", true)
		m.arrow:SetPoint("RIGHT", m, "LEFT", 6, 0)
		m.text = m:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		m.text:SetPoint("BOTTOM", m, "BOTTOM", 0, 1)
		m.note = m:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		m.note:SetPoint("TOP", m, "TOP", 0, -1)
		marks[button] = m
	end
	m.arrow:SetShown(false)
	m.text:SetText("")
	local txt = eq >= 10 and string.format("+%d", math.floor(eq + 0.5)) or string.format("+%.1f", eq)
	m.note:SetText(GREEN .. txt .. "|r")
	m.note:SetShown(true)
	m:Show()
end
function Rewards.MarkOf(button) return marks[button] end

local function hideMarks()
	for _, m in pairs(marks) do m:Hide() end
end

-- The quest giver's reward panel at turn-in (QuestFrameRewardPanel; QuestInfo_Display sets
-- QuestInfoFrame.rewardsFrame to QuestInfoRewardsFrame there, the map's own frame in map view, and
-- QuestInfoFrame.questLog for the quest log).
local function rewardPanel()
	if not (QuestFrameRewardPanel and QuestFrameRewardPanel:IsShown() and QuestInfoFrame) then return nil end
	if QuestInfoFrame.questLog then return nil end
	local frame = QuestInfoFrame.rewardsFrame
	if not (frame and frame == QuestInfoRewardsFrame and type(frame.RewardButtons) == "table") then return nil end
	return frame
end

-- The choices as Pick reads them, scored by the tooltip's per-link result (Tooltip.Lookup), so the gain
-- on the icon is the tooltip's. A currency choice (GetQuestItemInfoLootType 1) is not an item.
function Rewards.Choices(ctx)
	local choices = {}
	for i = 1, GetNumQuestChoices() or 0 do
		local c = { index = i }
		local currency = GetQuestItemInfoLootType and GetQuestItemInfoLootType("choice", i) == 1
		if not currency then
			local link = GetQuestItemLink("choice", i)
			local hit, wait = nil, not link
			if link then hit, wait = ns.Tooltip.Lookup(link, ctx) end
			c.pending = wait and not hit or nil
			if hit then
				local cmp = hit[2]
				c.usable, c.gain, c.score = true, cmp.equipped and 0 or cmp.gain, cmp.score
				if (hit[1].rl or 0) > ctx.level then c.rl = hit[1].rl end
			end
		end
		choices[i] = c
	end
	return choices
end

local function markConsumableRewards(frame, ctx, markedBtns)
	if not (ns.Consumables and ns.Consumables.Lookup and GetQuestItemLink) then return end
	for _, b in pairs(frame.RewardButtons) do
		if not markedBtns[b] and (b.type == "choice" or b.type == "reward") and b.objectType == "item" and b:IsShown() then
			local link = GetQuestItemLink(b.type, b:GetID())
			local id = link and tonumber(tostring(link):match("item:(%d+)"))
			local r = id and ns.Consumables.Lookup(id, ctx)
			if r and r.eq and r.eq > 0.05 then
				markConsumable(b, r.eq)
			end
		end
	end
end

local RETRIES, RETRY_DELAY = 3, 0.3
local tries = 0
function Rewards.Mark()
	hideMarks()
	if ns.Options and ns.Options.Get("rewardMark") == false then return end
	local frame = rewardPanel()
	local ctx = frame and ns.Context.Get()
	if not ctx then return end
	local markedBtns = {}
	local choices = Rewards.Choices(ctx)
	if #choices < 2 then
		markConsumableRewards(frame, ctx, markedBtns)
		return
	end
	local pending = false
	for _, c in ipairs(choices) do pending = pending or c.pending and true end
	if pending and tries < RETRIES then -- item data on its way (GET_ITEM_INFO_RECEIVED redraws too)
		tries = tries + 1
		C_Timer.After(RETRY_DELAY, Rewards.Mark)
		return
	end
	-- Still pending after the retries: those choices count as unusable, so the others get marked.
	for _, c in ipairs(choices) do c.pending = nil end
	if not pending then tries = 0 end
	local best, upgrade = Rewards.Pick(choices)
	local function markAt(index, c, up, other)
		for _, b in pairs(frame.RewardButtons) do
			if b.type == "choice" and b.objectType == "item" and b:IsShown() and b:GetID() == index then
				mark(b, c.gain, up, c.rl, other)
				markedBtns[b] = true
			end
		end
	end
	if best then markAt(best, choices[best], upgrade) end
	-- dual spec: the other spec's best choice, when it is another one and an upgrade for that spec
	local o = ns.Context.Other and ns.Context.Other()
	if o then
		local oc = Rewards.Choices(o)
		for _, c in ipairs(oc) do c.pending = nil end
		local obest, oup = Rewards.Pick(oc)
		if obest and oup and obest ~= best then
			local olabel = ns.Spec.Title(o.cls, o.spec)
			if o.spec == ctx.spec then
				olabel = ({
					dungeon_heal = "Heal", dungeon_dps = "DPS", dungeon_tank = "Tank",
					raid_dps = "Raid DPS", raid_heal = "Raid Heal", raid_tank = "Raid Tank",
				})[o.mode] or olabel
			end
			markAt(obest, oc[obest], true, olabel)
		end
	end
	markConsumableRewards(frame, ctx, markedBtns)
end

-- One redraw on the next frame after the panel's layout or new data.
local queued = false
local function schedule()
	if queued then return end
	queued = true
	C_Timer.After(0, function()
		queued = false
		Rewards.Mark()
	end)
end

-- The panel's layout clears our marks at once (no stale mark for a frame), then redraws them.
if QuestInfo_Display then hooksecurefunc("QuestInfo_Display", function() hideMarks() schedule() end) end
ns.RegisterEvent("QUEST_COMPLETE", function() tries = 0 end)
ns.RegisterEvent("QUEST_FINISHED", hideMarks)
ns.RegisterEvent("GET_ITEM_INFO_RECEIVED", function() if rewardPanel() then schedule() end end)
ns.On("SCORES_CHANGED", function() if rewardPanel() then schedule() end end)
ns.On("OPTIONS", function(k) if k == "rewardMark" and rewardPanel() then schedule() end end)
