-- Полировка по документу Vadim: шанс, цена и правила попыток. Предмет = { r редкость, q качество 1..5, tries, ups, streak }. Без Roblox API.
local Economy = require("./Economy")

local Polish = {}

function Polish.new(r: number, q: number)
	return { r = r, q = q, tries = 0, ups = 0, streak = 0 }
end

-- В какое качество поднимаем следующей попыткой.
function Polish.target(item): number
	return item.q - 1
end

-- Попытки не кончились, поднято меньше MaxSteps ступеней и предмет ещё не «Новый».
function Polish.canPolish(cfg, item): boolean
	local P = cfg.Polish
	return item.q > 1 and item.tries < P.Tries and item.ups < P.MaxSteps
end

-- Шанс успеха при streak неудачах подряд: базовый шанс цели × множитель редкости + бонус за неудачи, не больше 1.
function Polish.chance(cfg, r: number, target: number, streak: number): number
	local P = cfg.Polish
	return math.min(1, P.Base[target] * P.RarityMult[r] + streak * P.FailBonus)
end

-- Цена попытки номер attempt (1..Tries): минуты дохода «Нового» × AttemptMult^(attempt-1).
function Polish.cost(cfg, r: number, attempt: number): number?
	local P = cfg.Polish
	if attempt < 1 or attempt > P.Tries then
		return nil
	end
	return math.floor(cfg.Income[r] * P.CostMinutes * P.AttemptMult ^ (attempt - 1) + 0.5)
end

-- Одна попытка (roll в [0,1)): попытка и деньги тратятся при любом исходе, неудача ничего не ломает. Закрытый предмет возвращается тем же.
function Polish.apply(cfg, item, roll: number)
	if not Polish.canPolish(cfg, item) then
		return item
	end
	local ok = roll < Polish.chance(cfg, item.r, Polish.target(item), item.streak)
	return {
		r = item.r,
		q = if ok then item.q - 1 else item.q,
		tries = item.tries + 1,
		ups = if ok then item.ups + 1 else item.ups,
		streak = if ok then 0 else item.streak + 1,
	}
end

-- Что покажет окно полировки: можно ли, во что поднимаем, шанс и цена этой попытки, сколько попыток осталось и доход до и после.
function Polish.preview(cfg, item)
	local can = Polish.canPolish(cfg, item)
	local view = { can = can, left = cfg.Polish.Tries - item.tries }
	if can then
		local target = Polish.target(item)
		view.target = target
		view.attempt = item.tries + 1
		view.chance = Polish.chance(cfg, item.r, target, item.streak)
		view.cost = Polish.cost(cfg, item.r, view.attempt)
		view.incomeBefore = Economy.itemIncome(cfg, item.r, item.q)
		view.incomeAfter = Economy.itemIncome(cfg, item.r, target)
	end
	return view
end

return Polish
