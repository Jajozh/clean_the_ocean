-- Затемнение воды с глубиной. Чистые данные без Roblox API, цвета {r,g,b} 0..1 (waterColor = цвет воды Terrain, envScale = свет неба Environment*Scale 0..1), глубина в студах под водой.
-- Уровни по полкам дна: 1 (~0..70) светло; 2 (~136) темно, но видно без фонаря; 3 (>= 295) полная темнота без фонаря.
return {
	keys = {
		{ depth = 0, brightness = 1, ambient = { 0.55, 0.65, 0.75 }, fogEnd = 1500, fogColor = { 0.10, 0.45, 0.70 }, atmosphereDensity = 0.20, tint = { 1, 1, 1 } , waterColor = { 0.16, 0.50, 0.75 } , envScale = 1 },
		{ depth = 5, brightness = 0.92, ambient = { 0.50, 0.62, 0.74 }, fogEnd = 1200, fogColor = { 0.10, 0.44, 0.69 }, atmosphereDensity = 0.22, tint = { 0.97, 0.99, 1 } , waterColor = { 0.15, 0.48, 0.73 } , envScale = 0.95 },
		{ depth = 70, brightness = 0.5, ambient = { 0.18, 0.30, 0.50 }, fogEnd = 500, fogColor = { 0.06, 0.28, 0.52 }, atmosphereDensity = 0.3, tint = { 0.88, 0.94, 1 } , waterColor = { 0.06, 0.26, 0.44 } , envScale = 0.5 },
		{ depth = 136, brightness = 0.1, ambient = { 0.05, 0.09, 0.17 }, fogEnd = 200, fogColor = { 0.03, 0.14, 0.32 }, atmosphereDensity = 0.4, tint = { 0.8, 0.88, 1 } , waterColor = { 0.02, 0.10, 0.18 } , envScale = 0.1 },
		{ depth = 230, brightness = 0.06, ambient = { 0.03, 0.05, 0.10 }, fogEnd = 140, fogColor = { 0.02, 0.08, 0.2 }, atmosphereDensity = 0.5, tint = { 0.7, 0.8, 1 } , waterColor = { 0.01, 0.05, 0.09 } , envScale = 0.04 },
		{ depth = 295, brightness = 0, ambient = { 0, 0, 0 }, fogEnd = 70, fogColor = { 0, 0, 0 }, atmosphereDensity = 0.7, tint = { 0.45, 0.5, 0.7 } , waterColor = { 0, 0, 0 }, envScale = 0 },
		{ depth = 400, brightness = 0, ambient = { 0, 0, 0 }, fogEnd = 60, fogColor = { 0, 0, 0 }, atmosphereDensity = 0.8, tint = { 0.4, 0.45, 0.7 } , waterColor = { 0, 0, 0.01 } , envScale = 0 },
	},
	-- Завеса: чёрные плиты каждые Step студов до Bottom, шириной Size вокруг центра. Сверху вниз глубже = темнее, дно следующего уровня не видно.
	Veil = { Step = 25, Bottom = 325, Size = 1600, CenterX = 0, CenterZ = 150 },
	-- PROTOTYPE: фонарь на голове. Key = имя Enum.KeyCode.
	-- Levels[n] выбирается атрибутом игрока FlashlightLevel (по умолчанию 1).
	Flashlight = {
		Key = "F",
		Levels = { { Range = 60, Brightness = 2.5, Angle = 70 }, { Range = 95, Brightness = 3.5, Angle = 75 }, { Range = 140, Brightness = 4.5, Angle = 80 } },
	},
}
