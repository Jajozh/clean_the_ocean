-- Инвентарь находок: список { name, q } (вещь и ступень износа). Без Roblox API.
local Quality = require("./Quality")

local Inventory = {}

function Inventory.add(list: { any }, name: string, q: number)
	table.insert(list, { name = name, q = q })
end

-- Вынуть вещь по индексу; неверный индекс: nil, список не меняется.
function Inventory.take(list: { any }, i: number): any?
	if list[i] == nil then
		return nil
	end
	return table.remove(list, i)
end

-- "compass:3,compass:5": так список реплицируется клиенту атрибутом игрока.
function Inventory.encode(list: { any }): string
	local parts = {}
	for _, it in list do
		table.insert(parts, Quality.encode(it.name, it.q))
	end
	return table.concat(parts, ",")
end

function Inventory.decode(s: string): { any }
	local list = {}
	for part in string.gmatch(s, "[^,]+") do
		local name, q = Quality.decode(part)
		if name and q then
			Inventory.add(list, name, q)
		end
	end
	return list
end

-- Поставить на подиум вещь номер i: она уходит из списка, прежняя вещь подиума возвращается в список. Возвращает новую вещь подиума.
function Inventory.place(list: { any }, placed: any?, i: number): any?
	local it = Inventory.take(list, i)
	if not it then
		return placed
	end
	if placed then
		table.insert(list, placed)
	end
	return it
end

return Inventory
