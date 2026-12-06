-- Верхние этажи базы: когда игрок купил все витрины этажа, над базой вырастает следующий этаж с теми же восемью подиумами и кнопками касс.
-- Этаж = настил на опорах, подиумы и кнопки копируются со слотов первого этажа со сдвигом вверх, между этажами ходит лифт (подсказка на площадке).
-- Части лежат в workspace.Floors/<UserId>_<этаж>; при уходе игрока папки удаляются.
local Players = game:GetService("Players")

local ShowcaseBuilder = require(script.Parent.ShowcaseBuilder)

local M = {}

local FLOOR_HEIGHT = 18 -- студы между этажами
local DECK_COLOR = Color3.fromRGB(235, 230, 215)

local function root(): Folder
	local f = workspace:FindFirstChild("Floors") or Instance.new("Folder")
	f.Name = "Floors"
	f.Parent = workspace
	return f
end

local function part(parent: Instance, name: string, size: Vector3, pos: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Color = name, size, pos, color
	p.Material = Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Studs
	p.Anchored = true
	p.Parent = parent
	return p
end

-- Лифт: площадка с подсказкой, переносит владельца на этаж target (на площадку того же места).
local function addLift(folder: Instance, floors: Instance, owner: Player, at: Vector3, floor: number)
	local pad = part(folder, "Lift" .. floor, Vector3.new(5, 0.6, 5), at, Color3.fromRGB(90, 200, 255))
	pad.Material = Enum.Material.Neon
	pad.CanCollide = true
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Лифт (этаж " .. floor .. ")"
	prompt.ActionText = "Ехать"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = pad
	prompt.Triggered:Connect(function(who: Player)
		if who ~= owner then
			return
		end
		local count = 0 -- сколько этажей с лифтом сейчас (могли достроить после создания этой площадки)
		for _, c in floors:GetChildren() do
			if string.match(c.Name, "^" .. owner.UserId .. "_lift%d+$") then
				count += 1
			end
		end
		local target = floors:FindFirstChild(owner.UserId .. "_lift" .. (if floor >= count then 1 else floor + 1))
		local char = owner.Character
		if target and char then
			char:PivotTo(target.CFrame + Vector3.new(0, 4, 0))
		end
	end)
	pad.Name = owner.UserId .. "_lift" .. floor
	pad.Parent = floors -- лифты лежат рядом: ищем по имени
end

-- Построить этаж floor (2..) игрока, если его ещё нет; лифты связывают этажи по кругу.
function M.ensure(player: Player, floor: number)
	local floors = root()
	local name = player.UserId .. "_" .. floor
	if floors:FindFirstChild(name) then
		return
	end
	local base = workspace.Island.Bases:FindFirstChild("Base" .. (player:GetAttribute("BaseIndex") or 1))
	if not base then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	local dy = FLOOR_HEIGHT * (floor - 1)
	local minX, maxX, minZ, maxZ, ground = math.huge, -math.huge, math.huge, -math.huge, nil
	for i = 1, ShowcaseBuilder.PER_FLOOR do
		local slot = base:FindFirstChild("Showcase" .. i)
		local podium = slot and slot:FindFirstChild("Podium")
		local button = base:FindFirstChild("Button" .. i)
		if podium and button then
			ground = slot.Position.Y - slot.Size.Y / 2
			minX, maxX = math.min(minX, podium.Position.X, button.Position.X), math.max(maxX, podium.Position.X, button.Position.X)
			minZ, maxZ = math.min(minZ, podium.Position.Z, button.Position.Z), math.max(maxZ, podium.Position.Z, button.Position.Z)
			local k = (floor - 1) * ShowcaseBuilder.PER_FLOOR + ShowcaseBuilder.mirror(i)
			local p = podium:Clone()
			p.Name = "Podium" .. k
			for _, c in p:GetChildren() do
				if c:IsA("ProximityPrompt") or c:IsA("BillboardGui") then
					c:Destroy()
				end
			end
			p.Position = podium.Position + Vector3.new(0, dy, 0)
			p.Parent = folder
			ShowcaseBuilder.decoratePodium(p, k, player:GetAttribute("BaseIndex") or 1)
			local b = button:Clone()
			b.Name = "Button" .. k
			for _, c in b:GetChildren() do
				if c:IsA("ProximityPrompt") or c:IsA("BillboardGui") then
					c:Destroy()
				end
			end
			b.Position = button.Position + Vector3.new(0, dy, 0)
			b.Parent = folder
			ShowcaseBuilder.decorateButton(b, k, player:GetAttribute("BaseIndex") or 1)
		end
	end
	if not ground then
		return
	end
	local cx, cz = (minX + maxX) / 2, (minZ + maxZ) / 2
	local deck = part(folder, "Deck", Vector3.new(maxX - minX + 14, 1, maxZ - minZ + 14), Vector3.new(cx, ground + dy - 0.5, cz), DECK_COLOR)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(folder, "Pillar", Vector3.new(1.5, dy, 1.5), Vector3.new(deck.Position.X + sx * (deck.Size.X / 2 - 1), ground + dy / 2, deck.Position.Z + sz * (deck.Size.Z / 2 - 1)), DECK_COLOR)
		end
	end
	local liftSpot = Vector3.new(cx, 0, minZ - 4)
	addLift(folder, floors, player, Vector3.new(liftSpot.X, ground + dy + 0.3, liftSpot.Z), floor)
	if not floors:FindFirstChild(player.UserId .. "_lift1") then
		addLift(folder, floors, player, Vector3.new(liftSpot.X, ground + 0.3, liftSpot.Z), 1)
	end
	folder.Parent = floors
end

function M.clear(player: Player)
	for _, c in root():GetChildren() do
		if string.sub(c.Name, 1, #tostring(player.UserId) + 1) == player.UserId .. "_" then
			c:Destroy()
		end
	end
end

Players.PlayerRemoving:Connect(M.clear)

return M
