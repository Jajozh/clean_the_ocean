-- Формат сохранения коробок игрока: список размеров мешков (по одному на коробку в стопке). Без Roblox API.
-- Данные приходят из DataStore, поэтому decode проверяет всё и никогда не падает на мусоре.
local CrateSave = {}

local VERSION = 1
local MAX_BOXES = 500 -- потолок стопки: защита от раздутой записи
local MAX_COUNT = 1000 -- потолок размера одного мешка (вместимость с запасом под улучшения)

function CrateSave.encode(counts: { number }): { v: number, boxes: { number } }
	local boxes = {}
	for _, c in counts do
		if type(c) == "number" and c == c and #boxes < MAX_BOXES then
			table.insert(boxes, math.clamp(math.floor(c), 1, MAX_COUNT))
		end
	end
	return { v = VERSION, boxes = boxes }
end

function CrateSave.decode(data: any): { number }
	if type(data) ~= "table" or data.v ~= VERSION or type(data.boxes) ~= "table" then
		return {}
	end
	return CrateSave.encode(data.boxes).boxes
end

return CrateSave
