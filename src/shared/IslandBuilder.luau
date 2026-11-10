-- Строит остров v3 (хаб, 6 баз по дуге, плавательная зона, горы и пальмы за ней) и океан в Workspace. Идемпотентно.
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

-- Обрывы, водопады и пальмы v5 пишет другой модуль и Config.Cliff: на старом конфиге работает старое.
local CliffModule = Shared:FindFirstChild("Cliff")
local CliffCls = if CliffModule then require(CliffModule) else nil
local cliff = if CliffCls ~= nil and (Config :: any).Cliff ~= nil then (CliffCls :: any).new(Config, Shape) else nil

local GROUND_Y = 2 -- верх песка (суша плоская); Layout считает от y = 0, всё остальное стоит на этой высоте
local SLOT_HEIGHT = 1 -- центр слота на уровне песка, верх на 0.5 выше
local SEABED_THICKNESS = 8
local WATER_TOP_Y = -2
local WALL_TOP_Y = 60
local WALL_THICKNESS = 4
local WATER_STRIP = 150 -- ширина полосы заливки воды по Z
local BARRIER_HEIGHT = 40 -- стены по суше

local SAND_COLOR = Color3.fromRGB(240, 175, 70)
local FLOOR_COLOR = Color3.fromRGB(124, 92, 70)
local TRUNK_COLOR = Color3.fromRGB(120, 80, 45)
local LEAF_COLOR = Color3.fromRGB(60, 150, 60)
local ROCK_DARK = Color3.fromRGB(120, 105, 95)
local ROCK_LIGHT = Color3.fromRGB(150, 140, 130)
local SNOW_COLOR = Color3.fromRGB(245, 247, 250)
local SNOW_HEIGHT = 40 -- от этой высоты горы со снежной шапкой
local BARRIER_DEBUG_COLOR = Color3.fromRGB(255, 40, 40)
local POST_COLOR = Color3.fromRGB(150, 110, 70)
local COUNTER_COLOR = Color3.fromRGB(235, 225, 200)
local PLATE_COLOR = Color3.fromRGB(170, 170, 170)
local ROOF_COLOR = Color3.fromRGB(245, 245, 245)
local STRIPE_RED = Color3.fromRGB(210, 50, 50)
local STRIPE_GREEN = Color3.fromRGB(60, 180, 80)

local WATERFALL_COLOR = Color3.fromRGB(90, 160, 230)
local CLIFF_BUDGET = 450
local DIRT_COLOR = Color3.fromRGB(150, 95, 45)
local GRASS_COLOR = Color3.fromRGB(100, 195, 60)
local FALL_COLOR = Color3.fromRGB(120, 220, 255)
local STONE_PATH = Color3.fromRGB(222, 200, 150)
local WOOD = Color3.fromRGB(130, 90, 50)
local DARK_WOOD = Color3.fromRGB(70, 45, 28)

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
	Aquarium = Color3.fromRGB(150, 80, 200),
	Recycler = Color3.fromRGB(210, 50, 50),
}

local SLOT_LABELS = {
	Showcase = "Витрина",
	ShowcaseButton = "Кнопка",
	Aquarium = "Аквариум",
	Recycler = "Переработка мусора",
}

local BUILDING_LABELS = { Shop = "Магазин", Upgrades = "Апгрейды" }

local NUMBERED = { Showcase = true, ShowcaseButton = true }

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

		local bp = Layout:basePosition(i)
		local floorTop = groundAt(bp.x, bp.z) + 0.2
		makePart(
			"Floor",
			Vector3.new(Config.Base.Width, 1, Config.Base.Depth),
			CFrame.new(bp.x, floorTop - 0.5, bp.z) * rot,
			FLOOR_COLOR,
			model
		)

		local counters = {}
		for _, slot in slots do
			local wp = Layout:slotWorldPosition(i, slot)
			local part = makePart(
				slot.name,
				Vector3.new(slot.sizeX, SLOT_HEIGHT, slot.sizeZ),
				CFrame.new(wp.x, wp.y + groundAt(wp.x, wp.z), wp.z) * rot,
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
		spawn.Anchored = true
		spawn.TopSurface = Enum.SurfaceType.Smooth
		spawn.Material = Enum.Material.Plastic
		spawn.Color = Color3.fromRGB(255, 255, 255)
		spawn.Parent = spawns
		for _, child in spawn:GetChildren() do
			if child:IsA("Decal") then
				child:Destroy()
			end
		end
	end
end

local function buildLand(island: Folder)
	local land = folder("Land", island)
	local cell, thick = Config.Cell, Config.Island.Thickness
	-- Суша тянется до дна ямы: вертикальный обрыв у воды.
	local bottom = DEEP_Y
	local runs = Shape:runs()
	for _, r in runs do
		local top = r.y or GROUND_Y -- старые runs без y: плоская суша
		local part = makePart(
			"Sand",
			Vector3.new((r.cx1 - r.cx0 + 1) * cell, if bottom then top - bottom else top + thick, cell),
			CFrame.new((r.cx0 + r.cx1 + 1) / 2 * cell, if bottom then (top + bottom) / 2 else (top - thick) / 2, (r.cz + 0.5) * cell),
			SAND_COLOR,
			land
		)
		part.TopSurface = Enum.SurfaceType.Studs
	end
	return #runs
end

local function decor(part: Part)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
end

local function buildMountains(island: Folder)
	local folderM = folder("Mountains", island)
	local list = Shape:mountains() or {}
	for i, m in list do
		local tiers = if m.height < 20 then 3 elseif m.height < 40 then 4 else 5
		local tierH = m.height / tiers
		local yaw = (i * 37 % 90) * math.pi / 180 -- детерминированный поворот
		local aspect = 0.75 + (i % 4) * 0.08 -- глубина относительно ширины
		local shade = ((i * 7) % 5 - 2) * 0.03
		local model = Instance.new("Model")
		model.Name = "Mountain" .. i
		local origin = CFrame.new(m.x, GROUND_Y, m.z) * CFrame.Angles(0, yaw, 0)
		for k = 0, tiers - 1 do
			local w = math.max(m.base * (1 - 0.8 * k / tiers), 4)
			local color = ROCK_DARK:Lerp(ROCK_LIGHT, math.clamp(k / (tiers - 1) + shade, 0, 1))
			if k == tiers - 1 and m.height >= SNOW_HEIGHT then
				color = SNOW_COLOR
			end
			local part = makePart(
				"Tier" .. (k + 1),
				Vector3.new(w, tierH, w * aspect),
				origin * CFrame.new(0, tierH * (k + 0.5), 0),
				color,
				model
			)
			decor(part)
		end
		model.Parent = folderM
	end
	return #list
end

local function buildPalms(island: Folder)
	local palms = folder("Palms", island)
	local list = Shape:palms() or {}
	for i, p in list do
		local blocks = 3 + i % 2
		local scale = 1 + (i % 4) * 0.1
		local model = Instance.new("Model")
		model.Name = "Palm" .. i
		local origin = CFrame.new(p.x, groundAt(p.x, p.z), p.z)
		local function put(name: string, size: Vector3, off: Vector3, color: Color3)
			decor(makePart(name, size, origin * CFrame.new(off), color, model))
		end

		local trunkH = 3 * scale
		for k = 0, blocks - 1 do
			put("Trunk", Vector3.new(3, trunkH, 3), Vector3.new(0, trunkH * (k + 0.5), 0), TRUNK_COLOR)
		end
		local topY = trunkH * blocks
		-- Крона: четыре листа крестом и верхний блок.
		put("Leaf", Vector3.new(4, 1, 3), Vector3.new(3.5, topY + 0.5, 0), LEAF_COLOR)
		put("Leaf", Vector3.new(4, 1, 3), Vector3.new(-3.5, topY + 0.5, 0), LEAF_COLOR)
		put("Leaf", Vector3.new(3, 1, 4), Vector3.new(0, topY + 0.5, 3.5), LEAF_COLOR)
		put("Leaf", Vector3.new(3, 1, 4), Vector3.new(0, topY + 0.5, -3.5), LEAF_COLOR)
		put("LeafTop", Vector3.new(3, 1, 3), Vector3.new(0, topY + 1.5, 0), LEAF_COLOR)
		model.Parent = palms
	end
	return #list
end

-- Бутафорский водопад на горе: столб синих блоков вершина-подножие и пятно воды у подножия.
local function buildWaterfall(island: Folder): boolean
	local fn = (Shape :: any).waterfall
	local wf = if fn then fn(Shape) else nil
	if wf == nil then
		return false
	end
	local model = Instance.new("Model")
	model.Name = "Waterfall"
	local base = groundAt(wf.x, wf.z)
	local function blue(part: Part)
		part.Material = Enum.Material.Neon
		part.Transparency = 0.35
		decor(part)
	end
	blue(makePart("Fall", Vector3.new(wf.width, wf.height, 2), CFrame.new(wf.x, base + wf.height / 2, wf.z), WATERFALL_COLOR, model))
	blue(makePart("Pool", Vector3.new(wf.width, 1, wf.width), CFrame.new(wf.x, base + 0.5, wf.z), WATERFALL_COLOR, model))
	model.Parent = island
	return true
end

-- Ступенчатые обрывы: Part на колонку (земля) и травяная плита сверху (внутри высоты колонки, без z-fighting).
local function buildCliffs(island: Folder): number
	local f = folder("Cliffs", island)
	local cell = Config.Cell
	local cols = (cliff :: any):columns() or {}
	if #cols > CLIFF_BUDGET then
		warn(("IslandBuilder: %d cliff columns, building first %d"):format(#cols, CLIFF_BUDGET))
	end
	local n = 0
	for i = 1, math.min(#cols, CLIFF_BUDGET) do
		local c = cols[i]
		local w = (c.cx1 - c.cx0 + 1) * cell
		local x, z = (c.cx0 + c.cx1 + 1) / 2 * cell, (c.cz + 0.5) * cell
		local dirt = makePart("Cliff", Vector3.new(w, c.h - 1, cell), CFrame.new(x, GROUND_Y + (c.h - 1) / 2, z), DIRT_COLOR, f)
		dirt.Material = Enum.Material.Plastic -- Ground с этим цветом выглядит почти чёрным
		local grass = makePart("CliffGrass", Vector3.new(w, 1, cell), CFrame.new(x, GROUND_Y + c.h - 0.5, z), GRASS_COLOR, f)
		grass.Material = Enum.Material.Grass
		for _, p in { dirt, grass } do
			p.CanCollide = true
			p.CanQuery = false
			p.CanTouch = false
		end
		n += 2
	end
	return n
end

local function buildWaterfalls(island: Folder): number
	local list = (cliff :: any):waterfalls() or {}
	local f = folder("Waterfalls", island)
	local function piece(name: string, size: Vector3, pos: Vector3, color: Color3, mat: Enum.Material, tr: number)
		local p = makePart(name, size, CFrame.new(pos), color, f)
		p.Material = mat
		p.Transparency = tr
		decor(p)
	end
	for i, w in list do
		local h = w.topY - w.bottomY
		local n = 2 + i % 2
		local bw = w.width / n
		for k = 1, n do
			piece("Fall", Vector3.new(bw, h, 2), Vector3.new(w.x - w.width / 2 + (k - 0.5) * bw, w.bottomY + h / 2, w.z), FALL_COLOR, if k % 2 == 0 then Enum.Material.Glass else Enum.Material.Neon, 0.15)
		end
		piece("Pool", Vector3.new(w.width * 1.6, 1, w.width), Vector3.new(w.x, w.bottomY + 0.5, w.z + w.width / 2 + 1), WATERFALL_COLOR, Enum.Material.Neon, 0.35)
		for k = 1, 3 + i % 2 do
			local dx = (k - 2.5) * w.width / 3
			piece("Foam", Vector3.new(2.5, 1.5, 2), Vector3.new(w.x + dx, w.bottomY + 1, w.z + 2 + k % 2), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 0.1)
		end
	end
	return #list
end

local PALM_LEAVES = { Color3.fromRGB(170, 205, 60), Color3.fromRGB(110, 170, 50) }

local function buildPalmsV5(island: Folder): number
	local palms = folder("Palms", island)
	local list = (cliff :: any):palms() or {}
	for i, p in list do
		local model = Instance.new("Model")
		model.Name = "Palm" .. i
		local function put(name: string, size: Vector3, cf: CFrame, color: Color3)
			decor(makePart(name, size, cf, color, model))
		end
		local segs = math.clamp(math.ceil(p.height / 5), 3, 4)
		local segH = p.height / segs
		local dir = i * 1.3
		local dx, dz = p.lean * math.cos(dir), p.lean * math.sin(dir)
		local cx, cy, cz = p.x, p.y, p.z
		for _ = 1, segs do
			put("Trunk", Vector3.new(2, segH, 2), CFrame.new(cx, cy + segH / 2, cz), Color3.fromRGB(150, 95, 50))
			cx, cy, cz = cx + dx, cy + segH, cz + dz
		end
		for k = 0, 5 do
			local a = k * math.pi / 3 + i
			put("Leaf", Vector3.new(8, 1, 2), CFrame.new(cx, cy, cz) * CFrame.Angles(0, a, 0) * CFrame.new(3.5, 0, 0) * CFrame.Angles(0, 0, -0.35), PALM_LEAVES[k % 2 + 1])
		end
		for k = 1, 2 do
			put("Coconut", Vector3.new(1, 1, 1), CFrame.new(cx + (k - 1.5) * 1.2, cy - 1, cz + (k - 1.5) * 0.8), Color3.fromRGB(90, 60, 30))
		end
		model.Parent = palms
	end
	return #list
end

-- Реквизит берега, до 60 деталей. Хаб: x -20..20, z -34..-22; базы по бокам от |x| = 26; пляж z 4..36, вода с z = 36.
local function buildProps(island: Folder): number
	local f = folder("Props", island)
	local n = 0
	local function put(name: string, size: Vector3, pos: Vector3, color: Color3, solid: boolean?, mat: Enum.Material?, yaw: number?)
		local p = makePart(name, size, CFrame.new(pos) * CFrame.Angles(0, yaw or 0, 0), color, f)
		p.CanCollide = solid == true
		p.CanQuery = false
		p.CanTouch = false
		if mat then
			p.Material = mat
		end
		n += 1
	end
	local hubFront, hubX = -math.huge, Config.Hub.x
	for _, b in Layout:hubBuildings() do
		hubFront = math.max(hubFront, b.z + b.sizeZ / 2)
	end
	local sw = Layout:swim()
	local g = GROUND_Y

	-- Пирс справа от центра входа: настил над пляжем в воду, столбики по бокам.
	local px = (sw.minX + sw.maxX) / 2 + 14
	put("PierDeck", Vector3.new(6, 1, 30), Vector3.new(px, g + 0.5, sw.minZ + 6), WOOD, true)
	for k = 0, 2 do
		for _, sx in { -1, 1 } do
			put("PierPost", Vector3.new(1, 9, 1), Vector3.new(px + sx * 3.2, g - 3.5, sw.minZ - 8 + k * 14), DARK_WOOD, true)
		end
	end

	-- Забор вдоль песка западнее хаба.
	for k = 0, 4 do
		local cx, z = -110 + k * 20, 2
		put("FencePost", Vector3.new(1, 3, 1), Vector3.new(cx - 5, g + 1.5, z), WOOD)
		put("FencePost", Vector3.new(1, 3, 1), Vector3.new(cx + 5, g + 1.5, z), WOOD)
		put("FenceRail", Vector3.new(10, 0.6, 0.6), Vector3.new(cx, g + 2.2, z), WOOD)
	end

	-- Спасательные круги на пляже: кольцо из 4 блоков.
	for k, cx in { -30, -6, 30 } do
		local z = hubFront + 24
		local y = groundAt(cx, z) + 0.3
		for j, o in { Vector3.new(1.5, 0, 0), Vector3.new(-1.5, 0, 0), Vector3.new(0, 0, 1.5), Vector3.new(0, 0, -1.5) } do
			put("Ring", Vector3.new(2, 0.6, 2), Vector3.new(cx, y, z) + o, if (j + k) % 2 == 0 then STRIPE_RED else Color3.new(1, 1, 1))
		end
	end

	-- Бочки и ящики рядом с хабом.
	for k, o in { Vector3.new(-23, 0, 6), Vector3.new(-23, 0, 10), Vector3.new(23, 0, 6), Vector3.new(23, 0, 10) } do
		local x, z = hubX + o.X, hubFront + o.Z
		local y = groundAt(x, z)
		if k % 2 == 1 then
			put("Barrel", Vector3.new(2.4, 3, 2.4), Vector3.new(x, y + 1.5, z), Color3.fromRGB(140, 85, 45), false, Enum.Material.Wood)
		else
			put("Crate", Vector3.new(3, 3, 3), Vector3.new(x, y + 1.5, z), Color3.fromRGB(180, 130, 70), false, Enum.Material.Wood, 0.3)
		end
	end

	-- Фонари вдоль дорожки.
	for _, dx in { -22, -8, 8, 22 } do
		local x, z = hubX + dx, hubFront + 12
		local y = groundAt(x, z)
		put("LampPost", Vector3.new(0.8, 6, 0.8), Vector3.new(x, y + 3, z), DARK_WOOD)
		put("Lamp", Vector3.new(1.4, 1.4, 1.4), Vector3.new(x, y + 6.7, z), Color3.fromRGB(255, 200, 110), false, Enum.Material.Neon)
	end

	-- Гирлянда между двумя столбами над хабом, флажки по провисающей линии.
	local gz, gh = hubFront + 4, 12
	for _, sx in { -1, 1 } do
		put("GarlandPole", Vector3.new(0.8, gh, 0.8), Vector3.new(hubX + sx * 22, g + gh / 2, gz), DARK_WOOD)
	end
	local flagColors = { Color3.fromRGB(230, 60, 60), Color3.fromRGB(250, 200, 50), Color3.fromRGB(60, 170, 230), Color3.fromRGB(80, 200, 100) }
	for k = 1, 8 do
		local t = (k - 0.5) / 8
		put("Flag", Vector3.new(1, 1, 0.2), Vector3.new(hubX - 22 + 44 * t, g + gh - 1 - math.sin(t * math.pi) * 2, gz), flagColors[k % 4 + 1])
	end
	return n
end

-- Мощёная дорожка вдоль киосков и травяные пятна (у подножия обрывов и у киосков), до 25 плит-пятен.
local function buildGround(island: Folder)
	local f = folder("Ground", island)
	local function slab(name: string, size: Vector3, x: number, z: number, color: Color3, mat: Enum.Material)
		local p = makePart(name, size, CFrame.new(x, groundAt(x, z) + size.Y / 2, z), color, f)
		p.Material = mat
		decor(p)
	end
	local front = -math.huge
	local minX, maxX = math.huge, -math.huge
	for _, b in Layout:hubBuildings() do
		front = math.max(front, b.z + b.sizeZ / 2)
		minX, maxX = math.min(minX, b.x - b.sizeX / 2), math.max(maxX, b.x + b.sizeX / 2)
	end
	local nSlabs = math.floor((maxX - minX) / 4)
	for k = 0, nSlabs - 1 do
		slab("Path", Vector3.new(4, 0.2, 6), minX + (k + 0.5) * 4, front + 4, STONE_PATH:Lerp(Color3.new(1, 1, 1), (k % 2) * 0.08), Enum.Material.Slate)
	end

	local patches = 0
	local function patch(x: number, z: number)
		if patches >= 25 then
			return
		end
		patches += 1
		local s = 6 + (patches * 5) % 7 -- 6..12
		slab("Grass", Vector3.new(s, 0.2, s * 0.75), x, z, GRASS_COLOR, Enum.Material.Grass)
	end
	for _, b in Layout:hubBuildings() do
		patch(b.x - b.sizeX / 2 - 6, b.z + 2)
		patch(b.x + b.sizeX / 2 + 6, b.z + 2)
		patch(b.x, b.z - b.sizeZ / 2 - 5)
	end
	if cliff ~= nil then
		local cell = Config.Cell
		local cols = (cliff :: any):columns() or {}
		local occ: { [string]: boolean } = {}
		for _, c in cols do
			for cx = c.cx0, c.cx1 do
				occ[cx .. ":" .. c.cz] = true
			end
		end
		local step = math.max(math.floor(#cols / 19), 1)
		for i = 1, #cols, step do
			local c = cols[i]
			local mid = math.floor((c.cx0 + c.cx1) / 2)
			if not occ[mid .. ":" .. (c.cz + 1)] and not occ[mid .. ":" .. (c.cz + 2)] then
				patch((mid + 0.5) * cell, (c.cz + 2) * cell)
			end
		end
	end
end

local function applyWaterAndLight()
	local t = workspace.Terrain
	t.WaterColor = Color3.fromRGB(30, 190, 225)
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

	-- Стены вокруг плавательной зоны снаружи прямоугольника; север открыт.
	local s = Layout:swim()
	local h = WALL_TOP_Y - y0
	local cy = (WALL_TOP_Y + y0) / 2
	local midZ = (s.minZ + s.maxZ + t) / 2
	local lenZ = s.maxZ - s.minZ + t
	wall("SwimWest", Vector3.new(t, h, lenZ), CFrame.new(s.minX - t / 2, cy, midZ))
	wall("SwimEast", Vector3.new(t, h, lenZ), CFrame.new(s.maxX + t / 2, cy, midZ))
	wall("SwimSouth", Vector3.new(s.maxX - s.minX + 2 * t, h, t), CFrame.new((s.minX + s.maxX) / 2, cy, s.maxZ + t / 2))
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
	-- Прозрачная вода: при 0 она непрозрачна и под водой ничего не видно (проверено в Play).
	workspace.Terrain.WaterTransparency = 1

	local island = Instance.new("Folder")
	island.Name = "Island"
	local landRuns = buildLand(island)
	buildBases(island)
	buildHub(island)
	buildSpawns(island)
	local mountainCount, palmCount, cliffParts, waterfallCount = 0, 0, 0, 0
	local hasWaterfall = false
	if cliff ~= nil then
		cliffParts = buildCliffs(island)
		waterfallCount = buildWaterfalls(island)
		palmCount = buildPalmsV5(island)
		hasWaterfall = waterfallCount > 0
	else
		mountainCount = buildMountains(island)
		palmCount = buildPalms(island)
		hasWaterfall = buildWaterfall(island)
	end
	local propCount = buildProps(island)
	buildGround(island)
	applyWaterAndLight()
	buildBarrier(island, showBarriers)
	island.Parent = workspace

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
		palms = palmCount,
		mountains = mountainCount,
		barriers = barriers,
		waterfall = hasWaterfall,
		cliffParts = cliffParts,
		waterfalls = waterfallCount,
		props = propCount,
		pillars = pillarCount,
		slabs = slabCount,
		deepWater = seabed ~= nil,
		decor = decorCount,
	}
end

return { build = build }
