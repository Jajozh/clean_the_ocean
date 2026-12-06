-- Декор дна (заглушки под модели из D:\blender 3d\Clean the Ocean\Decor): размеры, масштаб и где стоит. Студы, +Z на юг.
-- Заглушка — полупрозрачный блок размером Size * Scale; модель потом ставится по CFrame заглушки и подгоняется под её размер.
-- Size — габарит модели в Blender (м): { X длина, Y глубина, Z высота } -> в Roblox (X, высота, Z) = (X, Z, Y) * Scale.
-- sink — доля высоты (в итоговом положении), утопленная в грунт; число или { от, до }.
-- pose: "up" стоит, "side" на боку (поворот вокруг длины), "lie" лёжа (вокруг ширины), "half" полубоком (наклон 30-55°),
-- "down" вверх дном, "nose" носом/дулом в грунт, "flat" плашмя (тонкая сторона вверх: штурвал); roll/pitch — доп. наклон, градусы.
return {
	Seed = 5150,
	Types = {
		Barrel = { Size = { 0.49, 0.49, 0.72 }, Scale = 5, Color = { 150, 95, 50 } },
		Crates = { Size = { 0.69, 0.59, 0.74 }, Scale = 5, Color = { 190, 150, 90 } },
		DivingHelmet = { Size = { 0.55, 0.55, 0.53 }, Scale = 5, Color = { 200, 160, 70 } },
		DivingTanks = { Size = { 0.44, 0.24, 0.65 }, Scale = 5, Color = { 230, 200, 60 } },
		ShipWheel = { Size = { 0.92, 0.11, 0.92 }, Scale = 5, Color = { 130, 85, 45 } },
		StarfishRock = { Size = { 0.85, 0.66, 0.47 }, Scale = 5, Color = { 240, 120, 80 } },
		Cannon = { Size = { 1.57, 0.94, 0.66 }, Scale = 5, Color = { 60, 60, 70 } },
		SwordInStone = { Size = { 1.01, 0.83, 1.40 }, Scale = 5, Color = { 170, 180, 200 } },
		Anchor = { Size = { 1.15, 0.84, 1.27 }, Scale = 5, Color = { 80, 80, 90 } },
		BrokenRowboat = { Size = { 2.20, 0.95, 0.61 }, Scale = 7, Color = { 140, 100, 60 } },
		BrokenColumns = { Size = { 1.60, 0.53, 0.45 }, Scale = 7, Color = { 220, 215, 200 } },
		SunkenShip = { Size = { 3.92, 1.68, 2.72 }, Scale = 12, Color = { 110, 75, 45 } },
		MastSail = { Size = { 2.20, 1.43, 0.81 }, Scale = 12, Color = { 225, 215, 185 } },
		MiniSubmarine = { Size = { 2.60, 0.92, 1.52 }, Scale = 8, Color = { 240, 200, 40 } },
		TempleRuins = { Size = { 2.97, 1.41, 2.00 }, Scale = 10, Color = { 210, 205, 185 } },
		PoseidonStatue = { Size = { 1.38, 1.10, 2.56 }, Scale = 8, Color = { 120, 170, 160 } },
		WhaleSkeleton = { Size = { 4.44, 1.88, 1.19 }, Scale = 8, Color = { 235, 230, 215 } },
	},
	-- Россыпь: count штук в полосе z [z0, z1] (по x от края песка), часть группами: groups — сколько кучек по 2-3 штуки.
	-- Позы выбираются из poses, утопление sink — случайно в диапазоне. Не ближе Gap к расщелине, растениям, камням и другому декору.
	Gap = 1,
	Scatter = {
		{ level = 1, type = "Barrel", count = 8, groups = 2, z0 = 90, z1 = 1470, sink = { 0.05, 0.4 }, poses = { "up", "side", "half", "down" } },
		{ level = 1, type = "Crates", count = 8, groups = 2, z0 = 90, z1 = 1470, sink = { 0.05, 0.4 }, poses = { "up", "side", "half" } },
		{ level = 2, type = "Barrel", count = 6, groups = 1, z0 = 1520, z1 = 1905, sink = { 0.05, 0.4 }, poses = { "up", "side", "half", "down" } },
		{ level = 2, type = "Crates", count = 6, groups = 1, z0 = 1520, z1 = 1905, sink = { 0.05, 0.4 }, poses = { "up", "side", "half" } },
	},
	-- Отдельные предметы. at = "floor": на грунт в (x, z), yaw — поворот, градусы. at = "wall" (пещера): у стены со стороны side
	-- (-1 запад, 1 восток) на высоте height над дном; into — доля ширины по x, ушедшая в стену, или gap — зазор до стены, студов.
-- at = "under" (пещера): на полу под предыдущим предметом, на out студов дальше от стены side, со сдвигом dz по z.
	Items = {
		-- уровень 1
		{ type = "BrokenRowboat", at = "floor", x = -55, z = 900, yaw = 25, pose = "up", roll = 12, sink = { 0.05, 0.1 } },
		-- уровень 2: на виду, далеко от расщелины
		{ type = "SwordInStone", at = "floor", x = 55, z = 1775, yaw = -30, pose = "up", sink = 0.05 },
		{ type = "StarfishRock", at = "floor", x = -100, z = 1570, yaw = 40, pose = "up", sink = 0.05 },
		{ type = "StarfishRock", at = "floor", x = 110, z = 1680, yaw = 160, pose = "up", sink = 0.05 },
		{ type = "StarfishRock", at = "floor", x = -105, z = 1825, yaw = -70, pose = "up", sink = 0.05 },
		-- уровень 2: крушение у сетки (сетка z = 1984, всё до z ≈ 1970)
		{ type = "SunkenShip", at = "floor", x = -35, z = 1952, yaw = 8, pose = "up", roll = 10, sink = 0.05 },
		{ type = "MastSail", at = "floor", x = 40, z = 1938, yaw = -35, pose = "up", roll = 6, sink = 0.15 },
		{ type = "Cannon", at = "floor", x = -78, z = 1935, yaw = 30, pose = "nose", sink = { 0.05, 0.3 } },
		{ type = "Cannon", at = "floor", x = -5, z = 1928, yaw = 100, pose = "side", sink = { 0.05, 0.3 } },
		{ type = "Cannon", at = "floor", x = -45, z = 1924, yaw = -20, pose = "up", roll = 14, sink = { 0.05, 0.3 } },
		{ type = "Cannon", at = "floor", x = 15, z = 1960, yaw = 60, pose = "nose", pitch = 10, sink = { 0.05, 0.3 } },
		{ type = "ShipWheel", at = "floor", x = -88, z = 1958, yaw = 20, pose = "flat", sink = 0.07 },
		{ type = "Barrel", at = "floor", x = -96, z = 1942, yaw = 70, pose = "side", sink = { 0.05, 0.4 } },
		{ type = "Barrel", at = "floor", x = 26, z = 1922, yaw = 10, pose = "half", sink = { 0.05, 0.4 } },
		{ type = "Crates", at = "floor", x = -20, z = 1920, yaw = 35, pose = "up", roll = 8, sink = { 0.05, 0.4 } },
		{ type = "Crates", at = "floor", x = -66, z = 1918, yaw = -15, pose = "side", sink = { 0.05, 0.4 } },
		-- уровень 3, запад: руины, колонны в стене, статуя лежит на боку перед руинами
		-- (z 1830-1870: там западная стена отвесная и сразу переходит в пол, без осыпи и ниш)
		{ type = "TempleRuins", at = "wall", side = -1, z = 1850, yaw = 90, pose = "up", into = 0.35, sink = 0.05 },
		{ type = "BrokenColumns", at = "wall", side = -1, z = 1828, yaw = 0, pose = "up", into = 0.35, sink = 0.05 },
		{ type = "BrokenColumns", at = "wall", side = -1, z = 1872, yaw = 12, pose = "up", into = 0.3, sink = 0.05 },
		{ type = "PoseidonStatue", at = "wall", side = -1, z = 1849, yaw = 0, pose = "side", gap = 20, sink = 0.05 },
		-- уровень 3, под входом: пара ящиков как попало
		{ type = "Crates", at = "floor", cave = true, x = 4, z = 1870, yaw = 20, pose = "half", sink = 0.1 },
		{ type = "Crates", at = "floor", cave = true, x = -7, z = 1884, yaw = -50, pose = "side", sink = 0.08 },
		-- уровень 3, восток: субмарина с креном, рядом на стене баллоны, под ними перевёрнутый шлем
		{ type = "MiniSubmarine", at = "floor", cave = true, x = 112, z = 1815, yaw = 75, pose = "up", roll = 15, sink = 0.05 },
		{ type = "DivingTanks", at = "wall", side = 1, z = 1855, yaw = 90, pose = "up", roll = 10, height = 5, into = 0.3, sink = 0 },
		{ type = "DivingHelmet", at = "under", side = 1, out = 3, dz = 2, yaw = 30, pose = "down", sink = 0.08 },
	},
}
