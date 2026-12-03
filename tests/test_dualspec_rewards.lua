-- Dual spec at the quest reward pick: when the other spec's best choice (Context.Other) differs from the
-- active spec's and is an upgrade for it, that button gets a blue mark with the other spec's name.
local T = require("t")
local ALL = { "Core.lua", "Options.lua", "Data/Weights.lua", "Data/Suffixes.lua", "Data/Items.lua", "Items.lua", "Score.lua", "Equip.lua",
	"Bands.lua", "Spec.lua", "Tooltip.lua", "Rewards.lua" }
local ACTIVE = { cls = "priest", spec = "shadow", level = 20, w = { int = 1 }, worn = { [1] = { inst = { id = 9, inv = 1 }, score = 5 } } }
local OTHER = { cls = "priest", spec = "holy", level = 20, other = true, group = 2, w = { spi = 3 }, worn = {} }
local function head(stats, rl) return { id = 1, inv = 1, c = 4, sc = 1, cm = 0, rl = rl or 10, stats = stats, armor = 0, dps = 0 } end

local function widget()
	local w = { shown = true }
	for _, m in ipairs({ "SetAllPoints", "SetFrameLevel", "SetPoint", "SetAtlas", "SetSize", "SetJustifyH" }) do w[m] = function() end end
	function w:Show() self.shown = true end
	function w:Hide() self.shown = false end
	function w:SetShown(v) self.shown = v and true or false end
	function w:IsShown() return self.shown end
	function w:SetText(t) self.text = t end
	function w:SetVertexColor(r, g, b) self.vertex = { r, g, b } end
	function w:CreateTexture() return widget() end
	function w:CreateFontString() return widget() end
	return w
end

local function panel(choices, items, other)
	local W = require("wow")
	local ns = T.addon(ALL)
	_G.CreateFrame = function() return widget() end
	ns.Context = { Get = function() return ACTIVE end, Other = function() return other end }
	ns.Live = { Instance = function(link) return items[link] end }
	_G.GetNumQuestChoices = function() return #choices end
	_G.GetQuestItemInfoLootType = function() return 0 end
	_G.GetQuestItemLink = function(_, i) return choices[i] end
	local buttons = {}
	for i = 1, #choices do
		local b = widget()
		b.type, b.objectType = "choice", "item"
		b.Icon = widget()
		function b:GetID() return i end
		function b:GetFrameLevel() return 1 end
		buttons[i] = b
	end
	_G.QuestInfoRewardsFrame = { RewardButtons = buttons }
	_G.QuestInfoFrame = { rewardsFrame = QuestInfoRewardsFrame }
	_G.QuestFrameRewardPanel = widget()
	W.flush()
	return ns, buttons
end
local function unpanel()
	_G.QuestInfoRewardsFrame, _G.QuestInfoFrame, _G.QuestFrameRewardPanel = nil, nil, nil
	_G.GetNumQuestChoices, _G.GetQuestItemInfoLootType, _G.GetQuestItemLink = nil, nil, nil
end
local function markOf(ns, b)
	local m = ns.Rewards.MarkOf(b)
	if not (m and m.shown) then return nil end
	return { arrow = m.arrow.shown, vertex = m.arrow.vertex, text = m.text.text, note = m.note and m.note.shown and m.note.text or nil }
end

local A = head({ int = 6 }) -- active +1, other 0
local B = head({ int = 4, spi = 10 }) -- active -1, other +30
return {
	other_best_marked_blue = function()
		local ns, b = panel({ "a", "b" }, { a = A, b = B }, OTHER)
		ns.Rewards.Mark()
		local ma, mb = markOf(ns, b[1]), markOf(ns, b[2])
		T.ok(ma, "the active spec's pick"); T.eq(ma.arrow, true); T.eq(ma.text, "|cff4cff4c+1.0|r"); T.eq(ma.note, nil)
		T.eq(ma.vertex[1], 1); T.eq(ma.vertex[3], 1)
		T.ok(mb, "the other spec's pick"); T.eq(mb.arrow, true)
		T.eq(mb.text, "|cff66b3ff+30.0|r"); T.eq(mb.note, "|cff66b3ffHoly|r")
		T.eq(mb.vertex[1], 0.4); T.eq(mb.vertex[2], 0.7); T.eq(mb.vertex[3], 1)
		unpanel()
	end,
	-- The same choice best for both: one mark (the active spec's).
	same_best_one_mark = function()
		local C = head({ int = 9, spi = 20 })
		local ns, b = panel({ "a", "c" }, { a = A, c = C }, OTHER)
		ns.Rewards.Mark()
		local mc = markOf(ns, b[2])
		T.ok(mc); T.eq(mc.text, "|cff4cff4c+4.0|r"); T.eq(mc.note, nil)
		T.eq(markOf(ns, b[1]), nil)
		unpanel()
	end,
	-- The other spec's best is no upgrade for it: no blue mark.
	other_no_upgrade = function()
		local other = { cls = "priest", spec = "holy", level = 20, other = true, group = 2, w = { spi = 3 },
			worn = { [1] = { inst = { id = 8, inv = 1 }, score = 100 } } }
		local ns, b = panel({ "a", "b" }, { a = A, b = B }, other)
		ns.Rewards.Mark()
		T.ok(markOf(ns, b[1])); T.eq(markOf(ns, b[2]), nil)
		unpanel()
	end,
	-- No other spec: as before.
	no_other_spec = function()
		local ns, b = panel({ "a", "b" }, { a = A, b = B }, nil)
		ns.Rewards.Mark()
		T.ok(markOf(ns, b[1])); T.eq(markOf(ns, b[2]), nil)
		unpanel()
	end,
}
