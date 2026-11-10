-- Чистая экономика: формулы цен/дохода и детерминированная симуляция «среднего игрока».
--
-- Модель simulate (шаг 1 минута, математическое ожидание, без случайности):
--  * активный доход/мин = bag * AvgTrashPrice * (60/CycleSeconds) * (1 + сумма бонусов oxygen и flippers);
--  * переработка даёт одну вещь за Player.CyclesPerItem заплывов; редкость вещи = лучшая открытая зона,
--    качество 1; вещь ложится в пустую витрину (иначе заменяет худшую, если новая реже);
--  * пассивный доход = сумма itemIncome по занятым витринам;
--  * стоки: bag/oxygen/flippers (растущие цены), витрина (когда пустых нет), этаж (когда все витрины
--    этажей куплены), «глубина» (костюм n, он же открывает зону n), полировка вещи. Жадно берём лучший по приросту/цена
--    и копим на него, если денег не хватает.
-- Допущения: 1-й этаж и костюм 1 бесплатны; уровень костюма i (i>=2) стоит Tiers.suit[i]; этаж k (k>=2)
-- стоит Floors[k-1]; фонарь и Floors[3] не используются.
local Economy = {}

function Economy.upgradeCost(cfg, id, level)
	local u = cfg.Upgrades[id]
	return u.base * u.growth ^ level
end

function Economy.luck(cfg, raw)
	return raw / (raw + cfg.LuckK)
end

function Economy.offlineIncome(cfg, ratePerMin, minutesAway)
	return ratePerMin * math.min(minutesAway, cfg.Player.OfflineCapHours * 60)
end

function Economy.itemIncome(cfg, rarityIndex, quality)
	return cfg.Rarity[rarityIndex].income * cfg.Quality.mult[quality]
end

function Economy.polishExpectedCost(cfg, level)
	local sum = 0
	for i = 1, level - 1 do
		local p = cfg.Quality.polish[i]
		sum += p.cost / p.chance
	end
	return sum
end

local MAX_MINUTES = 5000

function Economy.simulate(cfg)
	local P = cfg.Player
	local perFloor, maxFloors = #cfg.Showcase, 3
	local maxQ = #cfg.Quality.mult
	local lv = { bag = 0, oxygen = 0, flippers = 0 }
	local suit, zone, floors, owned = 1, 1, 1, 0 -- owned: куплено витрин всего
	local items = {} -- { r = редкость, q = качество }
	local money, itemProgress = 0, 0
	local reached, milestones = {}, {}
	local cyclesPerMin = 60 / P.CycleSeconds

	local function bagSize()
		return P.BagSize + lv.bag * cfg.Upgrades.bag.per
	end
	local function bonus()
		return 1 + lv.oxygen * cfg.Upgrades.oxygen.per + lv.flippers * cfg.Upgrades.flippers.per
	end
	local function active()
		return bagSize() * P.AvgTrashPrice * cyclesPerMin * bonus()
	end
	local function passive()
		local s = 0
		for _, it in items do
			s += Economy.itemIncome(cfg, it.r, it.q)
		end
		return s
	end
	local function topItems(n)
		local copy = table.clone(items)
		table.sort(copy, function(a, b)
			return Economy.itemIncome(cfg, a.r, a.q) > Economy.itemIncome(cfg, b.r, b.q)
		end)
		return table.move(copy, 1, math.min(n, #copy), 1, {})
	end

	local function addItem()
		if #items < owned then
			table.insert(items, { r = zone, q = 1 })
			return
		end
		local worst
		for _, it in items do
			if it.r < zone and (worst == nil or it.r < worst.r or (it.r == worst.r and it.q < worst.q)) then
				worst = it
			end
		end
		if worst then
			worst.r, worst.q = zone, 1
		end
	end

	local function check(t)
		local function mark(id, ok)
			if ok and not reached[id] then
				reached[id] = true
				milestones[id] = t
			end
		end
		local top = 0
		for _, it in items do
			top = math.max(top, it.r)
		end
		mark("first_showcase", #items >= 1)
		mark("bag_40", bagSize() >= 40)
		mark("suit_2", suit >= 2)
		mark("floor_2", floors >= 2)
		mark("epic", top >= 3)
		mark("floor_3", floors >= 3)
		mark("legendary", top >= 4)
		local ready = #items == perFloor * 3 and floors >= 3
		if ready then
			for _, it in topItems(perFloor) do
				ready = ready and it.q == maxQ
			end
		end
		mark("rebirth_ready", ready)
	end

	-- Доступные стоки: { cost, gain, buy }.
	local function sinks()
		local list = {}
		local function add(cost, gain, buy)
			table.insert(list, { cost = cost, gain = gain, buy = buy })
		end
		for id, u in cfg.Upgrades do
			local g = (id == "bag") and u.per * P.AvgTrashPrice * cyclesPerMin * bonus()
				or bagSize() * P.AvgTrashPrice * cyclesPerMin * u.per
			add(Economy.upgradeCost(cfg, id, lv[id]), g, function()
				lv[id] += 1
			end)
		end
		local newItem = Economy.itemIncome(cfg, zone, 1)
		if #items >= owned and owned < floors * perFloor then
			local price = cfg.Showcase[owned - (floors - 1) * perFloor + 1]
			-- игрок покупает витрину под пришедшую вещь сразу: вес x4 поднимает её выше типичных стоков
			add(price, newItem * 4, function()
				owned += 1
			end)
		end
		if owned == floors * perFloor and floors < maxFloors then
			add(cfg.Floors[floors], newItem * perFloor, function()
				floors += 1
			end)
		end
		if zone < #cfg.Tiers.suit then
			local cost = cfg.Tiers.suit[zone + 1] -- костюм n+1 открывает зону n+1, отдельной платы за зону нет
			local gain = (Economy.itemIncome(cfg, zone + 1, 1) - Economy.itemIncome(cfg, zone, 1)) * math.max(owned, 1)
			add(cost, gain, function()
				suit = math.max(suit, zone + 1)
				zone += 1
			end)
		end
		for _, it in items do
			if it.q < maxQ then
				local p = cfg.Quality.polish[it.q]
				local gain = Economy.itemIncome(cfg, it.r, it.q + 1) - Economy.itemIncome(cfg, it.r, it.q)
				add(p.cost / p.chance, gain, function()
					it.q += 1
				end)
			end
		end
		return list
	end

	local t = 0
	while not reached.rebirth_ready and t < MAX_MINUTES do
		t += 1
		money += active() + passive()
		itemProgress += cyclesPerMin / P.CyclesPerItem
		while itemProgress >= 1 do
			itemProgress -= 1
			addItem()
		end
		-- жадно: лучший по gain/cost; не хватает денег — копим
		while true do
			local best
			for _, s in sinks() do
				if best == nil or s.gain / s.cost > best.gain / best.cost then
					best = s
				end
			end
			if best == nil or best.cost > money then
				break
			end
			money -= best.cost
			best.buy()
		end
		check(t)
	end
	return { milestones = milestones, totalMinutes = t }
end

return Economy
