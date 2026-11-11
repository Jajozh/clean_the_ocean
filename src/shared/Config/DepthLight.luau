-- Затемнение воды с глубиной. Ключи привязаны к полкам дна: первая ~5, вторая ~136, третья ~307 студов под водой. Чистые данные без Roblox API, цвета {r,g,b} 0..1, глубина в студах под водой.
return {
	keys = {
		{ depth = 0, brightness = 1, ambient = { 0.55, 0.65, 0.75 }, fogEnd = 1500, fogColor = { 0.10, 0.45, 0.70 }, atmosphereDensity = 0.20, tint = { 1, 1, 1 } },
		{ depth = 5, brightness = 0.92, ambient = { 0.50, 0.62, 0.74 }, fogEnd = 1200, fogColor = { 0.10, 0.44, 0.69 }, atmosphereDensity = 0.22, tint = { 0.97, 0.99, 1 } },
		{ depth = 136, brightness = 0.40, ambient = { 0.12, 0.24, 0.42 }, fogEnd = 160, fogColor = { 0.05, 0.25, 0.50 }, atmosphereDensity = 0.35, tint = { 0.85, 0.92, 1 } },
		{ depth = 220, brightness = 0.15, ambient = { 0.05, 0.10, 0.22 }, fogEnd = 80, fogColor = { 0.02, 0.10, 0.28 }, atmosphereDensity = 0.5, tint = { 0.7, 0.8, 1 } },
		{ depth = 307, brightness = 0.02, ambient = { 0.01, 0.02, 0.05 }, fogEnd = 28, fogColor = { 0.005, 0.02, 0.06 }, atmosphereDensity = 0.7, tint = { 0.5, 0.6, 0.85 } },
		{ depth = 400, brightness = 0, ambient = { 0, 0, 0 }, fogEnd = 20, fogColor = { 0, 0, 0 }, atmosphereDensity = 0.8, tint = { 0.4, 0.45, 0.7 } },
	},
	-- PROTOTYPE: фонарь на голове. Key = имя Enum.KeyCode.
	Flashlight = { Range = 60, Brightness = 2, Key = "F" },
}
