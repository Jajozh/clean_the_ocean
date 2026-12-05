-- Предметы: доход, цена продажи, броски редкости, качества, вещи и числа за мешок. Без Roblox API; случайность приходит аргументом roll в [0,1).
local Items = {}

-- Монет/мин предмета редкости r (1..6) качества q (1..5) на витрине.
function Items.itemIncome(cfg, r: number, q: number): number
	return cfg.Income[r] * cfg.Quality.K[q]
end

function Items.sellPrice(cfg, r: number, q: number): number
	return math.floor(Items.itemIncome(cfg, r, q) * cfg.SellMinutes + 0.5)
end

-- Вместимость и цена мусорки на уровне мешка level (0..10); за полный мешок игрок получает их произведение.
function Items.bagCapacity(cfg, level: number): number?
	return cfg.Bag.Capacity[level + 1]
end

function Items.trashPrice(cfg, level: number): number?
	return cfg.Bag.Price[level + 1]
end

function Items.bagCoins(cfg, level: number): number?
	local cap, price = Items.bagCapacity(cfg, level), Items.trashPrice(cfg, level)
	return if cap and price then cap * price else nil
end

function Items.bagItems(cfg, level: number): number?
	return cfg.Bag.Items[level + 1]
end

-- Сколько предметов даёт мешок: целая часть гарантирована, дробная = шанс ещё одного (roll < дробной части).
function Items.itemsForBag(cfg, level: number, roll: number): number
	local x = Items.bagItems(cfg, level) or 1
	local n = math.floor(x)
	return if roll < x - n then n + 1 else n
end

-- Таблица глубины zone с удачей: шансы Epic и выше умножаются на mult, прибавка забирается у Common (не глубже нуля, остальное делится пропорционально).
function Items.luckChances(cfg, zone: number, mult: number): { number }
	local out = table.clone(cfg.Drop[zone])
	if mult <= 1 then
		return out
	end
	local extra = 0
	for i = 4, #out do
		local boosted = out[i] * mult
		extra += boosted - out[i]
		out[i] = boosted
	end
	local take = math.min(extra, out[1])
	out[1] -= take
	if take < extra then -- Common кончился: остальное снимаем со всех пропорционально, чтобы сумма осталась 1
		local scale = 1 / (1 + (extra - take))
		for i = 1, #out do
			out[i] *= scale
		end
	end
	return out
end

-- Редкость (1..6) по таблице глубины zone (1..3); luck > 1 включает удачу. Нулевые шансы не выбираются.
function Items.rarityRoll(cfg, zone: number, roll: number, luck: number?): number
	local chances = if luck and luck > 1 then Items.luckChances(cfg, zone, luck) else cfg.Drop[zone]
	local last = 1
	for i, p in chances do
		if p > 0 then
			last = i
			roll -= p
			if roll < 0 then
				return i
			end
		end
	end
	return last
end

-- Уровень глубины, по таблице которого бросается предмет: берётся случайная мусорка из мешка (counts[зона] = штук).
function Items.zoneOfBag(counts: { number }, roll: number): number
	local total = 0
	for _, n in counts do
		total += n
	end
	if total <= 0 then
		return 1
	end
	local target, acc = roll * total, 0
	for zone, n in counts do
		acc += n
		if n > 0 and target < acc then
			return zone
		end
	end
	return #counts
end

-- Уровень мусора (1..3) по глубине в студах под водой.
function Items.levelOfDepth(cfg, depth: number): number
	local z = cfg.ZoneDepth
	return if depth < z[1] then 1 elseif depth < z[2] then 2 else 3
end

-- Мешок после потери n штук: каждый раз убывает самая большая куча. Вход не меняется.
function Items.removeFromBag(counts: { number }, n: number): { number }
	local out = table.clone(counts)
	for _ = 1, n do
		local best = 1
		for level, c in out do
			if c > out[best] then
				best = level
			end
		end
		if out[best] <= 0 then
			break
		end
		out[best] -= 1
	end
	return out
end

-- Качество (1..5) предмета; бросается отдельно и одинаково для всех редкостей и уровней.
function Items.qualityRoll(cfg, roll: number): number
	for q, p in cfg.Quality.Chance do
		roll -= p
		if roll < 0 then
			return q
		end
	end
	return #cfg.Quality.Chance
end

-- Какая из пяти вещей редкости (1..5), все равновероятны.
function Items.itemRoll(roll: number): number
	return math.min(5, math.floor(roll * 5) + 1)
end

return Items
