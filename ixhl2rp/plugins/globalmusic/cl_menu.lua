local PLUGIN = PLUGIN
local timelineBackground = Color(43, 46, 51)
local timelineAccent = Color(111, 171, 211)
local modes = PLUGIN.musicModes
local modeLabels = {
	[modes.single] = "Play one track",
	[modes.loopTrack] = "Loop track",
	[modes.folder] = "Play folder",
	[modes.loopFolder] = "Loop folder"
}

local function FormatTime(seconds)
	seconds = math.floor(seconds)
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function ParseTime(text)
	text = string.Trim(text)
	local minutes, seconds = text:match("^(%d+):(%d+%.?%d*)$")
	if (minutes and tonumber(seconds) < 60) then
		return tonumber(minutes) * 60 + tonumber(seconds)
	end
	return tonumber(text)
end

local function AddButton(parent, label, width, callback)
	local button = vgui.Create("DButton", parent)
	button:Dock(LEFT)
	button:DockMargin(0, 0, 6, 0)
	button:SetWide(width)
	button:SetText(label)
	button.DoClick = callback
	return button
end

local function EnableTextEntry(entry)
	entry:SetEditable(true)

	local onMousePressed = entry.OnMousePressed
	entry.OnMousePressed = function(panel, button)
		onMousePressed(panel, button)
		if (button == MOUSE_LEFT and panel:IsEnabled()) then
			panel:RequestFocus()
		end
	end
end

function PLUGIN:ShowMusicPlayer()
	if (not IsValid(g_ContextMenu)) then return end
	if (IsValid(self.musicFrame)) then self.musicFrame:Remove() end

	-- The context menu provides visibility, cursor input, and keyboard focus for child text fields.
	local frame = vgui.Create("DFrame", g_ContextMenu)
	self.musicFrame = frame
	local width, height = math.min(720, ScrW() - 32), math.min(530, ScrH() - 32)
	frame:SetTitle("")
	frame:SetSize(width, height)
	frame:SetSizable(true)
	frame:SetMinWidth(math.min(420, width))
	frame:SetMinHeight(math.min(270, height))
	frame:SetScreenLock(true)
	frame:DockPadding(5, 29, 5, 20)
	frame:SetPos(math.floor((ScrW() - width) * 0.5), math.floor((ScrH() - height) * 0.5))
	frame:SetFocusTopLevel(false)
	frame:MoveToFront()
	frame.PaintOver = function(_, w, h)
		surface.SetDrawColor(255, 255, 255, 140)
		surface.DrawLine(w - 13, h - 5, w - 5, h - 13)
		surface.DrawLine(w - 9, h - 5, w - 5, h - 9)
	end
	frame:SetMouseInputEnabled(true)
	frame:SetKeyboardInputEnabled(true)

	local search = vgui.Create("DTextEntry", frame)
	search:Dock(TOP)
	search:DockMargin(0, 4, 0, 6)
	search:SetTall(28)
	search:SetPlaceholderText("Search tracks or folders")
	search:SetUpdateOnType(true)
	EnableTextEntry(search)

	local controls = vgui.Create("DPanel", frame)
	controls:Dock(BOTTOM)
	controls:DockMargin(0, 8, 0, 0)
	controls:SetTall(114)
	controls:SetPaintBackground(false)
	controls:SetMouseInputEnabled(true)
	controls:SetKeyboardInputEnabled(true)

	local tree = vgui.Create("DTree", frame)
	tree:Dock(FILL)
	tree:SetLineHeight(22)

	local folderNodes = {}
	local trackNodes = {}
	local expandedFolders = {}
	local filtering = false

	local keepContextOpen = false

	local function KeepContextOpen()
		if (keepContextOpen) then return end
		keepContextOpen = true
		frame:GetParent():SetHangOpen(true)
	end

	local function FilterTracks(text)
		local previous = tree:GetSelectedItem()
		local selected = IsValid(previous) and previous.track
		local filter = string.lower(string.Trim(text))
		if (not filtering) then
			for path, folder in pairs(folderNodes) do
				expandedFolders[path] = folder:GetExpanded()
			end
		end
		filtering = filter ~= ""
		tree:SetSelectedItem(nil)
		tree:Clear()
		folderNodes = {}
		trackNodes = {}

		local matches = {}
		for _, track in ipairs(self.musicLibrary) do
			if (string.find(string.lower(track), filter, 1, true)) then
				local parent, path = tree, ""
				for name in track:gmatch("([^/]+)/") do
					path = path .. name .. "/"
					local folder = folderNodes[path]
					if (not folder) then
						folder = parent:AddNode(name)
						folderNodes[path] = folder
					end
					parent = folder
				end
				matches[#matches + 1] = {parent = parent, track = track}
			end
		end

		for path, folder in pairs(folderNodes) do
			folder:SetExpanded(filtering or expandedFolders[path] == true, true)
		end

		for _, match in ipairs(matches) do
			local track = match.track
			local node = match.parent:AddNode(string.GetFileFromFilename(track), "icon16/music.png")
			node.track = track
			trackNodes[track] = node
			node.Label:SetTooltip(track)
			node.DoClick = function()
				KeepContextOpen()
				return true
			end
			node.Label.DoDoubleClick = function()
				KeepContextOpen()
				tree:SetSelectedItem(node)
				self:RequestMusicTrack(track)
			end
		end
		if (trackNodes[selected]) then tree:SetSelectedItem(trackNodes[selected]) end
	end
	search.OnValueChange = function(_, text) FilterTracks(text) end
	FilterTracks("")

	local status = vgui.Create("DLabel", controls)
	status:Dock(TOP)
	status:SetTall(20)

	local timeline = vgui.Create("DButton", controls)
	timeline:Dock(TOP)
	timeline:DockMargin(0, 5, 0, 6)
	timeline:SetTall(14)
	timeline:SetText("")
	timeline:SetTooltip("Click to seek")
	timeline.Paint = function(panel, w, h)
		draw.RoundedBox(4, 0, 0, w, h, timelineBackground)
		local fraction = panel.fraction or 0
		if (fraction > 0) then
			draw.RoundedBox(4, 0, 0, w * fraction, h, ix.config.Get("color", timelineAccent))
		end
	end
	timeline.DoClick = function(panel)
		local state = self.musicState
		if (not state.track) then return end
		local x = panel:CursorPos()
		self:SendMusicControl(self.actions.seek, math.Clamp(x / panel:GetWide(), 0, 1) * state.duration)
	end

	local buttons = vgui.Create("DPanel", controls)
	buttons:Dock(TOP)
	buttons:SetTall(28)
	buttons:SetPaintBackground(false)
	buttons:SetMouseInputEnabled(true)

	local play = AddButton(buttons, "Play selected", 92, function()
		local node = tree:GetSelectedItem()
		if (IsValid(node) and node.track) then self:RequestMusicTrack(node.track) end
	end)
	local pause = AddButton(buttons, "Pause", 72, function() self:SendMusicControl(self.actions.pause) end)
	local skip = AddButton(buttons, "Skip", 64, function()
		local state = self.musicState
		if (state.track and self:IsMusicFolderMode(self:GetMusicMode(state))) then
			self:SendMusicControl(self.actions.skip)
			return
		end
		local library = self.musicLibrary
		local current = table.KeyFromValue(library, state.track) or 0
		if (#library > 0) then self:RequestMusicTrack(library[current % #library + 1]) end
	end)
	skip:SetTooltip("Play the next track")
	local stop = AddButton(buttons, "Stop", 64, function() self:SendMusicControl(self.actions.stop) end)

	local seekRow = vgui.Create("DPanel", controls)
	seekRow:Dock(BOTTOM)
	seekRow:SetTall(25)
	seekRow:SetPaintBackground(false)
	seekRow:SetMouseInputEnabled(true)
	seekRow:SetKeyboardInputEnabled(true)

	local timeEntry = vgui.Create("DTextEntry", seekRow)
	timeEntry:Dock(LEFT)
	timeEntry:DockMargin(0, 0, 6, 0)
	timeEntry:SetWide(124)
	timeEntry:SetPlaceholderText("Seconds or m:ss")
	EnableTextEntry(timeEntry)
	local function SeekToEntry()
		if (not self.musicState.track) then return end
		local seconds = ParseTime(timeEntry:GetValue())
		if (seconds and seconds >= 0 and seconds < math.huge) then
			self:SendMusicControl(self.actions.seek, seconds)
		else
			LocalPlayer():Notify("Enter seconds or a time like 1:30.")
		end
	end
	timeEntry.OnEnter = SeekToEntry
	local seek = AddButton(seekRow, "Go to time", 86, SeekToEntry)

	local playbackMode = vgui.Create("DComboBox", seekRow)
	playbackMode:Dock(RIGHT)
	playbackMode:SetWide(152)
	playbackMode:SetSortItems(false)
	playbackMode:SetTooltip("Choose what plays when the current track ends")
	for mode = modes.single, modes.loopFolder do
		playbackMode:AddChoice(modeLabels[mode], mode)
	end
	playbackMode.OnSelect = function(_, _, _, mode) self:RequestMusicMode(mode) end

	local frameThink = frame.Think
	frame.Think = function(panel)
		frameThink(panel)
		local state = self.musicState
		local active = state.track ~= nil
		local position = active and self:GetMusicPosition(state) or 0
		local message
		if (self.playRequest and self.playRequest.checkingFolder) then
			local folder = self:GetMusicFolder(self.playRequest.track)
			message = "Preparing " .. (folder == "" and "sound/music/" or folder) .. "..."
		elseif (self.playRequest) then
			message = "Checking " .. self.playRequest.track .. "..."
		elseif (active) then
			message = string.format("%s  |  %s / %s  |  %s", state.paused and "Paused" or "Playing",
				FormatTime(position), FormatTime(state.duration), state.track)
			if (self.musicError) then message = self.musicError .. "  " .. message end
		else
			message = #self.musicLibrary == 0 and "No MP3, OGG, or WAV files found in sound/music." or "Nothing playing"
		end
		if (status:GetText() ~= message) then
			status:SetText(message)
			status:SetTooltip(message)
		end
		timeline.fraction = active and position / state.duration or 0
		timeline:SetEnabled(active)
		local selectedNode = tree:GetSelectedItem()
		play:SetEnabled(IsValid(selectedNode) and selectedNode.track ~= nil)
		pause:SetEnabled(active)
		pause:SetText(state.paused and "Resume" or "Pause")
		skip:SetEnabled(#self.musicLibrary > 0)
		stop:SetEnabled(active or self.playRequest ~= nil)
		local label = modeLabels[self.playRequest and self.playRequest.mode or self:GetMusicMode(state)]
		if (playbackMode:GetText() ~= label) then playbackMode:SetText(label) end
		seek:SetEnabled(active)
	end

	hook.Add("OnContextMenuOpen", frame, function(panel)
		if (keepContextOpen) then
			keepContextOpen = false
			panel:GetParent():SetHangOpen(false)
		end
	end)
	hook.Add("ContextMenuClosed", frame, function(panel)
		if (not panel:GetParent():IsVisible()) then
			keepContextOpen = false
			if (panel.Dragging or panel.Sizing) then panel:OnMouseReleased() end
		end
	end)
	frame.OnRemove = function(panel)
		local parent = panel:GetParent()
		if (keepContextOpen and IsValid(parent)) then parent:SetHangOpen(false) end
	end
end
