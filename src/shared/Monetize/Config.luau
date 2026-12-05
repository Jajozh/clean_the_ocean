-- Геймпассы и покупки за Robux по документу Vadim. id = 0: ещё не создано в Creator Dashboard (в окне такая карточка помечена ✕ и «скоро»);
-- после создания пропишите id здесь. Цены в Robux справочные: реальную цену ставит Dashboard.
return {
	PassOrder = { "double", "luck", "bigbag", "night", "auto" },
	Passes = {
		double = { id = 0, robux = 499, name = "×2 монеты", desc = "Двойные монеты за мешки и витрины" },
		luck = { id = 0, robux = 299, name = "Удачливый ныряльщик", desc = "Шансы Epic и выше ×1,5 навсегда" },
		bigbag = { id = 0, robux = 199, name = "Большой мешок", desc = "+25% к вместимости мешка" },
		night = { id = 0, robux = 149, name = "Ночная смена", desc = "Касса каждой витрины вмещает 6 часов дохода" },
		auto = { id = 0, robux = 149, name = "Авто-касса", desc = "Монеты витрин зачисляются сами" },
	},
	BigBagBonus = 0.25,
	LuckPass = 1.5,
	-- Паки монет: minutes минут дохода витрин, но не меньше min монет (цены растут вместе с игроком)
	Packs = {
		{ id = 0, robux = 29, name = "Горсть ракушек", minutes = 20, min = 1000 },
		{ id = 0, robux = 79, name = "Мешочек монет", minutes = 60, min = 3000 },
		{ id = 0, robux = 199, name = "Сундук", minutes = 180, min = 8000 },
		{ id = 0, robux = 449, name = "Клад", minutes = 480, min = 20000 },
		{ id = 0, robux = 999, name = "Затонувший корабль", minutes = 1200, min = 50000 },
	},
	Products = {
		starter = { id = 0, robux = 99, name = "Стартовый набор", desc = "5 000 монет, Epic и зелье удачи (один раз)", coins = 5000, rarity = 4 },
		potion = { id = 0, robux = 39, name = "Зелье удачи", desc = "15 минут: шансы Epic и выше ×2", minutes = 15, mult = 2 },
		sure1 = { id = 0, robux = 49, name = "Верная полировка I", desc = "Одна попытка со 100% успехом (Common–Rare)" },
		sure2 = { id = 0, robux = 99, name = "Верная полировка II", desc = "Одна попытка со 100% успехом (Epic–Legendary)" },
		sure3 = { id = 0, robux = 199, name = "Верная полировка III", desc = "Одна попытка со 100% успехом (Mythic)" },
		extra = { id = 0, robux = 49, name = "Доп. попытка полировки", desc = "4-я попытка для одной вещи" },
	},
	MaxReceipts = 60, -- сколько последних чеков помнит профиль (защита от повторной выдачи)
}
