-- Витрины игрока без Roblox API: доход в кассу (с лимитом), забрать деньги, поставить и снять вещь, продать, купить витрину, офлайн-доход.
-- Профиль p: shelf[i] = { item запись или nil, cash }, inv список вещей, coins, own куплено витрин. cfg = Economy/Config.
local Items = require("./Items")
local Economy = require("./Economy")

local Shelf = {}

local function incomeOf(cfg, slot, mult: number): number
	return if slot.item then Items.income(cfg, slot.item) * mult else 0
end

-- Суммарный доход всех витрин, монет в минуту.
function Shelf.totalIncome(cfg, shelf, mult: number): number
	local sum = 0
	for _, slot in shelf do
		sum += incomeOf(cfg, slot, mult)
	end
	return sum
end

-- Прошло dt секунд: касса каждой витрины растёт, но не выше лимита (capMult = 1, с «Ночной сменой» 3).
function Shelf.tick(cfg, shelf, dt: number, mult: number, capMult: number?)
	for _, slot in shelf do
		if slot.item then
			local base = Items.income(cfg, slot.item)
			local cap = Economy.cashCap(cfg, base) * (capMult or 1)
			slot.cash = math.min(cap, slot.cash + base * mult / 60 * dt)
		end
	end
end

-- Игрока не было minutes минут: касса растёт вполовину медленнее (Cash.OfflineRate) до того же лимита.
function Shelf.offline(cfg, shelf, minutes: number, mult: number, capMult: number?)
	for _, slot in shelf do
		if slot.item then
			local base = Items.income(cfg, slot.item)
			local cap = Economy.cashCap(cfg, base) * (capMult or 1)
			local gain = base * mult * cfg.Cash.OfflineRate * math.max(0, minutes)
			slot.cash = math.max(slot.cash, math.min(cap, slot.cash + gain))
		end
	end
end

-- Забрать кассу витрины i: целые монеты в кошелёк, остаток меньше монеты остаётся. Возвращает выплату.
function Shelf.collect(p, i: number): number
	local slot = p.shelf[i]
	if not slot then
		return 0
	end
	local pay = math.floor(slot.cash)
	slot.cash -= pay
	p.coins += pay
	return pay
end

function Shelf.collectAll(p): number
	local total = 0
	for i = 1, #p.shelf do
		total += Shelf.collect(p, i)
	end
	return total
end

-- Поставить вещь номер j из мешка на витрину i. Стоявшая там вещь возвращается в мешок, её касса выплачивается.
function Shelf.place(p, i: number, j: number): boolean
	local slot, item = p.shelf[i], p.inv[j]
	if not (slot and item) then
		return false
	end
	Shelf.collect(p, i)
	table.remove(p.inv, j)
	if slot.item then
		table.insert(p.inv, slot.item)
	end
	slot.item, slot.cash = item, 0
	return true
end

-- Снять вещь с витрины i в мешок, касса выплачивается.
function Shelf.take(p, i: number): boolean
	local slot = p.shelf[i]
	if not (slot and slot.item) then
		return false
	end
	Shelf.collect(p, i)
	table.insert(p.inv, slot.item)
	slot.item, slot.cash = nil, 0
	return true
end

-- Продать вещь номер j из мешка: цена = SellMinutes минут её дохода. Возвращает выплату или nil.
function Shelf.sell(cfg, p, j: number): number?
	local item = p.inv[j]
	if not item then
		return nil
	end
	table.remove(p.inv, j)
	local pay = Items.sell(cfg, item)
	p.coins += pay
	return pay
end

-- Купить следующую витрину: (удалось, цена).
function Shelf.buy(cfg, p): (boolean, number?)
	local price = Economy.showcasePrice(cfg, p.own + 1)
	if not price or p.coins < price then
		return false, price
	end
	p.coins -= price
	p.own += 1
	table.insert(p.shelf, { cash = 0 })
	return true, price
end

function Shelf.floorOf(cfg, k: number): number
	return Economy.floorOf(cfg, k)
end

return Shelf
