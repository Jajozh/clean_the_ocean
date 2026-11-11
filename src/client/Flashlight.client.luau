-- PROTOTYPE: узкий конус света + видимый объёмный конус в воде (как рассеяние света на глубине) от головы игрока по взгляду камеры (а не вперёд от головы: в плавании тело наклонено, а от камеры в 3-м лице светило бы назад).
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

-- Видимый конус: несколько наложенных Beam от лампы до точки на дальности фонаря (край мягкий, ядро ярче).
local tip = Instance.new("Part") -- конец луча
tip.Name = "FlashlightTip"
tip.Size = Vector3.new(0.2, 0.2, 0.2)
tip.Transparency = 1
tip.Anchored, tip.CanCollide, tip.CanQuery, tip.CanTouch, tip.CastShadow = true, false, false, false, false
local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
a0.Parent, a1.Parent = lamp, tip
local beams = {}
for i = 1, #DepthLight.beamLayers(1, 30) do
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.FaceCamera, b.LightEmission, b.LightInfluence, b.Segments = true, 1, 0, 12
	b.Color = ColorSequence.new(Color3.fromRGB(190, 225, 255))
	b.Parent = lamp
	beams[i] = b
end
local range = cfg.Levels[1].Range

local function applyLevel()
	local l = cfg.Levels[player:GetAttribute("FlashlightLevel") or 1] or cfg.Levels[1]
	light.Range, light.Brightness, light.Angle = l.Range, l.Brightness, l.Angle
	range = l.Range
	for i, layer in DepthLight.beamLayers(l.Range, l.Angle) do
		local b = beams[i]
		b.Width0, b.Width1 = 0.2 * layer.endWidth / DepthLight.beamLayers(l.Range, l.Angle)[1].endWidth * 4, layer.endWidth
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, layer.transparency),
			NumberSequenceKeypoint.new(0.55, layer.transparency + (1 - layer.transparency) * 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end
local function applyOn()
	light.Enabled = isOn()
	for _, b in beams do
		b.Enabled = isOn()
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
	local origin = if head then head.Position + look * 0.8 else camera.CFrame.Position + look * 0.5
	lamp.CFrame = CFrame.lookAt(origin, origin + look)
	tip.CFrame = CFrame.new(origin + look * range)
	lamp.Parent, tip.Parent = workspace, workspace
end)

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode[cfg.Key] and not UserInputService:GetFocusedTextBox() then
		player:SetAttribute("FlashlightOn", not isOn())
	end
end)

player:GetAttributeChangedSignal("FlashlightOn"):Connect(applyOn)
player:GetAttributeChangedSignal("FlashlightLevel"):Connect(applyLevel)
