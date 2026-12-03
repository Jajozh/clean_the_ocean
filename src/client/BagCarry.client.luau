-- Мешок в руках у всех игроков (третье лицо) и брошенные мешки на земле. Состояние берётся из атрибутов игрока BagCount/BagSize (их ставит сервер).
-- Свой мешок от первого лица рисует Viewmodel.client; здесь свой мешок в первом лице прячется. Бросок мешка (G зажать): ThrowCharge.client; здесь рисуется полёт брошенного мешка.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BagVisual = require(Shared.BagVisual)
local BagView = require(script.Parent:WaitForChild("BagView"))
local defaultSize = require(Shared.Config.Loot).BagSize
local player = Players.LocalPlayer
local Throw = require(Shared.Throw)
local throwCfg = require(Shared.Config.Throw)
local Recycler = require(Shared.Recycler)
local recyclerCfg = require(Shared.Config.Recycler)

BagView.waitReady()

local CARRY = CFrame.new(0, -0.5, -2) -- центр мешка относительно HumanoidRootPart: перед грудью, в пределах досягаемости рук
local HAND = Vector3.new(1.15, 0.9, 0) -- где руки берутся за мешок: края горловины слева и справа (в координатах мешка, студы)
local FIRST_PERSON_DIST = 2
local BAG_HALF = 1.2 -- центр мешка над его дном при полном размере, студы
local TILT_DEG = 28 -- мешок упал не ровно: наклон до стольких градусов по обеим осям

local carried = {} -- [Player] = { state, model, root }

local function stateOf(p: Player): (string, number)
	local count, size = p:GetAttribute("BagCount") or 0, p:GetAttribute("BagSize") or defaultSize
	return BagVisual.stateFor(count, size), BagVisual.shownItems(count, size, BagView.total)
end

local function clear(p: Player)
	local c = carried[p]
	if c then
		c.model:Destroy()
		carried[p] = nil
	end
end

local function refresh(p: Player)
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		clear(p)
		return
	end
	local st, shown = stateOf(p)
	local key = st .. shown
	local c = carried[p]
	if c and c.state == key and c.root == root and c.model.Parent then
		return
	end
	clear(p)
	local m = BagView.build(st, false, shown)
	if not m then
		return
	end
	m:PivotTo(root.CFrame * CARRY)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = root, m.PrimaryPart
	w.Parent = m.PrimaryPart
	m.Parent = char
	-- Руки тянутся к краям мешка (IK: цель — прикрепление на сетке).
	for side, names in { [-1] = { "LeftUpperArm", "LeftHand" }, [1] = { "RightUpperArm", "RightHand" } } do
		local upper, hand = char:FindFirstChild(names[1]), char:FindFirstChild(names[2])
		if upper and hand then
			local a = Instance.new("Attachment")
			a.Name = "Hand" .. side
			a.Position = Vector3.new(HAND.X * side, HAND.Y, HAND.Z)
			a.Parent = m.PrimaryPart
			local ik = Instance.new("IKControl")
			ik.Type = Enum.IKControlType.Position
			ik.ChainRoot, ik.EndEffector, ik.Target = upper, hand, a
			ik.Weight = 1
			ik.SmoothTime = 0.1
			ik.Parent = m -- уничтожится вместе с мешком
		end
	end
	carried[p] = { state = key, model = m, root = root, hiddenLocal = false }
end

local function watch(p: Player)
	p:GetAttributeChangedSignal("BagCount"):Connect(function()
		refresh(p)
	end)
	p:GetAttributeChangedSignal("BagSize"):Connect(function()
		refresh(p)
	end)
	p.CharacterAdded:Connect(function()
		task.wait(0.3) -- пока соберётся персонаж
		refresh(p)
	end)
	p.CharacterRemoving:Connect(function()
		clear(p)
	end)
	refresh(p)
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end
Players.PlayerRemoving:Connect(clear)

-- Свой мешок в первом лице: делаем невидимым (его рисует вьюмодель у камеры).
RunService.RenderStepped:Connect(function()
	local c = carried[player]
	if not c then
		return
	end
	local cam = workspace.CurrentCamera
	local head = player.Character and player.Character:FindFirstChild("Head")
	local fp = cam ~= nil and head ~= nil and (cam.CFrame.Position - head.Position).Magnitude < FIRST_PERSON_DIST
	if fp ~= c.hiddenLocal then
		c.hiddenLocal = fp
		for _, d in c.model:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = if fp then 1 else 0
			elseif d:IsA("IKControl") then
				d.Enabled = not fp -- в первом лице руки персонажа не нужны: их заменяют руки вьюмодели
			end
		end
	end
end)

-- Брошенные мешки: сервер кладёт невидимый маркер с атрибутами Count/Size, картинку рисует клиент.
local DROPPED_OFFSET = CFrame.new(0, 0.05, 0) -- маркер стоит так, что низ мешка на земле
local function showDropped(marker: Instance)
	if not marker:IsA("BasePart") then
		return
	end
	-- Брошенный мешок личный: чужие мешки не рисуем, и подсказку «Подобрать» держим выключенной (сервер её всё равно не примет).
	if marker:GetAttribute("Owner") ~= player.UserId then
		task.spawn(function()
			local prompt = marker:WaitForChild("ProximityPrompt", 10)
			if prompt and prompt:IsA("ProximityPrompt") then
				prompt.Enabled = false
				prompt:GetPropertyChangedSignal("Enabled"):Connect(function()
					prompt.Enabled = false
				end)
			end
		end)
		return
	end
	local count, size = marker:GetAttribute("Count") or 0, marker:GetAttribute("Size") or defaultSize
	local m = BagView.build(BagVisual.stateFor(count, size), true, BagVisual.shownItems(count, size, BagView.total))
	if not m then
		return
	end
	-- Мешок падает как попало: случайный поворот и наклон (от положения маркера, чтобы у каждого мешка свой, но стабильный).
	local rng = Random.new(math.floor(marker.Position.X * 131 + marker.Position.Z * 197 + (marker:GetAttribute("Count") or 0)))
	local tilt = math.rad(TILT_DEG)
	local k = throwCfg.BagScale
	m:ScaleTo(k)
	local final = CFrame.new((marker.CFrame * DROPPED_OFFSET).Position - Vector3.new(0, (1 - k) * BAG_HALF, 0)) -- уменьшенный мешок стоит дном на земле
		* CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
		* CFrame.Angles(rng:NextNumber(-tilt, tilt), 0, rng:NextNumber(-tilt, tilt))
	m:PivotTo(final)
	m.Parent = marker
	-- Значок над своим мешком, виден сквозь предметы и издалека: игрок находит все свои брошенные мешки. Появляется, когда мешок приземлился.
	local icon = Instance.new("BillboardGui")
	icon.Name = "BagIcon"
	icon.Size = UDim2.fromOffset(48, 58)
	icon.StudsOffset = Vector3.new(0, 4, 0)
	icon.AlwaysOnTop = true
	icon.MaxDistance = 400
	icon.Enabled = false
	local glyph = Instance.new("TextLabel")
	glyph.Size = UDim2.new(1, 0, 0, 40)
	glyph.BackgroundTransparency = 1
	glyph.Text = "🎒"
	glyph.TextScaled = true
	glyph.Parent = icon
	local num = Instance.new("TextLabel")
	num.Position = UDim2.fromOffset(0, 38)
	num.Size = UDim2.new(1, 0, 0, 18)
	num.BackgroundTransparency = 1
	num.Font = Enum.Font.GothamBold
	num.TextScaled = true
	num.TextColor3 = Color3.new(1, 1, 1)
	num.TextStrokeTransparency = 0.3
	num.Text = tostring(count)
	num.Parent = icon
	icon.Adornee = marker
	icon.Parent = marker
	local flight = marker:GetAttribute("ThrowTime")
	local landed = (marker:GetAttribute("ThrowAt") or 0) + (flight or 0)
	task.delay(math.max(0, landed - workspace:GetServerTimeNow()), function()
		icon.Enabled = true
	end)
	-- Брошенный мешок летит по дуге от рук к месту падения (сервер даёт точку, время и высоту дуги).
	local from, at, time, peak = marker:GetAttribute("ThrowFrom"), marker:GetAttribute("ThrowAt"), marker:GetAttribute("ThrowTime"), marker:GetAttribute("ThrowPeak")
	if typeof(from) ~= "Vector3" or not at or not time then
		return
	end
	local a = { from.X, from.Y, from.Z }
	local b = { final.Position.X, final.Position.Y, final.Position.Z }
	local spin = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)).Unit * rng:NextNumber(throwCfg.Spin.min, throwCfg.Spin.max) * time * 2 * math.pi -- кувырок в полёте вокруг случайной оси: скорость вращения постоянная, к концу полёта оборот гаснет
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if not m.Parent then
			conn:Disconnect()
			return
		end
		local f = (workspace:GetServerTimeNow() - at) / time
		if f >= 1 then
			-- Мешок в лотке: пока дверца накрывает лоток, он сжимается (иначе торчал бы сквозь неё); сервер уберёт его, когда дверца закрыта.
			local lid = marker:GetAttribute("LidAt")
			local s = if lid then Recycler.bagScale(recyclerCfg, workspace:GetServerTimeNow() - lid) else 1
			m:ScaleTo(k * s)
			m:PivotTo(final - Vector3.new(0, k * (1 - s) * BAG_HALF, 0)) -- уменьшаясь под дверцей, мешок остаётся на дне
			if not lid then
				conn:Disconnect()
			end
			return
		end
		local p = Throw.point(a, b, peak or 0, f)
		m:PivotTo(CFrame.new(p[1], p[2], p[3]) * CFrame.fromAxisAngle(spin.Unit, spin.Magnitude * (1 - f)) * final.Rotation)
	end)
end
local dropped = workspace:WaitForChild("DroppedBags")
dropped.ChildAdded:Connect(showDropped)
for _, m in dropped:GetChildren() do
	showDropped(m)
end
