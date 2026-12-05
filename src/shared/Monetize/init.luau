-- Монетизация без Roblox API: размер пака монет, удача, большой мешок, группа верной полировки, поиск покупки по id, учёт чеков.
local cfg = require("@self/Config")

local Monetize = {}

-- Монеты пака: max(минимум; минуты × доход витрин в минуту), округление вниз до сотен.
function Monetize.packCoins(pack, incomePerMin: number): number
	return math.floor(math.max(pack.min, pack.minutes * incomePerMin) / 100) * 100
end

-- Множитель удачи Epic и выше: геймпасс ×1,5 и действующее зелье ×2 перемножаются.
function Monetize.luckMult(pass: boolean, potion: boolean): number
	return (if pass then cfg.LuckPass else 1) * (if potion then cfg.Products.potion.mult else 1)
end

function Monetize.bagCapacity(base: number, bigBag: boolean): number
	return if bigBag then math.floor(base * (1 + cfg.BigBagBonus)) else base
end

-- Какая «верная полировка» подходит редкости (1..6): I для Common–Rare, II для Epic–Legendary, III для Mythic.
function Monetize.sureKind(rarity: number): string
	return if rarity <= 3 then "sure1" elseif rarity <= 5 then "sure2" else "sure3"
end

-- Покупка по ProductId: { kind = "pack", pack } или { kind = ключ из Products }; id 0 (не создано) никогда не совпадает.
function Monetize.byProductId(id: number)
	if type(id) ~= "number" or id <= 0 then
		return nil
	end
	for _, pack in cfg.Packs do
		if pack.id == id then
			return { kind = "pack", pack = pack }
		end
	end
	for key, product in cfg.Products do
		if product.id == id then
			return { kind = key, product = product }
		end
	end
	return nil
end

function Monetize.seen(list: { string }, receiptId: string): boolean
	return table.find(list, receiptId) ~= nil
end

-- Запомнить чек; старые вытесняются сверх MaxReceipts.
function Monetize.remember(list: { string }, receiptId: string)
	table.insert(list, receiptId)
	while #list > cfg.MaxReceipts do
		table.remove(list, 1)
	end
end

return Monetize
