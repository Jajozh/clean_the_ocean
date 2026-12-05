-- Прогресс: улучшения, костюм и глубина, витрины, касса и офлайн-доход. Без Roblox API.
local Progress = {}

-- Значение улучшения id (fins, tank, bag, gloves, flashlight) на уровне level 0..10.
function Progress.upgradeValue(cfg, id: string, level: number): number?
	return cfg.Upgrades[id].value[level + 1]
end

-- Цена покупки уровня level (1..10); вне диапазона nil.
function Progress.upgradeCost(cfg, id: string, level: number): number?
	return cfg.Upgrades[id].cost[level]
end

function Progress.glovesTime(cfg, level: number): number?
	return cfg.GlovesTime[level + 1]
end

function Progress.suitCost(cfg, level: number): number?
	return cfg.Suit.Cost[level]
end

-- Во сколько раз быстрее тратится кислород на глубине zone (1..3) с костюмом suit: nil = «холодная стена», не пускает.
function Progress.drainMult(cfg, suit: number, zone: number): number?
	local z = cfg.Suit.Zones[zone]
	if suit < z.min then
		return nil
	end
	return if suit < z.comfort then cfg.Suit.DrainPenalty else 1
end

-- Прибавка к запасу кислорода (доля) от костюма на глубине zone.
function Progress.suitOxygenBonus(cfg, suit: number, zone: number): number
	local sum = 0
	for _, b in cfg.Suit.OxygenBonus do
		if suit >= b.suit and (b.zone == 0 or b.zone == zone) then
			sum += b.bonus
		end
	end
	return sum
end

-- Цена витрины номер k (по всем этажам): 0 для бесплатных, дальше по таблице (4..8), выше 8-й каждая ×Floors.Growth; nil за пределами этажей.
function Progress.showcasePrice(cfg, k: number): number?
	local s = cfg.Showcases
	if k < 1 or k > s.Count * cfg.Floors.Max then
		return nil
	end
	if k <= s.Free then
		return 0
	elseif k <= s.Count then
		return s.Price[k - s.Free]
	end
	return s.Price[#s.Price] * cfg.Floors.Growth ^ (k - s.Count)
end

-- Этаж (1..) витрины номер k.
function Progress.floorOf(cfg, k: number): number
	return (k - 1) // cfg.Showcases.Count + 1
end

-- Касса витрины вмещает Cash.Minutes минут её дохода.
function Progress.cashCap(cfg, incomePerMin: number): number
	return incomePerMin * cfg.Cash.Minutes
end

-- Касса после minutesAway минут вне игры: растёт на OfflineRate скорости до предела; сверх предела (если лимит упал) не убывает.
function Progress.offlineCash(cfg, cash: number, incomePerMin: number, minutesAway: number): number
	local gain = incomePerMin * cfg.Cash.OfflineRate * math.max(0, minutesAway)
	return math.max(cash, math.min(Progress.cashCap(cfg, incomePerMin), cash + gain))
end

return Progress
