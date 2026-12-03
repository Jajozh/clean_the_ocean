-- Ступени износа редкой находки: Q1 идеал .. Q5 ломаный. Без Roblox API.
local Quality = {}

-- Ступень по броску roll в [0,1): вес ступени = доля находок (weights[q]).
function Quality.pick(weights: { number }, roll: number): number
	local total = 0
	for _, w in weights do
		total += w
	end
	roll *= total
	for q, w in weights do
		roll -= w
		if roll < 0 then
			return q
		end
	end
	return #weights
end

function Quality.better(a: number, b: number): boolean
	return a < b
end

-- Лучшая из двух ступеней; nil = ничего не найдено.
function Quality.best(a: number?, b: number?): number?
	if not a or not b then
		return a or b
	end
	return if Quality.better(b, a) then b else a
end

-- Атрибут игрока ShowcaseItem = "имя:ступень".
function Quality.encode(name: string, q: number): string
	return name .. ":" .. q
end

function Quality.decode(s: string): (string?, number?)
	local name, q = string.match(s, "^(%a+):(%d)$")
	q = tonumber(q)
	if not name or not q or q < 1 or q > 5 then
		return nil, nil
	end
	return name, q
end

return Quality
