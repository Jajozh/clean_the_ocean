-- PROTOTYPE: фонарь светит туда, куда смотрит камера (а не вперёд от головы: в плавании тело наклонено).
-- Клавиша из Config.DepthLight.Flashlight.Key. Состояние в атрибуте игрока FlashlightOn: его меняют клавиша и DebugFlashlight.client.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local cfg = require(ReplicatedStorage:WaitForChild("Shared").Config.DepthLight).Flashlight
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
light.Range = cfg.Range
light.Brightness = cfg.Brightness
light.Angle = cfg.Angle
light.Shadows = true
light.Face = Enum.NormalId.Front -- перед детали = направление взгляда (-Z)
light.Enabled = isOn()
light.Parent = lamp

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

player:GetAttributeChangedSignal("FlashlightOn"):Connect(function()
	light.Enabled = isOn()
end)
