-- HUD глубины: «Глубина: N м» 5 раз/с и баннер слоя на 2 секунды при смене слоя.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SURFACE_Y = require(Shared.Config.Loot).SurfaceY

-- Config/Layers приходит из другой ветки; пока нет, запасной список с теми же границами.
local ok, Layers = pcall(function()
	return require(Shared.Config.Layers)
end)
if not ok then
	Layers = {
		metersPerStud = 1 / 3.5,
		layers = {
			{ id = 1, name = "Мелководье", from = 0, to = 70 },
			{ id = 2, name = "Риф", from = 70, to = 210 },
			{ id = 3, name = "Бездна", from = 210, to = 525 },
		},
	}
end
local mps = Layers.metersPerStud

local gui = Instance.new("ScreenGui")
gui.Name = "DepthHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local function label(y: number, h: number, size: number)
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.fromScale(0.5, y)
	l.Size = UDim2.fromScale(0.5, h)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.4
	l.Visible = false
	l.Parent = gui
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size
	c.Parent = l
	return l
end

local depthLabel = label(0.02, 0.06, 36)
local banner = label(0.1, 0.1, 64)

local token = 0
local function showBanner(text: string)
	token += 1
	local my = token
	banner.Text, banner.TextTransparency, banner.TextStrokeTransparency, banner.Visible = text, 1, 1, true
	TweenService:Create(banner, TweenInfo.new(0.4), { TextTransparency = 0, TextStrokeTransparency = 0.4 }):Play()
	task.delay(2, function()
		if token ~= my then
			return
		end
		local tw = TweenService:Create(banner, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 })
		tw.Completed:Connect(function()
			if token == my then
				banner.Visible = false
			end
		end)
		tw:Play()
	end)
end

local function layerAt(depth: number)
	local found = Layers.layers[1]
	for _, l in Layers.layers do
		if depth >= l.from then
			found = l
		end
	end
	return found
end

local current, shown = nil, nil
while true do
	task.wait(0.2)
	local camera = workspace.CurrentCamera
	if camera then
		local depth = SURFACE_Y - camera.CFrame.Position.Y
		if depth <= 0 then
			depthLabel.Visible, current = false, nil
		else
			local m = math.floor(depth * mps + 0.5)
			if m ~= shown then
				shown = m
				depthLabel.Text = "Глубина: " .. m .. " м"
			end
			depthLabel.Visible = true
			local l = layerAt(depth)
			if l ~= current then
				current = l
				showBanner(l.name .. " — " .. math.floor(l.from * mps + 0.5) .. " м")
			end
		end
	end
end
