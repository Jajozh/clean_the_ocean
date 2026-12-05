-- PROTOTYPE: обычный фонарик (SpotLight от головы по взгляду камеры) + взвесь в воде (крошечные Part-ы), которую подсвечивает конус.
-- Освещение мира от фонаря не зависит: только SpotLight и этот конус. игрока по взгляду камеры (а не вперёд от головы: в плавании тело наклонено, а от камеры в 3-м лице светило бы назад).
-- Клавиша из Config.DepthLight.Flashlight.Key. Состояние в атрибуте игрока FlashlightOn: его меняет клавиша.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local cfg = require(Shared.Config.DepthLight).Flashlight
local DepthLight = require(Shared.DepthLight)
local Economy = require(Shared.Economy)
local econ = require(Shared.Economy.Config)
local SURFACE_Y = require(Shared.Config.Loot).SurfaceY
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
-- Без теней: тени движущегося источника движок пересчитывает с запаздыванием, и пятно света «догоняет» взгляд.
light.Shadows = false
light.Face = Enum.NormalId.Front -- перед детали = направление взгляда (-Z)
light.Parent = lamp

-- Взвесь: крошечные Part-ы вокруг камеры под водой. SpotLight освещает детали, поэтому в конусе они блестят, а вне конуса чёрные.
local motesFolder = Instance.new("Folder")
motesFolder.Name = "FlashlightMotes"
local motes, motePos, box = {}, {}, 0
local MOTE_COUNT = DepthLight.dustParams(cfg.Levels[1].Range).count
for i = 1, MOTE_COUNT do
	local m = Instance.new("Part")
	m.Shape = Enum.PartType.Ball
	m.Material = Enum.Material.SmoothPlastic
	m.Color = Color3.fromRGB(235, 245, 255)
	m.Anchored, m.CanCollide, m.CanQuery, m.CanTouch, m.CastShadow = true, false, false, false, false
	m.Parent = motesFolder
	motes[i] = m
end
local moteSeeded = false

-- Уровень фонарика (улучшение, атрибут Up_flashlight 0..10): радиус из Economy × RANGE_PER_UNIT студов, яркость и угол растут с уровнем.
local RANGE_PER_UNIT = 14
local function applyLevel()
	local level = player:GetAttribute("Up_flashlight") or 0
	local l = {
		Range = Economy.upgradeValue(econ, "flashlight", level) * RANGE_PER_UNIT,
		Brightness = cfg.Levels[1].Brightness + level * 0.8,
		Angle = cfg.Levels[1].Angle + level * 0.5,
	}
	light.Range, light.Brightness, light.Angle = l.Range, l.Brightness, l.Angle
	local d = DepthLight.dustParams(l.Range)
	box = d.box
	for _, m in motes do
		m.Size = Vector3.new(d.size, d.size, d.size)
	end
	moteSeeded = false -- заново разложить мотыльков по новой коробке
end
local function applyOn()
	light.Enabled = isOn()
end
applyLevel()
applyOn()

-- Сразу после обновления камеры в том же кадре: иначе лампа смотрит туда, куда камера смотрела кадр назад, и свет отстаёт.
RunService:BindToRenderStep("Flashlight", Enum.RenderPriority.Camera.Value + 1, function()
	local camera = workspace.CurrentCamera
	if not camera then
		lamp.Parent, motesFolder.Parent = nil, nil
		return
	end
	-- «из глаз»: у головы игрока (в 3-м лице камера сзади, свет от неё бил бы мимо), направление по взгляду камеры.
	local head = player.Character and player.Character:FindFirstChild("Head")
	local look = camera.CFrame.LookVector
	local origin = if head then head.Position + look * 0.8 else camera.CFrame.Position + look * 0.5
	lamp.CFrame = CFrame.lookAt(origin, origin + look)
	lamp.Parent = workspace
	local underwater = SURFACE_Y - camera.CFrame.Position.Y > 0
	motesFolder.Parent = if underwater then workspace else nil
	if underwater then
		local cam = camera.CFrame.Position
		if not moteSeeded then
			for i, o in DepthLight.moteOffsets(MOTE_COUNT, box) do
				motePos[i] = cam + Vector3.new(o.x, o.y, o.z)
				motes[i].Position = motePos[i]
			end
			moteSeeded = true
		end
		-- мотыльки остаются в мире; те, что отстали за границу коробки, переносятся на другую сторону
		for i = 1, MOTE_COUNT do
			local d = motePos[i] - cam
			local nx, ny, nz = DepthLight.wrap(d.X, box), DepthLight.wrap(d.Y, box * 0.6), DepthLight.wrap(d.Z, box)
			if nx ~= d.X or ny ~= d.Y or nz ~= d.Z then
				motePos[i] = cam + Vector3.new(nx, ny, nz)
				motes[i].Position = motePos[i]
			end
		end
	end
end)

-- Клавиша и экранная кнопка на телефоне (ContextActionService сам рисует кнопку, когда есть сенсорный экран).
ContextActionService:BindAction("ToggleFlashlight", function(_, state)
	if state == Enum.UserInputState.Begin then
		player:SetAttribute("FlashlightOn", not isOn())
	end
	return Enum.ContextActionResult.Pass
end, true, Enum.KeyCode[cfg.Key])
ContextActionService:SetTitle("ToggleFlashlight", "ФОНАРЬ")
ContextActionService:SetPosition("ToggleFlashlight", UDim2.new(1, -90, 1, -330))

player:GetAttributeChangedSignal("FlashlightOn"):Connect(applyOn)
player:GetAttributeChangedSignal("Up_flashlight"):Connect(applyLevel)
