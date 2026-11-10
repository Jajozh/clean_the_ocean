-- Рыбы и медузы только у игрока: пул Part-ов, видимые в радиусе 120 от камеры, набор раз в 0.5 с, движение одним Heartbeat.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fauna = require(Shared.Fauna)
local cfg = require(Shared.Config.Island)
local Layout = require(Shared.Layout)
local Seabed = require(Shared.Seabed)

local RADIUS, MAX_FISH, MAX_JELLY, RESCAN = 120, 40, 8, 0.5
local FISH_COLORS = { Color3.fromRGB(255, 160, 90), Color3.fromRGB(90, 170, 255), Color3.fromRGB(150, 110, 255) }

local schools = Fauna.schools(cfg, Seabed.new(cfg, Layout.new(cfg)))
local folder = Instance.new("Folder")
folder.Name = "Fauna"
folder.Parent = workspace

local function part(size: Vector3, color: Color3, name: string)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color = name, size, color
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	return p
end

-- Сущность = несколько Part-ов + их смещения от позы особи.
local function newFish(level: number)
	local c = FISH_COLORS[level]
	return { parts = { part(Vector3.new(1.2, 0.8, 0.5), c, "Fish"), part(Vector3.new(0.4, 0.8, 0.3), c, "Tail") }, offsets = { CFrame.new(), CFrame.new(-0.8, 0, 0) } }
end

local function newJelly()
	local c = Color3.fromRGB(150, 130, 255)
	local dome = part(Vector3.new(1.6, 1.2, 1.6), c, "Jelly")
	dome.Shape, dome.Material, dome.Transparency = Enum.PartType.Ball, Enum.Material.Neon, 0.4
	local parts, offsets = { dome }, { CFrame.new() }
	for _, o in { Vector3.new(-0.4, -1, 0), Vector3.new(0.3, -1, 0.3), Vector3.new(0.3, -1, -0.3) } do
		local t = part(Vector3.new(0.2, 1.4, 0.2), c, "Tentacle")
		t.Material, t.Transparency = Enum.Material.Neon, 0.4
		table.insert(parts, t)
		table.insert(offsets, CFrame.new(o))
	end
	return { parts = parts, offsets = offsets }
end

-- Пул: свободные сущности по ключу вида, активные по ключу "школа_номер".
local free = { fish1 = {}, fish2 = {}, jelly = {} }
local active = {} -- key -> {school, i, ent}
local nFish, nJelly = 0, 0
local moveParts, moveCFrames, moveEnts = {}, {}, {}

local function acquire(school, key: string)
	local pool = free[if school.kind == "jelly" then "jelly" else "fish" .. school.level]
	local ent = table.remove(pool)
	if not ent then
		ent = if school.kind == "jelly" then newJelly() else newFish(school.level)
		ent.pool = pool
	end
	for _, p in ent.parts do
		p.Parent = folder
	end
	return ent
end

local function release(ent)
	for _, p in ent.parts do
		p.Parent = nil
	end
	table.insert(ent.pool, ent)
end

local function rescan()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local cam, now = camera.CFrame.Position, workspace:GetServerTimeNow()
	local wanted, fish, jelly = {}, 0, 0
	for _, s in schools do
		local dx, dz = cam.X - s.cx, cam.Z - s.cz
		if dx * dx + dz * dz <= (RADIUS + s.radius) ^ 2 then
			for i = 1, s.count do
				local p = Fauna.positionAt(s, i, now)
				local d = Vector3.new(p.x, p.y, p.z) - cam
				local isJelly = s.kind == "jelly"
				if d.Magnitude <= RADIUS and (if isJelly then jelly < MAX_JELLY else fish < MAX_FISH) then
					if isJelly then
						jelly += 1
					else
						fish += 1
					end
					wanted[s.id .. "_" .. i] = { school = s, i = i }
				end
			end
		end
	end
	for key, a in active do
		if not wanted[key] then
			release(a.ent)
			active[key] = nil
		end
	end
	for key, w in wanted do
		if not active[key] then
			w.ent = acquire(w.school, key)
			active[key] = w
		else
			wanted[key] = active[key]
		end
	end
	table.clear(moveParts)
	table.clear(moveEnts)
	for _, a in wanted do
		table.insert(moveEnts, a)
		for _, p in a.ent.parts do
			table.insert(moveParts, p)
		end
	end
	table.clear(moveCFrames)
	for k = 1, #moveParts do
		moveCFrames[k] = CFrame.new()
	end
end

local last = -math.huge
RunService.Heartbeat:Connect(function()
	local now = workspace:GetServerTimeNow()
	if now - last >= RESCAN then
		last = now
		rescan()
	end
	local k = 0
	for _, a in moveEnts do
		local p = Fauna.positionAt(a.school, a.i, now)
		local base = CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.yaw, 0)
		for _, off in a.ent.offsets do
			k += 1
			moveCFrames[k] = base * off
		end
	end
	if k > 0 then
		workspace:BulkMoveTo(moveParts, moveCFrames)
	end
end)
