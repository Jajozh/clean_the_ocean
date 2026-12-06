-- Декор дна: заглушки под модели Decor (Config/Decor) на уровнях 1-3. Строит Workspace.Decor заново при каждом запуске сервера
-- (как скалы-шпили ReefBuilder): грунт ищется лучом по террейну, поэтому предметы ложатся на настоящее дно, а в пещере — на её
-- неровный каменный пол и к стенам. Требует Roblox API. Запускать после Seafloor: растения и камни, на месте которых встал
-- крупный предмет, убираются, а россыпь бочек/ящиков их обходит.
local Workspace = game:GetService("Workspace")
local cfg = require("./Config/Decor")
local caveCfg = require("./Config/Cave")
local seafloorCfg = require("./Config/Seafloor")

local M = {}

local rad = math.rad

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { Workspace.Terrain }
params.IgnoreWater = true

-- Верх грунта под (x, z). cave: луч из нижней части пещеры (дно ≈ -350..-320; выше на стенах бывают навесы-уступы), иначе сверху.
local function groundY(x: number, z: number, cave: boolean?): number?
	local from = if cave then -295 else 20
	local hit = Workspace:Raycast(Vector3.new(x, from, z), Vector3.new(0, -300, 0), params)
	return hit and hit.Position.Y
end

local function sizeOf(t): Vector3
	local s = cfg.Types[t].Size
	local k = cfg.Types[t].Scale
	return Vector3.new(s[1], s[3], s[2]) * k
end

local function poseCF(pose: string, rng: Random): CFrame
	if pose == "side" or pose == "flat" then
		return CFrame.Angles(math.pi / 2, 0, 0)
	elseif pose == "lie" then
		return CFrame.Angles(0, 0, math.pi / 2)
	elseif pose == "down" then
		return CFrame.Angles(math.pi, 0, 0)
	elseif pose == "nose" then
		return CFrame.Angles(0, 0, rad(-rng:NextNumber(30, 50)))
	elseif pose == "half" then
		local a = rad(rng:NextNumber(30, 55)) * (if rng:NextNumber() < 0.5 then -1 else 1)
		return if rng:NextNumber() < 0.5 then CFrame.Angles(a, 0, 0) else CFrame.Angles(0, 0, a)
	end
	return CFrame.identity
end

-- Полуразмеры коробки по осям мира при повороте R.
local function extents(R: CFrame, s: Vector3): Vector3
	local h = s / 2
	local function along(axis: Vector3): number
		return math.abs(R.XVector:Dot(axis)) * h.X + math.abs(R.YVector:Dot(axis)) * h.Y + math.abs(R.ZVector:Dot(axis)) * h.Z
	end
	return Vector3.new(along(Vector3.xAxis), along(Vector3.yAxis), along(Vector3.zAxis))
end

-- Дно под следом коробки (центр, 4 точки по краям и 4 угла): на песке — среднее, в пещере — самый высокий камень,
-- чтобы бугры каменного пола не протыкали предмет.
local function footGround(x: number, z: number, e: Vector3, cave: boolean?): number?
	local sum, n, top = 0, 0, -math.huge
	for _, d in { { 0, 0 }, { 0.8, 0 }, { -0.8, 0 }, { 0, 0.8 }, { 0, -0.8 }, { 0.7, 0.7 }, { -0.7, 0.7 }, { 0.7, -0.7 }, { -0.7, -0.7 } } do
		local g = groundY(x + d[1] * e.X, z + d[2] * e.Z, cave)
		if g then
			sum += g
			n += 1
			top = math.max(top, g)
		end
	end
	if n == 0 then
		return nil
	end
	return if cave then top else sum / n
end

local function pickSink(s, rng: Random): number
	if type(s) == "table" then
		return rng:NextNumber(s[1], s[2])
	end
	return s or 0.05
end

local function rotation(it, rng: Random): CFrame
	return CFrame.Angles(0, rad(it.yaw or rng:NextNumber(0, 360)), 0)
		* poseCF(it.pose or "up", rng)
		* CFrame.Angles(rad(it.roll or rng:NextNumber(-6, 6)), 0, rad(it.pitch or rng:NextNumber(-6, 6)))
end

-- Горизонтальные коробки занятых мест: { x0, x1, z0, z1, inst }.
local function boxOf(inst: Instance)
	local cf, size
	if inst:IsA("Model") then
		cf, size = inst:GetBoundingBox()
	elseif inst:IsA("BasePart") then
		cf, size = inst.CFrame, inst.Size
	else
		return nil
	end
	local e = extents(cf - cf.Position, size)
	return { cf.X - e.X, cf.X + e.X, cf.Z - e.Z, cf.Z + e.Z, inst, cf.Y - e.Y, cf.Y + e.Y }
end

local function overlaps(b, x: number, z: number, e: Vector3, gap: number): boolean
	return x + e.X + gap > b[1] and x - e.X - gap < b[2] and z + e.Z + gap > b[3] and z - e.Z - gap < b[4]
end

local function nearCrevice(x: number, z: number, e: Vector3): boolean
	local g = seafloorCfg.CreviceGap
	for _, cr in caveCfg.Crevices do
		if math.abs(x) - e.X < cr.half + g and z + e.Z > cr.z0 - g and z - e.Z < cr.z1 + g then
			return true
		end
	end
	return false
end

local function place(folder: Folder, t: string, cf: CFrame, size: Vector3, sink: number, pose: string)
	local c = cfg.Types[t].Color
	local p = Instance.new("Part")
	p.Name = t
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = Color3.fromRGB(c[1], c[2], c[3])
	p.Transparency = 0.3
	p.Size, p.CFrame = size, cf
	p:SetAttribute("Decor", t)
	p:SetAttribute("Pose", pose)
	p:SetAttribute("Sink", math.floor(sink * 100 + 0.5) / 100)
	p.Parent = folder
	return p
end

-- Центр коробки: низ (по оси мира) утоплен на sink её высоты ниже уровня ground.
local function centerY(ground: number, e: Vector3, sink: number): number
	return ground + e.Y - sink * 2 * e.Y
end

function M.build(): Folder
	local old = Workspace:FindFirstChild("Decor")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Decor"
	local rng = Random.new(cfg.Seed)
	local seafloor = Workspace:FindFirstChild("Seafloor")
	local taken = {}
	if seafloor then
		for _, c in seafloor:GetChildren() do
			local b = boxOf(c)
			if b then
				table.insert(taken, b)
			end
		end
	end
	local own = {} -- коробки уже поставленного декора
	local removed = 0
	local function clearUnder(x: number, z: number, e: Vector3, yTop: number)
		for i = #taken, 1, -1 do
			local b = taken[i]
			if b[5].Parent and overlaps(b, x, z, e, 0.5) and b[6] < yTop then
				b[5]:Destroy()
				removed += 1
				table.remove(taken, i)
			end
		end
	end
	local function add(t: string, cf: CFrame, size: Vector3, sink: number, pose: string)
		local p = place(folder, t, cf, size, sink, pose)
		table.insert(own, boxOf(p))
		return p
	end

	-- Отдельные предметы
	local last: Vector3? = nil
	for _, it in cfg.Items do
		local size = sizeOf(it.type)
		local R = rotation(it, rng)
		local e = extents(R, size)
		local sink = pickSink(it.sink, rng)
		local x, z = it.x or 0, it.z
		local ground
		if it.at == "wall" then
			-- стена: сначала грубо (луч от середины пещеры на высоте над дном), потом точно на высоте предмета у стены
			local side = it.side
			local g0 = groundY(side * 60, z, true) or caveCfg.Top[4]
			local w0 = Workspace:Raycast(Vector3.new(side * 40, g0 + 20, z), Vector3.new(side * 300, 0, 0), params)
			local wallX = if w0 then w0.Position.X else side * 170
			local function centerX(wx: number): number
				if it.gap then
					return wx - side * (it.gap + e.X)
				end
				return wx - side * e.X * (1 - 2 * (it.into or 0.4))
			end
			-- дно — только под передней частью предмета (до стены), самый высокий камень там; внутри стены луч дна не ищем
			local function frontGround(cx: number): number?
				local top
				local front = cx - side * e.X -- передняя грань (к середине пещеры)
				local depth = if it.into then 2 * e.X * (1 - it.into) else 2 * e.X
				for _, k in { 0.15, 0.5, 0.85 } do
					for _, dz in { -0.7, 0, 0.7 } do
						local g = groundY(front + side * depth * k, z + dz * e.Z, true)
						if g then
							top = math.max(top or g, g)
						end
					end
				end
				return top
			end
			x = centerX(wallX)
			ground = frontGround(x) or g0
			for _ = 1, 2 do
				-- стену меряем на уровне верхней части предмета: у пола перед стеной осыпь, она не стена
				local y = centerY(ground, e, sink) + (it.height or 0) + e.Y * 0.6
				local w1 = Workspace:Raycast(Vector3.new(x - side * (e.X + 20), y, z), Vector3.new(side * 300, 0, 0), params)
				if w1 then
					x = centerX(w1.Position.X)
				end
				ground = frontGround(x) or ground
			end
		elseif it.at == "under" and last then
			-- на полу под предыдущим предметом (шлем под баллонами), отступ out от стены к середине пещеры
			x, z = last.X - (it.side or 1) * (it.out or 2), last.Z + (it.dz or 0)
			ground = footGround(x, z, e, true)
		else
			ground = footGround(x, z, e, it.cave)
		end
		if ground then
			local y = centerY(ground, e, sink) + (it.height or 0)
			clearUnder(x, z, e, y + e.Y)
			last = add(it.type, CFrame.new(x, y, z) * R, size, sink, it.pose or "up").Position
		end
	end

	-- Россыпь бочек и ящиков
	local half = caveCfg.X - seafloorCfg.Margin
	for _, sc in cfg.Scatter do
		local size = sizeOf(sc.type)
		local placed, groupsLeft = 0, sc.groups or 0
		local tries = 0
		while placed < sc.count and tries < sc.count * 60 do
			tries += 1
			local n = 1
			if groupsLeft > 0 and sc.count - placed >= 2 then
				n = math.min(rng:NextInteger(2, 3), sc.count - placed)
			end
			local cx, cz = rng:NextNumber(-half, half), rng:NextNumber(sc.z0, sc.z1)
			local members = {}
			local ok = true
			for k = 1, n do
				local a, d = rng:NextNumber(0, math.pi * 2), if k == 1 then 0 else rng:NextNumber(3.5, 7)
				local x, z = cx + math.cos(a) * d, cz + math.sin(a) * d
				local pose = sc.poses[rng:NextInteger(1, #sc.poses)]
				local R = rotation({ pose = pose }, rng)
				local e = extents(R, size)
				if math.abs(x) + e.X > half or nearCrevice(x, z, e) then
					ok = false
					break
				end
				for _, b in taken do
					if overlaps(b, x, z, e, cfg.Gap) then
						ok = false
						break
					end
				end
				for _, b in own do
					if overlaps(b, x, z, e, 0.3) then
						ok = false
						break
					end
				end
				for _, m in members do
					if math.abs(m.x - x) < m.e.X + e.X + 0.3 and math.abs(m.z - z) < m.e.Z + e.Z + 0.3 then
						ok = false
						break
					end
				end
				if not ok then
					break
				end
				table.insert(members, { x = x, z = z, R = R, e = e, pose = pose })
			end
			if ok then
				for _, m in members do
					local ground = footGround(m.x, m.z, m.e)
					if ground then
						local sink = pickSink(sc.sink, rng)
						add(sc.type, CFrame.new(m.x, centerY(ground, m.e, sink), m.z) * m.R, size, sink, m.pose)
						placed += 1
					end
				end
				if n > 1 then
					groupsLeft -= 1
				end
			end
		end
	end

	folder:SetAttribute("RemovedSeafloor", removed)
	folder.Parent = Workspace
	return folder
end

return M
