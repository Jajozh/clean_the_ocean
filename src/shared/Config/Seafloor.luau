-- Подводный мир на дне (данные без Roblox API): валуны, галька и заглушки растений по уровням глубины.
-- depth = студов под уровнем воды. Количество на всю карту; позиции детерминированы по Seed.
return {
	Seed = 20261118,
	Margin = 6, -- отступ от краёв песка по x
	CreviceGap = 8, -- запрет декора вокруг расщелины
	-- kind: count; depth = { от, до }; size = { мин, макс }; region: "slope" (до конца камеры) или "chamber" (дно камеры 3).
	-- skip = true: вид не строится (старые палочки и шарики растений заменены заглушками Plants), но его случайные числа
	-- по-прежнему вынимаются, чтобы камни и галька остались на своих местах.
	Kinds = {
		seagrass = { count = 450, depth = { 12, 68 }, size = { 2, 4.8 }, skip = true },
		rock = { count = 200, depth = { 6, 140 }, size = { 1.6, 7 } },
		pebble = { count = 340, depth = { 2, 140 }, size = { 0.5, 1.3 } },
		kelp = { count = 110, depth = { 50, 140 }, size = { 14, 34 }, skip = true },
		coral = { count = 85, depth = { 8, 62 }, size = { 1.2, 2.8 }, skip = true },
		deepRock = { count = 50, depth = { 0, 0 }, size = { 2, 8 }, region = "chamber" }, -- дно камеры 3
	},
	-- Модели камней (образцы в ServerStorage.SeafloorRocks): вид -> какие образцы (выбор по повороту), Width — ширина модели = size * Width,
	-- Tilt — доля наклона it.tilt. Pebble — россыпь гальки; Boulder — валун с мхом; Stone — гладкий камень; BigStone — плоский валун.
	Rocks = {
		pebble = { Models = { "Pebble" }, Width = 2.5, Tilt = 0.2 },
		-- Flip: доля камней, перевёрнутых вверх ногами или на бок (чтобы одинаковые модели не выглядели копиями)
		rock = { Models = { "Boulder", "Stone", "BigStone" }, Width = 1.3, Tilt = 0.5, Flip = 0.6 },
		deepRock = { Models = { "Boulder", "BigStone" }, Width = 1.3, Tilt = 0.5, Flip = 0.6 },
	},
	-- Заглушки растений: на их место потом встанут модели из D:\blender 3d\Clean the Ocean\Plants (имя заглушки = папка, атрибут Variant = расцветка).
	-- Сколько света доходит (чистая морская вода): ~20-30% на 30 м, 1-5% на 100 м, < 1% глубже 150 м; ниже ~200 м светолюбивых нет.
	-- Поэтому: уровень 1 (до полки 1) — много растений: травы, морской салат, виноград, кораллы с водорослями-симбионтами, внизу келп;
	-- уровень 2 (уход на глубину и полка 2) — реже, в основном то, чему свет почти не нужен: красные водоросли (растут глубже всех),
	-- губки, морские хлысты (горгонарии), актинии; немного келпа и редкие кораллы сверху. Уровень 3 (пещера) — только губки, хлысты,
	-- актинии и пара красных водорослей, у пятна света под входом.
	Plants = {
		Seed = 7702, -- свой счётчик: раскладка камней не зависит от растений
		Levels = {
			{ count = 600 }, -- уровень 1: z от прибоя до конца полки 1 (глубина до ZoneDepth[1])
			{ count = 150, zTo = 1974 }, -- уровень 2: уход на глубину и полка 2, до zTo (сетка у края ямы Reef.Line.Z = 1984, отступ 10)
			-- уровень 3: дно пещеры, Inner штук в пятне света (радиус Radius), остальные по кольцу до Outer, не ближе Gap друг к другу
			{ count = 18, Inner = 8, Radius = 38, Outer = 150, Gap = 26 },
		},
		-- shape: "tall" — высокий прямоугольник w × h × w (длинные водоросли), "box" — куб size; depth — где вид вообще может расти;
		-- weight — частота на уровнях 1/2/3; Variants — расцветки (папки моделей) и примерный цвет заглушки.
		Species = {
			Seagrass = { shape = "tall", w = { 0.8, 1.2 }, h = { 2, 5 }, depth = { 3, 40 }, weight = { 30, 0, 0 },
				Variants = { Green = { 70, 150, 70 }, RedBrown = { 140, 80, 50 }, YellowGreen = { 160, 190, 70 } } },
			GiantKelp = { shape = "tall", w = { 1.2, 1.8 }, h = { 14, 34 }, depth = { 25, 100 }, weight = { 10, 10, 0 },
				Variants = { Brown = { 120, 90, 40 }, Golden = { 190, 150, 50 }, Green = { 90, 130, 50 } } },
			SeaWhip = { shape = "tall", w = { 0.8, 1.2 }, h = { 3, 6 }, depth = { 50, 400 }, weight = { 0, 16, 6 },
				Variants = { OrangeRed = { 240, 90, 50 }, Purple = { 150, 70, 190 }, Yellow = { 240, 210, 60 } } },
			SeaLettuce = { shape = "box", size = { 1.5, 2.5 }, depth = { 2, 30 }, weight = { 10, 0, 0 },
				Variants = { BrightGreen = { 90, 220, 90 }, DarkGreen = { 40, 110, 50 }, YellowGreen = { 170, 210, 80 } } },
			SeaGrapes = { shape = "box", size = { 1.2, 2 }, depth = { 4, 80 }, weight = { 8, 3, 0 },
				Variants = { Green = { 60, 150, 60 }, Lime = { 160, 220, 60 } } },
			BrainCoral = { shape = "box", size = { 2, 4 }, depth = { 6, 90 }, weight = { 6, 2, 0 },
				Variants = { Pink = { 230, 150, 170 }, Tan = { 200, 170, 120 }, Teal = { 70, 170, 160 }, YellowGreen = { 180, 200, 80 } } },
			StaghornCoral = { shape = "box", size = { 3, 5 }, depth = { 4, 50 }, weight = { 6, 0, 0 },
				Variants = { Blue = { 80, 130, 220 }, Cream = { 235, 225, 195 }, Purple = { 160, 90, 200 } } },
			TableCoral = { shape = "box", size = { 4, 6 }, depth = { 6, 90 }, weight = { 5, 2, 0 },
				Variants = { Brown = { 140, 100, 60 }, Green = { 100, 160, 90 }, Turquoise = { 70, 200, 190 } } },
			RoseCoral = { shape = "box", size = { 2, 3 }, depth = { 6, 90 }, weight = { 5, 2, 0 },
				Variants = { Olive = { 140, 140, 70 }, Pink = { 230, 140, 170 }, Yellow = { 230, 210, 80 } } },
			BubbleCoral = { shape = "box", size = { 1.5, 2.5 }, depth = { 6, 90 }, weight = { 4, 2, 0 },
				Variants = { Cream = { 240, 230, 200 }, LightGreen = { 170, 220, 150 }, Lilac = { 200, 170, 230 } } },
			ToadstoolCoral = { shape = "box", size = { 2, 3 }, depth = { 4, 50 }, weight = { 5, 0, 0 },
				Variants = { Cream = { 235, 225, 195 }, Pink = { 230, 150, 180 }, YellowGreen = { 180, 200, 90 } } },
			Anemone = { shape = "box", size = { 1.2, 2 }, depth = { 3, 400 }, weight = { 6, 10, 4 },
				Variants = { Green = { 90, 180, 90 }, Orange = { 240, 140, 50 }, Pink = { 240, 130, 180 }, Purple = { 150, 90, 200 } } },
			RedAlgae = { shape = "box", size = { 1.5, 2.5 }, depth = { 40, 400 }, weight = { 0, 26, 2 },
				Variants = { Pink = { 230, 120, 150 }, Purple = { 140, 60, 120 }, Red = { 190, 40, 50 } } },
			TubeSponge = { shape = "box", size = { 1.5, 3 }, depth = { 50, 400 }, weight = { 0, 22, 6 },
				Variants = { Blue = { 70, 110, 210 }, OrangeRed = { 230, 90, 50 }, Purple = { 140, 70, 180 }, Yellow = { 230, 200, 60 } } },
		},
	},
}
