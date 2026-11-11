-- DEBUG: экранная кнопка фонаря (то же, что клавиша F). Убрать перед релизом.
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "DebugFlashlight"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local b = Instance.new("TextButton")
b.Size = UDim2.fromOffset(196, 44)
b.Position = UDim2.new(1, -200, 1, -200)
b.TextColor3 = Color3.new(1, 1, 1)
b.TextScaled = true
b.Parent = gui

local function refresh()
	local on = player:GetAttribute("FlashlightOn") == true
	b.Text = if on then "фонарь: ВКЛ" else "фонарь: ВЫКЛ"
	b.BackgroundColor3 = if on then Color3.fromRGB(190, 150, 30) else Color3.fromRGB(30, 50, 80)
end

b.Activated:Connect(function()
	player:SetAttribute("FlashlightOn", not (player:GetAttribute("FlashlightOn") == true))
end)
player:GetAttributeChangedSignal("FlashlightOn"):Connect(refresh)
refresh()
