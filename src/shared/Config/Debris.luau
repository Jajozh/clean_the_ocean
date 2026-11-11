-- Блестящее «разное» в воде (не мусор, не собирается): ловит свет фонаря. Данные без Roblox API.
-- material = имя Enum.Material из набора, который освещает SpotLight: Glass, Metal, Foil, Ice, Marble.
return {
	Seed = 20261112, -- общий для всех: один мир
	SurfaceY = -2, -- как Config/Loot
	ViewRadius = 90,
	MaxActive = 150,
	Kinds = {
		{ id = "crystal", shape = "Block", material = "Glass", color = { 140, 220, 255 }, size = { min = 1, max = 3.5 } },
		{ id = "shard", shape = "Wedge", material = "Glass", color = { 200, 160, 255 }, size = { min = 0.8, max = 2.5 } },
		{ id = "scrap", shape = "Block", material = "Metal", color = { 170, 175, 185 }, size = { min = 1, max = 3 } },
		{ id = "foil", shape = "Block", material = "Foil", color = { 235, 235, 240 }, size = { min = 1, max = 3.5 }, thin = true },
		{ id = "orb", shape = "Ball", material = "Glass", color = { 120, 230, 200 }, size = { min = 0.8, max = 2 } },
		{ id = "iceorb", shape = "Ball", material = "Ice", color = { 190, 230, 255 }, size = { min = 1, max = 3 } },
		{ id = "coin", shape = "Cylinder", material = "Metal", color = { 230, 190, 70 }, size = { min = 0.8, max = 1.6 } },
	},
	-- Области воды по всей глубине (границы ручной постройки Studio). Depth = студов под SurfaceY.
	Zones = {
		{ id = "shelf1", Count = 400, Depth = { min = 4, max = 68 }, Area = { minX = -130, maxX = 130, minZ = 10, maxZ = 110 } },
		{ id = "swim", Count = 500, Depth = { min = 4, max = 134 }, Area = { minX = -130, maxX = 130, minZ = 68, maxZ = 332 } },
		{ id = "shelf3", Count = 600, Depth = { min = 140, max = 304 }, Area = { minX = -120, maxX = 120, minZ = 330, maxZ = 610 } },
	},
}
