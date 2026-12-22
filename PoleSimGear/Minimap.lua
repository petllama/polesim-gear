-- The minimap button: a plain Button on the Minimap's rim (no library, no secure template). Left-click
-- opens or closes the window (as /psg); drag moves it around the rim. Saved account-wide in
-- PoleSimGearDB.minimap = { angle = degrees, hide = bool }; `/psg minimap` hides/shows it.
local ADDON, ns = ...
local M = {}
ns.Minimap = M

M.DEFAULT_ANGLE = 225 -- bottom-left, clear of the zoom buttons and the calendar
M.RADIUS_PAD = 5 -- past the minimap's edge, so the 31 px button sits on the rim
M.ICON = "Interface\\Icons\\INV_Chest_Cloth_17" -- a cloth chest (the client's own Wardrobe portrait)

-- GetMinimapShape() (defined by minimap addons, not the client) -> which quadrants are round:
-- 1 top-right, 2 top-left, 3 bottom-right, 4 bottom-left (index = 1, +1 when x < 0, +2 when y < 0).
local SHAPES = {
	["ROUND"] = { true, true, true, true },
	["SQUARE"] = { false, false, false, false },
	["CORNER-TOPLEFT"] = { false, true, false, false },
	["CORNER-TOPRIGHT"] = { true, false, false, false },
	["CORNER-BOTTOMLEFT"] = { false, false, false, true },
	["CORNER-BOTTOMRIGHT"] = { false, false, true, false },
	["SIDE-LEFT"] = { false, true, false, true },
	["SIDE-RIGHT"] = { true, false, true, false },
	["SIDE-TOP"] = { true, true, false, false },
	["SIDE-BOTTOM"] = { false, false, true, true },
	-- TRICORNER-X: the corner opposite X is the square one (as minimap addons use the names)
	["TRICORNER-TOPLEFT"] = { true, true, false, true },
	["TRICORNER-TOPRIGHT"] = { true, true, true, false },
	["TRICORNER-BOTTOMLEFT"] = { false, true, true, true },
	["TRICORNER-BOTTOMRIGHT"] = { true, false, true, true },
}

-- The button's centre offset from the minimap's centre for an angle (degrees, 0 = right, 90 = up) on a
-- minimap of width w, height h and shape (nil/unknown = round). A square quadrant follows its corner.
function M.Offset(angle, w, h, shape)
	local a = math.rad(angle)
	local x, y = math.cos(a), math.sin(a)
	local q = 1
	if x < 0 then q = q + 1 end
	if y < 0 then q = q + 2 end
	local rw, rh = w / 2 + M.RADIUS_PAD, h / 2 + M.RADIUS_PAD
	local round = (SHAPES[shape or "ROUND"] or SHAPES.ROUND)[q]
	if round then return x * rw, y * rh end
	local s = math.sqrt(2)
	return math.max(-rw, math.min(x * rw * s, rw)), math.max(-rh, math.min(y * rh * s, rh))
end

-- The angle (degrees, 0..360) of point px,py seen from cx,cy.
function M.AngleFrom(cx, cy, px, py)
	return math.deg(math.atan2(py - cy, px - cx)) % 360
end

local function settings()
	local db = ns.db or PoleSimGearDB
	db.minimap = type(db.minimap) == "table" and db.minimap or {}
	local s = db.minimap
	if type(s.angle) ~= "number" then s.angle = M.DEFAULT_ANGLE end
	s.hide = s.hide == true
	return s
end

function M.Place()
	local b = M.button
	if not b then return end
	local shape = type(GetMinimapShape) == "function" and GetMinimapShape() or nil
	local x, y = M.Offset(settings().angle, Minimap:GetWidth(), Minimap:GetHeight(), shape)
	b:ClearAllPoints()
	b:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function follow(self)
	local mx, my = Minimap:GetCenter()
	local px, py = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	settings().angle = M.AngleFrom(mx, my, px / scale, py / scale)
	M.Place()
end

-- Right-click popup to switch weight type and equip best gear (taint-free Style.OpenPopup).
-- Detached and anchored in UIParent screen space so minimap button drawers/collectors (e.g.
-- EllesmereUI, HidingBar, Addon Compartment) that auto-hide on mouse-leave do not close the menu.
function M.OpenModeMenu(owner, atCursor)
	local S = ns.Style
	if not (S and S.OpenPopup) then return nil end
	local existing = S.PopupFrame and S.PopupFrame()
	if existing and existing:IsShown() and owner and existing.owner == owner then
		S.ClosePopup()
		return nil
	end
	local ctx = ns.Context and ns.Context.Get and ns.Context.Get()
	if not (ctx and ctx.cls and ctx.spec and ns.Bands and ns.Bands.Modes) then return nil end
	local modes = ns.Bands.Modes(ctx.cls, ctx.spec, ctx.level)
	if not modes or #modes == 0 then return nil end
	local specTitle = ns.Spec and ns.Spec.Title and ns.Spec.Title(ctx.cls, ctx.spec) or ctx.spec
	local items = { { text = specTitle .. " Weight Type", isTitle = true } }
	local cur = ctx.mode or "questing"
	local group = ctx.group or (ns.Spec and ns.Spec.ActiveGroup and ns.Spec.ActiveGroup()) or 1
	for _, m in ipairs(modes) do
		items[#items + 1] = {
			text = ns.Bands.ModeLabel(m),
			checked = (m == cur),
			onClick = function()
				if m == cur then return end
				if ns.Spec and ns.Spec.SetMode then ns.Spec.SetMode(group, m) end
				ns.Fire("STATE", "MODE")
				if ns.Window and ns.Window.Refresh then ns.Window.Refresh() end
				if ns.Print then ns.Print("weight type: " .. ns.Bands.ModeLabel(m) .. " (" .. specTitle .. ")") end
			end,
		}
	end
	local width = 175
	if ns.BestEquip and ns.BestEquip.AddMenuItems then
		ns.BestEquip.AddMenuItems(items, ctx)
		width = 235
	end
	local anchor
	if not atCursor and UIParent and owner and owner ~= UIParent and type(owner.GetLeft) == "function" and type(owner.GetBottom) == "function" then
		local l, b = owner:GetLeft(), owner:GetBottom()
		local oScale = (owner.GetEffectiveScale and owner:GetEffectiveScale()) or 1
		local uScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
		if l and b then
			local x, y = l * oScale / uScale, (b * oScale / uScale) - 2
			local pt = x < width + 16 and "TOPLEFT" or "TOPRIGHT"
			anchor = { pt, UIParent, "BOTTOMLEFT", x, y }
		end
	end
	if not anchor and UIParent and type(GetCursorPosition) == "function" then
		local x, y = GetCursorPosition()
		local uScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
		if x and y then
			local sx, sy = x / uScale, y / uScale
			local pt = sx < width + 16 and "TOPLEFT" or "TOPRIGHT"
			anchor = { pt, UIParent, "BOTTOMLEFT", sx, sy }
		end
	end
	anchor = anchor or { "TOPRIGHT", owner, "BOTTOMLEFT", 0, -2 }
	return S.OpenPopup(owner, items, anchor, width, true)
end

local function create()
	local b = CreateFrame("Button", "PoleSimGearMinimapButton", Minimap)
	M.button = b
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetPoint("TOPLEFT")
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(20, 20)
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	bg:SetPoint("TOPLEFT", 7, -5)
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetSize(17, 17)
	icon:SetTexture(M.ICON)
	icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
	icon:SetPoint("TOPLEFT", 7, -6)
	b.icon = icon

	b:SetScript("OnClick", function(self, button)
		if button == "LeftButton" then
			if ns.Style and ns.Style.ClosePopup then ns.Style.ClosePopup() end
			ns.Window.Toggle()
		elseif button == "RightButton" then
			GameTooltip:Hide()
			M.OpenModeMenu(self)
		end
	end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("PoleSim Gear")
		local ctx = ns.Context and ns.Context.Get and ns.Context.Get()
		if ctx and ctx.spec then
			local modeLbl = (ns.Bands and ns.Bands.ModeLabel and ns.Bands.ModeLabel(ctx.mode)) or "Open World Questing"
			GameTooltip:AddLine(string.format("Level %d %s - %s", ctx.level or 0, ns.Spec.Title(ctx.cls, ctx.spec), modeLbl), 0.90, 0.78, 0.35)
		end
		GameTooltip:AddLine("Left-click: open or close the window", 1, 1, 1)
		GameTooltip:AddLine(ns.BestEquip and "Right-click: weight type & equip best" or "Right-click: change weight type", 1, 1, 1)
		GameTooltip:AddLine("Drag: move", 1, 1, 1)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnDragStart", function(self)
		GameTooltip:Hide()
		self:LockHighlight()
		self:SetScript("OnUpdate", follow)
	end)
	b:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
		self:UnlockHighlight()
	end)
	M.Place()
	b:SetShown(not settings().hide)
end

ns.On("DB_READY", function()
	settings()
	-- a class with no weights gets no button (Context says so once at login)
	if ns.Context and ns.Context.Unsupported and ns.Context.Unsupported() then return end
	if Minimap and not M.button then create() end
end)

-- Hide or show the button (saved; the Settings tab and /psg minimap).
function M.SetHidden(hide)
	local s = settings()
	s.hide = hide and true or false
	if M.button then M.button:SetShown(not s.hide) end
end
ns.Slash("minimap", function()
	M.SetHidden(not settings().hide)
	ns.Print(settings().hide and "minimap button hidden (/psg minimap shows it)" or "minimap button shown")
end)
