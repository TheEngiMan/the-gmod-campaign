do
	local speakerIcon = Material("mrp/hud/speakericon.png", "smooth")
	local voiceIcon = Material("voice/icntlk_pl")
	if (not speakerIcon:IsError() and not voiceIcon:IsError()) then
		voiceIcon:SetTexture("$basetexture", speakerIcon:GetTexture("$basetexture"))
	end
end

local PANEL = {}
local cameraDirection = Vector(1, 0.32, 0.08)
local defaultPlayerColor = Vector(1, 1, 1)

function PANEL:Init()
	self:SetFOV(32)
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
end

function PANEL:LayoutEntity()
	-- Keep the portrait still while the speaker is talking.
end

function PANEL:PreDrawModel()
	-- DModelPanel does not inherit the voice row's alpha when drawing the model.
	render.SetBlend(self:GetParent():GetAlpha() / 255)
end

function PANEL:PostDrawModel()
	render.SetBlend(1)
end

function PANEL:SetPlayer(client)
	local model = IsValid(client) and client:GetModel()
	local entity = self:GetEntity()
	if (not model or model == "") then
		if (IsValid(entity)) then
			entity:Remove()
			self:SetEntity(nil)
		end
		self.speaker = nil
		return
	end

	local now = RealTime()
	if (self.speaker == client and self.speakerModel == model and now < self.nextSync) then
		return
	end
	self.speaker = client
	self.speakerModel = model
	self.nextSync = now + 0.15

	if (not IsValid(entity) or entity:GetModel() ~= model) then
		self:SetModel(model)
		entity = self:GetEntity()
		if (not IsValid(entity)) then return end

		local sequence = entity:SelectWeightedSequence(ACT_IDLE)
		entity:ResetSequence(math.max(sequence, 0))
		entity:SetupBones()
		entity.GetPlayerColor = function()
			return IsValid(self.speaker) and self.speaker:GetPlayerColor() or defaultPlayerColor
		end

		local mins, maxs = entity:GetModelBounds()
		local size = maxs - mins
		local focus = (mins + maxs) * 0.5
		local distance = math.max(size.x, size.y, size.z, 8) * 2
		local eyesIndex = entity:LookupAttachment("eyes")
		local eyes = eyesIndex > 0 and entity:GetAttachment(eyesIndex)
		local head = not eyes and entity:LookupBone("ValveBiped.Bip01_Head1")
		local headMatrix = head and entity:GetBoneMatrix(head)
		if (eyes or headMatrix) then
			focus = eyes and eyes.Pos - Vector(0, 0, 2) or headMatrix:GetTranslation() + Vector(0, 0, 2)
			distance = math.max(size.z * 0.38, 23)
		end
		self:SetLookAt(focus)
		self:SetCamPos(focus + cameraDirection * distance)
	end

	local tint = client:GetColor()
	self:SetColor(Color(tint.r, tint.g, tint.b))
	entity:SetSkin(client:GetSkin())
	entity:SetMaterial(client:GetMaterial())
	for index = 0, entity:GetNumBodyGroups() - 1 do
		entity:SetBodygroup(index, client:GetBodygroup(index))
	end
	for index = 0, #entity:GetMaterials() - 1 do
		entity:SetSubMaterial(index, client:GetSubMaterial(index) or "")
	end
	if (Schema.GetProxyColor and Schema.SetProxyColor) then
		for proxy in pairs(Schema.matproxynames or {}) do
			Schema:SetProxyColor(entity, proxy, Schema:GetProxyColor(client, proxy))
		end
	end
end

vgui.Register("ixCampaignVoicePortrait", PANEL, "DModelPanel")

local voiceNotify = vgui.GetControlTable("VoiceNotify")
if (not voiceNotify) then return end

-- Restore the stock fade when reloading a client that ran the old override.
if (voiceNotify.ixCampaignOriginalFadeOut) then
	voiceNotify.FadeOut = voiceNotify.ixCampaignOriginalFadeOut
	voiceNotify.ixCampaignOriginalFadeOut = nil
end

-- Keep the stock voice row and supply its Avatar:SetPlayer interface.
local originalInit = voiceNotify.ixCampaignOriginalInit or voiceNotify.Init
voiceNotify.ixCampaignOriginalInit = originalInit
function voiceNotify:Init()
	originalInit(self)
	local avatar = self.Avatar
	local width, height = avatar:GetSize()
	avatar:SetVisible(false)
	avatar:Remove()

	self.Avatar = vgui.Create("ixCampaignVoicePortrait", self)
	self.Avatar:Dock(LEFT)
	self.Avatar:SetSize(width, height)
end
