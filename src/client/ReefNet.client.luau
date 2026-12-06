-- Линия буйков с сетью до дна на южной границе плавания (Config/Reef.Line): только картинка, стену ставит сервер (ReefBuilder).
-- Буйки стоят по всей линии; сеть строится кусками по Net.Chunk студов только рядом с камерой и колышется: узлы сдвигаются поперёк линии
-- волной вдоль неё, сильнее у поверхности, у дна почти неподвижно. Буйки покачиваются вверх-вниз вместе с верхом сети.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local cfg = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Reef"))
local L, N = cfg.Line, cfg.Net

local TAU = math.pi * 2
local UPDATE_EVERY = 1 / 24 -- секунд между шагами анимации

local function rgb(c): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local folder = Instance.new("Folder")
folder.Name = "ReefNet"
folder.Parent = workspace

-- Сдвиг точки (x, y) сети в момент t: dz поперёк линии, dy (только у поверхности) — покачивание. bottom — дно под этой точкой.
local function offset(x: number, y: number, t: number, bottom: number?): (number, number)
	local b = bottom or L.Bottom
	local k = math.clamp((y - b) / (L.WaterY - b), 0, 1)
	local phase = TAU * (t / N.Period + x / N.Wave)
	local dz = N.Amp * k * k * (math.sin(phase) + 0.35 * math.sin(phase * 2.3 + 1.1))
	local dy = N.Bob * k * k * math.sin(phase * 0.8 + 0.6)
	return dz, dy
end

local function anchorPart(name: string, pos: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(pos)
	return p
end

local function beam(a0: Attachment, a1: Attachment, width: number, color: Color3, parent: Instance)
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.Width0, b.Width1 = width, width
	b.Color = ColorSequence.new(color)
	b.Transparency = NumberSequence.new(0)
	b.FaceCamera = true
	b.Segments = 1
	b.LightInfluence = 1
	b.Parent = parent
end

-- Буйки: шар цвета BuoyColors[1] с белым пояском, между соседними — верёвка у поверхности.
local buoys = {}
do
	local red, white = rgb(N.BuoyColors[1]), rgb(N.BuoyColors[2])
	local topColor = rgb(N.TopColor)
	local prev: Attachment? = nil
	local x = L.X0
	while x <= L.X1 + 0.01 do
		local ball = Instance.new("Part")
		ball.Name = "Buoy"
		ball.Shape = Enum.PartType.Ball
		ball.Anchored = true
		ball.CanCollide, ball.CanQuery, ball.CanTouch = false, false, false
		ball.Size = Vector3.one * N.BuoySize
		ball.Color = red
		ball.Material = Enum.Material.SmoothPlastic
		local band = Instance.new("Part")
		band.Name = "Band"
		band.Shape = Enum.PartType.Cylinder
		band.Anchored = true
		band.CanCollide, band.CanQuery, band.CanTouch = false, false, false
		band.Size = Vector3.new(N.BuoySize * 0.3, N.BuoySize * 1.04, N.BuoySize * 1.04)
		band.Color = white
		band.Material = Enum.Material.SmoothPlastic
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(0, -N.BuoySize * 0.25, 0)
		att.Parent = ball
		if prev then
			beam(prev, att, N.TopRopeWidth, topColor, ball)
		end
		prev = att
		ball.Parent, band.Parent = folder, folder
		table.insert(buoys, { x = x, ball = ball, band = band })
		x += N.BuoyStep
	end
end

local function placeBuoy(b, t: number)
	local dz, dy = offset(b.x, L.WaterY, t)
	local cf = CFrame.new(b.x, L.WaterY + dy, L.Z + dz) * CFrame.Angles(0, 0, math.rad(8 * dz / math.max(N.Amp, 0.01)))
	return cf, cf * CFrame.Angles(0, 0, math.pi / 2)
end

-- Сеть кусками: узлы сетки — Attachment в невидимой опоре куска, рёбра — Beam. Ряды сверху вниз с шагом Cell; в каждой колонке
-- сеть идёт до дна под ней (луч по террейну; кусок строится рядом с камерой, террейн там уже подгружен) и на ряд уходит в грунт.
local rows = {}
do
	local y = L.WaterY - N.BuoySize * 0.35
	while y > L.Bottom do
		table.insert(rows, y)
		y -= N.Cell
	end
	table.insert(rows, L.Bottom)
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { workspace.Terrain }
rayParams.IgnoreWater = true

local function bottomAt(x: number): number
	local hit = workspace:Raycast(Vector3.new(x, L.WaterY, L.Z), Vector3.new(0, L.Bottom - L.WaterY - 10, 0), rayParams)
	return if hit then math.max(hit.Position.Y, L.Bottom) else L.Bottom
end

local chunks: { [number]: { anchor: Part, x0: number, nodes: { { att: Attachment, x: number, y: number, b: number } } } } = {}
local chunkCount = math.ceil((L.X1 - L.X0) / N.Chunk)

local function buildChunk(k: number)
	local x0 = L.X0 + k * N.Chunk
	local anchor = anchorPart("NetChunk", Vector3.new(x0, 0, L.Z))
	local color = rgb(N.Color)
	local grid, nodes = {}, {}
	local cols = math.floor(N.Chunk / N.Cell)
	for i = 0, cols do
		local x = x0 + i * N.Cell
		if x > L.X1 + 0.01 then
			break
		end
		local b = bottomAt(x)
		grid[i] = {}
		for j, y in rows do
			if j > 1 and rows[j - 1] < b then
				break -- предыдущий ряд уже в грунте
			end
			local a = Instance.new("Attachment")
			a.Position = Vector3.new(x - x0, y, 0)
			a.Parent = anchor
			grid[i][j] = a
			table.insert(nodes, { att = a, x = x, y = y, b = b })
			if j > 1 then
				beam(grid[i][j - 1], a, N.RopeWidth, color, anchor)
			end
			if i > 0 and grid[i - 1] and grid[i - 1][j] then
				beam(grid[i - 1][j], a, N.RopeWidth, color, anchor)
			end
		end
	end
	anchor.Parent = folder
	chunks[k] = { anchor = anchor, x0 = x0, nodes = nodes }
end

local acc, t0 = 0, os.clock()
RunService.RenderStepped:Connect(function(dt)
	acc += dt
	if acc < UPDATE_EVERY then
		return
	end
	acc = 0
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local p = cam.CFrame.Position
	local dzLine = math.abs(p.Z - L.Z)
	local t = os.clock() - t0
	-- куски сети: строим рядом с камерой, убираем вдали
	for k = 0, chunkCount - 1 do
		local x0 = L.X0 + k * N.Chunk
		local dx = math.max(x0 - p.X, 0, p.X - (x0 + N.Chunk))
		local dist = math.sqrt(dx * dx + dzLine * dzLine)
		local c = chunks[k]
		if not c and dist < N.ShowRadius then
			buildChunk(k)
		elseif c and dist > N.HideRadius then
			c.anchor:Destroy()
			chunks[k] = nil
		end
	end
	-- анимация узлов
	for _, c in chunks do
		for _, n in c.nodes do
			local dz, dy = offset(n.x, n.y, t, n.b)
			n.att.Position = Vector3.new(n.x - c.x0, n.y + dy, dz)
		end
	end
	-- буйки рядом с камерой
	if dzLine < N.HideRadius then
		local parts, cfs = {}, {}
		for _, b in buoys do
			if math.abs(b.x - p.X) < N.HideRadius then
				local ballCf, bandCf = placeBuoy(b, t)
				table.insert(parts, b.ball)
				table.insert(cfs, ballCf)
				table.insert(parts, b.band)
				table.insert(cfs, bandCf)
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end)

-- начальная расстановка буйков (до первого кадра анимации и вдали от камеры)
do
	local parts, cfs = {}, {}
	for _, b in buoys do
		local ballCf, bandCf = placeBuoy(b, 0)
		table.insert(parts, b.ball)
		table.insert(cfs, ballCf)
		table.insert(parts, b.band)
		table.insert(cfs, bandCf)
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end
