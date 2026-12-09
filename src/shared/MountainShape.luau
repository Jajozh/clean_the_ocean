-- Природная форма гор острова. Очертания и высоты берутся из карты (Config/IslandMap через IslandShape: уровни гор 1..9),
-- поверх них: сглаживание уступов, шум, 2–3 хребта с ложбинами, крутые обрывы к пляжу (55–70°) и более пологие к морю.
-- Форма скругляется размытием, под пальмами (anchors) рельеф подгоняется к основанию ствола. Гора собирается из ровных
-- столбиков (columns): ступеньки по 1 студу, как у камня из мелких кубиков. Без Roblox API (math.noise есть в Luau).
-- Детерминированно: одинаковые входные данные дают одинаковую гору.
local MountainShape = {}
MountainShape.__index = MountainShape

local RES = 1 -- шаг сетки высот = ширина столбика = кубик текстуры (IslandVoxel StudsPerTile), студы
local GROUND_Y = 2 -- верх пляжа
local SEA_Y = -2 -- поверхность воды
local BODY_BOTTOM = -10 -- низ столбиков: ниже дна у берега
local SEED_NOISE = 17.31

local function clamp(v: number, a: number, b: number): number
	return if v < a then a elseif v > b then b else v
end

local function smoothstep(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Расстояние (студы) от каждой точки сетки до ближайшей точки, где pred истинно: двухпроходная фаска 3x3.
local function distanceTo(nx: number, nz: number, pred: (number) -> boolean): { number }
	local n, INF = nx * nz, 1e9
	local d = table.create(n, INF)
	for k = 1, n do
		if pred(k) then
			d[k] = 0
		end
	end
	local a, b = RES, RES * 1.4142
	for j = 0, nz - 1 do
		for i = 0, nx - 1 do
			local k = j * nx + i + 1
			local v = d[k]
			if i > 0 then
				v = math.min(v, d[k - 1] + a)
			end
			if j > 0 then
				v = math.min(v, d[k - nx] + a)
				if i > 0 then
					v = math.min(v, d[k - nx - 1] + b)
				end
				if i < nx - 1 then
					v = math.min(v, d[k - nx + 1] + b)
				end
			end
			d[k] = v
		end
	end
	for j = nz - 1, 0, -1 do
		for i = nx - 1, 0, -1 do
			local k = j * nx + i + 1
			local v = d[k]
			if i < nx - 1 then
				v = math.min(v, d[k + 1] + a)
			end
			if j < nz - 1 then
				v = math.min(v, d[k + nx] + a)
				if i < nx - 1 then
					v = math.min(v, d[k + nx + 1] + b)
				end
				if i > 0 then
					v = math.min(v, d[k + nx - 1] + b)
				end
			end
			d[k] = v
		end
	end
	return d
end

-- Размытие окном (2r+1) по X, потом по Z.
local function boxBlur(src: { number }, nx: number, nz: number, r: number): { number }
	local tmp, out = table.create(nx * nz, 0), table.create(nx * nz, 0)
	for j = 0, nz - 1 do
		for i = 0, nx - 1 do
			local s, c = 0, 0
			for di = -r, r do
				local ii = i + di
				if ii >= 0 and ii < nx then
					s += src[j * nx + ii + 1]
					c += 1
				end
			end
			tmp[j * nx + i + 1] = s / c
		end
	end
	for j = 0, nz - 1 do
		for i = 0, nx - 1 do
			local s, c = 0, 0
			for dj = -r, r do
				local jj = j + dj
				if jj >= 0 and jj < nz then
					s += tmp[jj * nx + i + 1]
					c += 1
				end
			end
			out[j * nx + i + 1] = s / c
		end
	end
	return out
end

-- shape: IslandShape. anchors: { { x, z, y } } точки, где верх горы должен быть ровно y (основания пальм).
function MountainShape.new(shape, anchors: { { x: number, z: number, y: number } }?)
	local self = setmetatable({}, MountainShape)
	local C = shape.C
	local b = shape:bounds()
	local pad = 10
	local x0, z0 = b.minX - pad, b.minZ - pad
	local nx = math.ceil((b.maxX - b.minX + 2 * pad) / RES)
	local nz = math.ceil((b.maxZ - b.minZ + 2 * pad) / RES)
	local n = nx * nz

	-- Класс точки: 1 гора, 2 ровная суша (пляж), 0 вода. Точки в центрах квадратов сетки.
	local cls, tier = table.create(n, 0), table.create(n, SEA_Y)
	for j = 0, nz - 1 do
		for i = 0, nx - 1 do
			local x, z = x0 + (i + 0.5) * RES, z0 + (j + 0.5) * RES
			local cx, cz = math.floor(x / C), math.floor(z / C)
			local k = j * nx + i + 1
			if shape:isLand(cx, cz) then
				local y = shape:groundY(cx, cz)
				if y > GROUND_Y then
					cls[k], tier[k] = 1, y
				else
					cls[k], tier[k] = 2, GROUND_Y
				end
			end
		end
	end
	local dSand = distanceTo(nx, nz, function(k)
		return cls[k] == 2
	end)
	local dSea = distanceTo(nx, nz, function(k)
		return cls[k] == 0
	end)
	local dMount = distanceTo(nx, nz, function(k)
		return cls[k] == 1
	end)

	-- Уступы карты сглаживаем в склоны (два прохода окна 14 студов), потом шум и хребты.
	local br = math.floor(6 / RES + 0.5) -- окно 14 студов при любом шаге сетки
	local smooth = boxBlur(boxBlur(tier, nx, nz, br), nx, nz, br)
	local H = table.create(n, 0)
	local limS = table.create(n, math.huge) -- предел высоты от обрыва к пляжу
	local maxH = GROUND_Y
	for j = 0, nz - 1 do
		for i = 0, nx - 1 do
			local k = j * nx + i + 1
			if cls[k] == 1 then
				local x, z = x0 + (i + 0.5) * RES, z0 + (j + 0.5) * RES
				-- Высота близка к карте: уступы только наполовину сглажены и не опускаются больше чем на 4 студа.
				local base = math.max((smooth[k] + tier[k]) / 2, tier[k] - 4)
				local hf = clamp((base - GROUND_Y) / 40, 0, 1) -- чем выше, тем сильнее хребты
				local fbm = 5 * math.noise(x / 30, z / 30, SEED_NOISE) -- только крупный шум: мелкий давал рябь на склонах
				local rn = 1 - math.abs(clamp(math.noise(x / 46, z / 46, SEED_NOISE + 3) * 2, -1, 1))
				local ridge = (rn * rn * rn - 0.3) * 16 * hf -- гребни вверх, ложбины между ними вниз
				local h = base + fbm * clamp(hf * 2, 0.35, 1) + ridge
				-- К пляжу обрыв 60–75°, к морю склон 55–70° над береговой скалой 16–28 студов (на карте у воды скалы 23–44);
				-- крутизна и высота меняются вдоль края. Пологий склон к морю срезал бы задние вершины, а очертания должны остаться.
				local slopeS = math.tan(math.rad(67.5 + 15 * clamp(math.noise(x / 18, z / 18, SEED_NOISE + 5), -0.5, 0.5)))
				local nW = clamp(math.noise(x / 22, z / 22, SEED_NOISE + 7), -0.5, 0.5)
				local slopeW = math.tan(math.rad(62.5 + 15 * nW))
				-- Обрыв к пляжу (первый уступ) применяется после сглаживания, чтобы остался резким; склон к морю сглаживается.
				limS[k] = GROUND_Y + 3 + slopeS * dSand[k]
				h = math.min(h, SEA_Y + 22 + 12 * nW + slopeW * dSea[k])
				H[k] = math.max(h, GROUND_Y + 1)
			end
		end
	end
	-- Скругление: шесть проходов окна 6x6 студов по точкам горы (≈ размытие на 10 студов): выше первого уступа склоны плавные.
	-- За краем к пляжу берём саму точку (край к пляжу не проседает), к воде уровень воды (подножие у моря скругляется).
	local R = math.max(1, math.floor(2 / RES + 0.5))
	for _ = 1, 6 do
		local nh = table.create(n, 0)
		for j = 0, nz - 1 do
			for i = 0, nx - 1 do
				local k = j * nx + i + 1
				if cls[k] == 1 then
					local s, c = 0, 0
					for dj = -R, R do
						for di = -R, R do
							local ii, jj = i + di, j + dj
							if ii >= 0 and jj >= 0 and ii < nx and jj < nz then
								local kk = jj * nx + ii + 1
								s += if cls[kk] == 1 then H[kk] elseif cls[kk] == 2 then H[k] else SEA_Y
								c += 1
							end
						end
					end
					nh[k] = math.max(s / c, GROUND_Y + 1)
				end
			end
		end
		H = nh
	end
	for k = 1, n do
		if cls[k] == 1 then
			H[k] = math.max(math.min(H[k], limS[k]), GROUND_Y + 1)
		end
	end
	-- Под пальмами верх горы ровно на основании ствола (чуть выше: ствол слегка утоплен), плавно на 10 студов вокруг.
	-- pins: точки под стволом, их верх columns() не опускает (вокруг вырастает склон ступеньками по одной).
	local pins = {}
	local reach = math.ceil(12 / RES)
	for _, a in anchors or {} do
		local ci, cj = math.floor((a.x - x0) / RES), math.floor((a.z - z0) / RES)
		for j = cj - reach, cj + reach do
			for i = ci - reach, ci + reach do
				if i >= 0 and i < nx and j >= 0 and j < nz then
					local k = j * nx + i + 1
					local x, z = x0 + (i + 0.5) * RES, z0 + (j + 0.5) * RES
					local d = math.sqrt((x - a.x) ^ 2 + (z - a.z) ^ 2)
					if cls[k] == 0 and d <= 4.5 then -- пальма у края над водой: гора чуть расширяется под ствол (пляж не трогаем)
						cls[k], H[k] = 1, a.y + 0.6
					elseif cls[k] == 1 then
						local w = 1 - smoothstep((d - 4) / 7)
						H[k] = H[k] + (a.y + 0.6 - H[k]) * w -- верх округляется вверх до студа: ствол утоплен
					end
					if cls[k] == 1 and d <= 3 then
						pins[k] = math.ceil(a.y + 0.2)
					end
				end
			end
		end
	end
	for k = 1, n do
		if cls[k] == 1 then
			maxH = math.max(maxH, H[k])
		end
	end

	self.x0, self.z0, self.nx, self.nz = x0, z0, nx, nz
	self.cls, self.H, self.dMount, self.pins = cls, H, dMount, pins
	self.maxH = maxH
	return self
end

function MountainShape:_index(x: number, z: number): number?
	local i, j = math.floor((x - self.x0) / RES), math.floor((z - self.z0) / RES)
	if i < 0 or j < 0 or i >= self.nx or j >= self.nz then
		return nil
	end
	return j * self.nx + i + 1
end

-- Класс точки: 1 гора, 2 пляж, 0 вода.
function MountainShape:classAt(x: number, z: number): number
	local k = self:_index(x, z)
	return if k then self.cls[k] else 0
end

-- Верх горы в точке; nil вне горы.
function MountainShape:heightAt(x: number, z: number): number?
	local k = self:_index(x, z)
	if k == nil or self.cls[k] ~= 1 then
		return nil
	end
	return self.H[k]
end

-- Верх поверхности: гора, иначе пляж или вода.
function MountainShape:surfaceAt(x: number, z: number): number
	local k = self:_index(x, z)
	if k == nil then
		return SEA_Y
	end
	local c = self.cls[k]
	return if c == 1 then self.H[k] elseif c == 2 then GROUND_Y else SEA_Y
end

-- Уклон (длина градиента высоты) и направление вверх по склону.
function MountainShape:gradient(x: number, z: number): (number, number)
	local hx = self:surfaceAt(x + RES, z) - self:surfaceAt(x - RES, z)
	local hz = self:surfaceAt(x, z + RES) - self:surfaceAt(x, z - RES)
	return hx / (2 * RES), hz / (2 * RES)
end

-- Гора из ровных столбиков сетки (RES x RES), верх кратен RES: плавная форма ступеньками ровно в один кубик, как у камня
-- из мелких кубиков. Соседние по горе столбики отличаются по высоте не больше чем на одну ступеньку (обрыв к пляжу и к воде
-- остаётся). Под пальмами (pins) верх не опускается, вокруг них склон тоже идёт ступеньками по одной.
-- Соседние столбики с одинаковым верхом и видом склеены в прямоугольники (жадно: вдоль X, потом вдоль Z).
-- Вид: "rock" там, где исходный склон круче 40°, иначе "grass". { x0, x1, z0, z1, top, bottom, kind }.
function MountainShape:columns(): { any }
	local nx, nz, cls, pins = self.nx, self.nz, self.cls, self.pins or {}
	local n = nx * nz
	local top = table.create(n, 0) -- в ступеньках (RES студов)
	for k = 1, n do
		if cls[k] == 1 then
			top[k] = pins[k] and math.ceil(pins[k] / RES) or math.floor(self.H[k] / RES + 0.5)
		end
	end
	-- Проходы в четыре стороны, пока что-то меняется. lower: верх не выше соседа + 1 (кроме pins);
	-- потом raise от pins: верх не ниже соседа - 1 (вокруг пальмы холмик ступеньками).
	local function relax(lower: boolean)
		local changed = true
		local guard = 0
		while changed and guard < 200 do
			changed, guard = false, guard + 1
			for pass = 1, 2 do
				local j0, j1, dj = if pass == 1 then 0 else nz - 1, if pass == 1 then nz - 1 else 0, if pass == 1 then 1 else -1
				local i0, i1, di = if pass == 1 then 0 else nx - 1, if pass == 1 then nx - 1 else 0, if pass == 1 then 1 else -1
				for j = j0, j1, dj do
					for i = i0, i1, di do
						local k = j * nx + i + 1
						if cls[k] == 1 and not (lower and pins[k]) then
							local t = top[k]
							local function check(kk: number)
								if cls[kk] == 1 then
									if lower and top[kk] + 1 < t then
										t = top[kk] + 1
									elseif not lower and top[kk] - 1 > t then
										t = top[kk] - 1
									end
								end
							end
							-- соседи, пройденные раньше в этом проходе
							if i - di >= 0 and i - di < nx then
								check(k - di)
							end
							if j - dj >= 0 and j - dj < nz then
								check(k - dj * nx)
							end
							if t ~= top[k] then
								top[k], changed = t, true
							end
						end
					end
				end
			end
		end
	end
	relax(true)
	relax(false)
	for k = 1, n do
		if cls[k] == 1 then
			top[k] *= RES
		end
	end
	self.tops = top
	local H = self.H
	local function hAt(i: number, j: number, k: number): number
		if i < 0 or j < 0 or i >= nx or j >= nz then
			return H[k]
		end
		local kk = j * nx + i + 1
		return if cls[kk] == 1 then H[kk] else H[k]
	end
	local kind = table.create(n, 0) -- 0 нет, 1 трава, 2 порода
	self.kinds = kind
	for j = 0, nz - 1 do
		for i = 0, nx - 1 do
			local k = j * nx + i + 1
			if cls[k] == 1 then
				local gx = (hAt(i + 1, j, k) - hAt(i - 1, j, k)) / (2 * RES)
				local gz = (hAt(i, j + 1, k) - hAt(i, j - 1, k)) / (2 * RES)
				kind[k] = if gx * gx + gz * gz <= 0.84 * 0.84 then 1 else 2 -- tan 40° ≈ 0.84
			end
		end
	end
	local used = table.create(nx * nz, false)
	local out = {}
	for j = 0, nz - 1 do
		for i = 0, nx - 1 do
			local k = j * nx + i + 1
			if kind[k] ~= 0 and not used[k] then
				local t, kd = top[k], kind[k]
				local function same(ii: number, jj: number): boolean
					local kk = jj * nx + ii + 1
					return kind[kk] == kd and top[kk] == t and not used[kk]
				end
				local i1 = i
				while i1 + 1 < nx and same(i1 + 1, j) do
					i1 += 1
				end
				local j1 = j
				while j1 + 1 < nz do
					local ok = true
					for ii = i, i1 do
						if not same(ii, j1 + 1) then
							ok = false
							break
						end
					end
					if not ok then
						break
					end
					j1 += 1
				end
				for jj = j, j1 do
					for ii = i, i1 do
						used[jj * nx + ii + 1] = true
					end
				end
				table.insert(out, {
					x0 = self.x0 + i * RES,
					x1 = self.x0 + (i1 + 1) * RES,
					z0 = self.z0 + j * RES,
					z1 = self.z0 + (j1 + 1) * RES,
					top = t,
					bottom = BODY_BOTTOM,
					kind = if kd == 1 then "grass" else "rock",
				})
			end
		end
	end
	return out
end

-- Верх столбика горы в точке (после columns()); nil вне горы.
function MountainShape:topAt(x: number, z: number): number?
	local k = self:_index(x, z)
	if k == nil or self.cls[k] ~= 1 or self.tops == nil then
		return nil
	end
	return self.tops[k]
end

MountainShape.RES = RES
MountainShape.BODY_BOTTOM = BODY_BOTTOM

return MountainShape
