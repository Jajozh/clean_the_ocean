-- Клиент личного мусора: локальные детали только в радиусе вокруг игрока (Config.Loot.Stream), сбор по E.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Loot = require(Shared.Loot)
local Layout = require(Shared.Layout)
local IslandShape = require(Shared.IslandShape)
local cfg = require(Shared.Config.Loot)
local islandCfg = require(Shared.Config.Island)
local Cave = require(Shared.Cave)
local caveCfg = require(Shared.Config.Cave)
local models = require(Shared.Config.TrashModels)
local VM = require(Shared.ViewmodelModel)
local AssetService = game:GetService("AssetService")
local remotes = require(Shared.Remotes).get()
local act = remotes:WaitForChild("Act")
local bagUpdate = remotes:WaitForChild("Bag")

local REFRESH = 0.3
local SWAY_RADIUS = 80 -- качаем в воде только близкое: сотни деталей, а не тысячи
local swaying = {} -- swaying[id] = Part
local stream = cfg.Stream
local player = Players.LocalPlayer

local layout = Layout.new(islandCfg)
local ground = Loot.groundFn(IslandShape.new(islandCfg, layout), islandCfg.Cell, function(x, z)
	return Cave.sandTop(caveCfg, x, z)
end)
-- коробки растений и декора публикует сервер (services/Trash): с ними раскладка совпадает с серверной
local obstacles = ReplicatedStorage:WaitForChild("TrashObstacles") :: StringValue
local caveFloor = ReplicatedStorage:WaitForChild("TrashCaveFloor") :: StringValue -- пол пещеры, замеренный сервером
local list = Loot.generate(cfg, layout:swim(), Loot.seedFor(player.UserId, 1), ground, require(Shared.TrashWorld)(obstacles.Value, caveFloor.Value))
local collected = {} -- подтверждено сервером
local pending = {} -- предсказано, ждём ответ
local colors, materials = {}, {}
for _, t in cfg.Types do
	colors[t.id] = Color3.fromRGB(t.color[1], t.color[2], t.color[3])
	materials[t.id] = Enum.Material[t.material]
end

local folder = Instance.new("Folder")
folder.Name = "LocalTrash"
folder.Parent = workspace

-- Детали живут только рядом с игроком: built[id] = Part, очередь создания разгружается Heartbeat по PerFrame штук.
local built = {}
local queue, queued = {}, {} -- queue[head..tail]: id в порядке добавления; queued[id] = true
local head, tail = 1, 0
local index = Loot.index(list, stream.Cell)

-- Шаблоны MeshPart по имени модели: меши грузятся параллельно один раз, дальше Clone. Не загрузился меш: обычный куб.
local templates = {}
do
	local left = 0
	for _, t in cfg.Types do
		for _, name in t.models do
			left += 1
			task.spawn(function()
				local m = models[name]
				local ok, mp = pcall(function()
					return AssetService:CreateMeshPartAsync(Content.fromUri(m.mesh))
				end)
				if ok then
					mp.TextureID = m.tex
					mp.Anchored, mp.CanCollide, mp.CanQuery, mp.CanTouch, mp.CastShadow = true, false, false, false, false
				end
				templates[name] = if ok then mp else false
				left -= 1
			end)
		end
	end
	while left > 0 do
		task.wait()
	end
end

local scaleOf = {}
for _, t in cfg.Types do
	scaleOf[t.id] = t.scale
end
local liftOf = {} -- liftOf[zone] = Lift зон, лежащих на песке
for _, z in cfg.Zones do
	liftOf[z.id] = if z.OnGround then z.Lift else nil
end
local bases = {} -- bases[id] = исходный CFrame

local function build(item)
	local name = Loot.modelFor(cfg, item.type, item.id)
	local tpl = templates[name]
	local part
	if tpl then
		part = tpl:Clone()
		local s = models[name].size
		part.Size = Vector3.new(s[1], s[2], s[3]) * scaleOf[item.type]
	else
		part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Size = Vector3.one * 1.5
		part.Color = colors[item.type]
		part.Material = materials[item.type]
	end
	local y = item.y
	if liftOf[item.zone] then -- на песке: центр модели на половину её высоты над грунтом (сервер считал центр на Lift)
		local sz = models[name].size
		y += math.max(sz[1], sz[2], sz[3]) * scaleOf[item.type] / 2 + 0.05 - liftOf[item.zone] -- по самой длинной стороне: кувыркнутый предмет не уходит в песок
	end
	local rnd = Random.new(item.id) -- хаотичный, но одинаковый при каждой подгрузке поворот по всем осям
	local base = CFrame.new(item.x, y, item.z) * CFrame.Angles(rnd:NextNumber(0, 6.28), rnd:NextNumber(0, 6.28), rnd:NextNumber(0, 6.28))
	part.CFrame = base
	bases[item.id] = base
	part.Parent = folder
	built[item.id] = part
end

-- Подсказка «E» на ближайшем.
local hint = Instance.new("BillboardGui")
hint.Size = UDim2.fromOffset(40, 40)
hint.StudsOffset = Vector3.new(0, 2, 0)
hint.AlwaysOnTop = true
local hintLabel = Instance.new("TextLabel")
hintLabel.Size = UDim2.fromScale(1, 1)
hintLabel.BackgroundColor3 = Color3.new(0, 0, 0)
hintLabel.BackgroundTransparency = 0.3
hintLabel.TextColor3 = Color3.new(1, 1, 1)
hintLabel.Font = Enum.Font.GothamBold
hintLabel.TextScaled = true
hintLabel.Text = "E"
hintLabel.Parent = hint

local function hidden(id: number)
	return collected[id] or pending[id]
end

local function rootPos(): Vector3?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root and root.Position
end

-- Подгрузка по радиусу: в очередь идут предметы клеток рядом, убираются дальние и собранные/предсказанные.
local function refresh()
	local pos = rootPos()
	if not pos then
		return
	end
	local near = {} -- near[key] = true: клетки в радиусе
	-- по высоте тоже радиус: на уровнях 2 и 3 мусор во всей толще воды, а клетки — столбы от поверхности до дна пещеры
	local function far(item): boolean
		return math.abs(item.y - pos.Y) > stream.Radius
	end
	for _, key in Loot.cellsNear(pos.X, pos.Z, stream.Radius, stream.Cell) do
		near[key] = true
		for _, item in index[key] or {} do
			if not built[item.id] and not queued[item.id] and not hidden(item.id) and not far(item) then
				queued[item.id] = true
				tail += 1
				queue[tail] = item.id
			end
		end
	end
	table.clear(swaying)
	for id, part in built do
		local item = list[id]
		if hidden(id) or far(item) or not near[Loot.cellKey(Loot.cellOf(item.x, item.z, stream.Cell))] then
			part:Destroy()
			built[id] = nil
		elseif item.y < cfg.SurfaceY and (Vector3.new(item.x, item.y, item.z) - pos).Magnitude < SWAY_RADIUS then
			swaying[id] = part
		end
	end
	local nearest = Loot.nearest(cfg, list, setmetatable({}, { __index = function(_, id) return hidden(id) end }), { x = pos.X, y = pos.Y, z = pos.Z })
	if nearest and built[nearest.id] then
		hint.Adornee = built[nearest.id]
		hint.Parent = workspace
	else
		hint.Adornee = nil
		hint.Parent = nil
	end
end

-- Мешок для HUD: атрибуты игрока.
local bag, bagSize = 0, cfg.BagSize
local function publish()
	player:SetAttribute("BagCount", bag)
	player:SetAttribute("BagSize", bagSize)
end
publish()

bagUpdate.OnClientEvent:Connect(function(newBag: number, size: number, collectedId: number?)
	bag, bagSize = newBag, size
	if collectedId then
		collected[collectedId] = true
		pending[collectedId] = nil
	else
		table.clear(pending) -- отказ или сброс: возвращаем предсказанные детали
	end
	publish()
	refresh()
end)

-- Подобранный предмет залетает в мешок: копия летит к мешку по дуге сверху (в первом лице — к вьюмодели, в третьем — к мешку перед грудью) и уменьшается.
local FLY_TIME = 0.45
local ARC = 2.5 -- высота дуги над прямой линией, студы: предмет влетает в горловину сверху
local function bagTarget(): Vector3?
	local cam = workspace.CurrentCamera
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (cam and head and root) then
		return nil
	end
	if (cam.CFrame.Position - head.Position).Magnitude < 2 then
		return (cam.CFrame * CFrame.new(VM.BagOffset.x, VM.BagOffset.y + 0.8, VM.BagOffset.z)).Position
	end
	return (root.CFrame * CFrame.new(0, 0.6, -2)).Position
end

local function fly(part: BasePart)
	local ghost = part:Clone()
	ghost.Parent = workspace
	local from, size0, t0 = ghost.CFrame, ghost.Size, os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local a = math.min((os.clock() - t0) / FLY_TIME, 1)
		local goal = bagTarget()
		if not goal or a >= 1 then
			conn:Disconnect()
			ghost:Destroy()
			return
		end
		local e = a * a * (3 - 2 * a)
		ghost.CFrame = CFrame.new(from.Position:Lerp(goal, e) + Vector3.new(0, math.sin(math.pi * a) * ARC, 0)) * from.Rotation
		ghost.Size = size0 * (1 - 0.7 * e)
	end)
end

local function collect(_, state)
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	local pos = rootPos()
	if not pos or bag >= bagSize then
		return Enum.ContextActionResult.Sink
	end
	local near = Loot.nearest(cfg, list, setmetatable({}, { __index = function(_, id) return hidden(id) end }), { x = pos.X, y = pos.Y, z = pos.Z })
	if near then
		if built[near.id] then
			fly(built[near.id])
		end
		pending[near.id] = true
		act:FireServer("collect", near.id)
		refresh()
	end
	return Enum.ContextActionResult.Sink
end
ContextActionService:BindAction("CollectTrash", collect, true, Enum.KeyCode.E)
ContextActionService:SetTitle("CollectTrash", "СБОР")
ContextActionService:SetPosition("CollectTrash", UDim2.new(1, -110, 1, -170))

-- Создание деталей из очереди (не больше PerFrame за кадр) и покачивание подводного мусора (течение) вблизи игрока.
RunService.Heartbeat:Connect(function()
	local n = 0
	while head <= tail and n < stream.PerFrame do
		local id = queue[head]
		queue[head] = nil
		head += 1
		queued[id] = nil
		if not built[id] and not hidden(id) then
			build(list[id])
			n += 1
		end
	end
	if head > tail then -- очередь пуста: сбрасываем индексы, чтобы массив не рос
		head, tail = 1, 0
	end
	local t = os.clock()
	for id, part in swaying do
		local dy, roll, yaw = Loot.drift(id, t)
		part.CFrame = bases[id] * CFrame.new(0, dy, 0) * CFrame.Angles(roll, yaw, 0)
	end
end)

-- Цикл: пересчёт деталей раз в REFRESH.
while true do
	task.wait(REFRESH)
	refresh()
end
