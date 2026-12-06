-- Данные мусора. Чистые данные без Roblox API: цвет как {r,g,b} 0..255, material = имя Enum.Material (блестящий: фонарь даёт блики).
-- Мусор личный и конечный: Count штук на зону, собранное не возвращается (решения опроса 2026-11-10).
return {
	PickupRadius = 8, -- студы, радиус сбора на клиенте
	PickupSlack = 4, -- допуск сервера по расстоянию (лаг)
	BagSize = 25, -- стартовая вместимость мешка
	SurfaceY = -2, -- уровень воды (WATER_TOP_Y в IslandBuilder)
	-- Зоны мусора, порядок = порядок id. Count штук, Depth = студов под поверхностью.
	-- Без Area зона берёт плавательный прямоугольник Layout:swim() с отступом Margin.
	Zones = {
		{ id = 1, Count = 1500, Depth = { min = 4, max = 68 }, Margin = 6 }, -- мелководье (0..70)
		{
			id = 3, -- дно 3 уровня (≈305 под поверхностью)
			Count = 400,
			Depth = { min = 296, max = 304 },
			-- PROTOTYPE: границы от ручной полки дна в Studio, не от Layout:swim.
			Area = { minX = -120, maxX = 120, minZ = 330, maxZ = 610 },
		},
		-- Зоны 2 и 4 добавлены в конец, чтобы id зон 1 и 3 не сдвинулись. Вместе зоны покрывают всю глубину.
		{
			id = 2, -- полка 2 (≈136) и вода над ней
			Count = 700,
			Depth = { min = 40, max = 134 },
			-- ручная постройка Studio: границы полки 2, не от Layout:swim.
			Area = { minX = -120, maxX = 120, minZ = 110, maxZ = 320 },
		},
		{
			id = 4, -- водная толща над полкой 3, между уровнями 140..296
			Count = 700,
			Depth = { min = 140, max = 296 },
			-- ручная постройка Studio: над полкой 3.
			Area = { minX = -120, maxX = 120, minZ = 330, maxZ = 610 },
		},
		{
			id = 5, -- кромка воды: от линии перед базами до начала дна уровня 1 (y от Loot.groundFn + Lift); добавлен в конец, чтобы id прежних зон не сдвинулись
			Count = 250,
			OnGround = true,
			Lift = 0.6,
			Depth = { min = 0, max = 0 },
			Area = { minX = -120, maxX = 120, minZ = 52, maxZ = 90 }, -- minZ: линия начала мусора, севернее только пляж с базами
		},
		{
			id = 6, -- уровень 1 целиком: дно от конца пляжа до полки 1 (z до обрыва), 10 000 штук на песке
			Count = 10000,
			OnGround = true,
			Lift = 0.6,
			Depth = { min = 0, max = 0 },
			Area = { minX = -120, maxX = 120, minZ = 90, maxZ = 1240 },
		},
		-- Уровни 2 и 3 (зоны 7-10, в конце: id прежних не сдвигаются). Плотность как на уровне 1: на дне 10 000 / (240 × 1150) ≈ 1 на
		-- 28 кв. студов, в воде как у зоны 1 (1500 в 260 × 252 × 64) ≈ 1 на 2800 куб. студов. Place — способ раскладки (Loot.generate),
		-- мусор не заходит в заглушки растений и декора (TrashWorld) и не лежит в щели-входе.
		{
			id = 7, -- уровень 2, дно: спуск с полки 1 (z 1500-1740) и полка 2 до сетки (z 1984), без щели: ~106 000 кв. студов
			Count = 3850,
			Place = "ground",
			OnGround = true,
			Lift = 0.6,
			Depth = { min = 0, max = 0 },
			Area = { minX = -120, maxX = 120, minZ = 1500, maxZ = 1975 },
		},
		{
			id = 8, -- уровень 2, вода над дном от Depth.min под поверхностью до дна: ~12.7 млн куб. студов
			Count = 4550,
			Place = "water",
			Depth = { min = 4, max = 0 },
			Area = { minX = -120, maxX = 120, minZ = 1500, maxZ = 1975 },
		},
		{
			id = 9, -- уровень 3, каменный пол пещеры: ~100 000 кв. студов
			Count = 3700,
			Place = "caveFloor",
			OnGround = true,
			Lift = 0.6,
			Depth = { min = 0, max = 0 },
			Area = { minX = -175, maxX = 175, minZ = 1690, maxZ = 2005 },
		},
		{
			id = 10, -- уровень 3, вода пещеры (y от Y[1] до Y[2], только там, где пустота): ~20 млн куб. студов
			Count = 7150,
			Place = "caveWater",
			Depth = { min = 0, max = 0 },
			Y = { -380, -150 },
			Area = { minX = -175, maxX = 175, minZ = 1690, maxZ = 2005 },
		},
		{
			id = 11, -- уровень 1, конец полки 1 до спуска (z 1240-1500): зона 6 кончается на 1240, тут было пусто. Плотность как у зоны 6
			Count = 2260,
			Place = "ground",
			OnGround = true,
			Lift = 0.6,
			Depth = { min = 0, max = 0 },
			Area = { minX = -120, maxX = 120, minZ = 1240, maxZ = 1500 },
		},
	},
	-- Подгрузка по радиусу: клиент держит детали только в клетках вокруг игрока (Cell студов, Radius студов, не больше PerFrame созданий за кадр).
	Stream = { Cell = 32, Radius = 100, PerFrame = 150 },
	Types = {
		-- weight: относительная частота типа (шин мало: они крупные). scale: студов на единицу исходной модели (в FBX размеры разных предметов не в одном масштабе: шина и бутылка почти одной высоты), подобран по реальным пропорциям: шина ≈ 8, бутылка ≈ 3, банка ≈ 2 студа. models: имена из Config/TrashModels (модель выбирается по id предмета).
		{ id = "bottle", color = { 120, 190, 150 }, material = "Glass", weight = 3, scale = 0.031, models = { "Bottle_Beer_Brown", "Bottle_Beer_Green", "Bottle_Vodka", "Bottle_Voxel", "Bottle_Voxel_Green", "Bottle_Voxel_OrangeLabel", "Bottle_Voxel_RedLabel", "Bottle_Wine" } },
		{ id = "can", color = { 190, 190, 200 }, material = "Metal", weight = 3, scale = 0.04, models = { "Can_Voxel_Meat_Blue", "Can_Voxel_Open_Blue_Rusty", "Can_Voxel_Open_Orange_Lid", "Can_Voxel_Open_Sardine_Red", "Can_Voxel_Open_Tuna_Green", "Can_Voxel_Open_Yellow_Torn", "Can_Voxel_Oval_Teal", "Can_Voxel_Peas_Green", "Can_Voxel_Rusty_Big", "Can_Voxel_Rusty_Orange", "Can_Voxel_Sardine_Blue", "Can_Voxel_Tall_Purple", "Can_Voxel_Tomato_Red", "Can_Voxel_Tuna_Blue", "Can_Voxel_Tuna_Yellow", "SodaCan_Voxel_Blue_Tall", "SodaCan_Voxel_Green_Short", "SodaCan_Voxel_Red" } },
		{ id = "bag", color = { 230, 230, 235 }, material = "Foil", weight = 3, scale = 0.046, models = { "PlasticBag_Voxel_Black", "PlasticBag_Voxel_Blue", "PlasticBag_Voxel_Striped", "PlasticBag_Voxel_White", "PlasticBag_Voxel_Yellow", "ChipsBag_Voxel_Blue", "ChipsBag_Voxel_Red_Open", "ChipsBag_Voxel_Yellow", "MilkCarton_Voxel_Blue", "MilkCarton_Voxel_Brown", "MilkCarton_Voxel_Green_Open" } },
		{ id = "shoe", color = { 140, 100, 70 }, material = "Fabric", weight = 2, scale = 0.048, models = { "Boot_Voxel_Black", "Boot_Voxel_Brown", "Boot_Voxel_Tan", "Boot_Voxel_Worn_Black_Holes", "Boot_Voxel_Worn_Brown_SoleOff", "Boot_Voxel_Worn_Tan_Slouched", "Sneaker_Voxel_Black", "Sneaker_Voxel_Blue", "Sneaker_Voxel_White", "Sneaker_Voxel_Worn_Black", "Sneaker_Voxel_Worn_Blue_Holes", "Sneaker_Voxel_Worn_White_SoleOff" } },
		{ id = "tire", color = { 60, 60, 65 }, material = "SmoothPlastic", weight = 0.4, scale = 0.073, models = { "Tire_Voxel_Flat", "Tire_Voxel_Upright" } },
		{ id = "food", color = { 200, 120, 60 }, material = "SmoothPlastic", weight = 3, scale = 0.035, models = { "AppleCore_Voxel", "BananaPeel_Voxel", "Carrot_Voxel_Bitten", "CornCob_Voxel_Bitten", "Cucumber_Voxel_Bitten", "OnionHalf_Voxel", "OrangeHalf_Voxel", "PearCore_Voxel", "Tomato_Voxel_Bitten", "Watermelon_Voxel_Bitten" } },
	},
}
