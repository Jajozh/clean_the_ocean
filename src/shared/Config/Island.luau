-- Данные острова v4. Студы, +Z на юг. Ряд баз и хаб по центру пологой дугой, базы смотрят на юг (чуть к фокусу F).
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
	Seed = 7, -- от него зависит шум края острова, горы и пальмы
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
	-- Остров: широкий боб (эллипс с неровным краем на севере, плоский юг), песок. Thickness до дна.
	Island = { CenterZ = -35, SemiX = 190, SemiZ = 85, Noise = 10, Thickness = 228 },
	-- Вода южнее острова; север Swim = южная кромка пляжа. Границы кратны Cell.
	Swim = { HalfWidth = 148, NorthZ = 36, Length = 264 },
	-- Пляж: полоса суши перед Swim, верх плавно опускается с 2 до 2 - Drop.
	Beach = { Length = 32, Drop = 8 },
	-- Декор: за прямой линией z = WallZ (севернее ряда баз). Недоступен игроку.
	Decor = { WallZ = -60, Mountains = 10, Palms = 30 },
	-- Массив ступенчатых обрывов v5: полоса севернее Decor.WallZ до северной кромки суши, ступени кратны Step.
	Cliff = { Step = 8, MaxHeight = 96, Waterfalls = 2, Palms = 35 },
	-- Границы зон по глубине, студы под водой (пока только данные).
	Zones = { Depths = { 70, 210, 525 } },
	-- Морское дно под Swim: этажи (глубина верха столбов), дно, кольцо вокруг ямы, скат от пляжа (длина по z, шаг по высоте).
	Sea = { Floors = { 70, 210, 525 }, Bottom = 640, Ring = 40, Slope = { Length = 60, Step = 4 } },
	Ocean = { Depth = 220, Half = 500 }, -- квадрат воды вокруг центра острова (0, Island.CenterZ)
	Slots = slots, -- смещения от центра базы, локальные координаты
}
