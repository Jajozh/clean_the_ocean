-- Строит остров v8 (песок и плоская трава, пляж с хабом и базами, подводная часть) и океан в Workspace. Идемпотентно.
-- В edit-режиме Studio require кэширует модуль: чтобы перестроить после правок, клонируй всю папку Shared и вызови require(клон.IslandBuilder).build()
-- Зависимости берём рядом с модулем (script.Parent), а не по пути ReplicatedStorage.Shared:
-- тогда клон всей папки Shared целиком получает свежий кэш require.
local Shared = script.Parent

local Config = require(Shared.Config.Island)
local Layout = require(Shared.Layout).new(Config)
local Shape = require(Shared.IslandShape).new(Config, Layout)

-- Морское дно (скат, столбы, корабль, водолаз) пишет другой модуль и конфиг: на старом конфиге просто пропускаем.
local SeabedModule = Shared:FindFirstChild("Seabed")
local Seabed = if SeabedModule then require(SeabedModule) else nil
local Sea = (Config :: any).Sea
local seabed = if Seabed ~= nil and Sea ~= nil then (Seabed :: any).new(Config, Layout) else nil
-- Нижняя отметка глубокой воды/дна или nil, если морского дна нет.
local DEEP_Y = if seabed ~= nil then -(2 + Sea.Bottom) else nil
local DEEP_FLOOR = 20 -- толщина песка под глубокой водой

local GROUND_Y = 2 -- верх песка (суша плоская); Layout считает от y = 0, всё остальное стоит на этой высоте
local SLOT_HEIGHT = 1 -- слот лежит низом на песке
local SEABED_THICKNESS = 8
local WATER_TOP_Y = -2
local WALL_TOP_Y = 60
local WALL_THICKNESS = 4
local WATER_STRIP = 150 -- ширина полосы заливки воды по Z
local ROCK_SHADES = { Color3.fromRGB(168, 84, 30), Color3.fromRGB(150, 72, 26) }
local BARRIER_HEIGHT = 80 -- стены по суше: выше самой высокой горы (2 + 9 * 7 = 65)

-- Цвета из Config.IslandStyle.colors (модуль может отсутствовать); иначе значения по умолчанию.
local okStyle, StyleCfg = pcall(function()
	return require(Shared.Config.IslandStyle)
end)
local styleColors: any = if okStyle and type(StyleCfg) == "table" then StyleCfg.colors else nil
local function styleColor(key: string, r: number, g: number, b: number): Color3
	local c = if styleColors ~= nil then styleColors[key] else nil
	if typeof(c) == "Color3" then
		return c
	elseif type(c) == "table" and (c.r or c[1]) then
		return Color3.fromRGB(c.r or c[1], c.g or c[2], c.b or c[3])
	end
	return Color3.fromRGB(r, g, b)
end

local SAND_COLOR = styleColor("sand", 240, 170, 70)
local BARRIER_DEBUG_COLOR = Color3.fromRGB(255, 40, 40)
local POST_COLOR = Color3.fromRGB(150, 110, 70)
local COUNTER_COLOR = Color3.fromRGB(235, 225, 200)
local PLATFORM_COLOR = Color3.fromRGB(176, 124, 74)
local FENCE_COLOR = Color3.fromRGB(245, 240, 225)
local PLATE_COLOR = Color3.fromRGB(170, 170, 170)
local ROOF_COLOR = Color3.fromRGB(245, 245, 245)
local STRIPE_RED = Color3.fromRGB(210, 50, 50)
local STRIPE_GREEN = Color3.fromRGB(60, 180, 80)

local GRASS_COLOR = styleColor("grass", 140, 200, 40)
local WATER_COLOR = styleColor("water", 30, 190, 225)

-- Верх суши в мировой точке: Shape:groundY по клетке, если контракт v4 его даёт, иначе плоский GROUND_Y.
local function groundAt(x: number, z: number): number
	local fn = (Shape :: any).groundY
	if fn == nil then
		return GROUND_Y
	end
	local cell = Config.Cell
	return fn(Shape, math.floor(x / cell), math.floor(z / cell)) or GROUND_Y
end

local SLOT_COLORS = {
	Showcase = Color3.fromRGB(150, 210, 255),
	ShowcaseButton = Color3.fromRGB(40, 90, 220),
	Recycler = Color3.fromRGB(210, 50, 50),
	Polisher = Color3.fromRGB(230, 170, 40),
}

local SLOT_LABELS = {
	Showcase = "Витрина",
	ShowcaseButton = "Кнопка",
	Recycler = "Переработка мусора",
	Polisher = "Полировка",
}

local BUILDING_LABELS = { Shop = "Магазин", Upgrades = "Апгрейды" }

local NUMBERED = { Showcase = true, ShowcaseButton = true }

-- MaterialVariant для суши/обрывов из Config.IslandTextures (может отсутствовать или быть пустым). Возвращает, применились ли.
local VARIANTS = {
	{ key = "grass", name = "IslandGrass", base = Enum.Material.Grass },
	{ key = "dirt", name = "IslandDirt", base = Enum.Material.Plastic },
	{ key = "sand", name = "IslandSand", base = Enum.Material.Sand },
}
local VOXEL_VARIANT = "IslandVoxel"
local variantName: { [string]: string } = {}

-- Воксельные кубики гор: MaterialVariant IslandVoxel приходит через Rojo (src/materials/IslandVoxel.model.json):
-- серая карта цвета (цвет даёт сама деталь) и нормали, один тайл = клетка 4 студа. Код его только находит.
local function findVoxel()
	local mv = game:GetService("MaterialService"):FindFirstChild(VOXEL_VARIANT)
	variantName.voxel = if mv and mv:IsA("MaterialVariant") then VOXEL_VARIANT else nil
end

-- Во время игры свойства MaterialVariant писать нельзя (нужны права плагина): берём те, что уже лежат в MaterialService.
local function useExistingMaterials()
	variantName = {}
	local ms = game:GetService("MaterialService")
	for _, v in VARIANTS do
		if ms:FindFirstChild(v.name) then
			variantName[v.key] = v.name
		end
	end
	findVoxel()
end

local function applyMaterials(): boolean
	variantName = {}
	local ok, tex = pcall(function()
		return require(Shared.Config.IslandTextures)
	end)
	local ms = game:GetService("MaterialService")
	for _, v in VARIANTS do
		for _, old in ms:GetChildren() do
			if old:IsA("MaterialVariant") and old.Name == v.name then
				old:Destroy()
			end
		end
		local id = if ok and type(tex) == "table" then tex[v.key] else nil
		if type(id) == "string" and id ~= "" then
			local mv = Instance.new("MaterialVariant")
			mv.Name = v.name
			mv.BaseMaterial = v.base
			mv.ColorMap = id
			mv.StudsPerTile = 4
			mv.Parent = ms
			variantName[v.key] = v.name
		end
	end
	findVoxel()
	return next(variantName) ~= nil
end

local function makePart(name: string, size: Vector3, cf: CFrame, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = Enum.Material.Plastic
	part.Anchored = true
	part.Parent = parent
	return part
end

local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function addLabel(part: Part, text: string)
	-- Надпись на верхней грани самой модели, а не над ней.
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.Adornee = part
	local label = Instance.new("TextLabel")
	-- Верх грани Top повёрнут на 90° к взгляду с берега: крутим метку и меняем размеры местами.
	label.Rotation = 90
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(part.Size.Z / part.Size.X, part.Size.X / part.Size.Z)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = gui
	gui.Parent = part
end

-- Надпись на передней (+Z) грани здания: у Part грань Back смотрит в +Z.
local function addFrontLabel(part: Part, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.Adornee = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(40, 40, 40)
	label.Text = text
	label.Parent = gui
	gui.Parent = part
end

local function buildBases(island: Folder)
	local bases = folder("Bases", island)
	local slots = Layout:baseSlots()
	for i = 1, Config.MaxPlayers do
		local model = Instance.new("Model")
		model.Name = "Base" .. i
		model:SetAttribute("BaseIndex", i)
		local rot = CFrame.Angles(0, Layout:baseYaw(i), 0)

		local deck = Layout:platform(i)
		for name, r in { Platform = deck, PlatformWing = Layout:wing(i) } do
			local cx, cz = (r.minX + r.maxX) / 2, (r.minZ + r.maxZ) / 2
			local board = makePart(name, Vector3.new(r.maxX - r.minX, r.height, r.maxZ - r.minZ), CFrame.new(cx, groundAt(cx, cz) + r.height / 2, cz), PLATFORM_COLOR, model)
			board.TopSurface = Enum.SurfaceType.Studs -- лего-шипы, как у подиумов
		end

		local fence = Instance.new("Folder")
		fence.Name = "Fence"
		fence.Parent = model
		for k, r in Layout:fence(i) do
			local cx, cz = (r.minX + r.maxX) / 2, (r.minZ + r.maxZ) / 2
			local h = Config.Fence.Height
			local wall = makePart("Fence" .. k, Vector3.new(r.maxX - r.minX, h, r.maxZ - r.minZ), CFrame.new(cx, groundAt(cx, cz) + h / 2, cz), FENCE_COLOR, fence)
			wall.TopSurface = Enum.SurfaceType.Studs
		end

		local counters = {}
		for _, slot in slots do
			local wp = Layout:slotWorldPosition(i, slot)
			local part = makePart(
				slot.name,
				Vector3.new(slot.sizeX, SLOT_HEIGHT, slot.sizeZ),
				CFrame.new(wp.x, wp.y + groundAt(wp.x, wp.z) + deck.height + SLOT_HEIGHT / 2, wp.z) * rot, -- на платформе базы
				SLOT_COLORS[slot.slotType],
				model
			)
			part:SetAttribute("SlotType", slot.slotType)
			part:SetAttribute("BaseIndex", i)

			local text = SLOT_LABELS[slot.slotType]
			if NUMBERED[slot.slotType] then
				counters[slot.slotType] = (counters[slot.slotType] or 0) + 1
				text ..= " " .. counters[slot.slotType]
			end
			addLabel(part, text)
		end
		model.Parent = bases
	end
end

local function buildHub(island: Folder)
	local hub = folder("Hub", island)
	for _, b in Layout:hubBuildings() do
		local model = Instance.new("Model")
		model.Name = b.id
		model:SetAttribute("BuildingId", b.id)
		local base = groundAt(b.x, b.z) -- верх земли под зданием
		local front = b.z + b.sizeZ / 2

		makePart("Plate", Vector3.new(b.sizeX, 1, b.sizeZ), CFrame.new(b.x, base + 0.5, b.z), PLATE_COLOR, model)

		-- Прилавок у передней кромки плиты, на нём надпись.
		local counter = makePart(
			"Counter",
			Vector3.new(b.sizeX - 2, 3, 3),
			CFrame.new(b.x, base + 1 + 1.5, front - 2),
			COUNTER_COLOR,
			model
		)
		addFrontLabel(counter, BUILDING_LABELS[b.id] or b.id)

		-- Четыре столба по углам.
		local postH = 8
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				makePart(
					"Post",
					Vector3.new(1, postH, 1),
					CFrame.new(b.x + sx * (b.sizeX / 2 - 0.5), base + 1 + postH / 2, b.z + sz * (b.sizeZ / 2 - 0.5)),
					POST_COLOR,
					model
				)
			end
		end

		-- Крыша-навес и яркая полоса по переднему краю.
		local roofY = base + 1 + postH + 0.5
		local roofW = b.sizeX + 2
		makePart("Roof", Vector3.new(roofW, 1, b.sizeZ + 2), CFrame.new(b.x, roofY, b.z), ROOF_COLOR, model)
		local stripeY = roofY + 1
		if b.id == "Upgrades" then
			local n = math.floor(roofW / 2)
			for k = 0, n - 1 do
				makePart(
					"Stripe",
					Vector3.new(roofW / n, 1, 1),
					CFrame.new(b.x - roofW / 2 + (k + 0.5) * roofW / n, stripeY, front + 0.5),
					if k % 2 == 0 then STRIPE_RED else ROOF_COLOR,
					model
				)
			end
		else
			makePart(
				"Stripe",
				Vector3.new(roofW, 1, 1),
				CFrame.new(b.x, stripeY, front + 0.5),
				STRIPE_GREEN,
				model
			)
		end
		model.Parent = hub
	end
end

local function buildSpawns(island: Folder)
	local spawns = folder("Spawns", island)
	for i = 1, Config.MaxPlayers do
		local sp = Layout:spawnPosition(i)
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "Spawn" .. i
		spawn.Size = Vector3.new(6, 1, 6)
		spawn.CFrame = CFrame.new(sp.x, sp.y + groundAt(sp.x, sp.z) + 0.5, sp.z) * CFrame.Angles(0, Layout:baseYaw(i), 0)
		spawn.Neutral = true
		spawn.Duration = 0 -- без защитного пузыря (ForceField) после спавна
		spawn.Anchored = true
		spawn.TopSurface = Enum.SurfaceType.Smooth
		-- Точка появления невидима и не мешает ходить: на пляже никаких плит.
		spawn.Transparency = 1
		spawn.CanCollide, spawn.CanQuery, spawn.CanTouch = false, false, false
		spawn.Parent = spawns
		for _, child in spawn:GetChildren() do
			if child:IsA("Decal") then
				child:Destroy()
			end
		end
	end
end

local function decor(part: Part)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
end

-- Горы природной формы (MountainShape): скруглённая форма из ровных столбиков ступеньками, как камень из мелких кубиков.
-- Пальмы на горах (Workspace.Scenery.Palms) остаются на месте: рельеф под каждой подгоняется к основанию ствола.
-- Кусты (Scenery.Bushes) переносятся на ближайшие ровные площадки; лишние, которым места нет, убираются.
local function voxelSkin(part: Part)
	if variantName.voxel then
		part.Material = Enum.Material.SmoothPlastic
		part.MaterialVariant = variantName.voxel
	end
end

-- Основания пальм на горах: низ нижнего сегмента ствола каждой пальмы.
local function palmAnchors(): { { x: number, z: number, y: number } }
	local out = {}
	local sc = workspace:FindFirstChild("Scenery")
	local palms = sc and sc:FindFirstChild("Palms")
	if palms == nil then
		return out
	end
	for _, f in palms:GetChildren() do
		local low: BasePart? = nil
		for _, p in f:GetChildren() do
			if p:IsA("BasePart") and p.Name == "Trunk" and (low == nil or p.Position.Y < (low :: BasePart).Position.Y) then
				low = p
			end
		end
		if low then
			table.insert(out, { x = low.Position.X, z = low.Position.Z, y = low.Position.Y - low.Size.Y / 2 })
		end
	end
	return out
end

-- Верх горы под точкой по деталям Land (луч сверху вниз): позиция и нормаль, nil мимо горы.
local function castDown(land: Instance, x: number, z: number): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { land }
	return workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -260, 0), params)
end

-- Кусты: пары деталей (большая плоская Bush и кубик рядом). Куст ставим целиком, как он собран, на ровную площадку горы:
-- все столбики под ним одной высоты, так ни один край не висит и не утоплен. Площадку берём ближайшую к прежнему месту,
-- травяные лучше каменных; от пальм и других кустов не ближе BUSH_GAP (на первом уступе BUSH_GAP_LOW), чтобы кусты не
-- сбивались в кучу. Ровных площадок на горе мало: куст, которому места не нашлось, убираем.
local BUSH_GAP = 3
local BUSH_GAP_LOW = 10 -- на первом уступе за пляжем ровного места много: там кусты реже, чтобы не было скопления
local BUSH_LOW_Y = 11 -- верх первого уступа не выше этого
local BUSH_MARGIN = 0 -- клеток ровного запаса вокруг куста
local function settleBushes(m: any)
	local sc = workspace:FindFirstChild("Scenery")
	local bushes = sc and sc:FindFirstChild("Bushes")
	if bushes == nil or m.tops == nil or m.kinds == nil then
		return
	end
	local big, small = {}, {}
	for _, p in bushes:GetChildren() do
		if p:IsA("BasePart") then
			table.insert(if p.Size.Y < p.Size.X * 0.85 then big else small, p)
		end
	end
	local groups = {}
	for _, b in big do
		groups[b] = { b }
	end
	for _, s in small do
		local best, bd = nil, math.huge
		for _, b in big do
			local d = (Vector2.new(b.Position.X, b.Position.Z) - Vector2.new(s.Position.X, s.Position.Z)).Magnitude
			if d < bd then
				best, bd = b, d
			end
		end
		if best then
			table.insert(groups[best], s)
		else
			s:Destroy() -- кубик без куста
		end
	end

	-- sq[k]: сторона самого большого ровного квадрата (в клетках), у которого клетка k левый нижний угол.
	local nx, nz, x0, z0, tops, cls = m.nx, m.nz, m.x0, m.z0, m.tops, m.cls
	local sq = table.create(nx * nz, 0)
	for j = nz - 1, 0, -1 do
		for i = nx - 1, 0, -1 do
			local k = j * nx + i + 1
			if cls[k] == 1 then
				local t = tops[k]
				if i < nx - 1 and j < nz - 1 and cls[k + 1] == 1 and cls[k + nx] == 1 and cls[k + nx + 1] == 1
					and tops[k + 1] == t and tops[k + nx] == t and tops[k + nx + 1] == t then
					sq[k] = 1 + math.min(sq[k + 1], sq[k + nx], sq[k + nx + 1])
				else
					sq[k] = 1
				end
			end
		end
	end

	local palms = palmAnchors()
	local placed = {} -- занятые квадраты { x0, x1, z0, z1 }
	local function free(ax0: number, ax1: number, az0: number, az1: number, y: number): boolean
		for _, a in palms do
			local px, pz = math.clamp(a.x, ax0, ax1), math.clamp(a.z, az0, az1)
			if (a.x - px) ^ 2 + (a.z - pz) ^ 2 < 2.5 ^ 2 then
				return false
			end
		end
		local gap = if y <= BUSH_LOW_Y then BUSH_GAP_LOW else BUSH_GAP
		for _, q in placed do
			if ax0 < q[2] + gap and ax1 > q[1] - gap and az0 < q[4] + gap and az1 > q[3] - gap then
				return false
			end
		end
		return true
	end

	-- Ставит куст parts (пятно считается от центра b) в середину ближайшего ровного квадрата: пятно + BUSH_MARGIN клеток с каждой стороны.
	local function placeOn(parts: { BasePart }, b: BasePart): boolean
		local bx, bz = b.Position.X, b.Position.Z
		local ex0, ex1, ez0, ez1 = math.huge, -math.huge, math.huge, -math.huge
		for _, p in parts do
			ex0 = math.min(ex0, p.Position.X - p.Size.X / 2 - bx)
			ex1 = math.max(ex1, p.Position.X + p.Size.X / 2 - bx)
			ez0 = math.min(ez0, p.Position.Z - p.Size.Z / 2 - bz)
			ez1 = math.max(ez1, p.Position.Z + p.Size.Z / 2 - bz)
		end
		local need = math.ceil(math.max(ex1 - ex0, ez1 - ez0) - 0.01) + 2 * BUSH_MARGIN
		local rx, rz = (ex0 + ex1) / 2, (ez0 + ez1) / 2 -- центр пятна относительно b
		local best, bestScore, bestY = nil, math.huge, 0
		for k = 1, nx * nz do
			if sq[k] >= need then
				local i, j = (k - 1) % nx, (k - 1) // nx
				local cx, cz = x0 + i + need / 2, z0 + j + need / 2
				local d = math.sqrt((cx - bx - rx) ^ 2 + (cz - bz - rz) ^ 2)
				local score = d + (if m.kinds[k] == 1 then 0 else 12)
				if score < bestScore and free(x0 + i + BUSH_MARGIN, x0 + i + need - BUSH_MARGIN, z0 + j + BUSH_MARGIN, z0 + j + need - BUSH_MARGIN, tops[k]) then
					best, bestScore, bestY = Vector2.new(cx, cz), score, tops[k]
				end
			end
		end
		if best == nil then
			return false
		end
		local dx, dz = best.X - (bx + rx), best.Y - (bz + rz)
		for _, p in parts do
			local pb = p.Position.Y - p.Size.Y / 2
			p.CFrame += Vector3.new(dx, bestY - 0.1 - pb, dz)
		end
		local h = need / 2 - BUSH_MARGIN -- само пятно, без запаса
		table.insert(placed, { best.X - h, best.X + h, best.Y - h, best.Y + h })
		return true
	end

	-- Крупные кусты первыми: им труднее найти место.
	local order = {}
	for b in groups do
		table.insert(order, b)
	end
	table.sort(order, function(a, b)
		return a.Size.X > b.Size.X
	end)
	for _, b in order do
		if not placeOn(groups[b], b) then
			for _, p in groups[b] do
				p:Destroy()
			end
		end
	end
end

-- Под пальмой не должно быть щели: если верх горы ниже основания ствола, ставим под ствол травяной блок.
local function fillUnderPalms(land: Instance, f: Folder)
	for _, a in palmAnchors() do
		-- центр, края и углы ствола (ствол до 3.6 студа в ширину)
		local gap = -math.huge
		for _, o in { { 0, 0 }, { 1.9, 0 }, { -1.9, 0 }, { 0, 1.9 }, { 0, -1.9 }, { 1.9, 1.9 }, { -1.9, 1.9 }, { 1.9, -1.9 }, { -1.9, -1.9 } } do
			local h = castDown(land, a.x + o[1], a.z + o[2])
			gap = math.max(gap, if h then a.y - h.Position.Y else 0)
		end
		if gap > 0.1 then
			local h = gap + 1.5
			-- ровный столбик по сетке: края на целых студах, верх на целом студе не ниже основания ствола
			local cx, cz, top = math.floor(a.x + 0.5), math.floor(a.z + 0.5), math.ceil(a.y + 0.3)
			h = math.ceil(h)
			local p = makePart("PalmBase", Vector3.new(6, h, 6), CFrame.new(cx, top - h / 2, cz), GRASS_COLOR, f)
			p.CanCollide, p.CanTouch = false, false
			voxelSkin(p)
		end
	end
end

local function buildLand(island: Folder)
	local land = folder("Land", island)
	local m = require(Shared.MountainShape).new(Shape, palmAnchors())

	-- Ровные столбики, все размеры и координаты кратны 0.25 студа: сетка мелких кубиков текстуры идёт по горе без швов.
	-- Порода полосами по высоте (два оттенка через каждые 7 студов), пологий верх травой.
	local cols = m:columns()
	local shell = folder("Shell", land)
	local chunk = folder("Chunk", nil :: any)
	for i, c in cols do
		local h = c.top - c.bottom
		local color = if c.kind == "grass" then GRASS_COLOR else ROCK_SHADES[(c.top // 7) % 2 + 1]
		local p = makePart(
			if c.kind == "grass" then "Grass" else "Rock",
			Vector3.new(c.x1 - c.x0, h, c.z1 - c.z0),
			CFrame.new((c.x0 + c.x1) / 2, c.bottom + h / 2, (c.z0 + c.z1) / 2),
			color,
			chunk
		)
		p.CanTouch = false
		voxelSkin(p)
		if i % 1000 == 0 then
			chunk.Parent = shell -- кусками, чтобы не вешать Studio
			chunk = folder("Chunk", nil :: any)
			task.wait()
		end
	end
	chunk.Parent = shell

	fillUnderPalms(land, shell)
	settleBushes(m)
	return #cols
end

local function applyWaterAndLight()
	local t = workspace.Terrain
	t.WaterColor = WATER_COLOR
	t.WaterReflectance = 0.3
	t.WaterWaveSize = 0.3
	local l = game:GetService("Lighting")
	l.Brightness = 2.5
	l.ClockTime = 14
end

local function buildBarrier(island: Folder, showBarriers: boolean)
	local barrier = folder("Barrier", island)
	local cell, t = Config.Cell, WALL_THICKNESS
	local y0 = DEEP_Y or -Config.Ocean.Depth

	local function wall(name: string, size: Vector3, cf: CFrame)
		local w = makePart(name, size, cf, if showBarriers then BARRIER_DEBUG_COLOR else Color3.new(1, 1, 1), barrier)
		w.Transparency = if showBarriers then 0.6 else 1
		w.CanCollide = true
		w.CanQuery = false
		w.CanTouch = false
	end

	-- Стены по клеткам: соседние клетки одной строки склеиваем в один Part.
	local rows: { [number]: { number } } = {}
	for _, c in Shape:barrierCells() or {} do
		rows[c.cz] = rows[c.cz] or {}
		table.insert(rows[c.cz], c.cx)
	end
	local function cellWall(cz: number, cx0: number, cx1: number)
		wall(
			"Barrier",
			Vector3.new((cx1 - cx0 + 1) * cell, BARRIER_HEIGHT, cell),
			CFrame.new((cx0 + cx1 + 1) / 2 * cell, GROUND_Y + BARRIER_HEIGHT / 2, (cz + 0.5) * cell)
		)
	end
	for cz, xs in rows do
		table.sort(xs)
		local start, prev = xs[1], xs[1]
		for k = 2, #xs do
			if xs[k] ~= prev + 1 then
				cellWall(cz, start, prev)
				start = xs[k]
			end
			prev = xs[k]
		end
		cellWall(cz, start, prev)
	end

	-- Стены по бокам плавательной зоны; север (пляж) и юг (уход на глубину) открыты.
	local s = Layout:swim()
	local h = WALL_TOP_Y - y0
	local cy = (WALL_TOP_Y + y0) / 2
	local midZ = (s.minZ + s.maxZ + t) / 2
	local lenZ = s.maxZ - s.minZ + t
	wall("SwimWest", Vector3.new(t, h, lenZ), CFrame.new(s.minX - t / 2, cy, midZ))
	wall("SwimEast", Vector3.new(t, h, lenZ), CFrame.new(s.maxX + t / 2, cy, midZ))
end

local function buildOcean()
	local oc = Config.Ocean
	local ocean = folder("Ocean", workspace)
	local cz0 = Config.Island.CenterZ
	local minX, maxX = -oc.Half, oc.Half
	local minZ, maxZ = cz0 - oc.Half, cz0 + oc.Half
	local y0 = -oc.Depth
	local wallH = WALL_TOP_Y - y0
	local wallCY = (WALL_TOP_Y + y0) / 2
	local t = WALL_THICKNESS

	local function wall(name: string, sx: number, sz: number, cx: number, cz: number)
		local w = makePart(name, Vector3.new(sx, wallH, sz), CFrame.new(cx, wallCY, cz), Color3.new(1, 1, 1), ocean)
		w.Transparency = 1
		w.CanCollide = true
		w.CanQuery = false
		w.CanTouch = false
	end
	-- Стены снаружи периметра квадрата воды.
	wall("WallWest", t, maxZ - minZ + 2 * t, minX - t / 2, (minZ + maxZ) / 2)
	wall("WallEast", t, maxZ - minZ + 2 * t, maxX + t / 2, (minZ + maxZ) / 2)
	wall("WallNorth", maxX - minX, t, 0, minZ - t / 2)
	wall("WallSouth", maxX - minX, t, 0, maxZ + t / 2)

	-- Вода и дно полосами по Z, чтобы не вешать Studio. FillBlock(cframe, size, material).
	local terrain = workspace.Terrain
	local width = maxX - minX
	local waterH = WATER_TOP_Y - y0
	local z = minZ
	while z < maxZ do
		local len = math.min(WATER_STRIP, maxZ - z)
		local cz = z + len / 2
		terrain:FillBlock(CFrame.new(0, (WATER_TOP_Y + y0) / 2, cz), Vector3.new(width, waterH, len), Enum.Material.Water)
		terrain:FillBlock(
			CFrame.new(0, y0 - SEABED_THICKNESS / 2, cz),
			Vector3.new(width, SEABED_THICKNESS, len),
			Enum.Material.Sand
		)
		z += len
		task.wait()
	end
	return ocean
end

-- Глубокая яма под Swim: песок под ней и кольцо твёрдого песка вокруг (до дна мелкого моря), потом вода.
-- Порядок важен: сначала твёрдое, затем вода внутри ямы (FillBlock перезаписывает материал).
local function buildDeepWater()
	local terrain = workspace.Terrain
	local oc = Config.Ocean
	local s = Layout:swim()
	local ring = Sea.Ring
	local outerY = -oc.Depth
	local cz0 = Config.Island.CenterZ
	local x0, x1 = math.max(s.minX - ring, -oc.Half), math.min(s.maxX + ring, oc.Half)
	local z1 = math.min(s.maxZ + ring, cz0 + oc.Half) -- север (минимальный Z) открыт
	local z0 = s.minZ

	local function sand(ax: number, bx: number, az: number, bz: number, ya: number, yb: number)
		terrain:FillBlock(
			CFrame.new((ax + bx) / 2, (ya + yb) / 2, (az + bz) / 2),
			Vector3.new(bx - ax, yb - ya, bz - az),
			Enum.Material.Sand
		)
	end
	sand(x0, x1, z0, z1, DEEP_Y - DEEP_FLOOR, DEEP_Y) -- дно под ямой и кольцом
	sand(x0, s.minX, z0, z1, DEEP_Y, outerY) -- кольцо: запад
	sand(s.maxX, x1, z0, z1, DEEP_Y, outerY) -- восток
	sand(s.minX, s.maxX, s.maxZ, z1, DEEP_Y, outerY) -- юг

	local z = s.minZ
	while z < s.maxZ do
		local len = math.min(WATER_STRIP, s.maxZ - z)
		terrain:FillBlock(
			CFrame.new((s.minX + s.maxX) / 2, (WATER_TOP_Y + DEEP_Y) / 2, z + len / 2),
			Vector3.new(s.maxX - s.minX, WATER_TOP_Y - DEEP_Y, len),
			Enum.Material.Water
		)
		z += len
		task.wait()
	end
end

local function buildWreck(parent: Instance, w: any)
	local model = Instance.new("Model")
	model.Name = "Wreck"
	local dark, light = Color3.fromRGB(80, 52, 32), Color3.fromRGB(190, 160, 120)
	local origin = CFrame.new(w.x, w.y + 1, w.z) * CFrame.Angles(0.12, 0.5, 0.18)
	local function put(name: string, size: Vector3, off: Vector3, color: Color3)
		local p = makePart(name, size, origin * CFrame.new(off), color, model)
		p.CanCollide = false
	end
	put("Hull1", Vector3.new(14, 4, 5), Vector3.new(0, 2, 0), dark)
	put("Hull2", Vector3.new(14, 4, 5), Vector3.new(-1, 6, 0), light)
	put("Hull3", Vector3.new(14, 4, 5), Vector3.new(-2, 10, 0), dark)
	put("Mast", Vector3.new(1, 10, 1), Vector3.new(0, 17, 0), dark)
	put("Flag", Vector3.new(4, 3, 0.5), Vector3.new(2.5, 20.5, 0), light)
	model.Parent = parent
end

local function buildDiver(parent: Instance, d: any)
	local model = Instance.new("Model")
	model.Name = "Diver"
	local suit, tank = Color3.fromRGB(40, 60, 110), Color3.fromRGB(200, 200, 205)
	local origin = CFrame.new(d.x, d.y, d.z)
	local function put(name: string, size: Vector3, off: Vector3, color: Color3)
		local p = makePart(name, size, origin * CFrame.new(off), color, model)
		p.CanCollide = false
	end
	put("Body", Vector3.new(2, 3, 1), Vector3.new(0, 1.5 + 1.5, 0), suit)
	put("Legs", Vector3.new(2, 1.5, 1), Vector3.new(0, 0.75, 0), suit)
	put("Head", Vector3.new(1.5, 1.5, 1.5), Vector3.new(0, 4.5 + 0.75 + 0.25, 0), tank)
	put("ArmL", Vector3.new(0.7, 2.5, 0.7), Vector3.new(-1.35, 3.25, 0), suit)
	put("ArmR", Vector3.new(0.7, 2.5, 0.7), Vector3.new(1.35, 3.25, 0), suit)
	put("TankL", Vector3.new(0.6, 2.2, 0.6), Vector3.new(-0.5, 3.5, 1.0), tank)
	put("TankR", Vector3.new(0.6, 2.2, 0.6), Vector3.new(0.5, 3.5, 1.0), tank)
	model.Parent = parent
end

-- Скат, столбы, корабль, водолаз в Ocean/Seabed. Возвращает число столбов и ступеней.
local function buildSeabed(ocean: Folder)
	local f = folder("Seabed", ocean)
	local slabs = (seabed :: any):slabs() or {}
	local pillars = (seabed :: any):pillars() or {}
	for _, sl in slabs do
		local p = makePart(
			"Slab",
			Vector3.new(sl.x1 - sl.x0, sl.top - sl.bottom, sl.z1 - sl.z0),
			CFrame.new((sl.x0 + sl.x1) / 2, (sl.top + sl.bottom) / 2, (sl.z0 + sl.z1) / 2),
			SAND_COLOR:Lerp(Color3.fromRGB(60, 60, 70), 0.35),
			f
		)
		p.Material = Enum.Material.Sand
	end
	local levels = #Sea.Floors
	for _, pl in pillars do
		local shade = (pl.level - 1) / math.max(levels - 1, 1)
		local p = makePart(
			"Pillar" .. pl.level,
			Vector3.new(pl.sizeX, pl.top - pl.bottom, pl.sizeZ),
			CFrame.new(pl.x, (pl.top + pl.bottom) / 2, pl.z),
			Color3.fromRGB(105, 112, 128):Lerp(Color3.fromRGB(28, 34, 52), shade),
			f
		)
		p.Material = Enum.Material.Slate
	end
	local w = (seabed :: any):wreck()
	if w then
		buildWreck(f, w)
	end
	local d = (seabed :: any):diver()
	if d then
		buildDiver(f, d)
	end
	return #pillars, #slabs
end

-- Подводный декор из блоков по контракту Decor:items(). Модуль Decor и Config/Layers пишет другой агент: nil допустим.
local DecorModule = Shared:FindFirstChild("Decor")
local Decor = if DecorModule then require(DecorModule) else nil
local LayersModule = if Shared:FindFirstChild("Config") then Shared.Config:FindFirstChild("Layers") else nil
local LayersCfg = if LayersModule then require(LayersModule) else nil
local Layers = if LayersCfg then (LayersCfg :: any).layers else nil -- массив слоёв {id, name, from, to, palette}
local DECOR_BUDGET = 450

local BONE = Color3.fromRGB(225, 220, 200)
local RUIN_STONE = Color3.fromRGB(110, 115, 125)
local SEAWEED = Color3.fromRGB(60, 160, 70)

local function rgb(c: any, fallback: Color3): Color3
	if typeof(c) == "Color3" then
		return c
	end
	if type(c) == "table" then
		local r, g, b = c.r or c[1], c.g or c[2], c.b or c[3]
		if r and g and b then
			return Color3.fromRGB(r, g, b)
		end
	end
	return fallback
end

local FALLBACK_CORAL = {
	{ Color3.fromRGB(235, 110, 130), Color3.fromRGB(240, 150, 90) },
	{ Color3.fromRGB(150, 80, 200), Color3.fromRGB(110, 70, 190) },
}
local CRYSTAL_DEFAULT = Color3.fromRGB(90, 220, 255)

-- Строит один предмет; возвращает число Part-ов. Все Part-ы внутри Model, парентится она снаружи.
local function buildDecorItem(it: any, idx: number, parent: Instance): number
	local rng = Random.new(idx * 7919 + 13)
	local s = it.size or 1
	local level = it.level or 1
	local layer = if Layers ~= nil then (Layers :: any)[math.clamp(level, 1, #(Layers :: any))] else nil
	local pal = if layer then layer.palette else nil
	local model = Instance.new("Model")
	model.Name = it.kind
	local origin = CFrame.new(it.x, it.y, it.z) * CFrame.Angles(0, it.rot or 0, 0)
	local n = 0
	-- Блок с основанием на y = 0 модели; off по X/Z, base по Y (низ блока).
	local function put(size: Vector3, off: Vector3, color: Color3, collide: boolean?, neon: boolean?, tilt: CFrame?)
		local sz = size * s
		local p = makePart(
			it.kind,
			sz,
			origin * CFrame.new(off.X * s, off.Y * s + sz.Y / 2, off.Z * s) * (tilt or CFrame.new()),
			color,
			model
		)
		decor(p)
		p.CanCollide = collide == true
		if neon then
			p.Material = Enum.Material.Neon
		end
		n += 1
	end

	if it.kind == "seaweed" then
		for _ = 1, rng:NextInteger(2, 3) do
			put(
				Vector3.new(1, rng:NextNumber(6, 14), 1),
				Vector3.new(rng:NextNumber(-1.2, 1.2), 0, rng:NextNumber(-1.2, 1.2)),
				SEAWEED:Lerp(Color3.new(0, 0.3, 0), rng:NextNumber(0, 0.25))
			)
		end
	elseif it.kind == "coral" then
		local colors = FALLBACK_CORAL[math.clamp(level, 1, 2)]
		local c1 = colors[1]
		local c2 = colors[2]
		if pal and pal.coral then
			c1 = rgb(pal.coral, c1)
			c2 = c1:Lerp(Color3.new(1, 1, 1), 0.15)
		end
		for k = 1, rng:NextInteger(3, 5) do
			local w = rng:NextNumber(1.5, 2.5)
			put(
				Vector3.new(w, rng:NextNumber(1.5, 2.5), w),
				Vector3.new(rng:NextNumber(-1.5, 1.5), (k - 1) % 2 * 1.2, rng:NextNumber(-1.5, 1.5)),
				if k % 2 == 0 then c2 else c1
			)
		end
	elseif it.kind == "crystal" then
		local c = rgb(pal and pal.crystal, CRYSTAL_DEFAULT)
		for _ = 1, rng:NextInteger(2, 3) do
			put(
				Vector3.new(1, rng:NextNumber(3, 6), 1),
				Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)),
				c,
				false,
				true,
				CFrame.Angles(rng:NextNumber(-0.2, 0.2), 0, rng:NextNumber(-0.2, 0.2))
			)
		end
	elseif it.kind == "rock" then
		local shade = (level - 1) / 2
		local c = Color3.fromRGB(135, 135, 140):Lerp(Color3.fromRGB(40, 42, 52), shade)
		for k = 1, rng:NextInteger(1, 2) do
			put(
				Vector3.new(rng:NextNumber(3, 5), rng:NextNumber(3, 5), rng:NextNumber(3, 5)),
				Vector3.new((k - 1) * 3, 0, rng:NextNumber(-1, 1)),
				c:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.15))
			)
		end
	elseif it.kind == "ruin" then
		put(Vector3.new(3, 12, 3), Vector3.new(-4.5, 0, 0), RUIN_STONE, true)
		put(Vector3.new(3, 12, 3), Vector3.new(4.5, 0, 0), RUIN_STONE, true)
		put(Vector3.new(12, 3, 3), Vector3.new(0, 12, 0), RUIN_STONE, true)
		put(Vector3.new(3, 3, 3), Vector3.new(9, 0, 5), RUIN_STONE, true, false, CFrame.Angles(0, 0.4, 0))
		put(Vector3.new(4, 2, 3), Vector3.new(-8, 0, 6), RUIN_STONE, true, false, CFrame.Angles(0, -0.3, 0))
	elseif it.kind == "skeleton" then
		-- Ось вдоль X: хвост -20 .. череп +20. Позвонки по 2 со шагом 3.
		local spine = rng:NextInteger(7, 9)
		for k = 0, spine - 1 do
			put(Vector3.new(2, 2, 2), Vector3.new(-17 + k * 3, 1, 0), BONE, true)
		end
		for k = 1, 6 do
			local x = -14 + k * 3
			for _, side in { -1, 1 } do
				put(
					Vector3.new(0.8, 5, 0.8),
					Vector3.new(x, 2, side * 2.2),
					BONE,
					true,
					false,
					CFrame.Angles(side * 0.5, 0, 0)
				)
			end
		end
		put(Vector3.new(6, 4, 5), Vector3.new(15, 0, 0), BONE, true)
		for _, side in { -1, 1 } do
			-- глазницы на переднем торце черепа (+X), чуть выступают
			local eye = makePart(
				"Eye",
				Vector3.new(0.4, 1, 1) * s,
				origin * CFrame.new(18.1 * s, 2.4 * s, side * 1.2 * s),
				Color3.fromRGB(20, 20, 25),
				model
			)
			decor(eye)
			n += 1
		end
	end
	model.Parent = parent
	return n
end

-- Возвращает число Part-ов. Папку Decor парентим в ocean одной операцией в конце.
local function buildDecor(ocean: Folder): number
	local items = (Decor :: any).new(Config, seabed):items() or {}
	local f = folder("Decor", nil :: any)
	local count = 0
	for i = 1, math.min(#items, DECOR_BUDGET) do
		count += buildDecorItem(items[i], i, f)
	end
	f.Parent = ocean
	return count
end

local function countParts(root: Instance): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

-- Пересобрать только горы и стены (SandPatches из старых сборок удаляется); остров, базы, хаб и террейн остаются (полный build стирает террейн).
local function rebuildLand(options: { showBarriers: boolean? }?)
	local island = workspace:FindFirstChild("Island")
	assert(island, "Island folder is missing: run build() first")
	for _, name in { "Land", "SandPatches", "Barrier" } do
		local old = island:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	if game:GetService("RunService"):IsRunning() then
		useExistingMaterials() -- WorldUpgrade при запуске игры
	else
		applyMaterials()
	end
	local runs = buildLand(island)
	buildBarrier(island, options ~= nil and options.showBarriers == true)
	return { landRuns = runs, barriers = #island.Barrier:GetChildren(), parts = countParts(island) }
end

-- Пересобрать то, что стоит на суше: базы, хаб и спавны (после переноса баз или смены высоты суши).
local function rebuildStructures()
	local island = workspace:FindFirstChild("Island")
	assert(island, "Island folder is missing: run build() first")
	for _, name in { "Bases", "Hub", "Spawns" } do
		local old = island:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	buildBases(island)
	buildHub(island)
	buildSpawns(island)
end

local function build(options: { showBarriers: boolean? }?)
	local started = os.clock()
	local showBarriers = options ~= nil and options.showBarriers == true

	-- Идемпотентность: убираем старое и шаблонные Baseplate/SpawnLocation.
	for _, name in { "Island", "Ocean", "Baseplate", "SpawnLocation" } do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	workspace.Terrain:Clear()
	-- Полупрозрачная вода: при 0.6 вид сверху чистый (проверено в Studio).
	workspace.Terrain.WaterTransparency = 0.6
	local textured = applyMaterials()

	local island = Instance.new("Folder")
	island.Name = "Island"
	local landRuns = buildLand(island)
	buildBases(island)
	buildHub(island)
	buildSpawns(island)
	applyWaterAndLight()
	buildBarrier(island, showBarriers)
	island.Parent = workspace
	require(Shared.OceanBuilder).beach(workspace.Terrain)

	local ocean = buildOcean()
	local pillarCount, slabCount, decorCount = 0, 0, 0
	if seabed ~= nil then
		buildDeepWater()
		pillarCount, slabCount = buildSeabed(ocean)
		if Decor ~= nil then
			decorCount = buildDecor(ocean)
		end
	end

	local barriers = #island.Barrier:GetChildren()
	local parts = countParts(island) + countParts(workspace:FindFirstChild("Ocean"))
	return {
		parts = parts,
		seconds = os.clock() - started,
		landRuns = landRuns,
		barriers = barriers,
		pillars = pillarCount,
		slabs = slabCount,
		deepWater = seabed ~= nil,
		textured = textured,
		decor = decorCount,
	}
end

return { build = build, rebuildLand = rebuildLand, rebuildStructures = rebuildStructures }
