-- PROTOTYPE: обычный фонарик (SpotLight от головы по взгляду камеры) + взвесь в воде, которую подсвечивает конус.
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

-- Взвесь: мелкие частицы вокруг камеры под водой. Их подсвечивает конус фонаря, поэтому луч виден как блики в воде.
local dust = Instance.new("Part") -- невидимый объём вокруг камеры, эмиттер излучает внутри него
dust.Name = "FlashlightDust"
dust.Transparency = 1
dust.Anchored, dust.CanCollide, dust.CanQuery, dust.CanTouch, dust.CastShadow = true, false, false, false, false
local motes = Instance.new("ParticleEmitter")
motes.Name = "Motes"
motes.Texture = "rbxasset://textures/particles/smoke_main.dds"
motes.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
motes.Shape = Enum.ParticleEmitterShape.Box
motes.ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut
motes.EmissionDirection = Enum.NormalId.Top
motes.SpreadAngle = Vector2.new(180, 180)
motes.Rotation = NumberRange.new(0, 360)
motes.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.15, 0.2),
	NumberSequenceKeypoint.new(0.85, 0.2),
	NumberSequenceKeypoint.new(1, 1),
})
motes.Enabled = false
motes.Parent = dust

local function applyLevel()
	local l = cfg.Levels[player:GetAttribute("FlashlightLevel") or 1] or cfg.Levels[1]
	light.Range, light.Brightness, light.Angle = l.Range, l.Brightness, l.Angle
	local d = DepthLight.dustParams(l.Range)
	dust.Size = Vector3.new(d.boxSize, d.boxSize * 0.6, d.boxSize)
	motes.Lifetime = NumberRange.new(d.lifetime)
	motes.Rate = d.rate
	motes.Size = NumberSequence.new(d.size)
	motes.Speed = NumberRange.new(d.speed * 0.5, d.speed)
	motes.LightInfluence = d.lightInfluence
	motes.LightEmission = d.lightEmission
end
local function applyOn()
	light.Enabled = isOn()
end
-- Взвесь есть только под водой.
local function applyDust(underwater: boolean)
	motes.Enabled = underwater
end
applyLevel()
applyOn()

RunService.RenderStepped:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera then
		lamp.Parent, dust.Parent = nil, nil
		return
	end
	-- «из глаз»: у головы игрока (в 3-м лице камера сзади, свет от неё бил бы мимо), направление по взгляду камеры.
	local head = player.Character and player.Character:FindFirstChild("Head")
	local look = camera.CFrame.LookVector
	local origin = if head then head.Position + look * 0.8 else camera.CFrame.Position + look * 0.5
	lamp.CFrame = CFrame.lookAt(origin, origin + look)
	lamp.Parent = workspace
	local underwater = SURFACE_Y - camera.CFrame.Position.Y > 0
	dust.CFrame = CFrame.new(camera.CFrame.Position + look * (cfg.Levels[1].Range * 0.3))
	dust.Parent = if underwater then workspace else nil
	applyDust(underwater)
end)

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode[cfg.Key] and not UserInputService:GetFocusedTextBox() then
		player:SetAttribute("FlashlightOn", not isOn())
	end
end)

player:GetAttributeChangedSignal("FlashlightOn"):Connect(applyOn)
player:GetAttributeChangedSignal("FlashlightLevel"):Connect(applyLevel)
