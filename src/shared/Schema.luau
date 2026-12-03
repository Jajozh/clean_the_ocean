-- Описание допустимых аргументов сообщений клиента: "string", "text" (длинная строка), "number", "integer:1:5", "boolean", "any"; суффикс "?" — можно не передавать.
-- Клиенту не доверяем: всё, что не подходит, отбрасывается до обработчика. Без Roblox API.
local Schema = {}

local MAX_NUMBER = 1e6 -- координаты и суммы в игре в разы меньше
local MAX_STRING = 64 -- id товаров, видов кейсов, скинов
local MAX_TEXT = 600 -- свободный текст (отзыв): Feedback.MAX = 500 с запасом

function Schema.check(v: any, spec: string): boolean
	local optional = spec:sub(-1) == "?"
	if optional then
		spec = spec:sub(1, -2)
	end
	if v == nil then
		return optional
	end
	local kind, lo, hi = table.unpack(string.split(spec, ":"))
	if kind == "any" then
		return true
	elseif kind == "string" then
		return type(v) == "string" and #v <= MAX_STRING
	elseif kind == "text" then
		return type(v) == "string" and #v <= MAX_TEXT
	elseif kind == "boolean" then
		return type(v) == "boolean"
	elseif kind == "number" or kind == "integer" then
		if type(v) ~= "number" or v ~= v or math.abs(v) >= MAX_NUMBER then
			return false
		end
		if kind == "integer" and v % 1 ~= 0 then
			return false
		end
		if lo and v < tonumber(lo) then
			return false
		end
		if hi and v > tonumber(hi) then
			return false
		end
		return true
	end
	error("неизвестный тип в схеме: " .. spec)
end

-- args — список значений, specs — список схем на те же места
function Schema.args(args: { any }, specs: { string }): boolean
	for i, spec in specs do
		if not Schema.check(args[i], spec) then
			return false
		end
	end
	return true
end

return Schema
