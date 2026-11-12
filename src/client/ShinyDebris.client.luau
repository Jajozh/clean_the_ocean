-- Блестящее «разное» в воде: ловит свет фонаря, не собирается. Локальные детали рядом с камерой, только под водой.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Debris = require(Shared.Debris)
local cfg = require(Shared.Config.Debris)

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

-- Все блестяшки создаются сразу: радиуса прорисовки нет, темноту даёт освещение.
for _, d in list do
	local k = kinds[d.kind]
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Shape = k.shape
	part.Material = k.material
	part.Color = k.color
	part.Size = if k.thin then Vector3.new(d.size, 0.1, d.size) else Vector3.one * d.size
	part.CFrame = CFrame.new(d.x, d.y, d.z) * CFrame.Angles(math.rad(d.rx), math.rad(d.ry), math.rad(d.rz))
	part.Parent = folder
end
