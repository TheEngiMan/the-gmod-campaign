local PANEL = {}

local noticeColor = Color(116, 47, 50)
local crateIcon = Material("mrp/radar/blip_box.png", "smooth")

local PADDING = 4
local SCROLLBAR_WIDTH = 5
local CONTENT_MARGIN = 14 -- horizontal space reserved for padding + scrollbar
local MAX_UINT32 = 4294967295

AccessorFunc(PANEL, "storageID", "StorageID", FORCE_NUMBER)

local function AddLabel(parent, font, color)
	local label = parent:Add("DLabel")
	label:SetFont(font)
	label:SetTextColor(color)
	return label
end

local function NotifyServerClosed()
	net.Start("ixStorageClose")
	net.SendToServer()
end

local function GetContainerDescription(entity)
	if (not IsValid(entity) or entity:GetClass() != "ix_container" or not ix.container) then
		return nil
	end

	local definition = ix.container.stored[entity:GetModel():lower()]
	return definition and definition.description
end

function PANEL:Init()
	local palette = ix.campaignMenu

	self.icon = self:Add("DImage")
	self.icon:SetMaterial(crateIcon)
	self.icon:SetImageColor(palette.text)

	self.title = AddLabel(self, "ixCampaignItemHeading", palette.text)
	self.description = AddLabel(self, "ixCampaignItemText", palette.muted)
	self.description:SetWrap(true)
	self.description:SetContentAlignment(7)

	self.scroll = self:Add("DScrollPanel")
	self.scroll:GetVBar():SetWide(SCROLLBAR_WIDTH)

	local canvas = self.scroll:GetCanvas()
	canvas.OnMousePressed = Schema.PressInventoryBackground
	self.grid = canvas:Add("ixInventory")
	self.grid:SetTitle(nil)
	ix.campaignInventory.StyleGrid(self.grid)
	self.grid.OnEquipmentDrop = function(grid, proxy, x, y)
		if (IsValid(self.view)) then return self.view:DropEquipment(grid, proxy, x, y) end
	end

	self.notice = AddLabel(canvas, "ixCampaignItemText", palette.text)
	self.notice:SetTextInset(palette.ReferenceSize(5), 0)
	self.notice:SetWrap(true)
	self.notice:SetText(L("storageWithdrawOnly"))
	self.notice:SetVisible(false)
	self.notice.Paint = function(_, width, height)
		palette.DrawTile(0, 0, width, height, noticeColor)
	end
end

function PANEL:BindStorage(view, inventory, entity, name, data)
	data = data or {}

	self.view = view
	self:SetStorageID(inventory:GetID())
	self.title:SetText(tostring(name or ""):utf8upper())
	self.description:SetText(data.description or GetContainerDescription(entity) or "")
	self.notice:SetVisible(data.withdrawOnly == true)

	self.grid:SetInventory(inventory)

	ix.gui["inv" .. self:GetStorageID()] = self.grid
	ix.gui.openedStorage = self

	if (ix.currencyEnabled and data.money != nil) then
		self.storageMoney = self:AddMoneyControls(self.scroll:GetCanvas(), "ixStorageMoneyTake", false)
		self.localMoney = self:AddMoneyControls(view.inventoryCanvas, "ixStorageMoneyGive", true)
		self:SetStorageMoney(data.money)

		if (view.character) then
			self:SetLocalMoney(view.character:GetMoney())
		end
	end
end

function PANEL:AddMoneyControls(parent, message, onLeft)
	local money = parent:Add("ixStorageMoney")
	money:Dock(NODOCK)
	money:SetLeft(onLeft)
	money.OnTransfer = function(_, amount)
		amount = math.floor(tonumber(amount) or 0)

		-- WriteUInt errors on negative / oversized values; the server must still validate.
		if (amount <= 0 or amount > MAX_UINT32) then return end

		net.Start(message)
			net.WriteUInt(self:GetStorageID(), 32)
			net.WriteUInt(amount, 32)
		net.SendToServer()
	end
	money.Paint = function(_, width, height)
		local palette = ix.campaignMenu
		palette.DrawTile(0, 0, width, height, palette.panel)
	end

	return money
end

function PANEL:SetStorageMoney(amount)
	if (IsValid(self.storageMoney)) then
		self.storageMoney:SetMoney(amount)
	end
end

function PANEL:SetLocalMoney(amount)
	if (IsValid(self.localMoney)) then
		self.localMoney:SetMoney(amount)
	end
end

-- Positions icon/title/description and returns the resulting header height.
function PANEL:LayoutHeader(width, minimumHeaderHeight)
	local size = ix.campaignMenu.ReferenceSize
	local iconSize = size(16)
	local gap = size(4)
	local titleHeight = size(15)
	local textX = PADDING + iconSize + gap
	local textWidth = math.max(1, width - textX - gap)

	self.icon:SetPos(PADDING, 0)
	self.icon:SetSize(iconSize, iconSize)
	self.title:SetPos(textX, 0)
	self.title:SetSize(textWidth, titleHeight)

	local headerHeight = minimumHeaderHeight

	if (self.description:GetText() != "") then
		self.description:SetPos(textX, titleHeight)
		self.description:SetWide(textWidth)
		self.description:SizeToContentsY()
		headerHeight = math.max(headerHeight, titleHeight + self.description:GetTall() + gap)
	end

	return headerHeight, gap
end

function PANEL:LayoutStorage(width, height, minimumHeaderHeight, cell)
	local headerHeight, gap = self:LayoutHeader(width, minimumHeaderHeight)

	self.scroll:SetPos(0, headerHeight)
	self.scroll:SetSize(width, math.max(1, height - headerHeight))

	ix.campaignInventory.SizeGrid(self.grid, cell)
	self.grid:SetPos(0, 0)

	local y = self.grid:GetTall() + gap
	local contentWidth = math.max(1, width - CONTENT_MARGIN)

	if (self.notice:IsVisible()) then
		self.notice:SetWide(contentWidth)
		self.notice:SizeToContentsY()
		self.notice:SetTall(self.notice:GetTall() + gap * 2)
		self.notice:SetPos(PADDING, y)
		y = y + self.notice:GetTall() + gap
	end

	if (IsValid(self.storageMoney)) then
		self.storageMoney:SetPos(PADDING, y)
		self.storageMoney:SetWide(contentWidth)
	end

	return headerHeight
end

-- Kept for existing callers; OnRemove handles notifying the server.
function PANEL:Close()
	self:Remove()
end

function PANEL:OnMousePressed(code)
	Schema:PressInventoryBackground(code)
end

function PANEL:OnRemove()
	-- Notify the server whenever we are the active storage panel, no matter
	-- how we were removed (explicit close, menu closed, page change, ...).
	if (ix.gui.openedStorage == self) then
		ix.gui.openedStorage = nil
		NotifyServerClosed()
	end
	Schema:ClearInventoryShortcutCursor()

	local id = self:GetStorageID()
	local key = id and ("inv" .. id)

	if (key and ix.gui[key] == self.grid) then
		ix.gui[key] = nil
	end

	if (IsValid(self.localMoney)) then
		self.localMoney:Remove()
	end

	local view = self.view

	if (IsValid(view) and view.storagePanel == self) then
		view.storagePanel = nil

		if (IsValid(view.inspectorScroll)) then
			view.inspectorScroll:SetVisible(view.selectedItem != nil)
		end

		view:InvalidateLayout()
	end
end

vgui.Register("ixCampaignStorageView", PANEL, "Panel")

function Schema:OpenStorageView(inventory, entity, name, data)
	-- The server has already switched storage. Clear the previous panel before
	-- changing pages, since closing it could close the new server session.
	local previous = ix.gui.openedStorage

	if (IsValid(previous)) then
		ix.gui.openedStorage = nil
		previous:Remove()
	end

	-- A rejected open is handled here so Helix skips its stock storage panel.
	if (hook.Run("CanPlayerViewInventory") == false) then
		NotifyServerClosed()
		return true
	end

	local menu = ix.gui.menu

	if (not IsValid(menu)) then
		menu = vgui.Create("ixCampaignMenu")
	end

	if (not IsValid(menu) or not menu.pages or not menu.pages.inv) then
		NotifyServerClosed()
		return true
	end

	menu:TransitionSubpanel("inv")

	local page = menu:GetActiveSubpanel()
	local view = IsValid(page) and page.inventoryView

	if (not IsValid(view) or not view.inventory) then
		NotifyServerClosed()
		return true
	end

	local storage = view:Add("ixCampaignStorageView")
	view.storagePanel = storage

	if (IsValid(view.inspectorScroll)) then
		view.inspectorScroll:SetVisible(false)
	end

	storage:BindStorage(view, inventory, entity, name, data)
	view:InvalidateLayout(true)

	return true
end
