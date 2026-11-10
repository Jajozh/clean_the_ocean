-- Строит остров v6 (пляж с хабом и базами, трава, ярусные обрывы, пальмы, водопады, подводная часть) и океан в Workspace. Идемпотентно.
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

-- Обрывы, водопады, пальмы и кубики v6 пишет другой модуль и Config.Cliff: если их нет, этого просто не строим.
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
local FLOOR_COLOR = Color3.fromRGB(124, 92, 70)
local BARRIER_DEBUG_COLOR = Color3.fromRGB(255, 40, 40)
local POST_COLOR = Color3.fromRGB(150, 110, 70)
local COUNTER_COLOR = Color3.fromRGB(235, 225, 200)
local PLATE_COLOR = Color3.fromRGB(170, 170, 170)
local ROOF_COLOR = Color3.fromRGB(245, 245, 245)
local STRIPE_RED = Color3.fromRGB(210, 50, 50)
local STRIPE_GREEN = Color3.fromRGB(60, 180, 80)

local WATERFALL_COLOR = Color3.fromRGB(90, 160, 230)
local CLIFF_BUDGET = 600
local DIRT_COLOR = styleColor("dirt", 135, 72, 30)
local GRASS_COLOR = styleColor("grass", 140, 200, 40)
local TRUNK_COLOR = styleColor("trunk", 200, 90, 20)
local LEAF_COLORS = { styleColor("leaf", 235, 245, 60), styleColor("leafDark", 200, 225, 40) }
local WATER_COLOR = styleColor("water", 30, 190, 225)
local PALM_BUDGET = 14 -- ~76 Part-ов на пальму
local COCONUT_COLOR = Color3.fromRGB(110, 70, 40)
local TUFT_COLORS = { Color3.fromRGB(90, 160, 35), Color3.fromRGB(170, 215, 60) }
local STAIR_COLOR = Color3.fromRGB(150, 140, 125)
local PATCH_COLOR = styleColor("sandDark", 205, 150, 95)
local TUFT_BUDGET = 120
local FALL_COLOR = Color3.fromRGB(120, 220, 255)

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

-- MaterialVariant для суши/обрывов из Config.IslandTextures (может отсутствовать или быть пустым). Возвращает, применились ли.
local VARIANTS = {
	{ key = "grass", name = "IslandGrass", base = Enum.Material.Grass },
	{ key = "dirt", name = "IslandDirt", base = Enum.Material.Plastic },
	{ key = "sand", name = "IslandSand", base = Enum.Material.Sand },
}
local variantName: { [string]: string } = {}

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
	return next(variantName) ~= nil
end

-- Вариант вешаем только если он создан; без текстур деталь остаётся просто цветной.
local function skin(part: Part, key: string)
	local name = variantName[key]
	if name then
		part.MaterialVariant = name
		part.Color = Color3.new(1, 1, 1) -- цвет детали умножается на текстуру и затемняет её
	end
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
		local grass = r.kind == "grass" -- нет kind: песок
		local part = makePart(
			if grass then "Grass" else "Sand",
			Vector3.new((r.cx1 - r.cx0 + 1) * cell, if bottom then top - bottom else top + thick, cell),
			CFrame.new((r.cx0 + r.cx1 + 1) / 2 * cell, if bottom then (top + bottom) / 2 else (top - thick) / 2, (r.cz + 0.5) * cell),
			if grass then GRASS_COLOR else SAND_COLOR,
			land
		)
		part.Material = if grass then Enum.Material.Grass else Enum.Material.Sand
		skin(part, if grass then "grass" else "sand")
		part.TopSurface = Enum.SurfaceType.Studs
	end
	return #runs
end

local function decor(part: Part)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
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
		dirt.Material = Enum.Material.Plastic
		skin(dirt, "dirt")
		local grass = makePart("CliffGrass", Vector3.new(w, 1, cell), CFrame.new(x, GROUND_Y + c.h - 0.5, z), GRASS_COLOR, f)
		grass.Material = Enum.Material.Grass
		skin(grass, "grass")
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

-- Пальмы v7: ствол из 4 сегментов 2.4 с изгибом на lean, крона-звезда из 10 листьев по 7 блоков 2x1x2, 2 кокоса.
-- Part-ов на пальму: 4 + 70 + 2 = 76; строим не больше PALM_BUDGET пальм.
local function buildPalms(island: Folder): number
	local palms = folder("Palms", island)
	local list = (cliff :: any):palms() or {}
	local n = math.min(#list, PALM_BUDGET)
	if #list > n then
		warn(("IslandBuilder: %d palms, building first %d"):format(#list, n))
	end
	for i = 1, n do
		local p = list[i]
		local model = Instance.new("Model")
		model.Name = "Palm" .. i
		local function put(name: string, size: Vector3, cf: CFrame, color: Color3)
			decor(makePart(name, size, cf, color, model))
		end
		local segH = p.height / 4
		local dir = i * 1.3
		local dx, dz = p.lean * math.cos(dir) / 4, p.lean * math.sin(dir) / 4
		local cx, cy, cz = p.x, p.y, p.z
		for k = 1, 4 do
			-- Каждый следующий сегмент смещён сильнее: изгиб.
			put("Trunk", Vector3.new(2.4, segH, 2.4), CFrame.new(cx, cy + segH / 2, cz), TRUNK_COLOR)
			cx, cy, cz = cx + dx * k, cy + segH, cz + dz * k
		end
		for k = 0, 9 do
			local a = k * 2 * math.pi / 10 + i
			local cf = CFrame.new(cx, cy, cz) * CFrame.Angles(0, a, 0)
			for j = 1, 7 do
				-- Блок j сдвинут наружу (до ~12 студов) и опущен по параболе, наклон растёт к концу листа.
				local out, drop = 1.8 + (j - 1) * 1.7, (j - 1) ^ 2 * 0.2
				put("Leaf", Vector3.new(2, 1, 2), cf * CFrame.new(out, -drop, 0) * CFrame.Angles(0, 0, -0.1 * (j - 1)), LEAF_COLORS[(k + j) % 2 + 1])
			end
		end
		for k = 0, 1 do
			put("Coconut", Vector3.new(1.4, 1.4, 1.4), CFrame.new(cx + (k - 0.5) * 1.8, cy - 1.6, cz + (k - 0.5) * 0.8), COCONUT_COLOR)
		end
		model.Parent = palms
	end
	return n
end

local function buildTufts(island: Folder): number
	local f = folder("Tufts", island)
	local list = (cliff :: any):tufts() or {}
	local n = math.min(#list, TUFT_BUDGET)
	for i = 1, n do
		local t = list[i]
		decor(makePart("Tuft", Vector3.new(1.5, 1.5, 1.5), CFrame.new(t.x, t.y + 0.75, t.z), TUFT_COLORS[i % 2 + 1], f))
	end
	return n
end

local function buildStairs(island: Folder): number
	local f = folder("Stairs", island)
	local list = (cliff :: any):stairs() or {}
	for _, st in list do
		local p = makePart("Stair", Vector3.new(10, 1, 4), CFrame.new(st.x, st.y - 0.5, st.z), STAIR_COLOR, f)
		p.Material = Enum.Material.Slate
	end
	return #list
end

-- 6..8 плит тёмного песка: плита целиком на песке (4 угла по Shape:kind), вне баз и хаба. Детерминированно по индексу.
local function buildSandPatches(island: Folder): number
	local f = folder("SandPatches", island)
	local cell = Config.Cell
	local sand = {}
	for _, r in Shape:runs() or {} do
		if r.kind == nil or r.kind == "sand" then
			table.insert(sand, r)
		end
	end
	if #sand == 0 then
		return 0
	end
	local function isSand(x: number, z: number): boolean
		local k = (Shape :: any).kind
		if k == nil then
			return true
		end
		return k(Shape, math.floor(x / cell), math.floor(z / cell)) == "sand"
	end
	-- Занятые прямоугольники: хаб и круги баз (полудиагональ с запасом на поворот).
	local rects = {}
	for _, b in Layout:hubBuildings() do
		table.insert(rects, { x0 = b.x - b.sizeX / 2 - 2, x1 = b.x + b.sizeX / 2 + 2, z0 = b.z - b.sizeZ / 2 - 2, z1 = b.z + b.sizeZ / 2 + 2 })
	end
	local br = math.sqrt(Config.Base.Width ^ 2 + Config.Base.Depth ^ 2) / 2 + 2
	for i = 1, Config.MaxPlayers do
		local bp = Layout:basePosition(i)
		table.insert(rects, { x0 = bp.x - br, x1 = bp.x + br, z0 = bp.z - br, z1 = bp.z + br })
	end
	local function free(x: number, z: number, hx: number, hz: number): boolean
		for _, r in rects do
			if x + hx > r.x0 and x - hx < r.x1 and z + hz > r.z0 and z - hz < r.z1 then
				return false
			end
		end
		return isSand(x - hx, z - hz) and isSand(x + hx, z - hz) and isSand(x - hx, z + hz) and isSand(x + hx, z + hz)
	end
	local placed = 0
	for attempt = 1, 60 do
		if placed >= 7 then
			break
		end
		local h1, h2, h3, h4 = (attempt * 2654435761) % 1000, (attempt * 40503) % 1000, (attempt * 7919) % 7, (attempt * 104729) % 7
		local r = sand[h1 % #sand + 1]
		local x = (r.cx0 + (r.cx1 - r.cx0 + 1) * (h2 / 1000)) * cell
		local z = (r.cz + 0.5) * cell
		local sx, sz = 6 + h3, 6 + h4 -- 6..12
		if free(x, z, sx / 2, sz / 2) then
			placed += 1
			local top = (r.y or GROUND_Y) + 0.1
			local p = makePart("SandPatch", Vector3.new(sx, 0.2, sz), CFrame.new(x, top, z), PATCH_COLOR, f)
			p.Material = Enum.Material.Sand
			skin(p, "sand")
			decor(p)
		end
	end
	return placed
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
	-- Полупрозрачная вода: при 0.6 вид сверху чистый (проверено в Studio).
	workspace.Terrain.WaterTransparency = 0.6
	local textured = applyMaterials()

	local island = Instance.new("Folder")
	island.Name = "Island"
	local landRuns = buildLand(island)
	buildBases(island)
	buildHub(island)
	buildSpawns(island)
	local palmCount, cliffParts, waterfallCount, tuftCount, stairCount = 0, 0, 0, 0, 0
	if cliff ~= nil then
		cliffParts = buildCliffs(island)
		waterfallCount = buildWaterfalls(island)
		palmCount = buildPalms(island)
		tuftCount = buildTufts(island)
		stairCount = buildStairs(island)
	end
	buildSandPatches(island)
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
		barriers = barriers,
		cliffParts = cliffParts,
		waterfalls = waterfallCount,
		tufts = tuftCount,
		stairs = stairCount,
		pillars = pillarCount,
		slabs = slabCount,
		deepWater = seabed ~= nil,
		textured = textured,
		decor = decorCount,
	}
end

return { build = build }
