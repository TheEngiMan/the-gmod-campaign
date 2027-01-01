-- Dossier tab: character portrait, equipment slots, status effects and condition meters.

local glyphTint = ix.campaignInventory.SlotGray(12)
local slotBackground = Color(20, 20, 20, 50)
local queuedArmorOutline = Color(206, 196, 191, 160)
local hevSlotOutlines = {III = Color(255, 255, 100, 90), IV = Color(255, 190, 0, 90)}
local effectTint = Color(206, 196, 191)
local conditionColors = {
	warmth = Color(146, 108, 89)
}

local defaultProfileIcon = Material("icon16/user.png", "smooth")
local factionIconPaths = {
	citizen = "citizen_logo.png",
	metropolice = "civilprotection_logo.png",
	ota = "transhumanforces_logo.png"
}

local inventoryReceiver = "ixInventoryItem"
local overflowGlyph = "icons/inventory/backpack_icon.png"
local syncInterval = 0.15

local equipmentTileSize = 85
local accessorySlots = {
	{key = "bag", material = "icons/inventory/backpack_icon.png", groups = {"bag", "cp_Bag"}},
	{key = "satchel", material = "icon16/briefcase.png", groups = {"satchel"}},
	{key = "patch", material = "icon16/tag_blue.png", groups = {"patch"}},
	{key = "ifak", material = "icon16/heart.png", groups = {"ifak"}},
	{key = "radio", material = "icon16/transmit.png", groups = {"radio"}}
}

local equipmentSlots = {
	{key = "headgear", material = "icons/icon_headgear.png", row = 1, column = 1},
	{key = "face", material = "icons/icon_head.png", row = 2, column = 1},
	{key = "torso", material = "icons/icon_torso.png", row = 3, column = 1},
	{key = "hands", material = "icons/icon_hands.png", row = 4, column = 1},
	{key = "legs", material = "icons/icon_leggings.png", row = 5, column = 1},
	{key = "feet", material = "icons/icon_feet.png", row = 6, column = 1},
	{key = "outfit", material = "icons/icon_inventory64.png", row = 2, column = 2},
	{key = "vest", material = "mrp/icons/shield.png", row = 3, column = 2},
	{key = "melee", material = "mrp/icons/knife.png", row = 4, column = 2},
	{key = "secondary", material = "mrp/icons/pistol.png", row = 5, column = 2},
	{key = "primary", material = "mrp/icons/rifle.png", row = 6, column = 2}
}

-- Row count of the gear grid, derived from the slot table so the layout math can't drift from it.
local equipmentGridRows = 0
for _, definition in ipairs(equipmentSlots) do
	equipmentGridRows = math.max(equipmentGridRows, definition.row)
end

-- Condition meters shown under the status effects, in display order: {bar identifier, label}.
local trackedConditions = {
	{"warmth", "Warmth"}
}

local portraitAngle = Angle(0, -7, 0)
local portraitViewAngle = Angle(5, 168, 0)
local portraitHalfFOVSlope = math.tan(math.rad(14)) -- tangent of the vertical half-FOV
local openEyeFlexes = {
	blink = 0,
	lid_closer = 0, left_lid_closer = 0, right_lid_closer = 0, center_lid_closer = 0,
	lid_droop = 0, left_lid_droop = 0, right_lid_droop = 0, center_lid_droop = 0,
	lid_raiser = 0.3, left_lid_raiser = 0.3, right_lid_raiser = 0.3, center_lid_raiser = 0.3
}

local function GetEffects(client, character)
	local effects = {}
	local protection, icon = Schema:GetBiohazardProtectionLabel(Schema:GetBiohazardProtection(client, character))
	if (protection) then effects[#effects + 1] = {protection, icon, 160} end

	if (client:GetLocalVar("CigaretteEffect", 0) > 0) then
		effects[#effects + 1] = {"Nicotine", "buffs/energized.png"}
	elseif (character.IsSmoking and character:IsSmoking()) then
		effects[#effects + 1] = {"Smoking", "buffs/energized.png"}
	end

	if (client:Health() > 0 and client:IsCriticallyInjured()) then
		effects[#effects + 1] = {"Wounded", "buffs/wounded.png"}
	end
	if (client:GetLocalVar("bleeding", false)) then
		effects[#effects + 1] = {"Bleeding", "buffs/bleeding.png"}
	end

	return effects
end

local function GetCondition(identifier, label)
	local bar = ix.bar.Get(identifier)
	if (not bar) then
		return
	end

	local fraction, text = bar.GetValue()
	if (not isnumber(fraction)) then
		return
	end

	if (not isstring(text) or text == "") then
		text = math.Round(math.Clamp(fraction, 0, 1) * 100) .. "%"
	end

	return {identifier, label, fraction, conditionColors[identifier] or bar.color, text}
end

local function GetConditions()
	local conditions = {}

	for _, definition in ipairs(trackedConditions) do
		local condition = GetCondition(definition[1], definition[2])
		if (condition) then
			conditions[#conditions + 1] = condition
		end
	end

	return conditions
end

-- DLabel:SetText re-lays the label out even when nothing changed, so skip redundant calls.
local function SetLabelText(label, text)
	if (label.shownText ~= text) then
		label.shownText = text
		label:SetText(text)
	end
end

local function PaintEffectIcon(panel, width, height)
	ix.campaignMenu.DrawTile(0, 0, width, height, slotBackground)

	if (panel.texture) then
		local padding = math.Round(math.min(width, height) * (2 / 15))
		surface.SetMaterial(panel.texture)
		surface.SetDrawColor(effectTint.r, effectTint.g, effectTint.b, panel.effectAlpha or 255)
		surface.DrawTexturedRect(padding, padding, width - padding * 2, height - padding * 2)
	end
end

-- Equipment slot ---------------------------------------------------------------------------------

local SLOT = {}

function SLOT:Init()
	self.bCampaignSlotStyle = true
	self.PlaySlotHoverSound = ix.campaignMenu.PlayHoverSound
	self.PlaySlotClickSound = ix.campaignMenu.PlayClickSound
	self:SetMouseInputEnabled(true)

	self.icon = self:Add("ixItemIcon")
	self.icon.campaignEquipmentSource = true
	self.icon.OnStartDragging = function(icon)
		FindMetaTable("Panel").OnStartDragging(icon)

		if (icon.inventoryDragButton == MOUSE_LEFT) then
			self.owner:OnEquipmentDragStarted()
		end
	end
	self.icon.Paint = function(panel, width, height)
		local item = self.item or self.queuedItem

		if (item and item.exRender and ikon) then
			local texture = ikon:GetIcon(item.uniqueID)
			panel.Icon:SetVisible(not texture)

			if (texture) then
				surface.SetMaterial(texture)
				surface.SetDrawColor(color_white)
				surface.DrawTexturedRect(0, 0, width, height)
			end
		end
	end
	self.icon:SetVisible(false)

	self:Receiver(inventoryReceiver, function(slot, panels, dropped)
		return slot.owner:ReceiveEquipmentDrop(panels[1], dropped, slot)
	end)
end

function SLOT:Describe(owner, material, equipmentRowIndex)
	self.owner = owner
	self.equipmentRowIndex = equipmentRowIndex
	self.glyph = material and ix.campaignMenu.GetMaterial(material)
end

function SLOT:SetHEVSlot(index, uniqueID)
	self.hevSlotIndex = index
	if (self.hevItemID == uniqueID) then return end
	self.hevItemID = uniqueID
	local isStimSlot = uniqueID == "stim"

	local item = ix.item.Get(uniqueID)
	if (not item) then
		if (IsValid(self.hevPreview)) then self.hevPreview:Remove() end
		return
	end

	if (not IsValid(self.hevPreview)) then
		self.hevPreview = self:Add("SpawnIcon")
		self.hevPreview:SetMouseInputEnabled(false)
		self.hevPreview:SetKeyboardInputEnabled(false)
	end
	self.hevPreview:SetModel(item.iconModel or item:GetModel(), item:GetSkin(), item.iconBodygroups)
	self.hevPreview:SetAlpha(isStimSlot and 64 or 90)
	self.hevPreview:SetVisible(not self.item)
end

function SLOT:GetItemTable()
	return self.item
end

function SLOT:SetEquipment(item, queuedItem, removing)
	if (self.icon:IsDragging()) then
		return
	end

	local displayItem = item or queuedItem
	local model = displayItem and (displayItem.iconModel or displayItem:GetModel() or "models/props_junk/popcan01a.mdl")
	local skin = displayItem and displayItem:GetSkin()
	local bodygroups = displayItem and displayItem.iconBodygroups
	local inventoryID = item and item.invID

	if (self.item == item and self.queuedItem == queuedItem and self.removing == removing and self.model == model and self.skin == skin
		and self.iconBodygroups == bodygroups and self.inventoryID == inventoryID) then
		return
	end

	self.item = item
	self.queuedItem = queuedItem
	self.removing = removing
	self.model = model
	self.skin = skin
	self.iconBodygroups = bodygroups
	self.inventoryID = inventoryID
	self.icon:SetItemTable(item)
	self.icon:SetInventoryID(inventoryID)
	self.icon:SetVisible(displayItem ~= nil)
	self.icon:SetMouseInputEnabled(item ~= nil)
	self.icon:SetAlpha((removing or (queuedItem and not item)) and 105 or 255)
	if (IsValid(self.hevPreview)) then self.hevPreview:SetVisible(not displayItem) end

	if (not displayItem) then
		return
	end

	self.icon.gridW = displayItem.width
	self.icon.gridH = displayItem.height
	self.icon:SetModel(model, skin, bodygroups)
	self.icon:SetHelixTooltip(function(tooltip)
		ix.campaignInventory.PopulateItemTooltip(tooltip, displayItem)
	end)
	self.icon.Icon:SetVisible(true)

	local camera = (displayItem.GetIconCamera and displayItem:GetIconCamera()) or displayItem.iconCam
	local modelKey = string.lower(model) .. (bodygroups or "")

	if (camera and (displayItem.forceRender or (ICON_RENDER_QUEUE and not ICON_RENDER_QUEUE[modelKey]))) then
		if (ICON_RENDER_QUEUE) then
			ICON_RENDER_QUEUE[modelKey] = true
		end

		self.icon:RebuildSpawnIconEx({
			cam_pos = camera.pos,
			cam_ang = camera.ang,
			cam_fov = camera.fov
		})
	end
end

function SLOT:OnItemReleased(_, clicked)
	local item = self.item

	if (clicked and item and hook.Run("CanPlayerViewInventory") ~= false) then
		if (not Schema:ClickInventoryItem(self.icon, IsValid(ix.gui.openedStorage))) then
			self.owner:OnEquipmentSelected(item, self)
		end
	end
end

function SLOT:OnItemPressed(_, code)
	if (Schema:PressEquippedItemShortcut(self.item, code)) then return true end
	return self:OnMousePressed(code)
end

function SLOT:OnMousePressed(code)
	if (code ~= MOUSE_LEFT or not Schema:HasInventoryShortcutCursor()) then return end
	local item = Schema:GetInventoryShortcutItem()
	if (item and self.owner:GetEquipmentDropTarget(item, self) == self and self.owner:EquipInSlot(item, self)) then
		Schema:ClearInventoryShortcutCursor()
	end
	return true
end

SLOT.OnMouseDoublePressed = SLOT.OnMousePressed

function SLOT:DragHoverEnd()
	self.owner:DragHoverEnd()
end

function SLOT:PerformLayout(width, height)
	if (IsValid(self.icon)) then
		self.icon:SetPos(0, 0)
		self.icon:SetSize(width, height)
	end
	if (IsValid(self.hevPreview)) then
		self.hevPreview:SetPos(0, 0)
		self.hevPreview:SetSize(width, height)
	end
end

function SLOT:IsSlotHovered()
	return self.owner.equipmentDropTarget == self or self:IsHovered() or self.icon:IsHovered()
end

function SLOT:Paint(width, height)
	local hovered = self:IsSlotHovered()
	ix.campaignInventory.PaintSlotBackground(width, height, hovered)

	if (self.item) then
		return
	end

	ix.campaignInventory.PaintSlotIndicator(width, height)

	if (self.glyph and not self.queuedItem) then
		local size = math.floor(math.min(width, height) * 0.46)

		surface.SetMaterial(self.glyph)
		surface.SetDrawColor(glyphTint)
		surface.DrawTexturedRect(math.floor((width - size) * 0.5), math.floor((height - size) * 0.5), size, size)
	end
end

function SLOT:PaintOver(width, height)
	if (self.hevOutline) then
		surface.SetDrawColor(self.hevOutline)
		surface.DrawOutlinedRect(0, 0, width, height)
	end
	if (self.queuedItem or self.removing) then
		surface.SetDrawColor(queuedArmorOutline)
		surface.DrawOutlinedRect(1, 1, width - 2, height - 2)
	end
end

function SLOT:PaintItemOverlay(icon, width, height)
	if (not self.item or icon.PaintingDragging) then return end
	ix.campaignInventory.PaintSlotIndicator(width, height, icon:GetItemTable())
end

vgui.Register("ixDossierEquipmentSlot", SLOT, "Panel")

-- Portrait ---------------------------------------------------------------------------------------

local function LayoutPortraitEntity(panel, entity, itemX, itemY)
	local view = panel.portraitView
	local gazeX, gazeY = 0, 0

	if (itemX and itemY) then
		gazeX = math.Clamp((itemX - view.x - view.w * 0.5) / view.h, -1.45, 1.45)
		gazeY = math.Clamp((view.y + view.h * 0.5 - itemY) / view.h, -0.55, 0.65)
	end

	local weight = 1 - math.exp(-12 * RealFrameTime())
	panel.gazeX = Lerp(weight, panel.gazeX or 0, gazeX)
	panel.gazeY = Lerp(weight, panel.gazeY or 0, gazeY)

	-- Map the item to the plane through the camera so the eyes follow its screen position.
	local forward = view.angles:Forward()
	local depth = (entity:GetPos() - view.origin):Dot(forward)
	local scale = 2 * portraitHalfFOVSlope
	local eyeTarget = view.origin + view.angles:Right() * (panel.gazeX * scale * depth)
		+ view.angles:Up() * (panel.gazeY * scale * depth)

	entity:SetAngles(portraitAngle)
	panel:RunAnimation()
	entity:SetEyeTarget(eyeTarget)
end

local function PaintPortrait(panel, width, height, bonemerges, equippedArmor)
	local entity = panel:GetEntity()
	local view = panel.portraitView

	if (not IsValid(entity) or not view or width <= 0 or height <= 0) then
		return
	end

	view.x, view.y = panel:LocalToScreen(0, 0)
	panel:LayoutEntity(entity)

	-- Give the 3D view the portrait's aspect instead of inheriting the game camera's.
	cam.Start(view)
	render.ClearDepth(false)
	render.SuppressEngineLighting(true)
	render.SetLightingOrigin(entity:GetPos())

	local ambient = panel:GetAmbientLight()
	render.ResetModelLighting(ambient.r / 255, ambient.g / 255, ambient.b / 255)
	local alpha = panel:GetAlpha() / 255
	render.SetBlend(alpha)
	panel:DrawModel()

	for _, attachment in pairs(bonemerges) do
		if (IsValid(attachment)) then
			render.SetBlend(alpha * attachment:GetColor().a / 255)
			attachment:SetupBones()
			attachment:DrawModel()
		end
	end

	render.SetBlend(alpha)
	hook.Run("BMBS_DrawArmorOnModel", LocalPlayer(), entity, nil, equippedArmor)
	render.SetBlend(1)
	render.SuppressEngineLighting(false)
	cam.End3D()
end

-- Equipment grid layout --------------------------------------------------------------------------

local function GetEquipmentLayout(width, height, gap, rows)
	local available = height - ix.campaignMenu.ReferenceSize(23)
	local minPitch = gap + 1
	local pitch = math.max(minPitch, math.min(equipmentTileSize + gap, math.floor((width + gap) / 3)))
	local columns, hotbarHeight

	while true do
		columns = math.max(1, math.floor((width + gap) / pitch))
		hotbarHeight = math.ceil(Schema.equipmentRowSize / columns) * pitch - gap

		if (pitch <= minPitch or rows * pitch + hotbarHeight <= available) then
			break
		end

		pitch = pitch - 1
	end

	return pitch, columns, hotbarHeight
end

-- Dossier panel ----------------------------------------------------------------------------------

local PANEL = {}

function PANEL:Init()
	local palette = ix.campaignMenu

	-- Set up all state before building any children so nothing sees a half-constructed panel.
	self.conditions = {}
	self.vitalCount = 0
	self.effects = {}
	self.effectPanels = {}
	self.equipment = {}
	self.equipmentRow = {}
	self.hevSlots = {}
	self.hevSlotCount = 0
	self.hevStimCount = 0
	self.equipmentItems = {}
	self.inventoryItems = {}
	self.extraEquipment = {}
	self.previewParts = {}
	self.previewBonemerges = {}
	self.nextSync = 0

	self:SetMouseInputEnabled(true)
	self:Receiver(inventoryReceiver, function(panel, panels, dropped)
		return panel:ReceiveEquipmentDrop(panels[1], dropped)
	end)

	self.portrait = self:Add("ixModelPanel")
	self.portrait:SetMouseInputEnabled(false)
	self.portrait.enableHook = true
	self.portrait.Paint = function(panel, width, height)
		PaintPortrait(panel, width, height, self.previewBonemerges, self.previewArmor)
	end
	self.portrait.LayoutEntity = function(panel, entity)
		LayoutPortraitEntity(panel, entity, self:GetPortraitGazePoint())
	end

	self.name = self:Add("DLabel")
	self.name:SetFont("ixCampaignItemHeading")
	self.name:SetTextColor(palette.text)
	self.name:SetText("")

	self.faction = self:Add("DLabel")
	self.faction:SetFont("ixCampaignMeterText")
	self.faction:SetTextColor(palette.accent)
	self.faction:SetText("")

	self.conditionPanel = self:Add("Panel")
	self.conditionPanel.Paint = function(_, width)
		self:PaintConditions(width)
	end

	self.visibleAccessories = {}
	local function addEquipmentSlot(definition)
		local slot = self:Add("ixDossierEquipmentSlot")
		slot:Describe(self, definition.material)
		slot.equipmentSlot = definition.key
		self.equipment[definition.key] = slot
		return slot
	end

	for _, definition in ipairs(equipmentSlots) do
		addEquipmentSlot(definition)
	end
	for _, definition in ipairs(accessorySlots) do
		addEquipmentSlot(definition):SetVisible(false)
	end

	self.equipmentOverflow = self:Add("DHorizontalScroller")
	self.equipmentOverflow:SetVisible(false)

	for index = 1, Schema.equipmentRowSize do
		local slot = self:Add("ixDossierEquipmentSlot")
		slot:Describe(self, nil, index)
		self.equipmentRow[index] = slot
	end

	self.constructed = true
	self:Think()
end

function PANEL:OnEquipmentSelected(item, slot)
end

function PANEL:OnEquipmentDragStarted()
end

function PANEL:GetPortraitGazePoint()
end

function PANEL:GetEquipmentDropTarget(item, hoveredSlot)
	if (not item or self.inventoryItems[item:GetID()] ~= item or not item.functions
		or not (item.functions.Equip or item.functions.AEquip) or item:GetData("equip", false)
		or hook.Run("CanPlayerViewInventory") == false) then
		return
	end

	if (hoveredSlot and hoveredSlot.hevSlotIndex) then
		if (item.invID == self.inventoryID and not hoveredSlot.item and hoveredSlot.hevItemID == item.uniqueID) then
			return hoveredSlot
		end
		return
	end

	if (item.CanWearClothing and not item:CanWearClothing(LocalPlayer())) then return end
	local category = Schema:GetEquipmentSlot(item)
	if (category ~= "equipmentRow") then
		local slot = self.equipment[category]
		if (hoveredSlot and Schema:GetAdditionalEquipmentSlots(item)[hoveredSlot.equipmentSlot]) then
			slot = hoveredSlot
		end
		if ((category == "headgear" or category == "face") and slot and slot.item and slot.item.hevClass) then return end
		if (category == "face" and slot and Schema:HelmetReservesFaceSlot(slot.item)) then return end
		if (IsValid(slot) and slot:IsVisible() and slot.queuedItem ~= item) then return slot end
		return
	end

	if (hoveredSlot and hoveredSlot.equipmentRowIndex
		and (not hoveredSlot.item or Schema:DoesEquipmentConflict(item, hoveredSlot.item))) then
		return hoveredSlot
	end

	for _, slot in ipairs(self.equipmentRow) do
		if (not slot.item or Schema:DoesEquipmentConflict(item, slot.item)) then
			return slot
		end
	end
end

function PANEL:ReceiveEquipmentDrop(source, dropped, hoveredSlot)
	local item
	if (IsValid(source) and not source.campaignEquipmentSource and source.GetItemTable) then
		item = source:GetItemTable()
		if (item and source.inventoryToggleDrag and source:GetDraggedStackSize() > 1
			and not (item.isSandstormWeapon and item.isGrenade)) then
			item = nil
		end
	end

	local target = self:GetEquipmentDropTarget(item, hoveredSlot)

	if (dropped) then
		self.equipmentDropTarget = nil

		if (target) then return self:EquipInSlot(item, target) end
	else
		self.equipmentDropTarget = target
	end
end

function PANEL:EquipInSlot(item, slot)
	local data = slot.equipmentRowIndex and {equipmentRowSlot = slot.equipmentRowIndex}
	if (slot.hevSlotIndex) then data = {hevSlot = slot.hevSlotIndex} end
	return ix.item.RunInventoryEquipmentAction(item, true, data)
end

function PANEL:DragHoverEnd()
	self.equipmentDropTarget = nil
end

function PANEL:IsItemInEquipmentSlot(item)
	if (item == nil or not self.equipmentItems[item:GetID()]) then
		return false
	end

	return item:GetData("equip", false) and true or false
end

function PANEL:LayoutPortrait(width, height)
	local entity = self.portrait:GetEntity()
	if (not IsValid(entity) or width <= 0 or height <= 0) then
		return
	end

	local mins, maxs = entity:GetModelBounds()
	local modelSize = maxs - mins
	local modelHeight = math.max(modelSize.z, 1)
	local center = (mins + maxs) * 0.5

	-- Frame from just above the head down to the upper legs.
	local frameTop = maxs.z + modelHeight * 0.09
	local frameBottom = mins.z + modelHeight * 0.29
	center.z = (frameTop + frameBottom) * 0.5

	-- Extent of the model's bounding box along the camera's right axis (halfWidth) and
	-- forward axis (halfDepth), given how far the model is turned relative to the camera.
	local relativeYaw = math.rad(portraitViewAngle.y - portraitAngle.y)
	local sine = math.abs(math.sin(relativeYaw))
	local cosine = math.abs(math.cos(relativeYaw))
	local halfWidth = (modelSize.x * sine + modelSize.y * cosine) * 0.5
	local halfDepth = (modelSize.x * cosine + modelSize.y * sine) * 0.5

	local aspect = width / height
	local horizontalSlope = portraitHalfFOVSlope * aspect
	local fitHeight = (frameTop - frameBottom) * 0.5 / portraitHalfFOVSlope
	local fitWidth = halfWidth / horizontalSlope
	-- Fit the near side of the model too, where perspective makes the armor widest.
	local distance = math.max(fitHeight, fitWidth, 8) + halfDepth
	local focus = LocalToWorld(center, angle_zero, entity:GetPos(), portraitAngle)

	self.portrait.portraitView = {
		type = "3D",
		w = width,
		h = height,
		aspect = aspect,
		fov = math.deg(2 * math.atan(horizontalSlope)),
		origin = focus - portraitViewAngle:Forward() * distance,
		angles = portraitViewAngle,
		znear = 5,
		zfar = math.max(4096, distance + halfDepth + 8)
	}
end

function PANEL:PerformLayout(width, height)
	if (not self.constructed or width < 80 or height < 100) then
		return
	end

	local palette = ix.campaignMenu
	local scale = palette.ReferenceSize
	local gap = scale(2)
	local accessoryRows = math.ceil(#self.visibleAccessories / 2)
	local pitch, hotbarColumns, hotbarHeight = GetEquipmentLayout(width, height, gap, equipmentGridRows + accessoryRows)
	local gearSize = pitch - gap
	local equipmentRowY = height - hotbarHeight
	local gearY = equipmentRowY - pitch * equipmentGridRows
	local portraitTop = scale(7)
	local portraitHeight = math.max(1, equipmentRowY - portraitTop)

	self.name:SetPos(scale(23), scale(2))
	self.name:SetSize(width - scale(23), scale(14))
	self.faction:SetPos(scale(24), scale(14))
	self.faction:SetSize(width - scale(24), scale(9))
	self.portrait:SetPos(0, portraitTop)
	self.portrait:SetSize(width, portraitHeight)
	self:LayoutPortrait(width, portraitHeight)

	for _, definition in ipairs(equipmentSlots) do
		local slot = self.equipment[definition.key]
		slot:SetPos((definition.column - 1) * pitch, gearY + (definition.row - 1) * pitch)
		slot:SetSize(gearSize, gearSize)
	end

	for index, slot in ipairs(self.visibleAccessories) do
		local offset = index - 1
		slot:SetPos((offset % 2) * pitch, gearY - (accessoryRows - math.floor(offset / 2)) * pitch)
		slot:SetSize(gearSize, gearSize)
	end

	self.gearSize = gearSize
	self.equipmentOverflow:SetOverlap(-gap)
	self.equipmentOverflow:SetPos(2 * pitch, gearY)
	self.equipmentOverflow:SetSize(width - 2 * pitch, gearSize)

	for _, slot in pairs(self.extraEquipment) do
		slot:SetWide(gearSize)
	end

	self.equipmentOverflow:InvalidateLayout()

	for index, slot in ipairs(self.equipmentRow) do
		local offset = index - 1
		slot:SetPos((offset % hotbarColumns) * pitch, equipmentRowY + math.floor(offset / hotbarColumns) * pitch)
		slot:SetSize(gearSize, gearSize)
	end

	local conditionX = 2 * pitch + scale(9)
	local effectSize = math.min(gearSize, scale(20))
	local effectsTop = draw.GetFontHeight("ixCampaignStatusHeading") + scale(1)
	self.effectsHeight = #self.effects > 0 and effectsTop + effectSize + scale(6) or 0

	local meterFont = "ixCampaignStatusMeter"
	local barOffset = draw.GetFontHeight(meterFont) + scale(1)
	local barHeight = 7
	self.meterLayout = {
		font = meterFont,
		barOffset = barOffset,
		barHeight = barHeight,
		rowHeight = barOffset + barHeight + scale(6)
	}
	local conditionHeight = self.meterLayout.rowHeight * (self.vitalCount + #self.conditions) + self.effectsHeight
	self.conditionPanel:SetPos(conditionX, equipmentRowY - scale(3) - conditionHeight)
	self.conditionPanel:SetSize(math.max(1, width - conditionX), conditionHeight)

	for index, icon in ipairs(self.effectPanels) do
		icon:SetPos((index - 1) * (effectSize + gap), effectsTop)
		icon:SetSize(effectSize, effectSize)
	end
end

function PANEL:LayoutHEVSlots(parent, right, y, cell, columns, gap)
	local panel = self.hevSlotPanel
	if (not IsValid(panel)) then return 0 end
	if (self.hevSlotCount == 0) then
		panel:SetVisible(false)
		return 0
	end

	local slotSize = math.max(1, cell - gap)
	local rowColumns = math.min(columns, self.hevSlotCount)
	local width = (rowColumns - 1) * cell + slotSize
	local height = (math.ceil(self.hevSlotCount / columns) - 1) * cell + slotSize

	if (panel:GetParent() ~= parent) then panel:SetParent(parent) end
	panel:SetPos(right - rowColumns * cell, y)
	panel:SetSize(width, height)
	panel:SetVisible(true)

	local moduleOffset, stimOffset = 0, self.hevSlotCount - self.hevStimCount
	for index = 1, self.hevSlotCount do
		local slot = self.hevSlots[index]
		local offset
		if (slot.hevItemID == "stim") then
			offset = stimOffset
			stimOffset = stimOffset + 1
		else
			offset = moduleOffset
			moduleOffset = moduleOffset + 1
		end
		local row = math.floor(offset / columns)
		local slotsInRow = math.min(columns, self.hevSlotCount - row * columns)
		local column = rowColumns - slotsInRow + offset % columns
		slot:SetPos(column * cell, row * cell)
		slot:SetSize(slotSize, slotSize)
	end

	return height
end

function PANEL:SyncEquipment(character)
	local inventory = character:GetInventory()
	self.inventoryID = inventory and inventory:GetID()
	local items = {}

	if (inventory and hook.Run("CanPlayerViewInventory") ~= false) then
		items = inventory:GetItems() or {}
	end

	local row = Schema:GetEquipmentRowItems(items)
	local hev = ix.plugin.Get("black_mesa_hev")
	local suit = hev and hev:GetEquippedSuit(items)
	local installed = suit and hev:GetInstalledItems(items, suit) or {}
	local queuedGear, queuedRow, queuedHEV, removing = {}, {}, {}, {}

	for _, request in ipairs(LocalPlayer():GetLocalVar("equipmentQueue") or {}) do
		local item = items[request.id]
		if (item and not request.equip) then
			removing[request.id] = true
		elseif (item and not item:GetData("equip", false)) then
			local category = Schema:GetEquipmentSlot(item)
			if (request.hevSlot or category == "hevModule") then
				for index, uniqueID in ipairs(suit and suit.hevSlots or {}) do
					if (item.uniqueID == uniqueID and not installed[index] and not queuedHEV[index]
						and (not request.hevSlot or request.hevSlot == index)) then
						queuedHEV[index] = item
						break
					end
				end
			elseif (category == "equipmentRow") then
				local index = request.row
				if (not self.equipmentRow[index] or queuedRow[index]
					or (row[index] and not Schema:DoesEquipmentConflict(item, row[index]))) then
					index = nil
					for candidate in ipairs(self.equipmentRow) do
						if (not queuedRow[candidate]
							and (not row[candidate] or Schema:DoesEquipmentConflict(item, row[candidate]))) then
							index = candidate
							break
						end
					end
				end
				if (index) then queuedRow[index] = item end
			elseif (category) then
				queuedGear[category] = queuedGear[category] or item
				for slot in pairs(Schema:GetAdditionalEquipmentSlots(item)) do
					queuedGear[slot] = queuedGear[slot] or item
				end
			end
		end
	end

	-- Hotbar slots first; anything they show is excluded from the gear/overflow pass below.
	local rowIDs = {}

	for index, slot in ipairs(self.equipmentRow) do
		local item = row[index]
		slot:SetEquipment(item, queuedRow[index], item and removing[item.id])

		if (item) then
			rowIDs[item:GetID()] = true
		end
	end
	local slotCount = suit and #suit.hevSlots or 0
	local suitMark = suit and suit.hevClass and scripted_ents.GetMember(suit.hevClass, "SuitType")
	local slotOutline = suitMark and hevSlotOutlines[suitMark]
	if (slotCount > 0 and not IsValid(self.hevSlotPanel)) then
		self.hevSlotPanel = self:GetParent():Add("Panel")
		self.hevSlotPanel:SetZPos(1)
		self.hevSlotPanel:SetMouseInputEnabled(true)
		self.hevSlotPanel:SetVisible(false)
	end
	local stimCount = 0
	for index = 1, slotCount do
		local slot = self.hevSlots[index]
		if (not IsValid(slot)) then
			slot = self.hevSlotPanel:Add("ixDossierEquipmentSlot")
			slot:Describe(self)
			self.hevSlots[index] = slot
		end
		local item = installed[index]
		local uniqueID = suit.hevSlots[index]
		if (uniqueID == "stim") then stimCount = stimCount + 1 end
		slot:SetHEVSlot(index, uniqueID)
		slot.hevOutline = slotOutline
		slot:SetEquipment(item, queuedHEV[index], item and removing[item.id])
		slot:SetVisible(true)
		if (item) then rowIDs[item:GetID()] = true end
	end
	for index = slotCount + 1, #self.hevSlots do
		local slot = self.hevSlots[index]
		slot:SetEquipment(nil)
		slot:SetVisible(false)
	end
	if (self.hevSlotCount ~= slotCount or self.hevStimCount ~= stimCount) then
		self.hevSlotCount = slotCount
		self.hevStimCount = stimCount
		if (self.OnHEVSlotsChanged) then self:OnHEVSlotsChanged() end
	end

	local equipped = {}
	local equippedIDs = {}

	for _, item in pairs(items) do
		if (item:GetData("equip", false)) then
			local id = item:GetID()
			equippedIDs[id] = true

			if (not rowIDs[id]) then
				equipped[#equipped + 1] = {
					item = item,
					id = id,
					category = Schema:GetEquipmentSlot(item) or "accessory"
				}
			end
		end
	end

	table.sort(equipped, function(first, second)
		return first.id < second.id
	end)

	self.inventoryItems = items
	self.equipmentItems = equippedIDs

	local byCategory = {}
	for _, entry in ipairs(equipped) do
		for slot in pairs(Schema:GetAdditionalEquipmentSlots(entry.item)) do
			byCategory[slot] = byCategory[slot] or entry.item
		end
	end
	-- The first item per category takes its dedicated slot; the rest spill into the overflow strip.
	local shownAsExtra = {}
	local previewArmor = {}

	for _, entry in ipairs(equipped) do
		local item, id, category = entry.item, entry.id, entry.category

		local reserved = byCategory[category]
		if (self.equipment[category] and (not reserved or (item.armorClass and reserved.reservesClothingSlots))) then
			byCategory[category] = item
			if (item.armorClass) then previewArmor[category] = item end
		else
			local slot = self.extraEquipment[id]

			if (not IsValid(slot)) then
				slot = self.equipmentOverflow:Add("ixDossierEquipmentSlot")
				slot:Describe(self, overflowGlyph)
				slot:SetWide(self.gearSize or equipmentTileSize)
				self.equipmentOverflow:AddPanel(slot)
				self.extraEquipment[id] = slot
			end

			slot:SetEquipment(item, nil, removing[id])
			shownAsExtra[id] = true
		end
	end

	-- Drop overflow slots whose item is gone (unless it is mid-drag).
	local removedAny = false

	for id, slot in pairs(self.extraEquipment) do
		if (not shownAsExtra[id] and (not IsValid(slot) or not slot.icon:IsDragging())) then
			if (IsValid(slot)) then
				table.RemoveByValue(self.equipmentOverflow.Panels, slot)
				slot:Remove()
			end

			self.extraEquipment[id] = nil
			removedAny = true
		end
	end

	if (removedAny) then
		self.equipmentOverflow:InvalidateLayout()
	end

	self.equipmentOverflow:SetVisible(next(self.extraEquipment) ~= nil)
	self.previewArmor = previewArmor

	if (Schema:HelmetReservesFaceSlot(byCategory.headgear)) then
		byCategory.face = byCategory.headgear
	end

	for key, slot in pairs(self.equipment) do
		local item = byCategory[key]
		slot:SetEquipment(item, queuedGear[key], item and removing[item.id])
	end
end

function PANEL:ClearPortraitParts()
	local entity = IsValid(self.portrait) and self.portrait:GetEntity()

	if (IsValid(entity) and isfunction(entity.RemovePACPart)) then
		for _, part in pairs(self.previewParts) do
			entity:RemovePACPart(part.applied)
		end
	end

	self.previewParts = {}

	for _, attachment in pairs(self.previewBonemerges or {}) do
		if (IsValid(attachment)) then attachment:Remove() end
	end
	self.previewBonemerges = {}
end

function PANEL:SyncPortraitParts(client, entity)
	if (not pac or not pac.SetupENT or not ix.pac or not isfunction(client.GetParts)) then
		return
	end

	local activeParts = client:GetParts() or {}

	if (next(activeParts) and not isfunction(entity.AttachPACPart)) then
		pac.SetupENT(entity)
	end

	if (not isfunction(entity.AttachPACPart) or not isfunction(entity.RemovePACPart)) then
		return
	end

	for id, part in pairs(self.previewParts) do
		if (not activeParts[id]) then
			entity:RemovePACPart(part.applied)
			self.previewParts[id] = nil
		end
	end

	for id in pairs(activeParts) do
		local item = ix.item.list[id]
		local source = ix.pac.list[id]

		if (item and item.isWeapon) then
			source = nil
		elseif (source and item and item.pacAdjust) then
			source = item:pacAdjust(source, client)
		end

		-- NOTE: sources are compared by identity. If an item's pacAdjust returns a fresh table on
		-- every call, the part is torn down and rebuilt on every sync.
		local part = self.previewParts[id]

		if (part and part.source ~= source) then
			entity:RemovePACPart(part.applied)
			self.previewParts[id] = nil
		end

		if (source and not self.previewParts[id]) then
			local applied = table.Copy(source)
			entity:AttachPACPart(applied)
			self.previewParts[id] = {source = source, applied = applied}
		end
	end
end

local function CopyPortraitAppearance(source, entity)
	entity:SetSkin(source:GetSkin())
	entity:SetMaterial(source:GetMaterial())

	for _, group in ipairs(entity:GetBodyGroups()) do
		entity:SetBodygroup(group.id, source:GetBodygroup(group.id))
	end

	for index = 0, #entity:GetMaterials() - 1 do
		entity:SetSubMaterial(index, source:GetSubMaterial(index) or "")
	end

	if (Schema.GetProxyColor and Schema.SetProxyColor) then
		for proxy in pairs(Schema.matproxynames or {}) do
			Schema:SetProxyColor(entity, proxy, Schema:GetProxyColor(source, proxy))
		end
	end
end

local function SyncBonemergedChildren(parent, previewParent, previous, attachments)
	for _, source in pairs(parent:GetChildren()) do
		-- PAC3 parts are rendered by the portrait's existing PAC hook.
		if (IsValid(source) and not source:IsWeapon() and source:IsEffectActive(EF_BONEMERGE)
			and not source.PACPart and not source.BMBSWornArmor) then
			local model = source:GetModel()
			if (not model or model == "") then continue end

			local attachment = previous[source]
			if (not IsValid(attachment) or attachment:GetModel() ~= model) then
				attachment = ClientsideModel(model, RENDERGROUP_BOTH)
				if (not IsValid(attachment)) then continue end

				attachment:SetNoDraw(true)
				attachment:AddEffects(EF_BONEMERGE)
				attachment.GetPlayerColor = previewParent.GetPlayerColor
			end

			if (attachment:GetParent() ~= previewParent) then
				attachment:SetParent(previewParent)
			end
			attachment:SetLocalPos(source:GetLocalPos())
			attachment:SetLocalAngles(source:GetLocalAngles())

			CopyPortraitAppearance(source, attachment)
			attachment:SetColor(source:GetColor())
			local scale = source:GetModelScale()
			if (attachment:GetModelScale() ~= scale) then attachment:SetModelScale(scale, 0) end
			attachments[source] = attachment
			SyncBonemergedChildren(source, attachment, previous, attachments)
		end
	end
end

function PANEL:SyncPortraitBonemerges(client, entity)
	local previous = self.previewBonemerges or {}
	local attachments = {}
	SyncBonemergedChildren(client, entity, previous, attachments)

	for source, attachment in pairs(previous) do
		if (attachments[source] ~= attachment and IsValid(attachment)) then attachment:Remove() end
	end
	self.previewBonemerges = attachments
end

function PANEL:SyncPortrait(client, character)
	local model = client:GetModel()
	if (not model or model == "") then
		model = character:GetModel()
	end

	if (not model or model == "") then
		return
	end

	local entity = self.portrait:GetEntity()

	if (not IsValid(entity) or self.previewModel ~= model) then
		-- Parts must come off the old entity before SetModel replaces it.
		self:ClearPortraitParts()
		self.portrait.portraitView = nil
		self.portrait:SetModel(model)
		self.previewModel = model

		entity = self.portrait:GetEntity()
		if (not IsValid(entity)) then
			return
		end

		entity:SetAngles(portraitAngle)
		for id = 0, math.min(entity:GetFlexNum(), 96) - 1 do
			local weight = openEyeFlexes[entity:GetFlexName(id)]
			if (weight) then entity:SetFlexWeight(id, weight) end
		end

		entity.GetCharacter = function() return LocalPlayer():GetCharacter() end
		entity.GetPlayerColor = function() return LocalPlayer():GetPlayerColor() end
		self:InvalidateLayout()
	end

	CopyPortraitAppearance(client, entity)
	local tint = client:GetColor()
	entity:SetColor(Color(tint.r, tint.g, tint.b))

	self:SyncPortraitParts(client, entity)
	self:SyncPortraitBonemerges(client, entity)
end

function PANEL:SyncAccessorySlots(client)
	local model = client:GetModel()
	if (model == self.accessoryModel) then return end
	self.accessoryModel = model

	local visible = {}
	for _, definition in ipairs(accessorySlots) do
		local slot = self.equipment[definition.key]
		local supported = false
		for _, group in ipairs(definition.groups) do
			local index = client:FindBodygroupByName(group)
			if (index >= 0 and client:GetBodygroupCount(index) > 1) then
				supported = true
				break
			end
		end
		slot:SetVisible(supported)
		if (supported) then visible[#visible + 1] = slot end
	end

	self.visibleAccessories = visible
	self:InvalidateLayout()
end

function PANEL:Think()
	local now = RealTime()
	if (now < self.nextSync) then
		return
	end

	self.nextSync = now + syncInterval

	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()
	if (not character) then
		return
	end

	local faction = ix.faction.indices[character:GetFaction()]
	local factionID = faction and faction.uniqueID

	if (self.profileFaction ~= factionID) then
		local path = factionID and factionIconPaths[factionID]
		self.profileFaction = factionID
		self.profileIcon = path and ix.campaignMenu.GetIcon(path) or defaultProfileIcon
	end

	SetLabelText(self.name, character:GetName())
	SetLabelText(self.faction, faction and L(faction.name) or "")
	self:SyncPortrait(client, character)
	self:SyncAccessorySlots(client)
	self:SyncEquipment(character)

	local effects = GetEffects(client, character)
	local conditions = GetConditions()
	local vitalCount = #Schema:GetCampaignVitals(client, character)

	-- Compare against the previous counts before overwriting them.
	if (vitalCount ~= self.vitalCount or #conditions ~= #self.conditions or #effects ~= #self.effects) then
		self:InvalidateLayout()
	end

	self.vitalCount = vitalCount
	self.conditions = conditions
	self.effects = effects
	self:SyncEffects(effects)
end

function PANEL:SyncEffects(effects)
	for index = 1, math.max(#self.effectPanels, #effects) do
		local effect = effects[index]
		local icon = self.effectPanels[index]

		if (effect and not IsValid(icon)) then
			icon = self.conditionPanel:Add("Panel")
			icon.Paint = PaintEffectIcon
			icon:SetHelixTooltip(function(tooltip)
				local row = tooltip:AddRow("effect")
				row:SetText(icon.effectName or "")
				row:SetFont("ixCampaignItemText")
				row:SetTextColor(ix.campaignMenu.text)
				row:SizeToContents()
			end)
			self.effectPanels[index] = icon
		end

		if (IsValid(icon)) then
			icon:SetVisible(effect ~= nil)

			if (not effect) then
				icon.effectName = nil
			elseif (icon.effectName ~= effect[1]) then
				icon.effectName = effect[1]
				icon.texture = ix.campaignMenu.GetIcon(effect[2])
				icon.effectAlpha = effect[3] or 255
				icon:Stop()
				icon:SetAlpha(90)
				icon:AlphaTo(255, 0.16, 0)
			end
		end
	end
end

function PANEL:PaintConditions(width)
	local layout = self.meterLayout
	if (not layout) then return end

	local y = 0

	if (#self.effects > 0) then
		draw.SimpleText("Status Effects", "ixCampaignStatusHeading", 0, y, ix.campaignMenu.text)
		y = self.effectsHeight or 0
	end

	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()

	if (character) then
		y = Schema:DrawCampaignMeters(Schema:GetCampaignVitals(client, character), 0, y, width, layout)
		Schema:DrawCampaignMeters(self.conditions, 0, y, width, layout)
	end
end

function PANEL:PaintOver()
	local palette = ix.campaignMenu
	local scale = palette.ReferenceSize

	surface.SetMaterial(self.profileIcon or defaultProfileIcon)
	surface.SetDrawColor(palette.text)
	surface.DrawTexturedRect(scale(4), scale(3), scale(16), scale(16))
end

function PANEL:OnRemove()
	self:ClearPortraitParts()
	if (IsValid(self.hevSlotPanel)) then self.hevSlotPanel:Remove() end
end

vgui.Register("ixDossierCharacter", PANEL, "Panel")
