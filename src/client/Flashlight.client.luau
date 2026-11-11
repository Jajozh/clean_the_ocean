-- PROTOTYPE: SpotLight от головы по взгляду камеры + видимый в воде луч: две ленты Beam с мягкой текстурой.
-- Освещение мира от фонаря не зависит: только SpotLight и этот конус. игрока по взгляду камеры (а не вперёд от головы: в плавании тело наклонено, а от камеры в 3-м лице светило бы назад).
-- Клавиша из Config.DepthLight.Flashlight.Key. Состояние в атрибуте игрока FlashlightOn: его меняют клавиша и DebugFlashlight.client.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local cfg = require(Shared.Config.DepthLight).Flashlight
local DepthLight = require(Shared.DepthLight)
local SURFACE_Y = require(Shared.Config.Loot).SurfaceY
local player = Players.LocalPlayer

local function isOn(): boolean
	return player:GetAttribute("FlashlightOn") == true
end

-- Невидимая локальная деталь с SpotLight: каждый кадр встаёт у головы игрока и смотрит по взгляду камеры.
local lamp = Instance.new("Part")
lamp.Name = "FlashlightLamp"
lamp.Size = Vector3.new(0.4, 0.4, 0.4)
lamp.Transparency = 1
lamp.Anchored, lamp.CanCollide, lamp.CanQuery, lamp.CanTouch, lamp.CastShadow = true, false, false, false, false

local light = Instance.new("SpotLight")
light.Name = "Flashlight"
light.Shadows = true
light.Face = Enum.NormalId.Front -- перед детали = направление взгляда (-Z)
light.Parent = lamp

-- Видимый луч в воде: две ленты Beam (гало и ядро) с мягкой гауссовой текстурой, всегда повёрнуты к камере.
local tip = Instance.new("Part") -- конец луча
tip.Name = "FlashlightTip"
tip.Size = Vector3.new(0.2, 0.2, 0.2)
tip.Transparency = 1
tip.Anchored, tip.CanCollide, tip.CanQuery, tip.CanTouch, tip.CastShadow = true, false, false, false, false
local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
a0.Parent, a1.Parent = lamp, tip
local beams = {}
for i = 1, 2 do
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.Texture = cfg.BeamTexture
	b.TextureMode = Enum.TextureMode.Stretch
	b.TextureLength = 1
	b.FaceCamera, b.LightEmission, b.LightInfluence, b.Segments = true, 1, 0, 1
	b.Color = ColorSequence.new(Color3.fromRGB(180, 220, 255))
	b.Enabled = false
	b.Parent = lamp
	beams[i] = b
end
local beamLength = DepthLight.beamLength(cfg.Levels[1].Range)

local function applyLevel()
	local l = cfg.Levels[player:GetAttribute("FlashlightLevel") or 1] or cfg.Levels[1]
	light.Range, light.Brightness, light.Angle = l.Range, l.Brightness, l.Angle
	beamLength = DepthLight.beamLength(l.Range)
	for i, layer in DepthLight.beamLayers(l.Range, l.Angle) do
		local b = beams[i]
		b.Width0, b.Width1 = layer.width0, layer.width1
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, layer.transparency),
			NumberSequenceKeypoint.new(0.6, layer.transparency + (1 - layer.transparency) * 0.5),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end
local function applyOn()
	light.Enabled = isOn()
end
-- Луч виден только под водой.
local function applyBeam(underwater: boolean)
	for _, b in beams do
		b.Enabled = isOn() and underwater
	end
end
applyLevel()
applyOn()

RunService.RenderStepped:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera then
		lamp.Parent, tip.Parent = nil, nil
		return
	end
	-- «из глаз»: у головы игрока (в 3-м лице камера сзади, свет от неё бил бы мимо), направление по взгляду камеры.
	local head = player.Character and player.Character:FindFirstChild("Head")
	local look = camera.CFrame.LookVector
	-- фонарь у правого плеча и чуть ниже глаз: из-за спины луч уходит вперёд шлейфом, а не кругом перед лицом
	local right = camera.CFrame.RightVector
	local origin = if head then head.Position + look * 0.8 + right * 1.1 + Vector3.new(0, -0.5, 0) else camera.CFrame.Position + look * 0.5
	lamp.CFrame = CFrame.lookAt(origin, origin + look)
	lamp.Parent = workspace
	tip.CFrame = CFrame.new(origin + look * beamLength)
	tip.Parent = workspace
	applyBeam(SURFACE_Y - camera.CFrame.Position.Y > 0)
end)

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode[cfg.Key] and not UserInputService:GetFocusedTextBox() then
		player:SetAttribute("FlashlightOn", not isOn())
	end
end)

player:GetAttributeChangedSignal("FlashlightOn"):Connect(applyOn)
player:GetAttributeChangedSignal("FlashlightLevel"):Connect(applyLevel)
