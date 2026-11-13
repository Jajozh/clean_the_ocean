-- Геометрия подводных уровней (без Roblox API): список твёрдых коробок, которыми заполняют Terrain поверх воды.
-- Коробка: { material = "Sand"|"Rock"|"Basalt", x0, x1, y0, y1, z0, z1 }.
local Cave = {}

local function box(material: string, x0, x1, y0, y1, z0, z1)
	return { material = material, x0 = x0, x1 = x1, y0 = y0, y1 = y1, z0 = z0, z1 = z1 }
end

-- Плита с шапкой; в местах расщелин (по z) скала только по краям x.
local function slab(list, c, n: number, capMat: string, bodyMat: string)
	local top = c.Top[n + 1]
	local bottom = top - c.Slab
	local z0 = c.ZNorth + c.Slope.Length
	local X = c.X + c.Wall
	local cut = nil
	for _, cr in c.Crevices do
		if cr.slab == n then
			cut = cr
		end
	end
	local function band(za: number, zb: number, xa: number, xb: number)
		table.insert(list, box(capMat, xa, xb, top - c.Cap, top, za, zb))
		table.insert(list, box(bodyMat, xa, xb, bottom, top - c.Cap, za, zb))
	end
	if not cut then
		return band(z0, c.ZSouth, -X, X)
	end
	band(z0, cut.z0, -X, X)
	band(cut.z1, c.ZSouth, -X, X)
	band(cut.z0, cut.z1, -X, -cut.half)
	band(cut.z0, cut.z1, cut.half, X)
end

function Cave.boxes(c)
	local list = {}
	local X, zN, zS = c.X + c.Wall, c.ZNorth, c.ZSouth + c.Wall
	local bottom = c.Top[4] - c.Floor
	-- Дно 3 и три стены (запад, восток, юг) от дна до поверхности.
	table.insert(list, box("Basalt", -X, X, bottom, c.Top[4], zN, zS))
	table.insert(list, box("Rock", -X, -c.X, bottom, 0, zN, zS))
	table.insert(list, box("Rock", c.X, X, bottom, 0, zN, zS))
	table.insert(list, box("Rock", -X, X, bottom, 0, c.ZSouth, zS))
	-- Скальная масса под скатом (берег опирается на неё).
	local zEnd = zN + c.Slope.Length
	table.insert(list, box("Rock", -X, X, bottom, c.Top[2] - c.Cap, zN, zEnd))
	-- Скат ступенями Step по z, спускается от y=Top[1] до Top[2].
	local n = math.ceil(c.Slope.Length / c.Slope.Step)
	for i = 1, n do
		local z0 = zN + c.Slope.Step * (i - 1)
		local top = c.Top[1] + (c.Top[2] - c.Top[1]) * i / n
		table.insert(list, box("Sand", -X, X, c.Top[2] - c.Cap, top, z0, math.min(z0 + c.Slope.Step, zEnd)))
	end
	slab(list, c, 1, "Sand", "Rock")
	slab(list, c, 2, "Rock", "Rock")
	return list
end

-- Доля солнечного столба расщелины 1 в точке (x, z): 1 над расщелиной, 0 дальше Margin студов от неё.
function Cave.shaft(c, x: number, z: number): number
	for _, cr in c.Crevices do
		if cr.slab == 1 then
			local dx, dz = math.max(0, math.abs(x) - cr.half), math.max(0, cr.z0 - z, z - cr.z1)
			return math.clamp(1 - math.sqrt(dx * dx + dz * dz) / c.Shaft.Margin, 0, 1)
		end
	end
	return 0
end

-- Объём светового луча над расщелиной 1: коробка от поверхности до пола камеры 2 (прозрачность по глубине задаёт градиент).
function Cave.beam(c)
	for _, v in c.Crevices do
		if v.slab == 1 then
			return { x0 = -v.half, x1 = v.half, y0 = c.Top[3], y1 = 0, z0 = v.z0, z1 = v.z1, from = c.Beam.From, to = c.Beam.To }
		end
	end
	error("no crevice on slab 1")
end

-- Пляж и первый уровень отдельно (профиль как на схеме): сухой песок -> прибой -> мелководье -> ровное дно. Сплошной песок от основания.
function Cave.level1(c)
	local L, list = c.Level1, {}
	local X, base, step = c.X, c.Top[2] - L.Thickness, c.Slope.Step
	local zS = c.ZNorth + L.Surf.Length -- конец прибоя
	local zFlat = zS + L.SlopeLength -- начало ровного дна
	local yS = c.Top[1] - L.Surf.Drop
	local function top(z: number)
		if z <= c.ZNorth then
			return c.Top[1]
		elseif z <= zS then
			return c.Top[1] + (yS - c.Top[1]) * (z - c.ZNorth) / L.Surf.Length
		end
		return yS + (c.Top[2] - yS) * math.min(1, (z - zS) / L.SlopeLength)
	end
	table.insert(list, box("Sand", -X, X, base, c.Top[1], c.ZNorth - L.Dry, c.ZNorth))
	local z = c.ZNorth
	while z < zFlat do
		local z1 = math.min(z + step, zFlat)
		table.insert(list, box("Sand", -X, X, base, top((z + z1) / 2), z, z1))
		z = z1
	end
	table.insert(list, box("Sand", -X, X, base, c.Top[2], zFlat, L.ZEnd))
	return list
end

-- Есть ли твёрдое в точке (для тестов проходимости).
function Cave.solidAt(list, x: number, y: number, z: number): boolean
	for _, b in list do
		if x > b.x0 and x < b.x1 and y > b.y0 and y < b.y1 and z > b.z0 and z < b.z1 then
			return true
		end
	end
	return false
end

return Cave
