-- Дно океана вокруг острова: поле расстояний до суши и высота дна по профилю. Без Roblox API.
local OceanFloor = {}

-- Расстояние (студы) от центра каждой клетки до ближайшей клетки суши: два прохода по сетке (приближение евклидова расстояния). 0 у клеток суши.
-- isLand(cx, cz) для клеток сетки [cx0, cx0 + nx) x [cz0, cz0 + nz); cell: размер клетки в студах. Возвращает плоский массив: индекс (cz - cz0) * nx + (cx - cx0) + 1.
function OceanFloor.distance(isLand: (number, number) -> boolean, cx0: number, cz0: number, nx: number, nz: number, cell: number): { number }
	local INF = 1e9
	local d = table.create(nx * nz, INF)
	local diag = cell * 1.41421356
	for j = 0, nz - 1 do
		for i = 0, nx - 1 do
			local k = j * nx + i + 1
			if isLand(cx0 + i, cz0 + j) then
				d[k] = 0
			else
				local v = d[k]
				if i > 0 then
					v = math.min(v, d[k - 1] + cell)
				end
				if j > 0 then
					v = math.min(v, d[k - nx] + cell)
					if i > 0 then
						v = math.min(v, d[k - nx - 1] + diag)
					end
					if i < nx - 1 then
						v = math.min(v, d[k - nx + 1] + diag)
					end
				end
				d[k] = v
			end
		end
	end
	for j = nz - 1, 0, -1 do
		for i = nx - 1, 0, -1 do
			local k = j * nx + i + 1
			local v = d[k]
			if i < nx - 1 then
				v = math.min(v, d[k + 1] + cell)
			end
			if j < nz - 1 then
				v = math.min(v, d[k + nx] + cell)
				if i < nx - 1 then
					v = math.min(v, d[k + nx + 1] + diag)
				end
				if i > 0 then
					v = math.min(v, d[k + nx - 1] + diag)
				end
			end
			d[k] = v
		end
	end
	return d
end

-- Высота дна на расстоянии dist от суши: кусочно-линейный профиль cfg.Profile, дальше последнее значение.
function OceanFloor.floorY(cfg, dist: number): number
	local p = cfg.Profile
	if dist <= p[1][1] then
		return p[1][2]
	end
	for i = 2, #p do
		if dist <= p[i][1] then
			local a, b = p[i - 1], p[i]
			return a[2] + (b[2] - a[2]) * (dist - a[1]) / (b[1] - a[1])
		end
	end
	return p[#p][2]
end

-- Высота дна на фланге: у края зоны (ax = 0) дно зоны edgeY, на расстоянии width и дальше дно океана baseY, между ними плавно.
function OceanFloor.flankFloor(edgeY: number, baseY: number, ax: number, width: number): number
	local t = math.clamp(ax / width, 0, 1)
	t = t * t * (3 - 2 * t)
	return edgeY + (baseY - edgeY) * t
end

-- Попадает ли точка в прямоугольник r = { x0, x1, z0, z1 }.
function OceanFloor.inRect(r, x: number, z: number): boolean
	return x >= r.x0 and x <= r.x1 and z >= r.z0 and z <= r.z1
end

-- Рамка вокруг прямоугольника inner внутри outer, нарезанная плитками не больше maxSize (у детали Roblox предел 2048 по оси). Прямоугольники { x0, x1, z0, z1 } не перекрываются.
function OceanFloor.frame(outer, inner, maxSize: number): { { x0: number, x1: number, z0: number, z1: number } }
	local pieces = {
		{ x0 = outer.x0, x1 = outer.x1, z0 = outer.z0, z1 = inner.z0 }, -- север
		{ x0 = outer.x0, x1 = outer.x1, z0 = inner.z1, z1 = outer.z1 }, -- юг
		{ x0 = outer.x0, x1 = inner.x0, z0 = inner.z0, z1 = inner.z1 }, -- запад
		{ x0 = inner.x1, x1 = outer.x1, z0 = inner.z0, z1 = inner.z1 }, -- восток
	}
	local out = {}
	for _, r in pieces do
		local nx, nz = math.max(1, math.ceil((r.x1 - r.x0) / maxSize)), math.max(1, math.ceil((r.z1 - r.z0) / maxSize))
		if r.x1 > r.x0 and r.z1 > r.z0 then
			for i = 0, nx - 1 do
				for j = 0, nz - 1 do
					table.insert(out, {
						x0 = r.x0 + (r.x1 - r.x0) * i / nx,
						x1 = r.x0 + (r.x1 - r.x0) * (i + 1) / nx,
						z0 = r.z0 + (r.z1 - r.z0) * j / nz,
						z1 = r.z0 + (r.z1 - r.z0) * (j + 1) / nz,
					})
				end
			end
		end
	end
	return out
end

return OceanFloor
