-- Океан вокруг острова: дно, пляж и вода в Terrain по прямоугольнику Config/Ocean.Near (кроме южной зоны сбора мусора) и плоская «дальняя вода» плитками до горизонта.
-- Запускать в Edit (требует Roblox API): terrain() пишет кусками по z, far() ставит плитки. Остров и южную зону не трогает.
local cfg = require("./Config/Ocean")
local islandCfg = require("./Config/Island")
local IslandShape = require("./IslandShape")
local Layout = require("./Layout")
local OceanFloor = require("./OceanFloor")
local Cave = require("./Cave")
local caveCfg = require("./Config/Cave")

local CELL, CHUNK = 4, 8
local RENDER_SHIFT = CELL / 2 -- Terrain рисует поверхность на полвокселя выше записанной (как в CaveBuilder)
local SAND_COLOR = Color3.fromRGB(226, 190, 120)
local DEEP_FROM = 140 -- дальше от берега дно из камня, ближе песок

local M = {}

local function smooth(t: number)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Записывает один кусок: столбцы xa..xb-1 (индексы от 1 в Near) на строках zc+1..zc+n (индексы от 0).
local function writeBlock(terrain: Terrain, shape_dist: { number }, nx: number, xa: number, xb: number, zc: number, n: number, flank: boolean): number
	local N, S = cfg.Near, cfg.Skip
	local bottom = if flank then cfg.Flank.Bottom else cfg.Bottom
	local ny = (cfg.Top - bottom) // CELL
	local w = cfg.Wobble
	local cols = xb - xa
	local materials, occupancy = {}, {}
	for xi = 1, cols do
		materials[xi], occupancy[xi] = {}, {}
		for yi = 1, ny do
			materials[xi][yi], occupancy[xi][yi] = table.create(n, Enum.Material.Air), table.create(n, 0)
		end
	end
	local columns = 0
	for zi = 1, n do
		local z = N.z0 + (zc + zi - 0.5) * CELL
		for xi = 1, cols do
			local x = N.x0 + (xa + xi - 0.5) * CELL
			local d = shape_dist[(zc + zi - 1) * nx + xa + xi]
			if d > 0 and not OceanFloor.inRect(S, x, z) then -- суша (плиты острова) и южная зона не пишутся
				local h = OceanFloor.floorY(cfg, d) + math.noise(x / w.Scale, z / w.Scale, 7) * 2 * w.Amp * smooth((d - w.From) / 60)
				if flank then -- у зоны сбора дно продолжает дно зоны и плавно поднимается к дну океана
					local edge = Cave.floorY(caveCfg, math.sign(x) * caveCfg.X, z)
					h = OceanFloor.flankFloor(edge, h, math.abs(x) - S.x1, cfg.Flank.Width)
				end
				-- Склоны по бокам ямы полки 2 песчаные, как сама полка; граница песка по z неровная (шум), без прямой линии.
				local pitSand = flank and z > caveCfg.Level1.Plateau1End + math.noise(x / 45, z / 45, 5) * 2 * 50
				local mat = if pitSand or (d < DEEP_FROM and h > -60) then Enum.Material.Sand else Enum.Material.Slate
				for yi = 1, ny do
					local cellY = bottom + (yi - 1) * CELL
					local solid = math.clamp((h - (cellY + RENDER_SHIFT)) / CELL, 0, 1)
					if solid > 0 then
						materials[xi][yi][zi], occupancy[xi][yi][zi] = mat, solid
					elseif cellY < cfg.WaterTop then
						materials[xi][yi][zi], occupancy[xi][yi][zi] = Enum.Material.Water, math.clamp((cfg.WaterTop - cellY) / CELL, 0, 1)
					end
				end
				columns += 1
			end
		end
	end
	local x0, zMin = N.x0 + xa * CELL, N.z0 + zc * CELL
	local region = Region3.new(Vector3.new(x0, bottom, zMin), Vector3.new(x0 + cols * CELL, cfg.Top, zMin + n * CELL))
	-- Сначала очистить: запись воды в клетку не стирает грунт, что там был, и при пересборке над дном висели куски старой корки.
	terrain:FillRegion(region, CELL, Enum.Material.Air)
	terrain:WriteVoxels(region, CELL, materials, occupancy)
	return columns
end

local BEACH_BOTTOM = -16 -- низ песчаной подушки под ровной сушей: ниже дна у берега
-- Верх записи: Terrain рисует поверхность на RENDER_SHIFT выше записанной, поэтому пишем до 0, а видно и ходят по y = 2.
local BEACH_WRITE_TOP = 0

-- Ровная суша (под базами и хабом): песок террейна вместо деталей. Вызывать после CaveBuilder: он пишет воздух над своим песком. Возвращает число полос.
function M.beach(terrain: Terrain): number
	terrain:SetMaterialColor(Enum.Material.Sand, SAND_COLOR)
	local C = islandCfg.Cell
	local runs = IslandShape.new(islandCfg, Layout.new(islandCfg)):flatRuns()
	for _, r in runs do
		local size = Vector3.new((r.cx1 - r.cx0 + 1) * C, BEACH_WRITE_TOP - BEACH_BOTTOM, C)
		local center = Vector3.new((r.cx0 + r.cx1 + 1) / 2 * C, (BEACH_WRITE_TOP + BEACH_BOTTOM) / 2, (r.cz + 0.5) * C)
		terrain:FillBlock(CFrame.new(center), size, Enum.Material.Sand)
	end
	return #runs
end

-- Пишет террейн. Саму зону сбора (Config/Ocean.Skip) не трогает; по бокам неё (Flank) террейн идёт до основания зоны и сшивается с ней по дну.
-- Порядок: сначала CaveBuilder, потом этот, потом снова CaveBuilder с fromZ у пещеры (камера 3 заходит под склоны Flank, а этот пишет
-- склоны сплошными до Flank.Bottom). Возвращает число записанных столбцов.
-- fromZ (необязательно): переписать только строки с z >= fromZ (без пляжа), например чтобы вернуть склоны у ямы полки 2.
function M.terrain(terrain: Terrain, fromZ: number?): number
	terrain:SetMaterialColor(Enum.Material.Sand, SAND_COLOR) -- тёплый песок, как у плит острова (и у южной зоны)
	local shape = IslandShape.new(islandCfg, Layout.new(islandCfg))
	local N, S = cfg.Near, cfg.Skip
	local nx, nz = (N.x1 - N.x0) // CELL, (N.z1 - N.z0) // CELL
	local dist = OceanFloor.distance(function(cx, cz)
		return shape:isLand(cx, cz)
	end, N.x0 // CELL, N.z0 // CELL, nx, nz, CELL)
	local fw = cfg.Flank.Width // CELL
	local sx0, sx1 = (S.x0 - N.x0) // CELL, (S.x1 - N.x0) // CELL -- столбцы зоны: [sx0, sx1)
	local function inSkipRow(row: number) -- row: строка с нуля
		local z = N.z0 + (row + 0.5) * CELL
		return z >= S.z0 and z <= S.z1
	end
	local columns = 0
	local function block(xa: number, xb: number, zc: number, n: number, flank: boolean)
		if xb > xa then
			columns += writeBlock(terrain, dist, nx, xa, xb, zc, n, flank)
		end
	end
	local function rows(zc: number, n: number, inZone: boolean)
		if inZone then
			block(0, sx0 - fw, zc, n, false)
			block(sx0 - fw, sx0, zc, n, true)
			block(sx1, sx1 + fw, zc, n, true)
			block(sx1 + fw, nx, zc, n, false)
		else
			block(0, nx, zc, n, false)
		end
	end
	local zFirst = if fromZ then math.clamp((fromZ - N.z0) // CELL, 0, nz) else 0
	for zc = zFirst, nz - 1, CHUNK do
		local n = math.min(CHUNK, nz - zc)
		local first, mixed = inSkipRow(zc), false
		for r = zc + 1, zc + n - 1 do
			mixed = mixed or inSkipRow(r) ~= first
		end
		if mixed then -- кусок на границе зоны: строки по одной
			for r = zc, zc + n - 1 do
				rows(r, 1, inSkipRow(r))
			end
		else
			rows(zc, n, first)
		end
		task.wait()
	end
	if not fromZ then
		M.beach(terrain)
	end
	return columns
end

-- Плоская вода за пределами террейна: плитки в Workspace.OceanFar (Anchored, без коллизий). Старые плитки заменяет.
function M.far(): number
	local old = workspace:FindFirstChild("OceanFar")
	if old then
		old:Destroy()
	end
	local f = cfg.Far
	local folder = Instance.new("Folder")
	folder.Name = "OceanFar"
	local tiles = OceanFloor.frame({ x0 = -f.Half, x1 = f.Half, z0 = -f.Half, z1 = f.Half }, cfg.Near, 2000)
	for _, t in tiles do
		local p = Instance.new("Part")
		p.Name = "Water"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(f.Color[1], f.Color[2], f.Color[3])
		p.Size = Vector3.new(t.x1 - t.x0, f.Thickness, t.z1 - t.z0)
		p.Position = Vector3.new((t.x0 + t.x1) / 2, f.Y - f.Thickness / 2, (t.z0 + t.z1) / 2)
		p.Parent = folder
	end
	folder.Parent = workspace
	return #tiles
end

return M
