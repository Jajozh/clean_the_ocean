-- Затемнение воды с глубиной. Чистые данные без Roblox API, цвета {r,g,b} 0..1, глубина в студах под водой.
return {
	keys = {
		{ depth = 0, brightness = 1, ambient = { 0.55, 0.65, 0.75 }, fogEnd = 1500, fogColor = { 0.10, 0.45, 0.70 }, atmosphereDensity = 0.20, tint = { 1, 1, 1 } },
		{ depth = 70, brightness = 0.65, ambient = { 0.20, 0.35, 0.55 }, fogEnd = 300, fogColor = { 0.05, 0.25, 0.50 }, atmosphereDensity = 0.35, tint = { 0.85, 0.92, 1 } },
		{ depth = 210, brightness = 0.3, ambient = { 0.07, 0.14, 0.28 }, fogEnd = 140, fogColor = { 0.02, 0.10, 0.28 }, atmosphereDensity = 0.5, tint = { 0.7, 0.8, 1 } },
		{ depth = 525, brightness = 0.02, ambient = { 0.01, 0.02, 0.05 }, fogEnd = 28, fogColor = { 0.005, 0.02, 0.06 }, atmosphereDensity = 0.7, tint = { 0.5, 0.6, 0.85 } },
		{ depth = 640, brightness = 0, ambient = { 0, 0, 0 }, fogEnd = 20, fogColor = { 0, 0, 0 }, atmosphereDensity = 0.8, tint = { 0.4, 0.45, 0.7 } },
	},
	-- PROTOTYPE: фонарь на голове. Key = имя Enum.KeyCode.
	Flashlight = { Range = 60, Brightness = 2, Key = "F" },
}
