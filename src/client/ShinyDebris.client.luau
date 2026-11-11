-- Блестящее «разное» в воде: ловит свет фонаря, не собирается. Локальные детали рядом с камерой, только под водой.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Debris = require(Shared.Debris)
local cfg = require(Shared.Config.Debris)

local REFRESH = 0.3
local list = Debris.generate(cfg, cfg.Seed)
local kinds = {}
for _, k in cfg.Kinds do
	kinds[k.id] = {
		shape = Enum.PartType[k.shape],
		material = Enum.Material[k.material],
		color = Color3.fromRGB(k.color[1], k.color[2], k.color[3]),
		thin = k.thin,
	}
end

local folder = Instance.new("Folder")
folder.Name = "ShinyDebris"
folder.Parent = workspace

local pool, active = {}, {} -- active[id] = Part
local function acquire(): Part
	local part = table.remove(pool)
	if not part then
		part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
	end
	part.Parent = folder
	return part
end
local function release(id: number)
	local part = active[id]
	active[id] = nil
	part.Parent = nil
	table.insert(pool, part)
end

local function refresh()
	local cam = workspace.CurrentCamera
	local pos = cam and cam.CFrame.Position
	local want = {}
	if pos and cfg.SurfaceY - pos.Y > 0 then
		for _, id in Debris.visible(list, { x = pos.X, y = pos.Y, z = pos.Z }, cfg.ViewRadius, cfg.MaxActive) do
			want[id] = list[id]
		end
	end
	for id in active do
		if not want[id] then
			release(id)
		end
	end
	for id, d in want do
		if not active[id] then
			local k = kinds[d.kind]
			local part = acquire()
			part.Shape = k.shape
			part.Material = k.material
			part.Color = k.color
			part.Size = if k.thin then Vector3.new(d.size, 0.1, d.size) else Vector3.one * d.size
			part.CFrame = CFrame.new(d.x, d.y, d.z) * CFrame.Angles(math.rad(d.rx), math.rad(d.ry), math.rad(d.rz))
			active[id] = part
		end
	end
end

while true do
	task.wait(REFRESH)
	refresh()
end
