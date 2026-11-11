-- Затемнение воды с глубиной по закону Бера-Ламберта. Чистые данные без Roblox API, цвета {r,g,b} 0..1.
-- Свет на глубине m метров (1 м = Layers.metersPerStud) = exp(-K * (m - StartM)) для m > StartM: на каждый метр теряется одна и та же доля.
-- K по каналам {r, g, b}: красный гаснет быстрее, синий дольше (вода синеет). K[2] даёт общую яркость.
-- С BlackFrom студов (дно уровня 3) свет за FadeLen студов плавно доходит до нуля: полная темнота, видно только конус фонаря.
return {
	Light = {
		StartM = 3,
		K = { 0.15, 0.07, 0.04 },
		SunPower = 2, -- прямое солнце (Lighting.Brightness) гаснет быстрее, чем рассеянный свет: exp(-SunPower*K*m). Глубоко видно только конус фонаря
		BlackFrom = 295,
		FadeLen = 40,
		FogK = 0.065, -- видимость: fogEnd = max(FogMin, Surface.fogEnd * exp(-FogK * (m - StartM)))
		FogMin = 170, -- не меньше 1.15 * самой дальней дальности фонаря: туман не режет конус (при нулевом свете он и так чёрный)
		-- Над водой / на старте затемнения (то, что умножается на пропускание).
		Surface = {
			ambient = { 0.55, 0.65, 0.75 },
			fogColor = { 0.10, 0.45, 0.70 },
			waterColor = { 0.16, 0.50, 0.75 },
			fogEnd = 1500,
			density = 0.2,
			tint = { 1, 1, 1 },
		},
		-- Куда уходят плотность дымки и оттенок на глубине.
		Deep = { density = 0.8, tint = { 0.4, 0.45, 0.7 } },
	},
	-- Завеса: чёрные плиты каждые Step студов (4 = 1 м) до Bottom, шириной Size вокруг центра. Сверху вниз глубже = темнее.
	Veil = { Step = 4, Bottom = 325, Size = 1600, CenterX = 0, CenterZ = 150 },
	-- PROTOTYPE: фонарь на голове. Key = имя Enum.KeyCode.
	-- Levels[n] выбирается атрибутом игрока FlashlightLevel (по умолчанию 1).
	Flashlight = {
		Key = "F",
		BeamTexture = "rbxassetid://133857293988466", -- мягкий гауссов градиент (tools: загружен через Studio, PNG 32x128)
		Levels = { { Range = 60, Brightness = 2, Angle = 28 }, { Range = 95, Brightness = 3, Angle = 34 }, { Range = 140, Brightness = 4, Angle = 40 } },
	},
}
