-- DEBUG: кнопки «−» / «+» меняют скорость (в воде плавание идёт по Humanoid.WalkSpeed). Убрать перед релизом.
local Players = game:GetService("Players")

local STEP, MIN, MAX = 4, 4, 200
local player = Players.LocalPlayer
local speed: number? = nil -- nil = пока берём скорость по умолчанию из Humanoid

local gui = Instance.new("ScreenGui")
gui.Name = "DebugSwim"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function button(text: string, x: number): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(44, 44)
	b.Position = UDim2.new(1, -200 + x, 1, -150)
	b.BackgroundColor3 = Color3.fromRGB(30, 50, 80)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextScaled = true
	b.Text = text
	b.Parent = gui
	return b
end

local label = Instance.new("TextLabel")
label.Size = UDim2.fromOffset(100, 44)
label.Position = UDim2.new(1, -200 + 48, 1, -150)
label.BackgroundColor3 = Color3.fromRGB(20, 30, 50)
label.TextColor3 = Color3.new(1, 1, 1)
label.TextScaled = true
label.Parent = gui

local function humanoid(): Humanoid?
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function apply()
	local h = humanoid()
	if h then
		speed = speed or h.WalkSpeed
		h.WalkSpeed = speed :: number
	end
	label.Text = ("скорость %d"):format(speed or 0)
end

local function change(d: number)
	local h = humanoid()
	speed = math.clamp((speed or (h and h.WalkSpeed) or 16) + d, MIN, MAX)
	apply()
end

button("−", 0).Activated:Connect(function()
	change(-STEP)
end)
button("+", 152).Activated:Connect(function()
	change(STEP)
end)

player.CharacterAdded:Connect(function(c)
	c:WaitForChild("Humanoid")
	apply()
end)
if player.Character then
	apply()
end
