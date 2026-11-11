-- PROTOTYPE: SpotLight от головы по взгляду камеры + видимый в воде мягкий луч из частиц.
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

-- Видимый луч в воде: мягкий поток крупных слабых частиц (встроенная мягкая текстура), LockedToPart: луч жёсткий вместе с лампой.
local beam = Instance.new("ParticleEmitter")
beam.Name = "FlashlightBeam"
beam.Texture = "rbxasset://textures/particles/smoke_main.dds"
beam.Color = ColorSequence.new(Color3.fromRGB(170, 215, 255))
beam.LightEmission = 1
beam.LightInfluence = 0
beam.LockedToPart = true
beam.Rate = 70
beam.Rotation = NumberRange.new(0, 360)
beam.EmissionDirection = Enum.NormalId.Front -- перед лампы = взгляд (-Z)
beam.Speed = NumberRange.new(1)
beam.Enabled = false
beam.Parent = lamp

local function applyLevel()
	local l = cfg.Levels[player:GetAttribute("FlashlightLevel") or 1] or cfg.Levels[1]
	light.Range, light.Brightness, light.Angle = l.Range, l.Brightness, l.Angle
	local p = DepthLight.particleBeam(l.Range, l.Angle)
	beam.Lifetime = NumberRange.new(p.lifetime)
	beam.Speed = NumberRange.new(p.speed)
	beam.SpreadAngle = Vector2.new(p.spread, p.spread)
	beam.Size = NumberSequence.new(p.size0, p.size1)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.5, 0.94),
		NumberSequenceKeypoint.new(1, 1),
	})
end
local function applyOn()
	light.Enabled = isOn()
end
-- Луч виден только под водой.
local function applyBeam(underwater: boolean)
	beam.Enabled = isOn() and underwater
end
applyLevel()
applyOn()

RunService.RenderStepped:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera then
		lamp.Parent = nil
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
	applyBeam(SURFACE_Y - camera.CFrame.Position.Y > 0)
end)

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode[cfg.Key] and not UserInputService:GetFocusedTextBox() then
		player:SetAttribute("FlashlightOn", not isOn())
	end
end)

player:GetAttributeChangedSignal("FlashlightOn"):Connect(applyOn)
player:GetAttributeChangedSignal("FlashlightLevel"):Connect(applyLevel)
