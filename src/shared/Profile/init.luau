-- Профиль игрока без Roblox API: значения по умолчанию, проверка записи из DataStore (мусор не ломает сервер и не создаёт деньги), время офлайна.
-- Поля: v версия, coins монеты, up уровни улучшений (id из Economy.Upgrades), suit уровень костюма, bag штук мусора в мешке, seen время последнего сохранения (секунды Unix).
-- Что не хранится: собранный мусор зоны (после входа зона снова полная), мешок в полёте; находки и подиумы добавятся с новой системой предметов.
local cfg = require("@self/Config")

local Profile = {}

local function int(v: any, lo: number, hi: number): number
	if typeof(v) ~= "number" or v ~= v then
		return lo
	end
	return math.floor(math.clamp(v, lo, hi))
end

function Profile.default(econ)
	local up = {}
	for id in econ.Upgrades do
		up[id] = 0
	end
	return { v = cfg.Version, coins = 0, up = up, suit = 0, bag = 0, seen = 0 }
end

-- Запись из хранилища (или nil, если её ещё нет) → (профиль, можно ли потом сохранять).
-- Запись от более новой версии игры не трогаем: сессия идёт с чистым профилем, но сохранение выключено.
function Profile.sanitize(econ, raw: any)
	if typeof(raw) ~= "table" then
		return Profile.default(econ), true
	end
	if typeof(raw.v) == "number" and raw.v > cfg.Version then
		return Profile.default(econ), false
	end
	local p = Profile.default(econ)
	p.coins = int(raw.coins, 0, cfg.MaxCoins)
	local saved = if typeof(raw.up) == "table" then raw.up else {}
	for id, u in econ.Upgrades do
		p.up[id] = int(saved[id], 0, #u.cost)
	end
	p.suit = int(raw.suit, 0, #econ.Suit.Cost)
	p.bag = int(raw.bag, 0, econ.Bag.Capacity[p.up.bag + 1])
	p.seen = int(raw.seen, 0, cfg.MaxSeen)
	return p, true
end

-- Сколько минут игрока не было (по метке seen); без метки или при сбитых часах 0.
function Profile.minutesAway(profile, now: number): number
	if profile.seen <= 0 then
		return 0
	end
	return math.max(0, (now - profile.seen) / 60)
end

return Profile
