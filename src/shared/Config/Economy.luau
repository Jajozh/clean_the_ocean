-- Данные экономики. Числа условные: их проверяет симулятор (Economy.simulate) и tests/economy_test.luau.
-- Доход считается в монетах за минуту. Ступенчатые стоки: цены по уровням; растущие: base * growth^уровень.
return {
	Player = {
		CycleSeconds = 105, -- заплыв + сдача + переработка
		BagSize = 25, -- стартовая вместимость мешка
		AvgTrashPrice = 4,
		OfflineCapHours = 8,
		CyclesPerItem = 1, -- одна вещь из переработки на столько заплывов
	},

	-- Доход одной вещи на витрине по редкости (монет/мин), индекс = редкость
	Rarity = {
		{ id = "common", income = 10 },
		{ id = "rare", income = 40 },
		{ id = "epic", income = 150 },
		{ id = "legendary", income = 600 },
		{ id = "mythic", income = 2500 },
	},

	-- Качество вещи 1..5 (Ржавая .. Идеальная): множитель дохода и полировка с уровня i до i+1
	Quality = {
		mult = { 1, 1.2, 1.5, 2, 3 },
		polish = {
			{ cost = 300, chance = 0.9, seconds = 3 },
			{ cost = 1500, chance = 0.7, seconds = 3 },
			{ cost = 8000, chance = 0.5, seconds = 3 },
			{ cost = 40000, chance = 0.3, seconds = 3 },
		},
	},

	LuckK = 100, -- удача: raw / (raw + LuckK), всегда < 1

	-- Бесконечные апгрейды: цена уровня n (с 0) = base * growth^n; per = прирост на уровень
	Upgrades = {
		bag = { base = 150, growth = 1.35, per = 5 }, -- + мест в мешке
		oxygen = { base = 200, growth = 1.4, per = 0.08 }, -- + доля к скорости заплыва
		flippers = { base = 200, growth = 1.4, per = 0.08 },
	},

	-- Ступени по уровням: цена уровня i (i = 1..5)
	Tiers = {
		suit = { 1000, 2000, 25000, 100000, 500000 }, -- глубина зоны
		flashlight = { 800, 4000, 20000, 80000, 300000 },
	},

	Showcase = { 100, 200, 300, 500, 800, 1200, 1800, 2500 }, -- цена 1..8-й витрины на этаже
	Floors = { 1500, 60000, 600000 }, -- цена 1-го (доп.) .. 3-го этажа, витрин на этаже 8
	Zones = { 0, 8000, 80000, 800000, 4000000 }, -- цена входа в зону 1..5 (зона n даёт редкость n)

	-- Контрольные точки: id, окно в минутах от старта игры (min..max)
	Milestones = {
		{ id = "first_showcase", min = 1, max = 5 },
		{ id = "bag_40", min = 3, max = 30 },
		{ id = "suit_2", min = 20, max = 120 },
		{ id = "floor_2", min = 20, max = 120 },
		{ id = "epic", min = 60, max = 360 },
		{ id = "floor_3", min = 120, max = 360 },
		{ id = "legendary", min = 240, max = 900 },
		{ id = "rebirth_ready", min = 600, max = 1200 }, -- все витрины 3 этажей заняты, качество 5 у лучших вещей
	},
}
