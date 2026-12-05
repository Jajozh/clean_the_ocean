-- Формат сохранения коробок игрока: список коробок, каждая = список выпавших вещей (строки Items). Без Roblox API.
-- Данные приходят из DataStore, поэтому decode проверяет всё и никогда не падает на мусоре. Версия 1 (числа, размеры мешков) устарела: такие записи пустые.
local Items = require("./Items")

local CrateSave = {}

local VERSION = 2
local MAX_BOXES = 200 -- потолок стопки: защита от раздутой записи
local MAX_ITEMS = 6 -- вещей в одной коробке (мешок даёт до трёх; запас)

function CrateSave.encode(boxes: { { any } }): { v: number, boxes: { string } }
	local out = {}
	for _, items in boxes do
		if type(items) == "table" and #out < MAX_BOXES then
			local list = {}
			for i, rec in items do
				if i <= MAX_ITEMS then
					table.insert(list, rec)
				end
			end
			table.insert(out, Items.encodeList(list))
		end
	end
	return { v = VERSION, boxes = out }
end

function CrateSave.decode(data: any): { { any } }
	if type(data) ~= "table" or data.v ~= VERSION or type(data.boxes) ~= "table" then
		return {}
	end
	local boxes = {}
	for _, s in data.boxes do
		local items = Items.decodeList(s)
		if #items > 0 and #boxes < MAX_BOXES then
			table.insert(boxes, { table.unpack(items, 1, MAX_ITEMS) })
		end
	end
	return boxes
end

return CrateSave
