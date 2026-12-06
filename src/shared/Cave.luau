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

-- 3D-шум скалы в две октавы, студы (math.noise в основном в ±0.5, поэтому * 2).
local function rockNoise(n, x: number, y: number, z: number, seed: number): number
	return math.noise(x / n.Wave + seed, y / n.Wave, z / n.Wave) * 2 * n.Amp
		+ math.noise(x / n.Wave2, y / n.Wave2 + seed, z / n.Wave2) * 2 * n.Amp2
end

-- Центр и полуоси овального входа в камеру 3.
function Cave.entrance(c): (number, number, number)
	local cr = c.Crevices[1]
	return (cr.z0 + cr.z1) / 2, cr.half, (cr.z1 - cr.z0) / 2
end

-- Первая колонка (по z), которую уже может задеть пещера.
local function caveFromZ(c): number
	return Cave.chamberStart(c) + c.Chamber.NorthPad - c.Chamber.Reach
end

-- Пустота камеры 3 в точке, студы: > 0 вода (внутри пещеры или входа), <= 0 скала. top: верх грунта этой колонки.
function Cave.chamberVoid(c, x: number, y: number, z: number, top: number): number
	local ch = c.Chamber
	local ax, zS, zEnd = math.abs(x), Cave.chamberStart(c), c.Level1.ZEnd
	local floorY, ceilY = c.Top[4] + ch.FloorLift, c.Top[3] - c.Slab - ch.CeilDrop
	local box = math.min(c.X - ch.Inset - ax, z - (zS + ch.NorthPad), zEnd - ch.SouthPad - z, y - floorY, ceilY - y)
	local f = math.min(box + rockNoise(ch, x, y, z, 0), top - ch.Roof - y)
	local zc, rx, rz = Cave.entrance(c)
	local e = ch.Entrance
	local w = ch.EntranceWarp -- горизонтальный сдвиг: контур входа неправильной формы на любой высоте, в том числе сверху
	local wx = math.noise(x / w.Wave, z / w.Wave, 3.3) * 2 * w.Amp
	local wz = math.noise(x / w.Wave, z / w.Wave, 8.7) * 2 * w.Amp * 0.6
	-- Как на фото «риф вход»: длинная щель в форме пирожка (линза с острыми концами), будто из скалы вынули огромный меч.
	-- Ширина в точке x: rz * (1 - (x/rx)^2) ^ Power; щель слегка изогнута (Bend), края ровные с мелкими сколами (шум Entrance).
	-- Вглубь она уходит на юг (Lean), так что южный край нависает козырьком, а северная стена идёт крутым склоном.
	local t = math.clamp((c.Top[3] - y) / (c.Top[3] - ceilY), 0, 1)
	local u = (x + wx) / rx
	if math.abs(u) < 1.5 then -- шахта входа сквозь плиту, внизу вливается в пещеру
		local half = rz * math.max(0, 1 - u * u) ^ e.Power
		local mid = zc + e.Bend * (u * u - 0.5) + e.Lean * t
		local shaft = math.min(half - math.abs(z + wz - mid), (1 - math.abs(u)) * rx) + rockNoise(e, x, y, z, 17)
		f = math.max(f, math.min(shaft, y - (ceilY - 20)))
	end
	-- Пещера не прорывается наружу: до края записи по x и на юге остаётся скала, снизу тоже.
	f = math.min(f, ch.BackHalf - ch.Outer - ax, zEnd + ch.Back - ch.Outer - z, y - (c.Top[4] - c.Floor + 4))
	return f
end

-- Интервалы пустоты колонки у пещеры { {y0, y1} } снизу вверх; границы уточнены линейно между выборками.
local function voids(c, x: number, z: number, top: number)
	local ch = c.Chamber
	local out, y, start = {}, c.Top[4] + ch.FloorLift - ch.Reach, nil
	local prev = Cave.chamberVoid(c, x, y, z, top)
	if prev > 0 then
		start = y
	end
	while y < top do
		local ny = math.min(y + ch.Step, top)
		local f = Cave.chamberVoid(c, x, ny, z, top)
		if (prev > 0) ~= (f > 0) then
			local cross = y + (ny - y) * prev / (prev - f)
			if f > 0 then
				start = cross
			else
				table.insert(out, { start, cross })
				start = nil
			end
		end
		y, prev = ny, f
	end
	if start then
		table.insert(out, { start, top })
	end
	return out
end

-- Верх борта ямы в колонке (неровный, около Rim).
local function rimTop(c, x: number, z: number): number
	return c.Chamber.Rim + rockNoise(c.Chamber.RimNoise, x, 0, z, 47) * 0.4
end

-- Насколько ниша (Chamber.Trench) в колонке x: 1 посередине, 0 у краёв (плавно за Blend студов).
local function trenchK(c, x: number): number
	local t = c.Chamber.Trench
	if not t then
		return 0
	end
	local k = math.clamp((t.Half + t.Blend - math.abs(x)) / t.Blend, 0, 1)
	return k * k * (3 - 2 * k)
end

-- Задний борт ямы полки 2, студы: > 0 скала борта. Неровный склон (3D-шум) лицом на север, сверху до rimTop.
-- Посередине борт отодвинут на юг на длину ниши.
local function rimSolid(c, x: number, y: number, z: number, topY: number): number
	local ch = c.Chamber
	local push = if ch.Trench then ch.Trench.Length * trenchK(c, x) else 0
	local face = z - (c.Level1.ZEnd + ch.Face + push) + rockNoise(ch.RimNoise, x, y, z, 31)
	return math.min(face, topY - y)
end

-- Сплошные интервалы колонки (x, z): { y0, y1, material }. До пещеры: сплошной песок от основания до профиля. У пещеры и дальше: грунт
-- (песок с дюнами или полка 2) с вырезанной скальной пещерой и рваным входом, сзади скальный борт до уровня дна океана с песком
-- сверху. Под склонами океана по бокам колонка наша только ниже Top[3] - Deep (там скала с продолжением пещеры), выше террейн океана.
-- Пустое ниже поверхности воды заливается водой (Cave.waterAt). Пустая колонка = не наша.
function Cave.column(c, x: number, z: number)
	local ch = c.Chamber
	local base = c.Top[4] - c.Floor
	local out, ax, zS, zEnd = {}, math.abs(x), Cave.chamberStart(c), c.Level1.ZEnd
	if z < caveFromZ(c) then
		if ax <= c.X then
			table.insert(out, { y0 = base, y1 = Cave.sandTop(c, x, z), material = Cave.patchMaterial(c, x, z) })
		end
		return out
	end
	if z > zEnd + ch.Back or ax > ch.BackHalf then
		return out
	end
	local deepTop = c.Top[3] - ch.Deep
	local sandCol, wallCol, back = ax <= c.X and z < zS, ax <= c.X + c.Wall and z >= zS and z <= zEnd, z > zEnd
	-- top: верх нашего грунта; voidTop: от него считается толщина потолка пещеры. За ZEnd грунта нет, только борт.
	-- ниша за ZEnd: дно на уровне полки 2 (песок) до ZEnd + Flat, дальше обрыв вниз до основания зоны (к краям ниши обрыв мельче)
	local tk = if back then trenchK(c, x) else 0
	local trench = tk > 0
	local trenchTop = c.Top[3]
	if trench then
		local t = ch.Trench
		local u = math.clamp((z - zEnd - t.Flat) / (ch.Back - t.Flat), 0, 1)
		trenchTop = c.Top[3] - tk * (c.Top[3] - base) * u * u * (3 - 2 * u)
	end
	local top = if sandCol then Cave.sandTop(c, x, z) elseif wallCol then c.Top[3] elseif trench then trenchTop elseif back then base else deepTop
	local voidTop = if back then deepTop else top
	local topMat = if sandCol then Cave.patchMaterial(c, x, z) elseif wallCol or trench then "Sand" else "Rock" -- верх полки 2 и стен в песке
	local floorLine, rTop = c.Top[4] + ch.FloorLift, if back then rimTop(c, x, z) else base
	-- f > 0 вода, иначе скала; материал скалы по тому, что её образует (грунт или борт) и высоте.
	local function sample(y: number): (number, string)
		local ground, rim = top - y, if back then rimSolid(c, x, y, z, rTop) else -math.huge
		local f = math.max(-math.max(ground, rim), Cave.chamberVoid(c, x, y, z, voidTop))
		local mat
		if rim > ground then
			mat = if y > rTop - ch.SandSkin then "Sand" else "Rock"
		else
			mat = if y > top - ch.SandSkin then topMat elseif y < floorLine then "Basalt" else "Rock"
		end
		return f, mat
	end
	local function add(y0: number, y1: number, mat: string)
		local last = out[#out]
		if last and last.material == mat and math.abs(last.y1 - y0) < 1e-9 then
			last.y1 = y1
		elseif y1 > y0 then
			table.insert(out, { y0 = y0, y1 = y1, material = mat })
		end
	end
	-- Под склонами океана выше deepTop не пишем (там его грунт).
	local hi = if sandCol or wallCol or back then math.max(top, rTop) + ch.Step else deepTop
	local y, f, mat = base, sample(base)
	while y < hi do
		local ny = math.min(y + ch.Step, hi)
		local nf, nmat = sample(ny)
		if f <= 0 and nf <= 0 then
			add(y, ny, mat)
		elseif f <= 0 then -- скала кончается между выборками
			add(y, y + (ny - y) * f / (f - nf), mat)
		elseif nf <= 0 then -- скала начинается
			add(y + (ny - y) * f / (f - nf), ny, nmat)
		end
		y, f, mat = ny, nf, nmat
	end
	return out
end

-- Высота дна пещеры под (x, z) (низ первой пустоты) или nil, если тут скала до верха / колонка не у пещеры.
function Cave.chamberFloorY(c, x: number, z: number): number?
	if z < Cave.chamberStart(c) or z > c.Level1.ZEnd or math.abs(x) > c.X then
		return nil
	end
	local v = voids(c, x, z, c.Top[3])[1]
	return v and v[1]
end

-- Пол пещеры под (x, z) для мусора: снизу вверх до первой пустоты (быстрее chamberFloorY: дальше не считает). Шире chamberFloorY:
-- и под склонами по бокам, и под уходом на глубину (пещера там тоже есть). nil — пустоты до низа плиты нет.
function Cave.caveFloor(c, x: number, z: number): number?
	local ch = c.Chamber
	local y = c.Top[4] + ch.FloorLift - ch.Reach
	local hi = c.Top[3] - c.Slab
	local prev = Cave.chamberVoid(c, x, y, z, c.Top[3])
	if prev > 0 then
		return nil -- пустота уже у самого низа: не пол
	end
	while y < hi do
		local ny = math.min(y + ch.Step, hi)
		local f = Cave.chamberVoid(c, x, ny, z, c.Top[3])
		if f > 0 then
			return y + (ny - y) * prev / (prev - f)
		end
		y, prev = ny, f
	end
	return nil
end

-- Вода ли в пустой клетке террейна (ниже поверхности): над песком, в пещере и нишах, над стенами камеры и задним бортом.
function Cave.waterAt(c, x: number, y: number, z: number): boolean
	if y >= c.WaterTop then
		return false
	end
	local ax, zEnd = math.abs(x), c.Level1.ZEnd
	if ax <= c.X then
		return true
	end
	-- Над стенами пещеры и над задним бортом; под склонами океана только ниже Top[3] - Deep (пещера), выше вода океана (клетки не наши).
	local ch = c.Chamber
	return (z >= Cave.chamberStart(c) and z <= zEnd and ax <= c.X + c.Wall)
		or (z > zEnd and z <= zEnd + ch.Back and ax <= ch.BackHalf)
		or (z >= caveFromZ(c) and z <= zEnd and ax <= ch.BackHalf and y < c.Top[3] - ch.Deep)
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

-- Твёрдое ли в точке (для тестов). Нижняя граница включена: стык двух материалов внутри скалы тоже твёрдый.
function Cave.solidAt(c, x: number, y: number, z: number): boolean
	for _, iv in Cave.column(c, x, z) do
		if y >= iv.y0 and y < iv.y1 then
			return true
		end
	end
	return false
end

return Cave
