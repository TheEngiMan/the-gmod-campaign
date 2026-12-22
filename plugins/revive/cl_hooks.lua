local titleColor = Color(129, 53, 55)
local promptColor = Color(210, 204, 203)
local blessingIcon = Material("icons/symbol_rejuv.png", "smooth")
local fonts = {
	title = "ixNearDeathTitle",
	countdown = "ixNearDeathCountdown",
	prompt = "ixRevivePrompt"
}
local wasDowned = false
local giveUp

local function GetDownedUntil(client)
	return IsValid(client) and client:GetLocalVar("downedUntil", 0) or 0
end

local function GetBleedoutTimeLeft(client, deadline)
	return deadline - client:GetLocalVar("downedPausedAt", CurTime())
end

local function LoadFonts()
	local scale = ScrH() / 1080
	surface.CreateFont(fonts.title, {
		font = "Segoe UI",
		size = math.max(22, math.Round(40 * scale)),
		weight = 800
	})
	surface.CreateFont(fonts.prompt, {
		font = "Segoe UI",
		size = math.max(12, math.Round(15 * scale)),
		weight = 600
	})
end

LoadFonts()

function PLUGIN:OnScreenSizeChanged()
	LoadFonts()
end

local function FormatCountdown(remaining)
	local minutes = math.floor(remaining / 60)
	local seconds = remaining % 60
	local minuteText = minutes .. (minutes == 1 and " minute" or " minutes")
	local secondText = seconds .. (seconds == 1 and " second" or " seconds")
	if (minutes == 0) then return secondText .. " remaining..." end
	if (seconds == 0) then return minuteText .. " remaining..." end
	return minuteText .. " and " .. secondText .. " remaining..."
end

local function DrawBlessing(width, height, finish)
	local x, y = width * 0.5, height * 0.5
	local size = math.max(56, math.Round(height * 0.09))
	local gap = math.Round(size * 0.15)
	local seconds = math.max(0, math.ceil(finish - CurTime()))
	surface.SetMaterial(blessingIcon)
	surface.SetDrawColor(255, 255, 255, 255)
	surface.DrawTexturedRect(x - size * 0.5, y - size - gap, size, size)
	local _, titleHeight = draw.SimpleText("Being blessed by God...", fonts.title, x, y, color_white, TEXT_ALIGN_CENTER)
	local text = seconds > 0 and ("Reviving in " .. seconds .. (seconds == 1 and " second" or " seconds")) or "Reviving..."
	ix.util.DrawDeathPrompt(text, x, y + titleHeight)
end

function PLUGIN:HUDPaint()
	local client = LocalPlayer()
	if (not IsValid(client)) then return end

	local deadline = GetDownedUntil(client)
	local width, height = ScrW(), ScrH()
	local useKey = input.LookupBinding("+use")
	if (deadline > 0) then
		local blessingUntil = client:GetLocalVar("reviveBlessingUntil")
		if (blessingUntil) then
			DrawBlessing(width, height, blessingUntil)
			return
		end

		local remaining = math.max(0, math.ceil(GetBleedoutTimeLeft(client, deadline)))
		local pausedAt = client:GetLocalVar("downedPausedAt")
		local reviveText = pausedAt and "You are being helped up"
		local prompt, depleted
		if (remaining > 0) then
			local status = client:GetLocalVar("hevMedicalStatus")
			if (status == "engaging") then
				prompt = "ENGAGING MEDICAL SYSTEMS..."
			elseif (status == "depleted") then
				prompt = "STIMDOSE DEPLETED"
				depleted = true
			elseif (status == "ready" and useKey and not pausedAt) then
				prompt = "PRESS " .. useKey:upper() .. " TO ADMINISTER STIMDOSE"
			end
		end

		local hud = BlackMesaSuitsHUD
		if (hud and hud.DrawDownedStatus and hud.DrawDownedStatus(client, remaining, prompt, depleted, fonts, reviveText)) then return end

		local _, titleHeight = draw.SimpleText("NEAR DEATH", fonts.title, width * 0.5, height * 0.5,
			titleColor, TEXT_ALIGN_CENTER)
		local countdownY = height * 0.5 + titleHeight
		local _, countdownHeight = ix.util.DrawDeathPrompt(reviveText or FormatCountdown(remaining), width * 0.5, countdownY)
		if (prompt) then
			draw.SimpleText(prompt, fonts.prompt,
				width * 0.5, countdownY + countdownHeight + 8, depleted and titleColor or promptColor, TEXT_ALIGN_CENTER)
		end
		return
	end

	if (not useKey or not client:Alive() or not client:GetCharacter()
		or vgui.CursorVisible() or Schema:IsCameraViewActive()) then return end
	local trace = client:GetEyeTrace()
	if (IsValid(trace.Entity) and trace.Entity:GetNetVar("ixDownedBody", false)
		and client:GetShootPos():DistToSqr(trace.HitPos) <= 96 ^ 2
		and not client:IsRestricted() and not client:InVehicle() and client:GetLocalVar("ragdoll", 0) == 0) then
		local prompt = trace.Entity:GetNetVar("ixBeingRevived", false) and "Revive in progress"
			or "Hold " .. useKey:upper() .. " to revive"
		draw.SimpleText(prompt, fonts.prompt,
			width * 0.5, height * 0.57, promptColor, TEXT_ALIGN_CENTER)
	end
end

function PLUGIN:PlayerBindPress(client, bind, pressed)
	local deadline = GetDownedUntil(client)
	if (deadline <= 0) then return end

	bind = bind:lower()
	if (bind == "+use") then
		if (pressed and deadline > CurTime() and not client:GetLocalVar("downedPausedAt")
			and client:GetLocalVar("hevMedicalStatus") == "ready") then
			net.Start("ixHEVSelfRevive")
			net.SendToServer()
		end
		return true
	end

	if (bind:match("^slot%d") or bind == "invnext" or bind == "invprev" or bind == "lastinv") then
		return true
	end
end

function PLUGIN:CreateMove(command)
	if (GetDownedUntil(LocalPlayer()) <= 0) then return end
	command:ClearButtons()
	command:ClearMovement()
end

local function SendGiveUp(deadline, completed)
	net.Start("ixReviveGiveUp")
		net.WriteDouble(deadline)
		net.WriteBool(completed)
	net.SendToServer()
end

function PLUGIN:DrawOverlay()
	local client = LocalPlayer()
	local now = CurTime()
	if (not giveUp or GetDownedUntil(client) ~= giveUp.deadline or GetBleedoutTimeLeft(client, giveUp.deadline) <= 0
		or gui.IsGameUIVisible() or gui.IsConsoleVisible()) then return end

	local height = ScrH()
	local size = math.max(42, math.floor(height * 0.1))
	local x, y = ScrW() * 0.5, height * 0.88
	local progress = giveUp.holdStarted and (now - giveUp.holdStarted) / self.giveUpHoldTime
	ix.util.DrawActionRing(x - size / 2, y - size - 8, size, progress)
	ix.util.DrawDeathPrompt("Hold Enter to give up", x, y)
end

function PLUGIN:Think()
	local client = LocalPlayer()
	local deadline = GetDownedUntil(client)
	if (deadline <= 0 or not client:Alive()) then
		wasDowned = false
		giveUp = nil
		return
	end

	if (not wasDowned) then
		wasDowned = true
		CloseDermaMenus()
		RunConsoleCommand("-menu")
		RunConsoleCommand("-menu_context")
		timer.Remove("ixItemUse")
		client.ixInteractionTarget = nil
		client.ixInteractionStartTime = nil
	end

	if (IsValid(ix.gui.menu)) then ix.gui.menu:Remove() end
	if (IsValid(ix.gui.openedStorage)) then ix.gui.openedStorage:Remove() end
	if (IsValid(ix.menu.panel)) then ix.menu.panel:Remove() end
	local characterMenu = ix.gui.characterMenu
	if (IsValid(characterMenu) and not characterMenu:IsClosing()) then characterMenu:Close(true) end

	local now = CurTime()
	if (GetBleedoutTimeLeft(client, deadline) <= 0) then return end
	if (not giveUp or giveUp.deadline ~= deadline) then giveUp = {deadline = deadline} end
	if (giveUp.holdCompletedAt) then return end

	local started, key = giveUp.holdStarted, giveUp.holdKey
	ix.util.UpdateEnterHold(giveUp, now, self.giveUpHoldTime, IsValid(vgui.GetKeyboardFocus()))
	if (giveUp.holdStarted and (giveUp.holdStarted ~= started or giveUp.holdKey ~= key)) then
		SendGiveUp(deadline, false)
	end
	if (giveUp.holdCompletedAt) then SendGiveUp(deadline, true) end
end

function PLUGIN:ScoreboardShow()
	if (GetDownedUntil(LocalPlayer()) > 0) then return true end
end

function PLUGIN:CanPlayerViewInventory()
	if (GetDownedUntil(LocalPlayer()) > 0) then return false end
end

function PLUGIN:SpawnMenuOpen()
	if (GetDownedUntil(LocalPlayer()) > 0) then return false end
end

function PLUGIN:ContextMenuOpen()
	if (GetDownedUntil(LocalPlayer()) > 0) then return false end
end

function PLUGIN:ShowEntityMenu()
	if (GetDownedUntil(LocalPlayer()) > 0) then return false end
end

function PLUGIN:ShouldPopulateEntityInfo()
	if (GetDownedUntil(LocalPlayer()) > 0) then return false end
end

function PLUGIN:ShouldHideBars()
	if (GetDownedUntil(LocalPlayer()) > 0) then return true end
end

function PLUGIN:ShouldDrawCrosshair()
	if (GetDownedUntil(LocalPlayer()) > 0) then return false end
end

function PLUGIN:CanDrawAmmoHUD()
	if (GetDownedUntil(LocalPlayer()) > 0) then return false end
end
