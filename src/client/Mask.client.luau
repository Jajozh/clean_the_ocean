-- Рамка подводной маски по краям экрана; видна только под водой (с гистерезисом ±1 стад).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SURFACE_Y = require(ReplicatedStorage:WaitForChild("Shared").Config.Loot).SurfaceY
local ORANGE = Color3.fromRGB(240, 120, 20)
local T = 0.02 -- толщина рамки, доля экрана (в 3 раза тоньше, чем была 0.06)

local gui = Instance.new("ScreenGui")
gui.Name = "Mask"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = -1
gui.Enabled = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local function edge(pos: UDim2, size: UDim2)
	local f = Instance.new("Frame")
	f.Position, f.Size, f.BackgroundColor3, f.BorderSizePixel = pos, size, ORANGE, 0
	f.Parent = gui
end
edge(UDim2.fromScale(0, 0), UDim2.fromScale(1, T))
edge(UDim2.fromScale(0, 1 - T), UDim2.fromScale(1, T))
edge(UDim2.fromScale(0, 0), UDim2.fromScale(T, 1))
edge(UDim2.fromScale(1 - T, 0), UDim2.fromScale(T, 1))

-- Скруглённый внутренний контур с тёмным обводом: затемняет углы.
local inner = Instance.new("Frame")
inner.Position, inner.Size = UDim2.fromScale(T, T), UDim2.fromScale(1 - 2 * T, 1 - 2 * T)
inner.BackgroundTransparency = 1
inner.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0.12, 0)
corner.Parent = inner
local stroke = Instance.new("UIStroke")
stroke.Color, stroke.Thickness, stroke.Transparency = Color3.new(0, 0, 0), 13, 0.4
stroke.Parent = inner

local under = false
RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local depth = SURFACE_Y - cam.CFrame.Position.Y
	if depth > 1 then
		under = true
	elseif depth < -1 then
		under = false
	end
	gui.Enabled = under
end)
