-- Форматирование чисел для надписей: 1234567 → "1,234,567", 1500000 → "1.5M". Без Roblox API.
local Fmt = {}

function Fmt.commas(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local UNITS = { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }

-- Коротко для тесных надписей: до 999 как есть, дальше K/M/B/T с одним знаком.
function Fmt.short(n: number): string
	for _, u in UNITS do
		if n >= u[1] then
			local v = math.floor(n / u[1] * 10) / 10
			return (if v == math.floor(v) then tostring(math.floor(v)) else tostring(v)) .. u[2]
		end
	end
	return tostring(math.floor(n))
end

return Fmt
