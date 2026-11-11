-- PROTOTYPE: SpotLight от головы по взгляду камеры + видимый в воде конус света (стопка слабых дисков вдоль оси, к оси ярче).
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

-- Конус в воде: DISCS слабых неоновых дисков (цилиндр лежит осью X, поэтому поворачиваем на 90 градусов вокруг Y).
local DISCS = 24
local coneFolder = Instance.new("Folder")
coneFolder.Name = "FlashlightCone"
local discs, discData = {}, {}
for i = 1, DISCS do
	local d = Instance.new("Part")
	d.Shape = Enum.PartType.Cylinder
	d.Material = Enum.Material.Neon
	d.Color = Color3.fromRGB(150, 205, 255)
	d.Transparency = 0.975
	d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
	d.Parent = coneFolder
	discs[i] = d
end

local function applyLevel()
	local l = cfg.Levels[player:GetAttribute("FlashlightLevel") or 1] or cfg.Levels[1]
	light.Range, light.Brightness, light.Angle = l.Range, l.Brightness, l.Angle
	discData = DepthLight.coneDiscs(l.Range, l.Angle, DISCS)
	for i, dd in discData do
		discs[i].Size = Vector3.new(dd.thickness, dd.radius * 2, dd.radius * 2)
		discs[i].Transparency = dd.transparency
	end
end
local function applyOn()
	light.Enabled = isOn()
end
applyLevel()
applyOn()

RunService.RenderStepped:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera then
		lamp.Parent, coneFolder.Parent = nil, nil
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
	-- Конус виден, только когда фонарь включён и камера под водой.
	local showCone = isOn() and SURFACE_Y - camera.CFrame.Position.Y > 0
	if showCone then
		for i, dd in discData do
			discs[i].CFrame = lamp.CFrame * CFrame.new(0, 0, -dd.dist) * CFrame.Angles(0, math.rad(90), 0)
		end
	end
	coneFolder.Parent = if showCone then workspace else nil
end)

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode[cfg.Key] and not UserInputService:GetFocusedTextBox() then
		player:SetAttribute("FlashlightOn", not isOn())
	end
end)

player:GetAttributeChangedSignal("FlashlightOn"):Connect(applyOn)
player:GetAttributeChangedSignal("FlashlightLevel"):Connect(applyLevel)
