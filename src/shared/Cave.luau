-- Геометрия берега и подводных уровней (без Roblox API): профиль поверхности и сплошные интервалы по y в каждой колонке (x, z).
local Cave = {}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Высота песка (карта высот) на расстоянии z: сухой пляж -> прибой -> мелководье -> полка 1 -> плавный уход -> полка 2.
function Cave.surfaceTop(c, z: number): number
	local L, T = c.Level1, c.Top
	local zS = c.ZNorth + L.Surf.Length
	local yS = T[1] - L.Surf.Drop
	local zShallowEnd = zS + L.SlopeLength
	if z <= c.ZNorth then
		return T[1]
	elseif z <= zS then
		return T[1] + (yS - T[1]) * (z - c.ZNorth) / L.Surf.Length
	elseif z <= zShallowEnd then
		return yS + (T[2] - yS) * (z - zS) / L.SlopeLength
	elseif z <= L.Plateau1End then
		return T[2]
	end
	return T[2] + (T[3] - T[2]) * smooth((z - L.Plateau1End) / L.DropLength)
end

local function lattice(i: number, j: number): number
	local v = math.sin(i * 127.1 + j * 311.7) * 43758.5453
	return v - math.floor(v)
end

-- Гладкий шум 0..1 (value noise) с периодом wave.
local function noise(x: number, z: number, wave: number): number
	local fx, fz = x / wave, z / wave
	local ix, iz = math.floor(fx), math.floor(fz)
	local tx, tz = smooth(fx - ix), smooth(fz - iz)
	local a = lattice(ix, iz) + (lattice(ix + 1, iz) - lattice(ix, iz)) * tx
	local b = lattice(ix, iz + 1) + (lattice(ix + 1, iz + 1) - lattice(ix, iz + 1)) * tx
	return a + (b - a) * tz
end

-- Высота песка с дюнами: профиль + рябь до ±(Amp + Amp2). Рябь выключена на сухом пляже и в конце ухода на глубину (границы остаются точными).
function Cave.sandTop(c, x: number, z: number): number
	local L = c.Level1
	local fadeIn = smooth((z - c.ZNorth) / 20)
	local fadeOut = 1 - smooth((z - L.Plateau1End) / L.DropLength)
	local D = L.Dune
	local dunes = (noise(x, z, D.Wave) * 2 - 1) * D.Amp + (noise(x + 500, z + 500, D.Wave2) * 2 - 1) * D.Amp2
	return Cave.surfaceTop(c, z) + dunes * fadeIn * fadeOut
end

-- Материал песчаного верха: скальные пятна (по шуму) на глубине, чтобы дно не было одной песочной простынёй.
function Cave.patchMaterial(c, x: number, z: number): string
	local deep = Cave.surfaceTop(c, z) < c.WaterTop - 15
	return if deep and noise(x + 900, z + 900, 70) > 0.74 then "Rock" else "Sand"
end

-- Высота дна под (x, z): песок с дюнами до камеры 3, дальше верх полки 2.
function Cave.floorY(c, x: number, z: number): number
	if z < Cave.chamberStart(c) then
		return Cave.sandTop(c, x, z)
	end
	return c.Top[3]
end

-- Начало камеры 3 (конец ухода на глубину).
function Cave.chamberStart(c): number
	return c.Level1.Plateau1End + c.Level1.DropLength
end

local function inCrevice(c, x: number, z: number): boolean
	for _, cr in c.Crevices do
		if math.abs(x) < cr.half and z > cr.z0 and z < cr.z1 then
			return true
		end
	end
	return false
end

-- Сплошные интервалы колонки (x, z): { y0, y1, material }. До камеры 3: сплошной песок от основания до профиля. Дальше: дно, плита полки 2
-- (с расщелиной) и скальные стены камеры по краям; между ними вода.
function Cave.column(c, x: number, z: number)
	local base = c.Top[4] - c.Floor
	local out, ax = {}, math.abs(x)
	if z < c.Level1.Plateau1End or z < Cave.chamberStart(c) then
		if ax <= c.X then
			table.insert(out, { y0 = base, y1 = Cave.sandTop(c, x, z), material = Cave.patchMaterial(c, x, z) })
		end
		return out
	end
	if ax > c.X + c.Wall or z > c.Level1.ZEnd then
		return out
	end
	if ax > c.X then
		table.insert(out, { y0 = base, y1 = c.Top[3], material = "Rock" })
		return out
	end
	table.insert(out, { y0 = base, y1 = c.Top[4], material = "Basalt" })
	if not inCrevice(c, x, z) then
		table.insert(out, { y0 = c.Top[3] - c.Slab, y1 = c.Top[3], material = "Sand" })
	end
	return out
end

-- Заполненность вокселя [y0, y0 + cell] интервалами колонки и материал с наибольшим вкладом (nil, если пусто).
function Cave.occupancy(intervals, y0: number, cell: number)
	local total, best, bestOverlap = 0, nil, 0
	for _, iv in intervals do
		local overlap = math.max(0, math.min(iv.y1, y0 + cell) - math.max(iv.y0, y0))
		total += overlap
		if overlap > bestOverlap then
			best, bestOverlap = iv.material, overlap
		end
	end
	return math.clamp(total / cell, 0, 1), best
end

-- Твёрдое ли в точке (для тестов).
function Cave.solidAt(c, x: number, y: number, z: number): boolean
	for _, iv in Cave.column(c, x, z) do
		if y > iv.y0 and y < iv.y1 then
			return true
		end
	end
	return false
end

return Cave
