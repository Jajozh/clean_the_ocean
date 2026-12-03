-- Расстояния между точками {x, y, z} (студы). Без Roblox API.
local Geo = {}

-- Точки a и b не дальше radius друг от друга.
function Geo.within(a: { number }, b: { number }, radius: number): boolean
	local dx, dy, dz = a[1] - b[1], a[2] - b[2], a[3] - b[3]
	return dx * dx + dy * dy + dz * dz <= radius * radius
end

return Geo
