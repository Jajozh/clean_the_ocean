-- PROTOTYPE: фонарь на голове, клавиша из Config.DepthLight.Flashlight.Key.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local cfg = require(ReplicatedStorage:WaitForChild("Shared").Config.DepthLight).Flashlight
local player = Players.LocalPlayer
-- Состояние фонаря лежит в атрибуте игрока FlashlightOn: его меняют клавиша и дебаг-кнопка (DebugFlashlight.client).
local light: SpotLight? = nil

local function isOn(): boolean
	return player:GetAttribute("FlashlightOn") == true
end

local function build(character: Model)
	local head = character:WaitForChild("Head")
	local l = Instance.new("SpotLight")
	l.Name = "Flashlight"
	l.Range = cfg.Range
	l.Brightness = cfg.Brightness
	l.Angle = cfg.Angle
	l.Shadows = true
	l.Face = Enum.NormalId.Front
	l.Enabled = isOn()
	l.Parent = head
	light = l
end

player.CharacterAdded:Connect(build)
if player.Character then
	build(player.Character)
end

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode[cfg.Key] and not UserInputService:GetFocusedTextBox() then
		player:SetAttribute("FlashlightOn", not isOn())
	end
end)

player:GetAttributeChangedSignal("FlashlightOn"):Connect(function()
	if light then
		light.Enabled = isOn()
	end
end)
