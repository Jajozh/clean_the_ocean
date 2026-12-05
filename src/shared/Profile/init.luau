-- Профиль игрока без Roblox API: значения по умолчанию, проверка записи из DataStore (мусор не ломает сервер и не создаёт деньги), время офлайна.
-- Поля сессии: v версия, coins монеты, up уровни улучшений (id из Economy.Upgrades), suit уровень костюма, bagz штук мусора в мешке по уровням глубины 1..3 (bag их сумма),
-- seen время последнего сохранения, inv список вещей (записи Items), own сколько витрин куплено, shelf витрины { item запись или nil, cash касса } (по одной на купленную),
-- dex коллекция: ключ вещи → лучшее качество, когда-либо выпавшее, receipts последние чеки покупок, starter куплен ли стартовый набор,
-- luckUntil до какого времени (секунды Unix) действует зелье удачи, tokens жетоны «верной полировки» sure1..sure3.
-- В DataStore лежит Profile.encode: вещи и витрины строками. Что не хранится: собранный мусор зоны (после входа зона снова полная), мешок в полёте.
local cfg = require("@self/Config")
local Economy = require("./Economy")
local Items = require("./Items")
local Monetize = require("./Monetize/Config")

local Profile = {}

local LEVELS = 3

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
	local shelf = {}
	for i = 1, econ.Showcases.Free do
		shelf[i] = { cash = 0 }
	end
	return { v = cfg.Version, coins = 0, up = up, suit = 0, bag = 0, bagz = { 0, 0, 0 }, seen = 0, inv = {}, own = econ.Showcases.Free, shelf = shelf, dex = {}, receipts = {}, starter = false, luckUntil = 0, tokens = { sure1 = 0, sure2 = 0, sure3 = 0 } }
end

-- Мешок по уровням: целые, в сумме не больше вместимости (лишнее срезается с самой глубокой кучи).
local function sanitizeBag(raw: any, capacity: number): ({ number }, number)
	local z = if typeof(raw) == "table" then raw else {}
	local out, total = {}, 0
	for level = 1, LEVELS do
		local n = int(z[level], 0, capacity)
		n = math.min(n, capacity - total)
		out[level] = n
		total += n
	end
	return out, total
end

local function sanitizeShelf(econ, raw: any, own: number)
	local list = if typeof(raw) == "table" then raw else {}
	local shelf = {}
	for i = 1, own do
		local slot = { cash = 0 }
		local s = list[i]
		if typeof(s) == "string" then
			local item, cash = string.match(s, "^(.-)@(.*)$")
			slot.item = if item and item ~= "" then Items.decode(item) else nil
			if slot.item then
				local cap = Economy.cashCap(econ, Items.income(econ, slot.item))
				slot.cash = math.clamp(tonumber(cash) or 0, 0, cap)
				if slot.cash ~= slot.cash then
					slot.cash = 0
				end
			end
		end
		shelf[i] = slot
	end
	return shelf
end

local function sanitizeDex(raw: any)
	local dex = {}
	if typeof(raw) == "table" then
		for key, q in raw do
			if typeof(key) == "string" and Items.get(key) and typeof(q) == "number" and q == math.floor(q) and q >= 1 and q <= 5 then
				dex[key] = q
			end
		end
	end
	return dex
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
	p.bagz, p.bag = sanitizeBag(raw.bagz, econ.Bag.Capacity[p.up.bag + 1])
	p.seen = int(raw.seen, 0, cfg.MaxSeen)
	p.inv = Items.decodeList(raw.inv)
	p.own = int(raw.own, econ.Showcases.Free, econ.Showcases.Count * econ.Floors.Max)
	p.shelf = sanitizeShelf(econ, raw.shelf, p.own)
	p.dex = sanitizeDex(raw.dex)
	p.receipts = {}
	if typeof(raw.receipts) == "table" then
		for _, id in raw.receipts do
			if typeof(id) == "string" and #id <= 64 and #p.receipts < Monetize.MaxReceipts then
				table.insert(p.receipts, id)
			end
		end
	end
	p.starter = raw.starter == true
	p.luckUntil = int(raw.luckUntil, 0, cfg.MaxSeen)
	local tokens = if typeof(raw.tokens) == "table" then raw.tokens else {}
	for kind in p.tokens do
		p.tokens[kind] = int(tokens[kind], 0, 99)
	end
	return p, true
end

-- Профиль сессии → простая таблица для DataStore (вещи и витрины строками).
function Profile.encode(p)
	local shelf = {}
	for i, slot in p.shelf do
		shelf[i] = (if slot.item then Items.encode(slot.item) else "") .. "@" .. math.floor(slot.cash)
	end
	return {
		v = cfg.Version,
		coins = p.coins,
		up = table.clone(p.up),
		suit = p.suit,
		bagz = table.clone(p.bagz),
		seen = p.seen,
		inv = Items.encodeList(p.inv),
		own = p.own,
		shelf = shelf,
		dex = table.clone(p.dex),
		receipts = table.clone(p.receipts),
		starter = p.starter,
		luckUntil = p.luckUntil,
		tokens = table.clone(p.tokens),
	}
end

-- Сколько минут игрока не было (по метке seen); без метки или при сбитых часах 0.
function Profile.minutesAway(profile, now: number): number
	if profile.seen <= 0 then
		return 0
	end
	return math.max(0, (now - profile.seen) / 60)
end

return Profile
