-- Данные острова v7 (форма суши, ярусы и пальмы лежат в Config/IslandMap, трассировка tools/trace_island.py). Студы, +Z на юг. Ряд баз и хаб по центру пологой дугой, базы смотрят на юг (чуть к фокусу F).
-- Swim: вода южнее острова, суша кончается пляжем на его северной кромке.
-- Локальные координаты базы: x вправо, z вперёд (к воде); при угле 0 совпадают с мировыми.
local showcaseRows = { -13, -6, 1, 8 }

local slots = {}
for k = 1, 8 do
	local side = if k <= 4 then -1 else 1
	local z = showcaseRows[(k - 1) % 4 + 1]
	table.insert(slots, { name = "Showcase" .. k, slotType = "Showcase", x = 18 * side, z = z, sizeX = 5, sizeZ = 5 })
	table.insert(slots, { name = "Button" .. k, slotType = "ShowcaseButton", x = 11 * side, z = z, sizeX = 3, sizeZ = 3 })
end
table.insert(slots, { name = "Aquarium", slotType = "Aquarium", x = 0, z = -16, sizeX = 11, sizeZ = 6 })
table.insert(slots, { name = "Recycler", slotType = "Recycler", x = -14, z = 16, sizeX = 10, sizeZ = 6 })

return {
	MaxPlayers = 4,
	Cell = 4, -- размер клетки суши, студы
	Seed = 7, -- от него зависит шум края, обрывы, пальмы
	Hub = { x = 0, z = -28 },
	-- Здания хаба: смещение от центра хаба, смотрят на юг (+Z).
	HubBuildings = {
		{ id = "Shop", x = -12, z = 0, sizeX = 16, sizeZ = 12 },
		{ id = "Upgrades", x = 12, z = 0, sizeX = 16, sizeZ = 12 },
	},
	-- Пологая дуга: фокус F = (Hub.x, Hub.z + R). База с углом a: центр F + R * (sin a, -cos a), перед смотрит на F.
	-- Углы подобраны на x = +-50 и +-104 (ряд баз около 256 студов).
	Arc = { R = 1000, Angles = { -5.97, -2.87, 2.87, 5.97 } },
	Base = { Width = 48, Depth = 40 },
	SpawnOffset = 15, -- спавн на столько студов перед передним краем базы
	MaxWalkToWater = 30, -- от спавна по направлению «перед» до плавательной зоны не дальше
	-- Остров по карте IslandMap. CenterZ задаёт центр океана, Thickness толщина до дна.
	Island = { CenterZ = -100, Thickness = 228 },
	-- Песок под базы и хаб: гарантированный прямоугольник sandRect карты (z до самой северной точки кромки); совпадает с IslandMap.sandRect (проверяет тест).
	Sand = { MinZ = -52, MinX = -160, MaxX = 160 },
	-- Вода южнее острова; NorthZ = IslandMap.swimNorthZ (южный край самой южной суши при |x| <= HalfWidth). Границы кратны Cell.
	Swim = { HalfWidth = 148, NorthZ = 36, Length = 264 },
	-- Пляж: верх суши плавно опускается с 2 до 2 - Drop по расстоянию до кромки воды (Length студов от кромки).
	Beach = { Length = 32, Drop = 8 },
	-- Декор: WallZ = северная кромка песка, невидимая стена игрока. Palms = всего пальм на острове.
	Decor = { WallZ = -52, Palms = 10 },
	-- Обрывы по карте: высота клетки из цифры карты (шаги по Step). Ярус по высоте: 1 до 24, 2 до 56, 3 выше.
	Cliff = {
		Step = 8,
		MaxHeight = 96,
		Tiers = {
			{ minH = 8, maxH = 24 },
			{ minH = 32, maxH = 56 },
			{ minH = 64, maxH = 96 },
		},
		Waterfalls = 2,
		Tufts = 120,
	},
	-- Границы зон по глубине, студы под водой (пока только данные).
	Zones = { Depths = { 70, 210, 525 } },
	-- Морское дно под Swim: этажи (глубина верха столбов), дно, кольцо вокруг ямы, скат от пляжа (длина по z, шаг по высоте).
	Sea = { Floors = { 70, 210, 525 }, Bottom = 640, Ring = 40, Slope = { Length = 60, Step = 4 } },
	Ocean = { Depth = 220, Half = 500 }, -- квадрат воды вокруг центра острова (0, Island.CenterZ)
	Slots = slots, -- смещения от центра базы, локальные координаты
}
