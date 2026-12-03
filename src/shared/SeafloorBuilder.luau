-- Подводный мир на дне: валуны, галька, морская трава, келп, кораллы (расклад Seafloor.luau). Статичные детали без коллизий, требует Roblox API.
-- Лежит в плейсе (строится в Edit, как остров); если папки Workspace.Seafloor нет, её строит сервер при запуске.
local Seafloor = require("./Seafloor")
local caveCfg = require("./Config/Cave")
local cfg = require("./Config/Seafloor")

local folder: Folder

local function part(shape: Enum.PartType, material: Enum.Material, color: Color3, size: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Shape, p.Material, p.Color, p.Size, p.CFrame = shape, material, color, size, cf
	p.Parent = folder
	return p
end

local GREYS = { Color3.fromRGB(110, 112, 118), Color3.fromRGB(88, 92, 100), Color3.fromRGB(130, 125, 115), Color3.fromRGB(70, 74, 82) }
local GRASS = { Color3.fromRGB(70, 150, 70), Color3.fromRGB(95, 170, 80), Color3.fromRGB(50, 125, 85) }
local KELP = { Color3.fromRGB(120, 105, 45), Color3.fromRGB(95, 110, 40), Color3.fromRGB(140, 115, 50) }
local CORAL = { Color3.fromRGB(255, 120, 110), Color3.fromRGB(235, 150, 60), Color3.fromRGB(190, 90, 220), Color3.fromRGB(255, 200, 90) }

local function pick(list, r: number): Color3
	return list[math.floor(r * #list) % #list + 1]
end

local build = {}

function build.rock(it, material)
	local s = it.size
	local cf = CFrame.new(it.x, it.y + s * 0.3, it.z) * CFrame.Angles(it.tilt, it.rot, it.tilt * 0.7)
	-- Половина валунов круглые (шар сплющен), половина угловатые: так силуэты разные.
	part(if it.tilt > 0 then Enum.PartType.Ball else Enum.PartType.Block, material, pick(GREYS, it.rot / 6.3), Vector3.new(s, s * 0.7, s * 0.9), cf)
end

function build.seagrass(it)
	for i = 1, cfg.Kinds.seagrass.blades do
		local a = it.rot + i * 1.7
		local h = it.size * (0.7 + 0.15 * i)
		local off = Vector3.new(math.cos(a), 0, math.sin(a)) * 0.5
		local tilt = CFrame.Angles(math.cos(a) * 0.25, 0, math.sin(a) * 0.25)
		part(Enum.PartType.Block, Enum.Material.Grass, pick(GRASS, (it.rot + i) / 7), Vector3.new(0.35, h, 0.15), CFrame.new(it.x + off.X, it.y + h / 2, it.z + off.Z) * tilt)
	end
end

function build.kelp(it)
	local h = it.size
	part(Enum.PartType.Block, Enum.Material.Grass, pick(KELP, it.rot / 6.3), Vector3.new(0.8, h, 0.2), CFrame.new(it.x, it.y + h / 2, it.z) * CFrame.Angles(it.tilt * 0.4, it.rot, it.tilt * 0.4))
end

function build.coral(it)
	for i = 1, 3 do
		local a = it.rot + i * 2.1
		local s = it.size * (1.1 - 0.25 * i)
		part(Enum.PartType.Ball, Enum.Material.SmoothPlastic, pick(CORAL, it.rot / 6.3 + i), Vector3.one * s, CFrame.new(it.x + math.cos(a) * it.size * 0.5, it.y + s * 0.4, it.z + math.sin(a) * it.size * 0.5))
	end
end

function build.pebble(it)
	part(Enum.PartType.Ball, Enum.Material.Slate, pick(GREYS, it.rot / 6.3), Vector3.new(it.size, it.size * 0.6, it.size * 0.8), CFrame.new(it.x, it.y, it.z) * CFrame.Angles(0, it.rot, 0))
end

local M = {}

-- Строит Workspace.Seafloor заново (старое заменяет). Возвращает число деталей.
function M.build(): number
	local old = workspace:FindFirstChild("Seafloor")
	if old then
		old:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "Seafloor"
	for _, it in Seafloor.generate(caveCfg, cfg) do
		if it.kind == "rock" then
			build.rock(it, Enum.Material.Slate)
		elseif it.kind == "deepRock" then
			build.rock(it, Enum.Material.Basalt)
		else
			build[it.kind](it)
		end
	end
	folder.Parent = workspace
	return #folder:GetChildren()
end

return M
