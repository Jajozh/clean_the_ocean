-- Переключение вида 1-е/3-е лицо: клавиша V и кнопка. Работает на суше и под водой.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local KEY = Enum.KeyCode.V
local THIRD_DISTANCE = 12
local player = Players.LocalPlayer

local function isFirst(): boolean
	return player.CameraMode == Enum.CameraMode.LockFirstPerson
end

local function setFirst(first: boolean)
	if first then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	else
		player.CameraMode = Enum.CameraMode.Classic
		-- вернуть камеру назад: на кадр поднимаем минимальную дистанцию
		player.CameraMinZoomDistance = THIRD_DISTANCE
		task.delay(0.15, function()
			player.CameraMinZoomDistance = 0.5
		end)
	end
end

local gui = Instance.new("ScreenGui")
gui.Name = "CameraToggle"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local b = Instance.new("TextButton")
b.Size = UDim2.fromOffset(120, 44)
b.Position = UDim2.new(0, 10, 0.5, 120)
b.BackgroundColor3 = Color3.fromRGB(30, 50, 80)
b.TextColor3 = Color3.new(1, 1, 1)
b.TextScaled = true
b.Parent = gui

local function refresh()
	b.Text = if isFirst() then "вид: 1 лицо [V]" else "вид: 3 лицо [V]"
end
local function toggle()
	setFirst(not isFirst())
	refresh()
end

b.Activated:Connect(toggle)
UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == KEY and not UserInputService:GetFocusedTextBox() then
		toggle()
	end
end)
refresh()
