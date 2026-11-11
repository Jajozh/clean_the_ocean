-- PROTOTYPE: фонарь светит туда, куда смотрит камера (а не вперёд от головы: в плавании тело наклонено).
-- Клавиша из Config.DepthLight.Flashlight.Key. Состояние в атрибуте игрока FlashlightOn: его меняют клавиша и DebugFlashlight.client.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local cfg = require(Shared.Config.DepthLight).Flashlight
local DepthLight = require(Shared.DepthLight)
local player = Players.LocalPlayer

local function isOn(): boolean
	return player:GetAttribute("FlashlightOn") == true
end

-- Невидимая локальная деталь с SpotLight: каждый кадр встаёт у головы и смотрит по взгляду камеры.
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

-- Видимый луч: Beam от лампы до Range вдоль взгляда + пылинки.
local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
a0.Parent, a1.Parent = lamp, lamp
local beam = Instance.new("Beam")
beam.Attachment0, beam.Attachment1 = a0, a1
beam.Color = ColorSequence.new(Color3.fromRGB(255, 244, 214))
beam.LightEmission = 1
beam.FaceCamera = true
beam.Width0 = 0.4
beam.Segments = 10
beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
beam.Parent = lamp
local dust = Instance.new("ParticleEmitter")
dust.Rate, dust.Lifetime, dust.Speed = 30, NumberRange.new(3, 5), NumberRange.new(0.5, 1.5)
dust.Size = NumberSequence.new(0.15)
dust.LightEmission = 1
dust.Color = ColorSequence.new(Color3.fromRGB(255, 244, 214))
dust.Shape = Enum.ParticleEmitterShape.Cylinder
dust.Parent = a0

local function applyLevel()
	local l = cfg.Levels[player:GetAttribute("FlashlightLevel") or 1] or cfg.Levels[1]
	light.Range, light.Brightness, light.Angle = l.Range, l.Brightness, l.Angle
	local size = DepthLight.beamSize(l.Range, l.Angle)
	a1.Position = Vector3.new(0, 0, -size.length) -- перед лампы = -Z
	beam.Width1 = size.endWidth
end
local function applyOn()
	light.Enabled, beam.Enabled, dust.Enabled = isOn(), isOn(), isOn()
end
applyLevel()
applyOn()

RunService.RenderStepped:Connect(function()
	local camera, head = workspace.CurrentCamera, player.Character and player.Character:FindFirstChild("Head")
	if not camera or not head then
		lamp.Parent = nil
		return
	end
	local look = camera.CFrame.LookVector
	lamp.CFrame = CFrame.lookAt(head.Position + look * 1.5, head.Position + look * 2.5)
	lamp.Parent = workspace
end)

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode[cfg.Key] and not UserInputService:GetFocusedTextBox() then
		player:SetAttribute("FlashlightOn", not isOn())
	end
end)

player:GetAttributeChangedSignal("FlashlightOn"):Connect(applyOn)
player:GetAttributeChangedSignal("FlashlightLevel"):Connect(applyLevel)
