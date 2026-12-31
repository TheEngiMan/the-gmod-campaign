-- Reuse the table on reload so other files holding a reference stay valid.
local palette = ix.campaignMenu or {}
ix.campaignMenu = palette

palette.text = Color(229, 225, 221)
palette.muted = Color(168, 168, 168)
palette.accent = Color(211, 211, 211)
palette.line = Color(96, 96, 96, 150)
palette.panel = Color(16, 16, 16)
palette.action = Color(16, 16, 16)

local railColor = Color(15, 15, 16, 178)
local sectionHover = Color(36, 36, 36, 225)
local backdrop = Color(8, 8, 9, 225)
local tileCornerSize = 2

local fontStyles = {
	ixCampaignTitle = {33, 780},
	ixCampaignHeading = {28, 750},
	ixCampaignLabel = {17, 550},
	ixCampaignSmall = {14, 500}
}
local compactFontStyles = {
	ixCampaignItemHeading = {12, 750},
	ixCampaignItemSection = {9, 700},
	ixCampaignItemText = {8, 550},
	ixCampaignMeterText = {7, 600},
	ixCampaignStatusHeading = {11, 600, "Segoe UI"},
	ixCampaignStatusMeter = {7, 400, "Segoe UI"}
}

-- Sounds ---------------------------------------------------------------------

function palette.PlayHoverSound()
	surface.PlaySound("helix/hl2rp/hover.mp3")
end

function palette.PlayClickSound()
	surface.PlaySound("helix/hl2rp/click.wav")
end

function palette.SetButtonAction(button, callback)
	if button.PlayRolloverSound then
		button.PlayRolloverSound = palette.PlayHoverSound
		button.PlayPressSound = palette.PlayClickSound
		button.DoClick = callback
		return
	end

	-- Plain DButtons may not define OnCursorEntered at all.
	local onCursorEntered = button.OnCursorEntered
	button.OnCursorEntered = function(panel, ...)
		if onCursorEntered then
			onCursorEntered(panel, ...)
		end

		if panel:IsEnabled() then
			palette.PlayHoverSound()
		end
	end

	button.DoClick = function(panel, ...)
		palette.PlayClickSound()
		return callback(panel, ...)
	end
end

-- Item actions ---------------------------------------------------------------

function palette.RunItemAction(action)
	if not action.options or #action.options == 0 then
		action.run()
		return
	end

	local menu = DermaMenu()
	local main = menu:AddOption(action.label, action.run)

	if action.icon then
		main:SetImage(action.icon)
	end

	for _, option in ipairs(action.options) do
		menu:AddOption(option.label, option.run)
	end

	menu:Open()
end

-- Materials and sizing -------------------------------------------------------

local materialCache = {}

function palette.GetMaterial(path)
	local material = materialCache[path]
	if material then
		return material
	end

	material = Material(path, "smooth")
	if material:IsError() then
		return nil
	end

	materialCache[path] = material
	return material
end

function palette.GetIcon(path)
	return palette.GetMaterial("icons/" .. path)
end

function palette.Scale(pixels)
	return math.max(1, math.Round(pixels * math.min(ScrH() / 1080, ScrW() / 1600)))
end

-- Keep the reference proportions on displays with different aspect ratios.
function palette.ReferenceSize(pixels)
	return math.max(1, math.Round(pixels * math.min(ScrW() / 854, ScrH() / 480)))
end

function palette.SquareSize()
	return math.max(1, math.Round(84 * math.min(ScrW() / 1920, ScrH() / 1080)))
end

function palette.DrawTile(x, y, width, height, fill)
	if width < 1 or height < 1 then return end

	local radius = math.min(palette.ReferenceSize(tileCornerSize), math.floor((math.min(width, height) - 1) * 0.5))
	draw.RoundedBox(radius, x, y, width, height, fill)
end

-- Fonts ----------------------------------------------------------------------

local function CreateFonts(styles, minimumSize, sizer)
	for name, style in pairs(styles) do
		surface.CreateFont(name, {
			font = style[3] or "Trebuchet MS",
			size = math.max(minimumSize, sizer(style[1])),
			weight = style[2],
			extended = true
		})
	end
end

local function LoadMenuFonts()
	CreateFonts(fontStyles, 10, palette.Scale)
	CreateFonts(compactFontStyles, 7, palette.ReferenceSize)
end

LoadMenuFonts()
hook.Add("OnScreenSizeChanged", "ixCampaignMenuFonts", LoadMenuFonts)

-- Rail icons -----------------------------------------------------------------

local tabOrder = {"inv", "scoreboard", "crafting", "skills"}
local utilityOrder = {"chat", "help", "settings"}

-- NOTE: scoreboard and skills use each other's "obvious" icon names. If the
-- icons look swapped in-game, swap the two paths below.
local railIcons = {
	inv = "icons/inventory/backpack_icon.png",
	scoreboard = "icons/skills_icon.png",
	crafting = "icons/inventory/lambda_icon.png",
	skills = "icons/inner_thoughts.png",
	chat = "mrp/icons/chat.png",
	help = "mrp/radar/blip_question.png",
	settings = "mrp/icons/settings.png"
}

-- Fallback line symbols, used when an icon material is missing.
-- Each stroke uses a shared 20 by 20 coordinate space.
local symbols = {
	inv = {{3, 6, 17, 6, 17, 17, 3, 17, 3, 6}, {6, 6, 6, 3, 14, 3, 14, 6},
		{3, 10, 17, 10}, {8, 10, 8, 13, 12, 13, 12, 10}},
	skills = {{7, 3, 13, 3, 15, 6, 15, 9, 12, 12, 8, 12, 5, 9, 5, 6, 7, 3},
		{2, 18, 4, 15, 8, 14, 12, 14, 16, 15, 18, 18}},
	crafting = {{2, 7, 10, 7, 10, 10, 13, 10, 13, 7, 18, 7, 17, 4, 8, 4, 8, 5, 2, 5, 2, 7},
		{10, 10, 9, 18, 13, 18, 13, 10}},
	scoreboard = {{2, 17, 18, 17}, {4, 17, 4, 10, 6, 10, 6, 17}, {9, 17, 9, 4, 11, 4, 11, 17},
		{14, 17, 14, 7, 16, 7, 16, 17}},
	chat = {{2, 3, 18, 3, 18, 14, 9, 14, 4, 18, 4, 14, 2, 14, 2, 3},
		{5, 7, 15, 7}, {5, 10, 13, 10}},
	settings = {{2, 5, 18, 5}, {2, 10, 18, 10}, {2, 15, 18, 15}, {6, 3, 6, 7}, {14, 8, 14, 12}, {8, 13, 8, 17}},
	help = {{6, 6, 8, 3, 13, 3, 15, 5, 15, 8, 10, 11, 10, 13}, {10, 16, 10, 17}},
	classes = {{3, 5, 10, 9, 17, 5}, {3, 10, 10, 14, 17, 10}, {3, 15, 10, 19, 17, 15}},
	generic = {{4, 3, 16, 3, 16, 17, 4, 17, 4, 3}, {7, 7, 13, 7}, {7, 10, 13, 10}, {7, 13, 11, 13}}
}

local function DrawRailSymbol(symbol, x, y, size)
	local scale = size / 20

	for _, stroke in ipairs(symbol) do
		for i = 1, #stroke - 2, 2 do
			surface.DrawLine(x + stroke[i] * scale, y + stroke[i + 1] * scale,
				x + stroke[i + 2] * scale, y + stroke[i + 3] * scale)
		end
	end
end

-- Skills page ----------------------------------------------------------------

local function CreateSkills(_, container)
	local list = container:Add("DScrollPanel")
	list:Dock(FILL)

	local inset = palette.Scale(13)
	local barHeight = palette.Scale(6)

	-- Sort by what the player actually sees, not by the raw phrase key.
	local sorted = {}
	for key, attribute in pairs(ix.attributes.list) do
		sorted[#sorted + 1] = {key = key, attribute = attribute, name = L(attribute.name)}
	end

	table.sort(sorted, function(a, b)
		return a.name < b.name
	end)

	for _, entry in ipairs(sorted) do
		local key, attribute, name = entry.key, entry.attribute, entry.name

		local row = list:Add("DPanel")
		row:Dock(TOP)
		row:SetTall(palette.Scale(71))
		row:DockMargin(0, 0, 0, palette.Scale(6))

		if attribute.description then
			row:SetTooltip(L(attribute.description))
		end

		row.Paint = function(_, width, height)
			surface.SetDrawColor(palette.panel)
			surface.DrawRect(0, 0, width, height)

			local character = LocalPlayer():GetCharacter()
			if not character then
				return
			end

			local maximum = math.max(attribute.maxValue or ix.config.Get("maxAttributes", 100), 1)
			local value = character:GetAttribute(key, 0)
			local track = math.max(0, width - inset * 2)
			local barY = height - inset - barHeight

			draw.SimpleText(name, "ixCampaignLabel", inset, inset, palette.text)
			draw.SimpleText(string.format("%g / %g", value, maximum), "ixCampaignSmall",
				width - inset, inset, palette.muted, TEXT_ALIGN_RIGHT)

			surface.SetDrawColor(palette.line)
			surface.DrawRect(inset, barY, track, barHeight)
			surface.SetDrawColor(palette.accent)
			surface.DrawRect(inset, barY, track * math.Clamp(value / maximum, 0, 1), barHeight)
		end
	end
end

-- Menu panel -----------------------------------------------------------------

DEFINE_BASECLASS("EditablePanel")
local PANEL = {}
PANEL.PaintOverCampaignAction = true

function PANEL:Init()
	if IsValid(ix.gui.menu) then
		ix.gui.menu:Remove()
	end

	ix.gui.menu = self
	self.currentAlpha = 255
	self.noAnchor = CurTime() + 0.4
	self.anchorMode = true
	self.pages = {}
	self.railButtons = {}

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)

	self.character = self:Add("ixDossierCharacter")
	self.character.OnHEVSlotsChanged = function()
		local page = self.pages.inv
		local view = page and IsValid(page.panel) and page.panel.inventoryView
		if IsValid(view) then view:InvalidateLayout() end
	end
	self.character.OnEquipmentDragStarted = function()
		if hook.Run("CanPlayerViewInventory") ~= false then
			self:TransitionSubpanel("inv")
		end
	end
	self.character.OnEquipmentSelected = function(_, item, slot)
		local inventoryPage = self.pages.inv

		if item and inventoryPage and hook.Run("CanPlayerViewInventory") ~= false then
			self:TransitionSubpanel("inv")

			local view = IsValid(inventoryPage.panel) and inventoryPage.panel.inventoryView
			if IsValid(view) then
				view:SelectItem(item, slot)
			end
		end
	end
	self.character.GetPortraitGazePoint = function()
		local page = self.activePage
		local view = page and page.name == "inv" and IsValid(page.panel) and page.panel.inventoryView

		if IsValid(view) then
			return view:GetSelectedItemPosition()
		end
	end

	self:PopulateTabs()
	self:PerformLayout(self:GetWide(), self:GetTall())
	self:MakePopup()
	self:SetAlpha(0)
	self:AlphaTo(255, 0.12, 0)
	self:TransitionSubpanel(ix.gui.lastCampaignMenuTab or self.defaultTab)

	-- The remembered tab may no longer exist (different character, permissions).
	if not self.activePage then
		self:TransitionSubpanel(self.defaultTab)
	end
end

function PANEL:AddRailButton(name, text, callback, utility)
	local button = self:Add("ixMenuButton")
	local path = railIcons[name]
	local icon = path and palette.GetMaterial(path)
	local symbol = symbols[name] or symbols.generic
	local iconScale = name == "help" and 0.45 or 0.64

	button:SetText("")
	button:SetTooltip(text)
	button:SetCursor("hand")
	palette.SetButtonAction(button, function(panel)
		panel.pressedUntil = RealTime() + 0.12
		return callback(panel)
	end)

	button.Paint = function(panel, width, height)
		local active = self.activePage and self.activePage.root == name
		local size = math.max(1, math.floor(math.min(width, height) * iconScale))
		local x = math.floor((width - size) * 0.5)
		local y = math.floor((height - size) * 0.5)

		local highlighted = active or panel:IsHovered() or (panel.pressedUntil or 0) > RealTime()
		palette.DrawTile(0, 0, width, height, highlighted and ix.campaignInventory.slotHoverColor or railColor)
		surface.SetDrawColor(palette.text)

		if icon then
			surface.SetMaterial(icon)
			surface.DrawTexturedRect(x, y, size, size)
		else
			DrawRailSymbol(symbol, x, y, size)
		end
	end

	self.railButtons[#self.railButtons + 1] = {button = button, utility = utility}
	return button
end

function PANEL:AddPage(name, info, root, label)
	local page = {
		name = name,
		info = info,
		root = root or name,
		label = label or L(name)
	}

	self.pages[name] = page
	return page
end

function PANEL:PopulateTabs()
	local tabs = {}
	hook.Run("CreateMenuButtons", tabs)
	tabs.keys = nil
	tabs.skills = {Create = CreateSkills}

	-- Helix allows a tab to be a bare function(container); normalise it to a table.
	local function EnsureTable(name)
		local tab = tabs[name]

		if isfunction(tab) then
			local create = tab
			tab = {Create = function(_, container) create(container) end}
			tabs[name] = tab
		end

		return tab
	end

	local function MoveToSection(root, name)
		local section = tabs[name]
		if not tabs[root] or not section then
			return
		end

		local tab = EnsureTable(root)
		tab.Sections = tab.Sections or {}
		tab.Sections[name] = section
		tabs[name] = nil
	end

	MoveToSection("skills", "you")
	MoveToSection("skills", "classes")

	if tabs.settings then
		local config = tabs.config
		local characters = tabs.characters

		MoveToSection("settings", "config")
		MoveToSection("settings", "characters")

		-- Fetch after the moves: EnsureTable may have replaced the original entry.
		local settings = EnsureTable("settings")
		settings.Sections = settings.Sections or {}

		if istable(config) and config.Sections then
			for name, section in pairs(config.Sections) do
				settings.Sections[name] = section
			end
		end

		if not characters then
			local create = settings.Create

			settings.Create = function(info, container)
				local switcher = container:Add("ixMenuButton")
				switcher:SetText(L("characters"))
				switcher:Dock(BOTTOM)
				switcher:DockMargin(0, palette.Scale(8), 0, 0)
				switcher:SetTall(palette.Scale(36))
				palette.SetButtonAction(switcher, function()
					self:Remove()
					vgui.Create("ixCharMenu")
				end)

				if create then
					create(info, container)
				end
			end
		end
	end

	if tabs.inv and hook.Run("CanPlayerViewInventory") ~= false then
		tabs.inv = {
			bDefault = true,
			Create = function(_, container)
				container.inventoryView = container:Add("ixSchemaInventoryView")
				container.inventoryView.characterDossier = self.character
				container.inventoryView:Dock(FILL)
			end,
			OnSelected = function(_, container)
				container.inventoryView:SetMenuActive(true)
			end,
			OnDeselected = function(_, container)
				container.inventoryView:SetMenuActive(false)
			end
		}
	else
		tabs.inv = nil
	end

	local function AddTab(name, utility)
		local info = tabs[name]
		if not info then
			return
		end

		local page = self:AddPage(name, info)
		local button = self:AddRailButton(name, page.label, function()
			self:TransitionSubpanel(name)
		end, utility)

		if not self.defaultTab or (istable(info) and info.bDefault) then
			self.defaultTab = name
		end

		if istable(info) then
			if info.PopulateTabButton then
				local paint = button.Paint
				info:PopulateTabButton(button)
				button.Paint = paint
			end

			if info.Sections and next(info.Sections) then
				page.sections = {page}

				for section, sectionInfo in SortedPairs(info.Sections) do
					local entry = self:AddPage(name .. "/" .. section, sectionInfo, name, L(section))
					page.sections[#page.sections + 1] = entry
					entry.sections = page.sections
				end
			end
		end

		tabs[name] = nil
	end

	for _, name in ipairs(tabOrder) do
		AddTab(name)
	end

	for name in SortedPairs(tabs) do
		if not table.HasValue(utilityOrder, name) then
			AddTab(name)
		end
	end

	for _, name in ipairs(utilityOrder) do
		if name == "chat" and not tabs.chat and IsValid(ix.gui.chat) then
			self:AddRailButton("chat", L("chat"), function()
				if IsValid(ix.gui.chat) then
					self:Remove()
					ix.gui.chat:SetActive(true)
				end
			end, true)
		else
			AddTab(name, true)
		end
	end

	self:CreateCloseButton()
end

function PANEL:CreateCloseButton()
	local closeText = L("close"):utf8upper()
	local size = palette.ReferenceSize

	self.close = self:Add("DButton")
	self.close:SetText("")
	self.close:SetTooltip(L("close"))
	self.close:SetCursor("hand")
	palette.SetButtonAction(self.close, function()
		self:Remove()
	end)

	self.close.Paint = function(panel, width, height)
		local tone = panel:IsHovered() and palette.accent or palette.muted
		local center = height * 0.5

		draw.SimpleText(closeText, "ixCampaignMeterText", width - size(10), center,
			tone, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

		surface.SetDrawColor(tone)
		surface.DrawLine(width - size(7), center - size(2), width - size(3), center + size(2))
		surface.DrawLine(width - size(3), center - size(2), width - size(7), center + size(2))
	end
end

-- Pages ----------------------------------------------------------------------

function PANEL:GetActiveTab()
	return self.activePage and self.activePage.name
end

function PANEL:GetActiveSubpanel()
	return self.activePage and self.activePage.panel
end

-- Helix's character tab calls this on selection. The portrait is rendered in the
-- left column throughout this menu, so it can leave the world camera in place.
function PANEL:SetCharacterOverview()
end

function PANEL:GetCharacterOverview()
	return false
end

function PANEL:GetStandardSubpanelSize()
	local area = self.pageArea
	return area.width, area.height
end

local function CallPageHook(page, name)
	local info = page.info

	if istable(info) and info[name] then
		info[name](info, page.panel)
	end
end

function PANEL:TransitionSubpanel(name)
	local page = self.pages[name]

	if not page or page == self.activePage then
		return
	end

	local previous = self.activePage
	self.activePage = page

	if previous then
		if IsValid(previous.panel) then
			CallPageHook(previous, "OnDeselected")
			previous.panel:SetVisible(false)
		end

		if IsValid(previous.header) then
			previous.header:SetVisible(false)
		end

		LocalPlayer():EmitSound("Helix.Whoosh")
	end

	if not IsValid(page.panel) then
		self:CreatePage(page)
	end

	page.panel:SetVisible(true)

	if IsValid(page.header) then
		page.header:SetVisible(true)
	end

	CallPageHook(page, "OnSelected")
	ix.gui.lastCampaignMenuTab = name
end

function PANEL:LayoutPage(page)
	local area = self.pageArea
	local inset = IsValid(page.header) and (page.header:GetTall() + area.gap) or 0

	if IsValid(page.header) then
		page.header:SetPos(area.x, area.y)
		page.header:SetWide(area.width)
	end

	local top = page.name == "inv" and palette.ReferenceSize(5) or area.y
	page.panel:SetPos(area.x, top + inset)
	page.panel:SetSize(area.width, math.max(1, area.y + area.height - top - inset))
end

function PANEL:CreateHeader(page)
	local gap = self.pageArea.gap
	local header = self:Add("DPanel")
	local title = page.label:utf8upper()

	header:SetTall(math.max(29, gap * 3))
	header.Paint = function(_, width, height)
		surface.SetDrawColor(palette.line)
		surface.DrawRect(0, height - 1, width, 1)

		if not page.sections then
			draw.SimpleText(title, "ixCampaignHeading", 1, height * 0.5,
				palette.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
	end

	surface.SetFont("ixCampaignLabel")

	for _, section in ipairs(page.sections or {}) do
		local label = section.label:utf8upper()
		local button = header:Add("DButton")

		button:SetText("")
		button:SetCursor("hand")
		button:Dock(LEFT)
		button:DockMargin(0, 0, gap, 2)
		button:SetWide(surface.GetTextSize(label) + palette.Scale(30))
		palette.SetButtonAction(button, function()
			self:TransitionSubpanel(section.name)
		end)

		button.Paint = function(control, width, height)
			local active = section == self.activePage

			surface.SetDrawColor(control:IsHovered() and sectionHover or railColor)
			surface.DrawRect(0, 0, width, height)
			draw.SimpleText(label, "ixCampaignLabel", width * 0.5, height * 0.5,
				active and palette.accent or palette.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
	end

	return header
end

function PANEL:CreatePage(page)
	local panel = self:Add("ixSubpanel")
	page.panel = panel
	panel.subpanelName = page.name
	panel.info = page.info

	if page.name ~= "inv" then
		page.header = self:CreateHeader(page)
	else
		panel.OnMousePressed = Schema.PressInventoryBackground
	end

	self:LayoutPage(page)

	local info = page.info

	if istable(info) and info.Create then
		info:Create(panel)
	elseif isfunction(info) then
		info(panel)
	end

	hook.Run("MenuSubpanelCreated", page.name, panel)
end

-- Layout and painting --------------------------------------------------------

function PANEL:PerformLayout(width, height)
	if not IsValid(self.character) or not IsValid(self.close) then
		return
	end

	local ref = palette.ReferenceSize
	local gap = ref(5)
	local inset = ref(5)
	local railGap = ref(2)
	local columnWidth = math.min(ref(280), math.floor(width * 0.35))
	local top = ref(29)
	local railSize = math.min(palette.SquareSize(), math.max(1,
		math.floor((height - top - inset) / math.max(#self.railButtons, 1)) - railGap))
	local railX = width - inset - railSize

	self.character:SetPos(inset, inset)
	self.character:SetSize(columnWidth, height - inset * 2)
	self.close:SetPos(width - inset - ref(51), ref(2))
	self.close:SetSize(ref(51), ref(12))

	local lowerCount = 0
	for _, entry in ipairs(self.railButtons) do
		if entry.utility then
			lowerCount = lowerCount + 1
		end
	end

	-- Regular tabs stack from the top, utility tabs stack up from the bottom.
	local upperY = top
	local lowerY = height - inset - lowerCount * (railSize + railGap) + railGap

	for _, entry in ipairs(self.railButtons) do
		entry.button:SetSize(railSize, railSize)

		if entry.utility then
			entry.button:SetPos(railX, lowerY)
			lowerY = lowerY + railSize + railGap
		else
			entry.button:SetPos(railX, upperY)
			upperY = upperY + railSize + railGap
		end
	end

	local x = inset + columnWidth + gap
	local pageTop = ref(8)

	self.pageArea = {
		x = x,
		y = pageTop,
		width = math.max(1, railX - gap - x),
		height = height - pageTop - inset,
		gap = gap
	}

	for _, page in pairs(self.pages) do
		if IsValid(page.panel) then
			self:LayoutPage(page)
		end
	end
end

function PANEL:Paint(width, height)
	ix.util.DrawBlur(self, 4)
	surface.SetDrawColor(backdrop)
	surface.DrawRect(0, 0, width, height)
end

function PANEL:PaintOver(width, height)
	if Schema.DrawCampaignAction and not IsValid(ix.gui.deathScreen) then
		Schema:DrawCampaignAction(width, height, true)
	end
end

function PANEL:OnMousePressed(code)
	Schema:PressInventoryBackground(code)
end

function PANEL:OnKeyCodePressed(key)
	self.noAnchor = CurTime() + 0.5

	if key == KEY_TAB or (key == KEY_ESCAPE and ix.option.Get("escCloseMenu", false)) then
		self:Remove()
	end
end

function PANEL:Think()
	Schema:ThinkInventoryShortcuts(self)

	if self:GetWide() ~= ScrW() or self:GetTall() ~= ScrH() then
		self:SetSize(ScrW(), ScrH())
	end

	local tabDown = input.IsKeyDown(KEY_TAB)

	if tabDown and self.anchorMode and self.noAnchor < CurTime() then
		self.anchorMode = false
		surface.PlaySound("buttons/lightswitch2.wav")
	end

	local pause = gui.IsGameUIVisible()
	local client = LocalPlayer()
	local released = not self.anchorMode and not tabDown and not IsValid(ix.gui.clothingColorEditor)

	if released or pause or not IsValid(client) or not client:GetCharacter() then
		self:Remove()

		if pause and ix.option.Get("escCloseMenu", false) then
			gui.HideGameUI()
		end
	end
end

function PANEL:Remove()
	if self.bClosing then
		return
	end

	self.bClosing = true
	Schema:ClearInventoryShortcutCursor()
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)

	local page = self:GetActiveSubpanel()
	if IsValid(page) and IsValid(page.inventoryView) then
		page.inventoryView:SetMenuActive(false)
	end

	if ix.gui.menu == self then
		ix.gui.menu = nil
		CloseDermaMenus()
		gui.EnableScreenClicker(false)
	end

	BaseClass.Remove(self)
end

function PANEL:OnRemove()
	if ix.gui.menu == self then
		ix.gui.menu = nil
	end
end

vgui.Register("ixCampaignMenu", PANEL, "EditablePanel")

function Schema:ScoreboardShow()
	if IsValid(ix.gui.menu) or IsValid(ix.gui.openedStorage) then
		return true
	end

	local client = LocalPlayer()

	if IsValid(client) and client:GetCharacter() then
		vgui.Create("ixCampaignMenu")
		return true
	end
end
