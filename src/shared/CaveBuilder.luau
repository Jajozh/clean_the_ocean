-- Записывает берег и подводные уровни из Cave в Terrain (вода над песком и в камере 3, если water ~= false) вокселями (4 студа) с дробной заполненностью: склоны гладкие, внутри песка пустот нет.
-- Запускать в Edit (требует Roblox API). Пишет кусками по z, чтобы не раздувать память.
-- Пишет каналами (грунт и вода раздельно): обычная запись воды в клетку не стирает грунт, что там был, и при пересборке оставались
-- куски старого рельефа. Клетки, которые Cave не заполняет (сбоку от зоны, там террейн океана), остаются как были.
local Cave = require("./Cave")
local cfg = require("./Config/Cave")

local CELL, CHUNK, SUB = 4, 8, 4 -- SUB: подвыборок по z внутри вокселя (площадь, а не одна точка: иначе склон идёт волнами)
local RENDER_SHIFT = CELL / 2 -- замер raycast: Terrain рисует поверхность на полвокселя выше записанной, поэтому профиль берём на RENDER_SHIFT выше
local MATERIAL = { Sand = Enum.Material.Sand, Rock = Enum.Material.Slate, Basalt = Enum.Material.Basalt }
local CHANNELS = { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" }
local SOLID = 0.1 -- с какой заполненности клетка считается скалой для поиска висящих кусков (и мелкие обрывки тоже убираются)

-- Убирает висящие в воде куски грунта в области (не связанные гранями с дном или краями области): остатки шума и старых построек.
local function removeFloating(terrain: Terrain, region: Region3): number
	local ch = terrain:ReadVoxelChannels(region, CELL, CHANNELS)
	local sm, so, lo = ch.SolidMaterial, ch.SolidOccupancy, ch.LiquidOccupancy
	local nx, ny, nz = #so, #so[1], #so[1][1]
	local yBottom = region.CFrame.Position.Y - region.Size.Y / 2
	local reached = {}
	local function key(x, y, z)
		return ((z - 1) * ny + (y - 1)) * nx + x
	end
	local queue = {}
	local function visit(x, y, z)
		if x >= 1 and x <= nx and y >= 1 and y <= ny and z >= 1 and z <= nz and so[x][y][z] > SOLID then
			local k = key(x, y, z)
			if not reached[k] then
				reached[k] = true
				table.insert(queue, x)
				table.insert(queue, y)
				table.insert(queue, z)
			end
		end
	end
	for x = 1, nx do
		for z = 1, nz do
			visit(x, 1, z)
		end
	end
	for y = 1, ny do
		for z = 1, nz do
			visit(1, y, z)
			visit(nx, y, z)
		end
		for x = 1, nx do
			visit(x, y, 1)
			visit(x, y, nz)
		end
	end
	local head = 1
	while head < #queue do
		local x, y, z = queue[head], queue[head + 1], queue[head + 2]
		head += 3
		visit(x + 1, y, z)
		visit(x - 1, y, z)
		visit(x, y + 1, z)
		visit(x, y - 1, z)
		visit(x, y, z + 1)
		visit(x, y, z - 1)
	end
	local removed = 0
	for x = 1, nx do
		for y = 1, ny do
			local cellY = yBottom + (y - 1) * CELL
			local water = math.clamp((cfg.WaterTop - cellY) / CELL, 0, 1)
			for z = 1, nz do
				if so[x][y][z] > SOLID and not reached[key(x, y, z)] then
					sm[x][y][z], so[x][y][z], lo[x][y][z] = Enum.Material.Air, 0, water
					removed += 1
				end
			end
		end
	end
	if removed > 0 then
		terrain:WriteVoxelChannels(region, CELL, { SolidMaterial = sm, SolidOccupancy = so, LiquidOccupancy = lo })
	end
	return removed
end

-- Убирает навесы у заднего борта (z >= ZEnd - 8, выше полки 2): клетка грунта остаётся, только если под ней тоже грунт.
-- Шум борта и сход ниши (Chamber.Trench.Blend) давали тонкие козырьки и «плавники» с водой под ними — со стороны ниши они висят в воздухе.
-- Ось x — до BackHalf - 4: дальше тонкая корка дна океана, её не трогаем.
local function removeOverhangs(terrain: Terrain, zFrom: number, zTo: number): number
	local half = cfg.Chamber.BackHalf - 4
	local yFrom = cfg.Top[3] - 8 -- внутри плиты полки 2: здесь грунт сплошной (ниже — потолок пещеры, его не трогаем)
	local region = Region3.new(Vector3.new(-half, yFrom, zFrom), Vector3.new(half, 8, zTo))
	local ch = terrain:ReadVoxelChannels(region, CELL, CHANNELS)
	local sm, so, lo = ch.SolidMaterial, ch.SolidOccupancy, ch.LiquidOccupancy
	local nx, ny, nz = #so, #so[1], #so[1][1]
	local removed = 0
	for x = 1, nx do
		for z = 1, nz do
			for y = 2, ny do
				if so[x][y][z] > 0 and so[x][y - 1][z] < SOLID then
					local cellY = yFrom + (y - 1) * CELL
					sm[x][y][z], so[x][y][z], lo[x][y][z] = Enum.Material.Air, 0, math.clamp((cfg.WaterTop - cellY) / CELL, 0, 1)
					removed += 1
				end
			end
		end
	end
	if removed > 0 then
		terrain:WriteVoxelChannels(region, CELL, { SolidMaterial = sm, SolidOccupancy = so, LiquidOccupancy = lo })
	end
	return removed
end

-- fromZ (необязательно): переписать только строки с z >= fromZ (например, одну пещеру), остальной берег не трогать.
-- Возвращает число клеток и сколько клеток висящих кусков убрано.
return function(terrain: Terrain, water: boolean?, fromZ: number?): (number, number)
	local L = cfg.Level1
	-- По x до конца заднего борта (BackHalf).
	local x0, y0, z0 = -(cfg.Chamber.BackHalf + 4), cfg.Top[4] - cfg.Floor - 1, cfg.ZNorth - L.Dry -- кратно 4
	local nx, ny, nz = (-2 * x0) // CELL, (4 - y0) // CELL, (L.ZEnd + cfg.Chamber.Back - z0) // CELL -- до задней стенки ямы
	local zFirst = if fromZ then math.max(0, (fromZ - z0) // CELL) else 0
	for zc = zFirst, nz - 1, CHUNK do
		local n = math.min(CHUNK, nz - zc)
		local zMin = z0 + zc * CELL
		local region = Region3.new(Vector3.new(x0, y0, zMin), Vector3.new(x0 + nx * CELL, y0 + ny * CELL, zMin + n * CELL))
		local ch = terrain:ReadVoxelChannels(region, CELL, CHANNELS)
		local sm, so, lo = ch.SolidMaterial, ch.SolidOccupancy, ch.LiquidOccupancy
		for zi = 1, n do
			local zCell = z0 + (zc + zi - 1) * CELL
			for xi = 1, nx do
				local x = x0 + (xi - 0.5) * CELL
				local subs = {}
				for k = 1, SUB do
					subs[k] = Cave.column(cfg, x, zCell + (k - 0.5) * CELL / SUB)
				end
				for yi = 1, ny do
					local cellY, sum, mat = y0 + (yi - 1) * CELL, 0, nil
					for k = 1, SUB do
						local occ, m = Cave.occupancy(subs[k], cellY + RENDER_SHIFT, CELL)
						sum += occ
						mat = mat or m
					end
					local wet = water ~= false and Cave.waterAt(cfg, x, cellY, zCell + CELL / 2)
					local waterFrac = if wet then math.clamp((cfg.WaterTop - cellY) / CELL, 0, 1) else 0
					if sum > 0 then
						local s = sum / SUB
						sm[xi][yi][zi], so[xi][yi][zi], lo[xi][yi][zi] = MATERIAL[mat], s, waterFrac
					elseif wet then
						sm[xi][yi][zi], so[xi][yi][zi], lo[xi][yi][zi] = Enum.Material.Air, 0, waterFrac
					elseif math.abs(x) <= cfg.X and (cellY >= cfg.WaterTop or water == false) then
						sm[xi][yi][zi], so[xi][yi][zi], lo[xi][yi][zi] = Enum.Material.Air, 0, 0 -- воздух над песком зоны
					end
				end
			end
		end
		terrain:WriteVoxelChannels(region, CELL, { SolidMaterial = sm, SolidOccupancy = so, LiquidOccupancy = lo })
		task.wait()
	end
	local zFrom = z0 + zFirst * CELL
	local removed = removeFloating(terrain, Region3.new(Vector3.new(x0, y0, zFrom), Vector3.new(x0 + nx * CELL, y0 + ny * CELL, z0 + nz * CELL)))
	local zRim = math.max(zFrom, (L.ZEnd - 8) // CELL * CELL)
	if zRim < z0 + nz * CELL then
		removed += removeOverhangs(terrain, zRim, z0 + nz * CELL)
	end
	return nx * ny * (nz - zFirst), removed
end
