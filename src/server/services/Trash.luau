-- Личный мусор на сервере: список из seed, проверка сбора (действие "collect"), мешок в руках, бросок полного мешка ("drop", сила 0..1 от времени зажатия).
-- Мешок летит по дуге (Shared/Throw); упавший в лоток машины уходит в переработку: Events.BagRecycled(player, count).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Loot = require(Shared.Loot)
local Layout = require(Shared.Layout)
local IslandShape = require(Shared.IslandShape)
local lootCfg = require(Shared.Config.Loot)
local islandCfg = require(Shared.Config.Island)
local Cave = require(Shared.Cave)
local caveCfg = require(Shared.Config.Cave)
local Actions = require(script.Parent.Parent.Actions)
local Events = require(script.Parent.Parent.Events)
local Profile = require(script.Parent.Profile)
local RecyclerBuilder = require(script.Parent.Parent.builders.RecyclerBuilder)
local Recycler = require(Shared.Recycler)
local recyclerCfg = require(Shared.Config.Recycler)
local recyclerAnim = require(Shared.Config.RecyclerAnim)
local Oxygen = require(Shared.Oxygen)
local Upgrades = require(Shared.Upgrades)
local Monetize = require(Shared.Monetize)
local ProfileData = require(Shared.Profile)
local Economy = require(Shared.Economy)
local econ = require(Shared.Economy.Config)
local oxygenCfg = require(Shared.Oxygen.Config)
local Throw = require(Shared.Throw)
local throwCfg = require(Shared.Config.Throw)

local M = {}

local layout = Layout.new(islandCfg)
local swim = layout:swim()
local ground = Loot.groundFn(IslandShape.new(islandCfg, layout), islandCfg.Cell, function(x, z)
	return Cave.sandTop(caveCfg, x, z)
end)

local bagRemote: RemoteEvent
local noteRemote: RemoteEvent
local dropped: Folder
local lists = {} -- [Player] = список мусора
local states = {} -- [Player] = { bag штук, levels штук по уровням глубины 1..3, collected, capacity вместимость мешка }
local lastDrop = {}
local defaults = Upgrades.stats(econ, ProfileData.default(econ))

local function sum(levels: { number }): number
	local n = 0
	for _, c in levels do
		n += c
	end
	return n
end

local function sendBag(player: Player, collectedId: number?)
	local st = states[player]
	player:SetAttribute("BagCount", st.bag) -- реплицируется всем: по ним рисуется мешок в руках
	player:SetAttribute("BagSize", st.capacity)
	bagRemote:FireClient(player, st.bag, st.capacity, collectedId)
end

-- Вместимость мешка по уровню улучшения «Мешок» из профиля (до загрузки профиля стартовая).
local function refreshCapacity(player: Player)
	local st, profile = states[player], Profile.get(player)
	if st then
		st.capacity = Monetize.bagCapacity(Economy.bagCapacity(econ, if profile then profile.up.bag else 0), player:GetAttribute("Pass_bigbag") == true)
	end
end

-- Препятствия для мусора: всё в Workspace.Decor и растения в Workspace.Seafloor (атрибут Species). Коробки по осям мира снимаются
-- с того, что стоит в мире, поэтому модель, поставленная вместо заглушки (в ту же папку, растение — с атрибутом Species), работает
-- так же. Строка публикуется в ReplicatedStorage.TrashObstacles: по ней клиент раскладывает мусор так же, как сервер.
local env
local function publishObstacles()
	local boxes = {}
	local function add(inst: Instance)
		local cf, size
		if inst:IsA("Model") then
			cf, size = inst:GetBoundingBox()
		elseif inst:IsA("BasePart") then
			cf, size = inst.CFrame, inst.Size
		else
			return
		end
		local h = size / 2
		local function along(axis: Vector3): number
			return math.abs(cf.XVector:Dot(axis)) * h.X + math.abs(cf.YVector:Dot(axis)) * h.Y + math.abs(cf.ZVector:Dot(axis)) * h.Z
		end
		local ex, ey, ez = along(Vector3.xAxis), along(Vector3.yAxis), along(Vector3.zAxis)
		table.insert(boxes, { cf.X - ex, cf.X + ex, cf.Z - ez, cf.Z + ez, cf.Y - ey, cf.Y + ey })
	end
	local decor = workspace:FindFirstChild("Decor")
	if decor then
		for _, c in decor:GetChildren() do
			add(c)
		end
	end
	local seafloor = workspace:FindFirstChild("Seafloor")
	if seafloor then
		for _, c in seafloor:GetChildren() do
			if c:GetAttribute("Species") then
				add(c)
			end
		end
	end
	local value = ReplicatedStorage:FindFirstChild("TrashObstacles") or Instance.new("StringValue")
	value.Name = "TrashObstacles"
	value.Value = Loot.encodeBoxes(boxes)
	value.Parent = ReplicatedStorage
	-- пол пещеры: лучи сверху вниз по сетке (из воды пещеры, ниже потолка); область — у зоны пола пещеры (Config/Loot, Place = "caveFloor")
	local area
	for _, z in lootCfg.Zones do
		if z.Place == "caveFloor" then
			area = z.Area
		end
	end
	local floorStr = ""
	if area then
		local step, x0, z0 = 3, area.minX - 3, area.minZ - 3
		local nx, nz = math.ceil((area.maxX + 3 - x0) / step) + 1, math.ceil((area.maxZ + 3 - z0) / step) + 1
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { workspace.Terrain }
		params.IgnoreWater = true
		local vals = table.create(nx * nz, "")
		for iz = 0, nz - 1 do
			for ix = 0, nx - 1 do
				local hit = workspace:Raycast(Vector3.new(x0 + ix * step, -295, z0 + iz * step), Vector3.new(0, -110, 0), params)
				if hit then
					vals[iz * nx + ix + 1] = tostring(math.floor((hit.Position.Y + 400) * 10 + 0.5))
				end
			end
		end
		floorStr = ("%d,%d,%d,%d,%d|"):format(x0, z0, step, nx, nz) .. table.concat(vals, ",")
	end
	local floorValue = ReplicatedStorage:FindFirstChild("TrashCaveFloor") or Instance.new("StringValue")
	floorValue.Name = "TrashCaveFloor"
	floorValue.Value = floorStr
	floorValue.Parent = ReplicatedStorage
	env = require(Shared.TrashWorld)(value.Value, floorValue.Value)
end

local function onPlayer(player: Player)
	lists[player] = Loot.generate(lootCfg, swim, Loot.seedFor(player.UserId, 1), ground, env)
	states[player] = { bag = 0, levels = { 0, 0, 0 }, collected = {}, capacity = Economy.bagCapacity(econ, 0) }
	player.CharacterAdded:Connect(function()
		sendBag(player, nil)
	end)
end

local function take(player: Player, st, list, id: number)
	st.bag += 1
	st.levels[Economy.levelOfDepth(econ, lootCfg.SurfaceY - list[id].y)] += 1
	st.collected[id] = true
	sendBag(player, id)
end

-- Подбор по нажатию; перчатки уровней 4 и 8 берут за раз 2 и 3 штуки (ближайшие к игроку).
local function collect(player: Player, id: number)
	local list, st = lists[player], states[player]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (list and st and root) then
		return
	end
	local profile = Profile.get(player)
	local stats = if profile then Upgrades.stats(econ, profile) else defaults
	local p = root.Position
	local pos = { x = p.X, y = p.Y, z = p.Z }
	if Loot.pickup(lootCfg, list, st, id, pos) then
		take(player, st, list, id)
		for _ = 2, stats.pickCount do
			local near = Loot.nearest(lootCfg, list, st.collected, pos)
			if not near or st.bag >= st.capacity then
				break
			end
			take(player, st, list, near.id)
		end
	else
		sendBag(player, nil) -- клиент вернёт предсказанно скрытую деталь
	end
end

-- Невидимый маркер брошенного мешка с числом мусора (картинку рисует клиент по атрибутам). Мешок личный: видит и берёт только владелец (Owner).
local function newMarker(levels: { number }, cf: CFrame, owner: Player): Part
	local marker = Instance.new("Part")
	marker.Name = "DroppedBag"
	marker.Size = Vector3.new(2.4, 2.4, 2.4)
	marker.Transparency = 1
	marker.Anchored, marker.CanCollide = true, false
	marker.CFrame = cf
	marker:SetAttribute("Count", sum(levels))
	marker:SetAttribute("Size", states[owner].capacity)
	for level, n in levels do
		marker:SetAttribute("L" .. level, n) -- мусор по уровням глубины: от него зависит, что выпадет из коробки
	end
	marker:SetAttribute("Owner", owner.UserId)
	return marker
end

-- Подсказка «Подобрать» на маркере. С пустыми руками мешок берётся, с полными меняется местами: свой остаётся на этом месте, чужой в руках.
local function addPrompt(marker: Part, enabled: boolean)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Мешок"
	prompt.ActionText = "Подобрать"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Enabled = enabled
	prompt.Parent = marker
	prompt.Triggered:Connect(function(who: Player)
		local st = states[who]
		if not (st and marker.Parent and who.UserId == marker:GetAttribute("Owner")) then
			return
		end
		local taken, held = { marker:GetAttribute("L1") or 0, marker:GetAttribute("L2") or 0, marker:GetAttribute("L3") or 0 }, st.levels
		local cf = marker.CFrame
		marker:Destroy()
		st.levels, st.bag = taken, sum(taken)
		if sum(held) > 0 then
			local swapped = newMarker(held, cf, who)
			addPrompt(swapped, true)
			swapped.Parent = dropped
		end
		sendBag(who, nil)
	end)
	return prompt
end

-- Бросить мешок: он летит по дуге на дальность от силы (0..1), на земле в точке падения ложится невидимый маркер с числом мусора (картинку и полёт рисует клиент по атрибутам Throw*).
-- Упал у приёмника машины, мешок уходит в переработку, иначе его можно подобрать.
local function dropBag(player: Player, power: number?)
	local st = states[player]
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not st or not root or os.clock() - (lastDrop[player] or 0) < throwCfg.Cooldown then
		return
	end
	if not Loot.canThrow(st.bag, st.capacity) then -- бросить можно только полный мешок
		lastDrop[player] = os.clock()
		noteRemote:FireClient(player, ("Мешок ещё не полный: %d из %d"):format(st.bag, st.capacity))
		return
	end
	lastDrop[player] = os.clock()
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	local dist = Throw.distance(throwCfg, power or 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char, dropped }
	local target = root.Position + flat * dist
	-- Целишься в лоток машины: попадание считаем по точке прицела в осях машины, а не по лучу вниз (луч уткнулся бы в крышу корпуса над лотком).
	local machine = RecyclerBuilder.machineFor(player)
	local inTray = false
	local ground: Vector3
	if machine then
		local p = machine.CFrame:PointToObjectSpace(target)
		inTray = Recycler.aimsAt(recyclerCfg, recyclerAnim, { p.X, p.Y, p.Z })
		if inTray then
			ground = machine.CFrame:PointToWorldSpace(Vector3.new(table.unpack(Recycler.trayLanding(recyclerCfg, recyclerAnim, { p.X, p.Y, p.Z })))) -- в лоток, на дно
		end
	end
	if not inTray then
		local hit = workspace:Raycast(target + Vector3.new(0, 60, 0), Vector3.new(0, -200, 0), params)
		ground = if hit then hit.Position else target - Vector3.new(0, 3, 0)
	end
	local from = root.Position + flat * throwCfg.Hands.forward + Vector3.new(0, throwCfg.Hands.up, 0)
	local flight = Throw.flightTime(throwCfg, dist)
	local count, levels = st.bag, st.levels
	st.bag, st.levels = 0, { 0, 0, 0 }
	sendBag(player, nil)

	local marker = newMarker(levels, CFrame.new(ground + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, root.Orientation.Y / 57.2958, 0), player)
	marker:SetAttribute("ThrowFrom", from)
	marker:SetAttribute("ThrowAt", workspace:GetServerTimeNow())
	marker:SetAttribute("ThrowTime", flight)
	marker:SetAttribute("ThrowPeak", Throw.peak(throwCfg, dist))
	if inTray then
		marker:SetAttribute("LidAt", workspace:GetServerTimeNow() + flight) -- когда начнёт ходить дверца: клиент сжимает мешок под ней
		-- мешок упал в лоток: лежит в нём, пока дверца закрывается, потом исчезает (под дверцей), а дверца открывается и там пусто
		marker.Parent = dropped
		task.delay(flight, function()
			if player.Parent then
				Events.BagRecycled:Fire(player, count, levels) -- с этого момента идёт анимация дверцы
			end
			task.delay(Recycler.CLOSED_AT, marker.Destroy, marker)
		end)
		return
	end

	local prompt = addPrompt(marker, false) -- пока мешок в полёте, его не подобрать
	marker.Parent = dropped
	task.delay(flight, function()
		if prompt.Parent then
			prompt.Enabled = true
		end
	end)
end

function M.Init(remotes: Folder)
	bagRemote = remotes.Bag
	noteRemote = remotes.Note
	dropped = workspace:FindFirstChild("DroppedBags") or Instance.new("Folder")
	dropped.Name = "DroppedBags"
	dropped.Parent = workspace
	Actions.on("collect", collect, { "integer:1" })
	Actions.on("drop", dropBag, { "number:0:1?" })
	Actions.debug("fillBag", function(player: Player, n) -- только в Studio: наполнить мешок для проверки
		local st, count = states[player], Actions.num(n)
		if st and count then
			st.bag = math.clamp(math.floor(count), 0, st.capacity)
			st.levels = { st.bag, 0, 0 }
			sendBag(player, nil)
		end
	end)
end

function M.Start()
	publishObstacles() -- до первого игрока: декор и растения уже построены (Main)
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		lists[p], states[p], lastDrop[p] = nil, nil, nil
	end)
	-- мешок переживает выход из игры; собранный мусор зоны не хранится: после входа зона снова полная
	Profile.provide("bagz", function(player)
		return states[player] and states[player].levels
	end)
	Events.ProfileLoaded:Connect(function(player, profile)
		local st = states[player]
		if st then
			refreshCapacity(player)
			for level, n in profile.bagz do -- прибавляем: игрок мог успеть собрать до загрузки
				local add = math.min(n, st.capacity - st.bag)
				st.levels[level] += add
				st.bag += add
			end
			sendBag(player, nil)
		end
	end)
	Events.StatsChanged:Connect(function(player) -- улучшение куплено: вместимость могла вырасти
		if states[player] then
			refreshCapacity(player)
			sendBag(player, nil)
		end
	end)
	Events.OutOfAir:Connect(function(player)
		local st = states[player]
		if not st then
			return
		end
		local had = st.bag
		local lost = Oxygen.lost(oxygenCfg, had)
		st.levels = Economy.removeFromBag(st.levels, lost)
		st.bag = sum(st.levels) -- потерянное уже собрано (collected): зона не пополняется, мусор конечный
		sendBag(player, nil)
		noteRemote:FireClient(player, if lost > 0 then ("Кислород кончился: потеряно %d из %d"):format(lost, had) else "Кислород кончился")
	end)
end

return M
