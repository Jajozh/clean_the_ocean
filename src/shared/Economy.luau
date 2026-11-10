-- Чистая экономика: формулы цен/дохода и детерминированная симуляция «среднего игрока».
--
-- Правила: мусор личный и конечный (Zone.TrashCount на зону, собранное не возвращается), денег за мусор нет.
-- Мешок = переработка = ровно одна вещь. Деньги только: доход витрин и продажа лишних вещей (SellMinutes минут дохода).
--
-- Модель simulate (шаг 1 минута, математическое ожидание, без случайности):
--  * цикл = Player.DeliverSeconds сдачи + заплыв (CycleSeconds - DeliverSeconds) / (1 + бонусы oxygen и flippers);
--    за цикл из зоны убывает вместимость мешка, и выдаётся одна вещь редкости зоны (первая вещь игры: редкость 2);
--  * игрок дочищает зону, затем ныряет в следующую, если куплен костюм (костюм n открывает зону n, платы за зону нет);
--    если все открытые зоны пусты, а костюма нет, это «стол»: минуты идут в result.stuckMinutes;
--  * вещи отсортированы по доходу: лучшие `owned` стоят на витринах, ещё до maxSlots лежат в рюкзаке
--    (под будущие витрины), остальные сразу продаются;
--  * пассивный доход = сумма itemIncome по вещам на витринах;
--  * мешок покупается первым, пока меньше Player.BagMax (больше мешок = меньше вещей из зоны);
--    остальные стоки берутся жадно по приросту/цене и копятся: oxygen, flippers, витрина, этаж, костюм, полировка.
--    Когда до конца зоны меньше Player.SaveBelow мусора, а костюма следующей зоны нет, копим только на костюм.
-- Допущения: костюм 1 и 1-й этаж бесплатны, Player.StartShowcases витрин открыты; фонарь, магнит, питомцы, мутации,
-- зона 3 и Floors[3] не моделируются; игрок идеален (без простоев, промахов и ходьбы).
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

function Economy.sellPrice(cfg, rarityIndex, quality)
	return cfg.Player.SellMinutes * Economy.itemIncome(cfg, rarityIndex, quality)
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
local SPEED_HORIZON = 60 -- минут, на которые оценивается выигрыш от ускорения заплыва

function Economy.simulate(cfg)
	local P = cfg.Player
	local perFloor, maxFloors = #cfg.Showcase, 3
	local maxSlots = perFloor * maxFloors
	local maxQ = #cfg.Quality.mult
	local lv = { bag = 0, oxygen = 0, flippers = 0 }
	local suit, floors, owned = 1, 1, P.StartShowcases
	local items = {} -- { r = редкость, q = качество }, по убыванию дохода; первые owned стоят на витринах
	local money = 0
	local trash = {}
	local collected = {}
	for z = 1, cfg.Zone.Count do
		trash[z], collected[z] = cfg.Zone.TrashCount, 0
	end
	local cycleProgress, firstItemRarity = 0, nil
	local income = { trash = 0, showcase = 0, sell = 0, total = 0 }
	local reached, milestones, stuck = {}, {}, 0

	local function bagSize()
		return P.BagSize + lv.bag * cfg.Upgrades.bag.per
	end
	local function speed()
		return 1 + lv.oxygen * cfg.Upgrades.oxygen.per + lv.flippers * cfg.Upgrades.flippers.per
	end
	local function cyclesPerMin(spd)
		return 60 / (P.DeliverSeconds + (P.CycleSeconds - P.DeliverSeconds) / spd)
	end
	local function value(it)
		return Economy.itemIncome(cfg, it.r, it.q)
	end
	local function currentZone()
		for z = 1, math.min(suit, cfg.Zone.Count) do
			if trash[z] > 1e-9 then
				return z
			end
		end
		return nil
	end
	local function passive()
		local s = 0
		for i = 1, math.min(owned, #items) do
			s += value(items[i])
		end
		return s
	end
	-- порядок по доходу; лишние сверх maxSlots сразу продаются
	local function normalize()
		table.sort(items, function(a, b)
			return value(a) > value(b)
		end)
		while #items > maxSlots do
			local it = table.remove(items)
			local price = Economy.sellPrice(cfg, it.r, it.q)
			money += price
			income.sell += price
			income.total += price
		end
	end
	local function zoneBest()
		return Economy.itemIncome(cfg, math.min(math.max(currentZone() or 1, 1), #cfg.Rarity), 1)
	end

	local function check(t)
		local function mark(id, ok)
			if ok and not reached[id] then
				reached[id] = true
				milestones[id] = t
			end
		end
		mark("first_showcase", #items >= 1)
		mark("bag_40", bagSize() >= 40)
		mark("suit_2", suit >= 2)
		mark("floor_2", floors >= 2)
		mark("zone1_cleared", trash[1] <= 1e-9)
		mark("floor_3", floors >= 3)
		mark("zone2_cleared", trash[2] <= 1e-9)
		mark("all_showcases_filled", owned == maxSlots and #items >= maxSlots)
	end

	-- Доступные стоки: { cost, gain, buy, suit }.
	local function sinks()
		local list = {}
		local function add(cost, gain, buy, isSuit)
			table.insert(list, { cost = cost, gain = gain, buy = buy, suit = isSuit })
		end
		local spd = speed()
		local newItem = zoneBest()
		for _, id in { "oxygen", "flippers" } do
			local u = cfg.Upgrades[id]
			local dRate = cyclesPerMin(spd + u.per) - cyclesPerMin(spd)
			add(Economy.upgradeCost(cfg, id, lv[id]), dRate * newItem * SPEED_HORIZON, function()
				lv[id] += 1
			end)
		end
		if #items >= owned and owned < floors * perFloor then
			local price = cfg.Showcase[owned - (floors - 1) * perFloor + 1]
			add(price, newItem * 4, function()
				owned += 1
			end)
		elseif #items > owned and owned < floors * perFloor then
			local price = cfg.Showcase[owned - (floors - 1) * perFloor + 1]
			add(price, value(items[owned + 1]), function()
				owned += 1
			end)
		end
		if owned == floors * perFloor and floors < maxFloors then
			add(cfg.Floors[floors], newItem * perFloor, function()
				floors += 1
			end)
		end
		if suit < cfg.Zone.Count then
			local gain = (Economy.itemIncome(cfg, suit + 1, 1) - Economy.itemIncome(cfg, suit, 1)) * math.max(owned, 1)
			add(cfg.Tiers.suit[suit + 1], gain, function()
				suit += 1
			end, true)
		end
		for i = 1, math.min(owned, #items) do
			local it = items[i]
			if it.q < maxQ then
				local p = cfg.Quality.polish[it.q]
				local gain = Economy.itemIncome(cfg, it.r, it.q + 1) - value(it)
				add(p.cost / p.chance, gain, function()
					it.q += 1
				end)
			end
		end
		return list
	end

	local t = 0
	while t < MAX_MINUTES do
		t += 1
		local sc = passive()
		money += sc
		income.showcase += sc
		income.total += sc

		local z = currentZone()
		if z == nil then
			if suit < cfg.Zone.Count then
				stuck += 1 -- зона очищена, костюма следующей зоны ещё нет: дохода от сбора нет
			end
		else
			cycleProgress += cyclesPerMin(speed())
			while cycleProgress >= 1 do
				z = currentZone()
				if z == nil then
					break
				end
				cycleProgress -= 1
				local take = math.min(bagSize(), trash[z])
				trash[z] -= take
				collected[z] += take
				local r = math.min(z, #cfg.Rarity)
				if firstItemRarity == nil then
					r = math.max(r, 2) -- первый мешок гарантирует редкую вещь
					firstItemRarity = r
				end
				table.insert(items, { r = r, q = 1 })
				normalize()
			end
		end

		-- мешок: первым и до BagMax
		while bagSize() < P.BagMax and Economy.upgradeCost(cfg, "bag", lv.bag) <= money do
			money -= Economy.upgradeCost(cfg, "bag", lv.bag)
			lv.bag += 1
		end
		-- жадно: лучший по gain/cost; не хватает денег — копим
		while true do
			local saving = suit < cfg.Zone.Count and trash[suit] <= P.SaveBelow * cfg.Zone.TrashCount
			local best
			for _, s in sinks() do
				if (not saving or s.suit) and (best == nil or s.gain / s.cost > best.gain / best.cost) then
					best = s
				end
			end
			if best == nil or best.cost > money then
				break
			end
			money -= best.cost
			best.buy()
			normalize()
		end
		check(t)
		if reached.all_showcases_filled and reached.zone2_cleared then
			break
		end
	end
	return {
		milestones = milestones,
		totalMinutes = t,
		stuckMinutes = stuck,
		collected = collected,
		income = income,
		firstItemRarity = firstItemRarity,
	}
end

return Economy
