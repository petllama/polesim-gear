-- Upgrade arrows on item buttons: the client's bags and Bagnon, loot rolls, the merchant, mail and the
-- auction house. An arrow = the character can wear it now and it scores above what is worn. The verdict
-- is read from the tooltip's per-link result (Tooltip.Lookup: one Live read and one comparison per link
-- until scores change). Only our own texture is added to the buttons (nothing written into them, no
-- protected calls), from hooks that run after the client's own updates: no scanning per frame.
local ADDON, ns = ...
local Arrows = {}
ns.Arrows = Arrows

-- inst, ctx, cmp (Equip.Compare, optional) -> true, gain when it is an upgrade the character can wear
-- now; else false
function Arrows.IsUpgrade(inst, ctx, cmp)
	if not ns.Equip.CanUse(inst, ctx.cls, ctx.level) or (inst.rl or 0) > ctx.level then return false end
	cmp = cmp or ns.Equip.Compare(inst, ctx.w, ctx.cls, ctx.worn, ctx.canDw, ctx.rules, ctx)
	if cmp ~= nil and not cmp.equipped and cmp.gain > 1e-6 then return true, cmp.gain end
	return false
end

local waiting = {} -- item id -> true: a verdict waited for the client's item data
-- link -> isUpgrade, gain, cmp (Equip.Compare: the slot it replaces, base), waiting (the client's item
-- data has not come yet: GET_ITEM_INFO_RECEIVED for its id may change the answer)
function Arrows.Verdict(link)
	local ctx = ns.Context.Get()
	if not (ctx and type(link) == "string") then return false end
	local hit, wait = ns.Tooltip.Lookup(link, ctx)
	if wait then
		local id = tonumber(link:match("item:(%d+)"))
		if id then waiting[id] = true end
	end
	if not hit then return false, nil, nil, wait and true or false end
	local up, gain = Arrows.IsUpgrade(hit[1], ctx, hit[2])
	return up, gain, hit[2], wait and true or false
end

-- Dual spec: the same for the other spec (Context.Other, compared with the best items owned for it):
-- link -> isUpgrade, gain, cmp | false (no other spec, no item, no upgrade)
function Arrows.OtherVerdict(link)
	local o = ns.Context.Other and ns.Context.Other()
	if not (o and type(link) == "string") then return false end
	local hit = ns.Tooltip.Lookup(link, o)
	if not hit then return false end
	local up, gain = Arrows.IsUpgrade(hit[1], o, hit[2])
	return up, gain, hit[2]
end

-- The other spec's verdict for a new item that may already be part of its owned base (the keep-it line):
-- compared with the owned base WITHOUT it (Context.OtherWithout). -> isUpgrade, gain, cmp, waiting
local PAIR = { [11] = 12, [12] = 11, [13] = 14, [14] = 13, [16] = 17, [17] = 16 }
function Arrows.OtherEquipVerdict(link)
	local o = ns.Context.Other and ns.Context.Other()
	if not (o and type(link) == "string") then return false end
	local hit, wait = ns.Tooltip.Lookup(link, o)
	if not hit then return false, nil, nil, wait and true or false end
	local cmp = hit[2]
	if cmp.equipped and ns.Context.OtherWithout then
		local base = ns.Context.OtherWithout(link)
		if base then
			cmp = ns.Equip.Compare(hit[1], o.w, o.cls, base, o.canDw, o.rules, o)
			-- a second physical copy of an item the set still has (two identical rings): it competes for the
			-- pair's other slot; never for a unique item, a weapon only as a one-hander the character dual wields
			local inst = hit[1]
			local p = cmp.equipped and not inst.unique and PAIR[cmp.slot]
			if p and (p == 16 or p == 17) and not (o.canDw and inst.inv == 13) then p = nil end
			if p then
				local s = ns.Score.Score(inst, o.w, o.cls, ns.Equip.ROLE_OF_SLOT[p] or "gear")
				local b = base[p] and base[p].score or 0
				local rep = base[p] and base[p].inst and { base[p].inst } or {}
				local sd, sparts = 0, nil
				if ns.Score.SetBonusDelta and ns.Score.WornSetCounts then
					sd, sparts = ns.Score.SetBonusDelta(inst, rep, ns.Score.WornSetCounts(base), o.w)
				end
				cmp = { score = s, gain = (s - b) + sd, base = b, slot = p,
					setDelta = sd ~= 0 and sd or nil, setParts = (sparts and #sparts > 0) and sparts or nil }
			end
		end
	end
	local up, gain = Arrows.IsUpgrade(hit[1], o, cmp)
	return up, gain, cmp, wait and true or false
end

-- The equip prompt's verdict: as Verdict, except for the owned weapon the weapons are compared with
-- (weapon swap: a weapon in the bags better than the one worn is the base, so not an upgrade over itself
-- and it gets no arrow): asked whether to wear it, it is compared with the best set WITHOUT it
-- (Context.BaseWithout), so a new better weapon still asks.
function Arrows.EquipVerdict(link)
	local up, gain, cmp, wait = Arrows.Verdict(link)
	if up or not (cmp and cmp.owned) then return up, gain, cmp, wait end
	local ctx = ns.Context.Get()
	local hit = ctx and ns.Tooltip.Lookup(link, ctx)
	local base = hit and ns.Context.BaseWithout and ns.Context.BaseWithout(link)
	if not base then return up, gain, cmp, wait end
	local c = ns.Equip.Compare(hit[1], ctx.w, ctx.cls, base, ctx.canDw, ctx.rules, ctx)
	local up2, gain2 = Arrows.IsUpgrade(hit[1], ctx, c)
	return up2, gain2, c, wait
end

-- By item id (auction house browse rows: no link). Random-suffix items get no arrow there: the row
-- stands for every suffix; each auction's own row in the item list has its link.
function Arrows.VerdictByID(id)
	local rec = ns.Items.Get(id)
	if rec and #rec.sfx > 0 then return false end
	return Arrows.Verdict("item:" .. id)
end

-- Consumable score badge verdict: link (or numeric itemID) -> statEquiv | nil.
-- When allowAboveLevel is true (e.g. crafting recipes), shows the value even for items above current level.
function Arrows.ConsumableVerdict(link, allowAboveLevel)
	if not (link and ns.Consumables and ns.Consumables.Lookup and ns.Context and ns.Context.Get) then return nil end
	local ctx = ns.Context.Get()
	if not ctx then return nil end
	local id = type(link) == "number" and link or tonumber(tostring(link):match("item:(%d+)"))
	if not id then return nil end
	local r = ns.Consumables.Lookup(id, ctx)
	if not (r and r.eq and r.eq > 0.05) then return nil end
	if not allowAboveLevel and (r.meta and (r.meta.lvl or 0) > (ctx.level or 60)) then return nil end
	return r.eq
end

local function fmtConsBadge(v)
	if v >= 10 then return string.format("|cff4cff4c+%d|r", math.floor(v + 0.5)) end
	return string.format("|cff4cff4c+%.1f|r", v)
end

local marks = setmetatable({}, { __mode = "k" })
local gains = setmetatable({}, { __mode = "k" })
local consBadges = setmetatable({}, { __mode = "k" })
function Arrows.ConsumableBadge(button) return consBadges[button] end
-- Our arrow sits top-right (Polestar's own sits top-left, so both stay readable if the player keeps both).
-- gain (optional): an upgrade's gain, in green at the icon's bottom as on quest rewards (no text for a
-- non-upgrade: no minus numbers). other: an upgrade only for the other spec (dual spec): arrow and gain in blue.
-- consGain (optional): when not a gear upgrade, a scored consumable's stat-equivalent value at the icon's top
-- (clear of stack counts at bottom-right).
function Arrows.Mark(button, show, gain, other, consGain)
	local t = marks[button]
	if show and not t then
		t = button:CreateTexture(nil, "OVERLAY", nil, 4)
		t:SetAtlas("bags-greenarrow", true)
		t:SetPoint("TOPRIGHT", button, "TOPRIGHT", 0, 0)
		marks[button] = t
	end
	if t then t:SetShown(show and true or false) end
	if t and t.SetDesaturated then
		t:SetDesaturated(other and true or false)
	end
	if t and t.SetVertexColor then
		if other then t:SetVertexColor(0.4, 0.7, 1) else t:SetVertexColor(1, 1, 1) end
	end
	local fs = gains[button]
	local text = show and type(gain) == "number" and gain > 0
	if text and not fs and button.CreateFontString then
		fs = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		fs:SetPoint("BOTTOM", button, "BOTTOM", 0, 2)
		gains[button] = fs
	end
	if fs then
		if text then fs:SetText(string.format(other and "|cff66b3ff%+.1f|r" or "|cff4cff4c%+.1f|r", gain)) end
		fs:SetShown(text and true or false)
	end
	local cfs = consBadges[button]
	local showCons = not show and type(consGain) == "number" and consGain > 0
	if showCons and not cfs and button.CreateFontString then
		cfs = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		cfs:SetPoint("TOP", button, "TOP", 0, -2)
		consBadges[button] = cfs
	end
	if cfs then
		if showCons then cfs:SetText(fmtConsBadge(consGain)) end
		cfs:SetShown(showCons and true or false)
	end
end

-- Paint one button for one link (verdict: Arrows.Verdict, or another function of the link). An error
-- is trapped per button, so the other buttons still paint; it is reported once per link per session
-- (shared with the tooltip's reporter), and the button keeps no arrow.
local function paint(button, link, verdict, allowAboveLevel)
	if not link then return Arrows.Mark(button, false) end
	local show, gain = (verdict or Arrows.Verdict)(link)
	local other = false
	if not show and not verdict then -- the default verdict only: an upgrade for the other spec (blue)
		show, gain = Arrows.OtherVerdict(link)
		other = show and true or false
	end
	local consGain
	if not show and not verdict then
		consGain = Arrows.ConsumableVerdict(link, allowAboveLevel)
	end
	Arrows.Mark(button, show, gain, other, consGain)
end
function Arrows.Paint(button, link, verdict, allowAboveLevel)
	if ns.Options and ns.Options.Get("arrows") == false then pcall(Arrows.Mark, button, false) return end
	local ok, err = pcall(paint, button, link, verdict, allowAboveLevel)
	if ok then return end
	pcall(Arrows.Mark, button, false)
	ns.ReportOnce(link or "?", err)
end

-- A redraw error is reported once per session for each distinct message (ns.ReportOnce).
local redraws = {}
function Arrows.OnRedraw(fn) redraws[#redraws + 1] = fn end
function Arrows.Redraw()
	for _, fn in ipairs(redraws) do
		local ok, err = pcall(fn)
		if not ok then ns.ReportOnce("redraw:" .. tostring(err), err) end
	end
end

-- One redraw shortly after a burst of changes.
local queued = false
local function schedule()
	if queued then return end
	queued = true
	C_Timer.After(0.2, function()
		queued = false
		Arrows.Redraw()
	end)
end

ns.On("SCORES_CHANGED", function()
	waiting = {}
	schedule()
end)
-- The Settings switch: arrows cleared (off) or painted again (on) at once.
ns.On("OPTIONS", function(k) if k == "arrows" then Arrows.Redraw() end end)
ns.RegisterEvent("GET_ITEM_INFO_RECEIVED", function(itemID)
	if itemID and waiting[itemID] then
		waiting[itemID] = nil
		schedule()
	end
end)

-- The client's bags (Blizzard_UIPanels_Game Mainline ContainerFrame.lua, which Forever loads): each
-- frame of ContainerFrameContainer.ContainerFrames and ContainerFrameCombinedBags carries
-- ContainerFrameMixin's functions (XML mixin), and Update -> AddItemsForRefresh calls self:UpdateItems()
-- on every bag change: hook UpdateItems on the frames.
local hooked = {}
local function paintContainer(frame)
	for _, button in frame:EnumerateValidItems() do
		Arrows.Paint(button, C_Container.GetContainerItemLink(button:GetBagID(), button:GetID()))
	end
end
local function containerFrames()
	local out = {}
	local list = ContainerFrameContainer and ContainerFrameContainer.ContainerFrames
	for _, f in ipairs(type(list) == "table" and list or {}) do out[#out + 1] = f end
	if ContainerFrameCombinedBags then out[#out + 1] = ContainerFrameCombinedBags end
	return out
end
local function hookBags()
	for _, f in ipairs(containerFrames()) do
		if not hooked[f] and type(f.UpdateItems) == "function" then
			hooksecurefunc(f, "UpdateItems", paintContainer)
			hooked[f] = true
		end
	end
end
Arrows.OnRedraw(function()
	for _, f in ipairs(containerFrames()) do
		if hooked[f] and f:IsShown() then paintContainer(f) end
	end
end)

-- Bagnon (BagBrother 12.1.12: Poncho classes, methods looked up at call time; ContainerItem:Update
-- calls Item:Update through Super, which sets self.info). Another character's view gets no arrows: its
-- items are not this character's. That is the owner's `offline` flag (Item:GetOwner() is the frame's
-- owner, through Parented; core/api/owners.lua: offline = not the player and not the guild). Not
-- Item:IsCached(): it is also true for the player's own bank and vault viewed away from the banker
-- (frames/bank/bank.lua, frames/vault/vault.lua), whose items keep their arrows.
local function otherCharacter(item)
	if type(item.GetOwner) ~= "function" then return false end
	local ok, owner = pcall(item.GetOwner, item)
	return ok and type(owner) == "table" and owner.offline and true or false
end
-- Bagnon builds its own copy of BagBrother's classes in its own namespace (Bagnon/src/main.xml includes
-- BagBrother's core: _G.Bagnon.Item), and BagBrother's namespace may have none: hook every namespace
-- that has an Item class, once each.
local BAG_ADDONS = { "Bagnon", "BagBrother", "Bagnonium" }
local function hookBagnon()
	hooked.bagnonNS = hooked.bagnonNS or {}
	for _, name in ipairs(BAG_ADDONS) do
		local B = _G[name]
		local Item = type(B) == "table" and B.Item
		if not hooked.bagnonNS[name] and type(Item) == "table" and type(Item.Update) == "function" then
			hooksecurefunc(Item, "Update", function(self)
				local link = not otherCharacter(self) and type(self.info) == "table" and self.info.hyperlink
				Arrows.Paint(self, link or nil)
			end)
			hooked.bagnonNS[name] = true
			hooked.bagnon = true
		end
	end
end
Arrows.OnRedraw(function()
	for name in pairs(hooked.bagnonNS or {}) do
		local B = _G[name]
		if type(B) == "table" and type(B.Frames) == "table" and B.Frames.Update then B.Frames:Update() end
	end
end)

ns.RegisterEvent("PLAYER_LOGIN", function()
	hookBags()
	hookBagnon()
end)
ns.RegisterEvent("ADDON_LOADED", function(name)
	if name == "BagBrother" or name == "Bagnon" or name == "Bagnonium" then hookBagnon() end
end)

-- Group loot rolls (Mainline GroupLootFrame.lua/.xml, GroupLootFrame1..4): GroupLootContainer_OpenNewFrame
-- sets frame.rollID, then shows the frame; the item icon is the frame's IconFrame button.
local function paintRoll(frame)
	local link = frame.rollID and GetLootRollItemLink(frame.rollID)
	if frame.IconFrame then Arrows.Paint(frame.IconFrame, link or nil) end
end
ns.RegisterEvent("PLAYER_LOGIN", function()
	if hooked.rolls then return end
	for i = 1, 4 do
		local f = _G["GroupLootFrame" .. i]
		if f and f.HookScript then f:HookScript("OnShow", paintRoll) end
	end
	hooked.rolls = true
end)
Arrows.OnRedraw(function()
	if not hooked.rolls then return end
	for i = 1, 4 do
		local f = _G["GroupLootFrame" .. i]
		if f and f:IsShown() then paintRoll(f) end
	end
end)

-- The merchant (Mainline MerchantFrame.lua): MerchantItem<i>ItemButton for the shown page
-- (MERCHANT_ITEMS_PER_PAGE). The buyback tab (selectedTab 2, MerchantFrame_UpdateBuybackInfo) reuses
-- the same buttons: no arrows there.
local function paintMerchant()
	if not (MerchantFrame and MerchantFrame:IsShown()) then return end
	local per = MERCHANT_ITEMS_PER_PAGE or 10
	for i = 1, per do
		local b = _G["MerchantItem" .. i .. "ItemButton"]
		if b then
			local index = ((MerchantFrame.page or 1) - 1) * per + i
			Arrows.Paint(b, MerchantFrame.selectedTab == 1 and b:IsShown() and GetMerchantItemLink(index) or nil)
		end
	end
end
if MerchantFrame_UpdateMerchantInfo then hooksecurefunc("MerchantFrame_UpdateMerchantInfo", paintMerchant) end
if MerchantFrame_UpdateBuybackInfo then hooksecurefunc("MerchantFrame_UpdateBuybackInfo", paintMerchant) end
Arrows.OnRedraw(paintMerchant)

-- Mail (Blizzard_MailFrame, loaded at startup): the open letter's attachments
-- (OpenMailAttachmentButton<i>, GetInboxItemLink), and each inbox row's first item (MailItem<i>Button,
-- the 15th value of GetInboxHeaderInfo). OpenMailFrame:Update() and InboxFrame:Update() are
-- OpenMailMixin/InboxMixin methods on the frames.
local function paintOpenMail()
	if not (OpenMailFrame and InboxFrame) then return end
	local id = OpenMailFrame:IsShown() and InboxFrame.openMailID
	if id == 0 then id = nil end
	for i = 1, ATTACHMENTS_MAX_RECEIVE or 16 do
		local b = _G["OpenMailAttachmentButton" .. i]
		if b then
			Arrows.Paint(b, id and b:IsShown() and GetInboxItemLink(id, i) or nil)
		end
	end
end
local function paintInbox()
	if not (InboxFrame and InboxFrame:IsShown()) then return end
	local per = INBOXITEMS_TO_DISPLAY or 7
	for i = 1, per do
		local b = _G["MailItem" .. i .. "Button"]
		if b then
			local index = ((InboxFrame.pageNum or 1) - 1) * per + i
			Arrows.Paint(b, b:IsShown() and select(15, GetInboxHeaderInfo(index)) or nil)
		end
	end
end
local function hookMail()
	if hooked.mail or not (OpenMailFrame and InboxFrame and OpenMailFrame.Update and InboxFrame.Update) then return end
	hooksecurefunc(OpenMailFrame, "Update", paintOpenMail)
	hooksecurefunc(InboxFrame, "Update", paintInbox)
	hooked.mail = true
end
Arrows.OnRedraw(function()
	if not hooked.mail then return end
	paintOpenMail()
	paintInbox()
end)

-- Auction house (Blizzard_AuctionHouseUI, load on demand): rows are ScrollBox frames whose element data
-- is an index into the list's getEntry (AuctionHouseItemListMixin: CreateIndexRangeDataProvider; the
-- table builder sets row.rowData from it in its own callback, which may run after ours). Browse rows
-- carry an itemKey, the item buy list one auction (with its link) per row.
-- Each list: its frame, and entry -> the item (id or link) and the verdict for it.
local AH_LISTS = {
	{ "BrowseResultsFrame", function(d)
		local key = type(d) == "table" and d.itemKey
		return key and key.itemID, Arrows.VerdictByID
	end },
	{ "ItemBuyFrame", function(d) return type(d) == "table" and d.itemLink, Arrows.Verdict end },
}
local function paintRow(list, item, row, data)
	local d = type(data) == "number" and type(list.getEntry) == "function" and list.getEntry(data) or row.rowData
	local key, verdict = item(d)
	-- a wide row: the arrow only (a gain under a row's middle would sit over its text)
	Arrows.Paint(row, key or nil, function(k) return (verdict(k)) end)
end
local function hookAuctionHouse()
	local AH = AuctionHouseFrame
	if hooked.ah or not (AH and AH.BrowseResultsFrame and AH.ItemBuyFrame and ScrollUtil) then return end
	for _, l in ipairs(AH_LISTS) do
		local list, item = AH[l[1]].ItemList, l[2]
		-- No iterateExisting: it calls ScrollBox:ForEachFrame, which needs the view the list makes on Init.
		ScrollUtil.AddInitializedFrameCallback(list.ScrollBox, function(_, row, data)
			paintRow(list, item, row, data)
		end, Arrows)
	end
	hooked.ah = true
end
Arrows.OnRedraw(function()
	local AH = AuctionHouseFrame
	if not (hooked.ah and AH:IsShown()) then return end
	for _, l in ipairs(AH_LISTS) do
		local list, item = AH[l[1]].ItemList, l[2]
		local box = list.ScrollBox
		if box:GetView() then
			box:ForEachFrame(function(row, data) paintRow(list, item, row, data) end)
		end
	end
end)

-- Crafting / Professions: Classic TradeSkillFrame + CraftFrame + Mainline ProfessionsFrame.
local function paintTradeSkill()
	if not (TradeSkillFrame and TradeSkillFrame:IsShown()) then return end
	local sel = GetTradeSkillSelectionIndex and GetTradeSkillSelectionIndex()
	if TradeSkillSkillIcon then
		local link = sel and sel > 0 and GetTradeSkillItemLink and GetTradeSkillItemLink(sel) or nil
		Arrows.Paint(TradeSkillSkillIcon, link, nil, true)
	end
	local numR = (sel and sel > 0 and GetTradeSkillNumReagents and GetTradeSkillNumReagents(sel)) or 0
	for i = 1, 8 do
		local b = _G["TradeSkillReagent" .. i]
		if b then
			local rlink = (i <= numR and b:IsShown() and GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(sel, i)) or nil
			Arrows.Paint(b, rlink, nil, true)
		end
	end
end
local function hookTradeSkill()
	if hooked.tradeskill then return end
	if type(TradeSkillFrame_SetSelection) == "function" then
		hooksecurefunc("TradeSkillFrame_SetSelection", paintTradeSkill)
		if type(TradeSkillFrame_Update) == "function" then
			hooksecurefunc("TradeSkillFrame_Update", paintTradeSkill)
		end
		hooked.tradeskill = true
	end
end

local function paintProfessions(form)
	local sf = form or (ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.SchematicForm)
	if not (sf and sf.OutputIcon) then return end
	local info = sf.GetRecipeInfo and sf:GetRecipeInfo()
	local link = info and info.recipeID and C_TradeSkillUI and C_TradeSkillUI.GetRecipeItemLink and C_TradeSkillUI.GetRecipeItemLink(info.recipeID)
	Arrows.Paint(sf.OutputIcon, link or nil, nil, true)
end
local function hookProfessions()
	if hooked.professions then return end
	local sf = ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.SchematicForm
	if sf and type(sf.Init) == "function" then
		hooksecurefunc(sf, "Init", paintProfessions)
		hooked.professions = true
	end
end

-- Bank slots (BankFrameItem1..28; bank bags already go through ContainerFrameContainer).
local function paintBank()
	if not (BankFrame and BankFrame:IsShown() and C_Container and C_Container.GetContainerItemLink) then return end
	for i = 1, 28 do
		local b = _G["BankFrameItem" .. i]
		if b and b:IsShown() then
			Arrows.Paint(b, C_Container.GetContainerItemLink(-1, b:GetID() or i))
		end
	end
end
local function hookBank()
	if hooked.bank then return end
	if type(BankFrameItemButton_Update) == "function" then
		hooksecurefunc("BankFrameItemButton_Update", function(b)
			if b and b.GetID and not b.isBag and C_Container and C_Container.GetContainerItemLink then
				Arrows.Paint(b, C_Container.GetContainerItemLink(-1, b:GetID()))
			end
		end)
		hooked.bank = true
	end
end

-- Loot window (Classic LootButton1..4 and Mainline LootFrame.ScrollBox).
local function paintLootClassic()
	if not (LootFrame and LootFrame:IsShown() and GetLootSlotLink) then return end
	local n = LOOTFRAME_NUMBUTTONS or 4
	for i = 1, n do
		local b = _G["LootButton" .. i]
		if b and b:IsShown() and b.slot then
			Arrows.Paint(b, GetLootSlotLink(b.slot))
		end
	end
end
local function hookLoot()
	if hooked.loot then return end
	if LootFrame and LootFrame.ScrollBox and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
		ScrollUtil.AddInitializedFrameCallback(LootFrame.ScrollBox, function(_, row, data)
			local slot = type(data) == "table" and data.slotIndex
			if row and row.Item then
				Arrows.Paint(row.Item, slot and GetLootSlotLink and GetLootSlotLink(slot) or nil)
			end
		end, Arrows)
		hooked.loot = true
	elseif type(LootFrame_UpdateButton) == "function" then
		hooksecurefunc("LootFrame_UpdateButton", function(index)
			local b = _G["LootButton" .. tostring(index)]
			if b and b:IsShown() and b.slot and GetLootSlotLink then
				Arrows.Paint(b, GetLootSlotLink(b.slot))
			end
		end)
		hooked.loot = true
	end
end

Arrows.OnRedraw(function()
	paintTradeSkill()
	paintProfessions()
	paintBank()
	paintLootClassic()
end)

ns.RegisterEvent("PLAYER_LOGIN", function()
	hookMail()
	hookAuctionHouse()
	hookTradeSkill()
	hookProfessions()
	hookBank()
	hookLoot()
end)
ns.RegisterEvent("ADDON_LOADED", function(name)
	if name == "Blizzard_MailFrame" then hookMail() end
	if name == "Blizzard_AuctionHouseUI" then hookAuctionHouse() end
	if name == "Blizzard_TradeSkillUI" then hookTradeSkill() end
	if name == "Blizzard_Professions" then hookProfessions() end
end)
