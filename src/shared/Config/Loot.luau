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
	},
	Types = {
		{ id = "bottle", color = { 120, 190, 150 }, material = "Glass" },
		{ id = "can", color = { 190, 190, 200 }, material = "Metal" },
		{ id = "bag", color = { 230, 230, 235 }, material = "Foil" },
		{ id = "shoe", color = { 140, 100, 70 }, material = "Fabric" },
		{ id = "tire", color = { 60, 60, 65 }, material = "SmoothPlastic" },
	},
}
