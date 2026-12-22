local action = {}
local card = Color(12, 12, 13, 208)
local border = Color(65, 59, 62, 138)
local track = Color(67, 65, 66, 225)
local actionRing = Material("effects/action_ring.png", "smooth")
local holdCompleteDisplayTime = 0.15
local deathPromptColor = Color(156, 153, 153)

local function LoadDeathPromptFont()
	surface.CreateFont("ixNearDeathCountdown", {
		font = "Segoe UI",
		size = math.max(12, math.Round(15 * ScrH() / 1080)),
		weight = 500,
		italic = true
	})
end

LoadDeathPromptFont()
hook.Add("OnScreenSizeChanged", "ixCampaignDeathPrompt", LoadDeathPromptFont)

function ix.util.DrawDeathPrompt(text, x, y)
	return draw.SimpleText(text, "ixNearDeathCountdown", x, y, deathPromptColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
end

function ix.util.UpdateEnterHold(state, now, duration, inputBlocked)
	if (state.holdCompletedAt) then return now >= state.holdCompletedAt + holdCompleteDisplayTime end

	local key = input.IsKeyDown(KEY_ENTER) and KEY_ENTER or input.IsKeyDown(KEY_PAD_ENTER) and KEY_PAD_ENTER
	if (inputBlocked or not system.HasFocus() or gui.IsGameUIVisible() or gui.IsConsoleVisible()) then
		state.holdArmed = false
		state.holdStarted = nil
	elseif (not key) then
		state.holdArmed = true
		state.holdStarted = nil
	elseif (state.holdArmed and (not state.holdStarted or state.holdKey ~= key)) then
		state.holdKey = key
		state.holdStarted = now
	end
	if (state.holdStarted and now - state.holdStarted >= duration) then
		state.holdCompletedAt = now
	end
	return false
end

function ix.util.DrawActionRing(x, y, size, progress)
	if (not progress) then return end

	surface.SetMaterial(actionRing)
	surface.SetDrawColor(255, 255, 255, 255)
	local rotation = -360 * math.Clamp(progress, 0, 1)
	surface.DrawTexturedRectRotated(x + size / 2, y + size / 2, size, size, rotation)
end

function Schema:DrawCampaignAction(width, height, inMenu)
	local palette = ix.campaignMenu
	if (not palette) then return end

	local start, finish, text = ix.bar.actionStart, ix.bar.actionEnd, ix.bar.actionText
	local now, realTime = CurTime(), RealTime()
	if (finish <= now) then
		local client = LocalPlayer()
		local progress = IsValid(client) and client:GetLocalVar("equipmentProgress")
		if (progress and (progress.finish > now or progress.finish == action.finish)) then
			start, finish, text = progress.start, progress.finish, progress.text
		end
	end
	local active = finish > now and finish > start
	local opacity
	local anchor = inMenu and 409 / 480 or 347 / 480

	if (active) then
		if (action.start != start or action.finish != finish) then
			action.start, action.finish = start, finish
			action.appearedAt = realTime
			action.anchor = anchor
			action.cardAlpha = inMenu and 1 or 0
		end

		action.text = text
		action.fraction = math.Clamp((now - start) / (finish - start), 0, 1)
		action.remaining = math.max(0, math.ceil((finish - now) * 100))
		action.fadeAt = nil
		opacity = math.Clamp((realTime - action.appearedAt) / 0.12, 0, 1)
	else
		if (not action.text) then return end
		action.fadeAt = action.fadeAt or realTime
		opacity = 1 - math.Clamp((realTime - action.fadeAt) / 0.16, 0, 1)
		if (opacity == 0) then
			action.text = nil
			return
		end
		if (finish == action.finish and now >= finish) then
			action.fraction = 1
			action.remaining = 0
		end
	end

	local blend = math.min(1, RealFrameTime() * 12)
	action.anchor = Lerp(blend, action.anchor, anchor)
	action.cardAlpha = Lerp(blend, action.cardAlpha, inMenu and 1 or 0)
	local size = palette.ReferenceSize
	local trackWidth = size(218)
	local trackHeight = size(4)
	local x = math.floor((width - trackWidth) * 0.5)
	local y = math.Round(height * action.anchor)
	local cardX, cardY = x - size(11), y - size(21)
	local cardAlpha = opacity * action.cardAlpha

	if (cardAlpha > 0.01) then
		surface.SetDrawColor(card.r, card.g, card.b, card.a * cardAlpha)
		surface.DrawRect(cardX, cardY, size(240), size(55))
		surface.SetDrawColor(border.r, border.g, border.b, border.a * cardAlpha)
		surface.DrawOutlinedRect(cardX, cardY, size(240), size(55))
	end

	palette.DrawTile(x, y, trackWidth, trackHeight, ColorAlpha(track, track.a * opacity))
	palette.DrawTile(x, y, math.Round(trackWidth * action.fraction), trackHeight,
		ColorAlpha(self.campaignHealthColor, 255 * opacity))

	local remaining = action.remaining
	local timeText = string.format("%02d:%02d:%02d", math.floor(remaining / 6000),
		math.floor(remaining / 100) % 60, remaining % 100)
	local font = "ixCampaignMeterText"
	local textY = y - size(3)
	local timeWidth = draw.SimpleText(timeText, font, x + trackWidth, textY,
		ColorAlpha(palette.muted, 255 * opacity), TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
	render.SetScissorRect(x, textY - size(20), x + trackWidth - timeWidth - size(5), textY, true)
	draw.SimpleText(action.text, font, x, textY, ColorAlpha(palette.text, 255 * opacity),
		TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
	render.SetScissorRect(0, 0, 0, 0, false)
end

function Schema:DrawActionBar()
	if (IsValid(ix.gui.deathScreen)) then return end
	if (not IsValid(ix.gui.menu) or not ix.gui.menu.PaintOverCampaignAction) then
		self:DrawCampaignAction(ScrW(), ScrH(), false)
	end
	return true
end
