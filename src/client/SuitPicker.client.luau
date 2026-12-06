-- Только в Studio: панель выбора вида гидрокостюма для проверки (сервер services/Suit принимает "suitLook" только в Studio).
-- Авто — вид по уровню костюма из магазина, Нет — без костюма, 1..3 — вид вручную.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local player = Players.LocalPlayer
local act = require(ReplicatedStorage.Shared.Remotes).get():WaitForChild("Act")

local gui = Instance.new("ScreenGui")
gui.Name = "SuitPicker"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50

local bar = Instance.new("Frame")
bar.AnchorPoint = Vector2.new(1, 1)
bar.Position = UDim2.new(1, -60, 1, -88)
bar.Size = UDim2.fromOffset(260, 34)
bar.BackgroundColor3 = Color3.fromRGB(20, 30, 50)
bar.BackgroundTransparency = 0.25
bar.Parent = gui
Instance.new("UICorner").Parent = bar
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.Padding = UDim.new(0, 4)
layout.VerticalAlignment = Enum.VerticalAlignment.Center
layout.SortOrder = Enum.SortOrder.LayoutOrder -- иначе по имени: подпись уезжает в конец
layout.Parent = bar
local pad = Instance.new("UIPadding")
pad.PaddingLeft = UDim.new(0, 6)
pad.Parent = bar
local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Size = UDim2.fromOffset(62, 26)
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.TextColor3 = Color3.new(1, 1, 1)
title.Text = "Костюм:"
title.Parent = bar

local buttons = {}
local function mark()
	local cur = player:GetAttribute("SuitLook")
	for v, b in buttons do
		local on = (v == -1 and cur == nil) or v == cur
		b.BackgroundColor3 = if on then Color3.fromRGB(80, 200, 255) else Color3.fromRGB(60, 70, 90)
	end
end
for i, opt in { { -1, "Авто" }, { 0, "Нет" }, { 1, "1" }, { 2, "2" }, { 3, "3" } } do
	local b = Instance.new("TextButton")
	b.LayoutOrder = i
	b.Size = UDim2.fromOffset(if opt[1] == -1 then 44 else 30, 26)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = opt[2]
	b.Parent = bar
	Instance.new("UICorner").Parent = b
	buttons[opt[1]] = b
	b.Activated:Connect(function()
		act:FireServer("suitLook", opt[1])
	end)
end
player:GetAttributeChangedSignal("SuitLook"):Connect(mark)
mark()

gui.Parent = player:WaitForChild("PlayerGui")
