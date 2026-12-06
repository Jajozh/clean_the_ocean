-- HUD: глубина, кислород (считает сервер, берём из атрибутов игрока O2 и O2Max), мешок, градусник 0-80 м, баннер слоя.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SURFACE_Y = require(Shared.Config.Loot).SurfaceY
local Layers = require(Shared.Config.Layers)
local cfg = require(Shared.Config.Hud)
local Oxygen = require(Shared.Oxygen)
local oxygenCfg = require(Shared.Oxygen.Config)
local HudModel = require(Shared.HudModel)
local Fmt = require(Shared.Fmt)
local Kit = require(script.Parent:WaitForChild("ui").Kit)
local player = Players.LocalPlayer
local mps = Layers.metersPerStud

local function c3(c)
	return Color3.new(c[1], c[2], c[3])
end

local gui = Instance.new("ScreenGui")
gui.Name = "Hud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function frame(parent, anchor: Vector2, pos: UDim2, size: UDim2, color: Color3?, transp: number?)
	local f = Instance.new("Frame")
	f.AnchorPoint, f.Position, f.Size = anchor, pos, size
	f.BackgroundColor3 = color or Color3.new(0, 0, 0)
	f.BackgroundTransparency = transp or 0.35
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function text(parent, size: UDim2, str: string, textSize: number, align: Enum.TextXAlignment?)
	local l = Instance.new("TextLabel")
	l.Size, l.Text, l.TextSize = size, str, textSize
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.Parent = parent
	return l
end

local function pill(f)
	local u = Instance.new("UICorner")
	u.CornerRadius = UDim.new(1, 0)
	u.Parent = f
end

-- Глубину показывает шкала справа; пилюля сверху убрана (там кнопки), текст остаётся скрытым, чтобы не трогать обновление.
local depthText = Instance.new("TextLabel")

-- Кольцо O2 слева.
local ring = frame(gui, Vector2.new(0, 0.5), UDim2.new(0, 20, 0.35, 0), UDim2.fromOffset(72, 72))
local rc = Instance.new("UICorner")
rc.CornerRadius = UDim.new(1, 0)
rc.Parent = ring
local stroke = Instance.new("UIStroke")
stroke.Thickness = 6
stroke.Parent = ring
local o2Text = text(ring, UDim2.fromScale(1, 1), "", 22)
o2Text.TextSize = 22

-- Пилюля мешка слева внизу.
local bagPill = frame(gui, Vector2.new(0, 1), UDim2.new(0, 20, 1, -20), UDim2.fromOffset(130, 40))
pill(bagPill)
local _ = text(bagPill, UDim2.fromOffset(40, 40), "🎒", 22)
local bagText = text(bagPill, UDim2.new(1, -44, 1, 0), "", 20)
bagText.Position = UDim2.fromOffset(40, 0)

-- Монеты и доход витрин рядом с мешком.
local coinPill = frame(gui, Vector2.new(0, 1), UDim2.new(0, 160, 1, -20), UDim2.fromOffset(250, 40))
pill(coinPill)
local coinIcon = Instance.new("ImageLabel")
coinIcon.BackgroundTransparency, coinIcon.Image, coinIcon.Size, coinIcon.Position = 1, "rbxassetid://115656995271022", UDim2.fromOffset(30, 30), UDim2.fromOffset(8, 5)
coinIcon.Parent = coinPill
local coinText = text(coinPill, UDim2.fromOffset(120, 40), "0", 20, Enum.TextXAlignment.Left)
coinText.Position, coinText.TextColor3 = UDim2.fromOffset(44, 0), Color3.fromRGB(255, 220, 90)
local incomeText = text(coinPill, UDim2.fromOffset(80, 40), "", 13, Enum.TextXAlignment.Right)
incomeText.Position = UDim2.new(1, -92, 0, 0)
local function refreshCoins()
	coinText.Text = Fmt.commas(player:GetAttribute("Coins") or 0)
	incomeText.Text = ("+%s/МИН"):format(Fmt.short(player:GetAttribute("Income") or 0))
end
player:GetAttributeChangedSignal("Coins"):Connect(refreshCoins)
player:GetAttributeChangedSignal("Income"):Connect(refreshCoins)
refreshCoins()

-- Телефон: на телефоне слева внизу стоит стик, поэтому пилюли уходят наверх (под кнопки Roblox).
if UserInputService.TouchEnabled then
	bagPill.AnchorPoint, bagPill.Position = Vector2.new(0, 0), UDim2.fromOffset(12, 56)
	coinPill.AnchorPoint, coinPill.Position = Vector2.new(0, 0), UDim2.fromOffset(150, 56)
end

-- Градусник справа.
local GH = 0.6
local gauge = frame(gui, Vector2.new(1, 0.5), UDim2.new(1, -50, 0.5, 0), UDim2.new(0, 14, GH, 0), Color3.new(1, 1, 1), 0)
local gc = Instance.new("UICorner")
gc.CornerRadius = UDim.new(0, 7)
gc.Parent = gauge
local grad = Instance.new("UIGradient")
grad.Rotation = 90
local keys = {}
for _, s in cfg.Gradient do
	table.insert(keys, ColorSequenceKeypoint.new(s.t, c3(s.c)))
end
grad.Color = ColorSequence.new(keys)
grad.Parent = gauge
for m = 0, cfg.GaugeMax, cfg.TickEvery do
	local y = HudModel.gaugePosition(m)
	frame(gauge, Vector2.new(1, 0.5), UDim2.fromScale(0, y), UDim2.fromOffset(8, 2), Color3.new(1, 1, 1), 0)
	local l = text(gauge, UDim2.fromOffset(40, 14), tostring(m), 12, Enum.TextXAlignment.Right)
	l.AnchorPoint, l.Position = Vector2.new(1, 0.5), UDim2.new(0, -12, y, 0)
end
local marker = text(gauge, UDim2.fromOffset(60, 20), "◀ 0 m", 14, Enum.TextXAlignment.Left)
marker.AnchorPoint = Vector2.new(0, 0.5)
marker.TextStrokeTransparency = 0.5
marker.Position = UDim2.new(1, 18, 0, 0)

-- Баннер слоя.
local banner = text(gui, UDim2.fromScale(0.5, 0.1), "", 48)
banner.AnchorPoint, banner.Position = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.1)
banner.TextStrokeTransparency, banner.Visible = 0.4, false
local token = 0
local function showBanner(str: string)
	token += 1
	local my = token
	banner.Text, banner.TextTransparency, banner.TextStrokeTransparency, banner.Visible = str, 1, 1, true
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

-- Весь HUD ужимается под маленький экран (как окна и кнопки сверху).
for _, o in { ring, bagPill, coinPill, gauge, banner } do
	Kit.autoScale(o, 1100, 600)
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

local current = nil
while true do
	task.wait(0.1)
	local now = os.clock()
	local camera = workspace.CurrentCamera
	if camera then
		local depth = SURFACE_Y - camera.CFrame.Position.Y
		local m = HudModel.meters(depth)
		local mr = math.floor(m + 0.5)
		depthText.Text = mr .. " m"
		marker.Text = "◀ " .. mr .. " m"
		marker.Position = UDim2.new(1, 18, HudModel.gaugePosition(m), 0)

		local o2Max = player:GetAttribute("O2Max") or oxygenCfg.Max
		local o2 = player:GetAttribute("O2") or o2Max
		local f = math.clamp(o2 / o2Max, 0, 1)
		o2Text.Text = tostring(math.ceil(o2))
		stroke.Color = c3(Oxygen.color(oxygenCfg, f))
		-- ниже порога кольцо мигает
		stroke.Transparency = if f <= oxygenCfg.Warn and math.floor(now * 3) % 2 == 0 then 0.8 else 0

		if depth <= 0 then
			current = nil
		else
			local l = layerAt(depth)
			if l ~= current then
				current = l
				showBanner(l.name .. " — " .. math.floor(l.from * mps + 0.5) .. " m")
			end
		end
	end
	bagText.Text = string.format("%d/%d", player:GetAttribute("BagCount") or 0, player:GetAttribute("BagSize") or 0)
end
