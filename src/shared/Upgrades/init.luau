-- Покупка улучшений и костюма без Roblox API: цена следующего уровня, покупка за монеты профиля, итоговые значения для игры, строка окна магазина.
-- Профиль p: coins, up[id], suit. cfg = Economy/Config.
local Economy = require("./Economy")

local Upgrades = {}

Upgrades.IDS = { "fins", "tank", "bag", "gloves", "flashlight" } -- порядок в окне
Upgrades.NAMES = { fins = "Ласты", tank = "Баллон", bag = "Мешок", gloves = "Перчатки", flashlight = "Фонарик", suit = "Костюм" }
Upgrades.HINTS = {
	fins = "Скорость под водой, студов/с",
	tank = "Запас кислорода, секунд",
	bag = "Вместимость мешка и цена мусорки",
	gloves = "Мусорок за одно нажатие",
	flashlight = "Радиус света",
}

local function levelOf(p, id: string): number
	return if id == "suit" then p.suit else p.up[id]
end

local function maxLevel(cfg, id: string): number
	return if id == "suit" then #cfg.Suit.Cost else #cfg.Upgrades[id].cost
end

-- Цена следующего уровня или nil, если это последний (или такой вещи нет).
function Upgrades.nextCost(cfg, p, id: string): number?
	if id ~= "suit" and not cfg.Upgrades[id] then
		return nil
	end
	local n = levelOf(p, id) + 1
	return if id == "suit" then Economy.suitCost(cfg, n) else Economy.upgradeCost(cfg, id, n)
end

-- Купить следующий уровень: (true, цена) или (false, "max" | "coins" | "unknown").
function Upgrades.buy(cfg, p, id: string): (boolean, any)
	if id ~= "suit" and not cfg.Upgrades[id] then
		return false, "unknown"
	end
	local cost = Upgrades.nextCost(cfg, p, id)
	if not cost then
		return false, "max"
	end
	if p.coins < cost then
		return false, "coins"
	end
	p.coins -= cost
	if id == "suit" then
		p.suit += 1
	else
		p.up[id] += 1
	end
	return true, cost
end

-- Значения, которые применяет игра: скорость плавания, запас кислорода (до бонуса костюма), вместимость мешка, мусорок за нажатие и время подбора, радиус света.
function Upgrades.stats(cfg, p)
	return {
		speed = Economy.upgradeValue(cfg, "fins", p.up.fins),
		oxygen = Economy.upgradeValue(cfg, "tank", p.up.tank),
		capacity = Economy.bagCapacity(cfg, p.up.bag),
		pickCount = Economy.upgradeValue(cfg, "gloves", p.up.gloves),
		pickTime = Economy.glovesTime(cfg, p.up.gloves),
		light = Economy.upgradeValue(cfg, "flashlight", p.up.flashlight),
	}
end

-- Строка окна магазина: уровень, предел, текущее и следующее значение (для костюма вместо значений текст следующего уровня), цена.
function Upgrades.row(cfg, p, id: string)
	local level = levelOf(p, id)
	local row = { id = id, name = Upgrades.NAMES[id], level = level, max = maxLevel(cfg, id), cost = Upgrades.nextCost(cfg, p, id) }
	if id == "suit" then
		row.text = cfg.Suit.Text[level + 1]
	else
		row.hint = Upgrades.HINTS[id]
		row.cur = Economy.upgradeValue(cfg, id, level)
		row.nextValue = Economy.upgradeValue(cfg, id, level + 1)
		if level >= row.max then
			row.nextValue = nil
		end
	end
	return row
end

return Upgrades
