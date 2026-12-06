-- Подводный мир на дне: валуны, галька и заглушки растений (расклад Seafloor.luau). Статичные детали без коллизий, требует Roblox API.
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

local function pick(list, r: number): Color3
	return list[math.floor(r * #list) % #list + 1]
end

-- Камни и галька из моделей-образцов: ServerStorage.SeafloorRocks (лежат в плейсе, не в git). Pivot образца — центр низа.
-- Образец масштабируется так, что его ширина (больший из X/Z) = it.size * Width. Если образцов нет — старые простые детали.
local function fromTemplate(kind: string, it): boolean
	local ok, store = pcall(function()
		return game:GetService("ServerStorage"):FindFirstChild("SeafloorRocks")
	end)
	local r = cfg.Rocks and cfg.Rocks[kind]
	if not ok or not store or not r then
		return false
	end
	local name = r.Models[math.floor(it.rot / (2 * math.pi) * #r.Models) % #r.Models + 1]
	local t = store:FindFirstChild(name)
	if not t then
		return false
	end
	local m = t:Clone()
	local _, size = m:GetBoundingBox()
	m:ScaleTo(m:GetScale() * it.size * r.Width / math.max(size.X, size.Z))
	local cf = CFrame.new(it.x, it.y, it.z) * CFrame.Angles(0, it.rot, 0) * CFrame.Angles(it.tilt * r.Tilt, 0, it.tilt * r.Tilt * 0.7)
	-- Переворот (r.Flip — доля камней): вверх ногами или на бок, чтобы одинаковые модели рядом не выглядели копиями.
	-- Своё случайное число из позиции (раскладка дна не сдвигается). Перевёрнутый камень ставится низом своей коробки на дно и чуть вкапывается.
	local f = math.sin(it.x * 12.9898 + it.z * 78.233) * 43758.5453
	f -= math.floor(f)
	if r.Flip and f < r.Flip then
		local flip = if f < r.Flip / 2 then CFrame.Angles(math.pi, 0, 0) else CFrame.Angles(0, 0, math.pi / 2)
		m:PivotTo(cf * flip)
		m:PivotTo(m:GetPivot() + (cf.Position - m:GetBoundingBox().Position) * Vector3.new(1, 0, 1)) -- центр обратно над точкой
		local low, high = math.huge, -math.huge
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				local R, h = p.CFrame, p.Size / 2
				local ext = math.abs(R.XVector.Y) * h.X + math.abs(R.YVector.Y) * h.Y + math.abs(R.ZVector.Y) * h.Z
				low, high = math.min(low, p.Position.Y - ext), math.max(high, p.Position.Y + ext)
			end
		end
		m:PivotTo(m:GetPivot() + Vector3.new(0, it.y - low - (high - low) * 0.15, 0))
	else
		m:PivotTo(cf)
	end
	m.Parent = folder
	return true
end

local build = {}

function build.rock(it, material)
	if fromTemplate(if material == Enum.Material.Basalt then "deepRock" else "rock", it) then
		return
	end
	local s = it.size
	local cf = CFrame.new(it.x, it.y + s * 0.3, it.z) * CFrame.Angles(it.tilt, it.rot, it.tilt * 0.7)
	-- Половина валунов круглые (шар сплющен), половина угловатые: так силуэты разные.
	part(if it.tilt > 0 then Enum.PartType.Ball else Enum.PartType.Block, material, pick(GREYS, it.rot / 6.3), Vector3.new(s, s * 0.7, s * 0.9), cf)
end

-- Заглушка растения: полупрозрачный блок w × h × w, низом на дне. Имя = вид (папка моделей в Plants), атрибуты Species, Variant
-- (расцветка = файл <Species>_<Variant>.fbx), Level (уровень 1..3), Shape ("tall"/"box"). Модель потом ставится по Pivot и размеру заглушки.
function build.plant(it)
	local c = cfg.Plants.Species[it.species].Variants[it.variant]
	local p = part(Enum.PartType.Block, Enum.Material.SmoothPlastic, Color3.fromRGB(c[1], c[2], c[3]), Vector3.new(it.w, it.h, it.w),
		CFrame.new(it.x, it.y + it.h / 2, it.z) * CFrame.Angles(0, it.rot, 0))
	p.Name = it.species
	p.Transparency = 0.35
	p:SetAttribute("Species", it.species)
	p:SetAttribute("Variant", it.variant)
	p:SetAttribute("Level", it.level)
	p:SetAttribute("Shape", it.shape)
end

function build.pebble(it)
	if fromTemplate("pebble", it) then
		return
	end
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
