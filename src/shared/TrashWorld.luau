-- Окружение раскладки мусора для Loot.generate (без Roblox API): препятствия (растения и декор), пол и вода пещеры, щель-вход.
-- Сервер и клиент строят его одинаково из одной строки коробок (ReplicatedStorage.TrashObstacles), поэтому списки мусора совпадают.
local Cave = require("./Cave")
local Loot = require("./Loot")
local caveCfg = require("./Config/Cave")
local seafloorCfg = require("./Config/Seafloor")
local lootCfg = require("./Config/Loot")
local models = require("./Config/TrashModels")

-- Карта пола пещеры (строка ReplicatedStorage.TrashCaveFloor, её меряет сервер лучами по настоящему террейну: пол в Studio
-- местами доработан и не совпадает с формулой Cave): "x0,z0,step,nx,nz|h,h,..." — высоты в десятых долях студа от -400, пусто — пола нет.
local function parseFloor(s: string?)
	if not s or s == "" then
		return nil
	end
	local head, body = string.match(s, "^([^|]*)|(.*)$")
	if not head then
		return nil
	end
	local h = {}
	for v in string.gmatch(head, "[^,]+") do
		table.insert(h, tonumber(v))
	end
	local map = { x0 = h[1], z0 = h[2], step = h[3], nx = h[4], nz = h[5], v = {} }
	local i = 0
	for v in string.gmatch(body .. ",", "([^,]*),") do
		i += 1
		map.v[i] = if v == "" then false else tonumber(v) / 10 - 400
	end
	return map
end

-- Высота по карте (билинейно по 4 узлам) и разброс узлов; nil, если хоть одного узла нет.
local function sampleFloor(map, x: number, z: number): (number?, number)
	local fx, fz = (x - map.x0) / map.step, (z - map.z0) / map.step
	local ix, iz = math.floor(fx), math.floor(fz)
	if ix < 0 or iz < 0 or ix >= map.nx - 1 or iz >= map.nz - 1 then
		return nil, 0
	end
	local function at(a, b)
		return map.v[(b * map.nx) + a + 1]
	end
	local a, b, c, d = at(ix, iz), at(ix + 1, iz), at(ix, iz + 1), at(ix + 1, iz + 1)
	if not (a and b and c and d) then
		return nil, 0
	end
	local tx, tz = fx - ix, fz - iz
	return (a * (1 - tx) + b * tx) * (1 - tz) + (c * (1 - tx) + d * tx) * tz, math.max(a, b, c, d) - math.min(a, b, c, d)
end

return function(boxes: string, floor: string?)
	local map = parseFloor(floor)
	return {
		obstacles = Loot.obstacles(Loot.parseBoxes(boxes)),
		radius = function(typeId: string, id: number): number
			return Loot.radius(lootCfg, models, typeId, id)
		end,
		caveFloor = function(x: number, z: number): number?
			if map then
				return (sampleFloor(map, x, z))
			end
			return Cave.caveFloor(caveCfg, x, z) -- без карты (тесты): по формуле
		end,
		-- пологий ли пол у (x, z): на крутом мусор встаёт косо и уходит углом в камень; там его не кладём
		caveFlat = function(x: number, z: number, gy: number): boolean
			if map then
				local _, spread = sampleFloor(map, x, z)
				return spread <= 2
			end
			return true
		end,
		-- запас воды вокруг точки в пещере: по формуле, а над настоящим полом (карта) — не больше высоты над ним
		caveVoid = function(x: number, y: number, z: number): number
			local f = Cave.chamberVoid(caveCfg, x, y, z, caveCfg.Top[3])
			if map then
				local g = sampleFloor(map, x, z)
				if g and y - g < f then
					return y - g
				end
			end
			return f
		end,
		-- щель-вход в пещеру с отступом CreviceGap (как у декора дна): на полке 2 там дыры, мусор туда не кладём
		crevice = function(x: number, z: number, r: number): boolean
			local g = seafloorCfg.CreviceGap + r
			for _, cr in caveCfg.Crevices do
				if math.abs(x) < cr.half + g and z > cr.z0 - g and z < cr.z1 + g then
					return true
				end
			end
			return false
		end,
	}
end
