-- Подиумы и кнопки касс на базах: меш подиума на каждом слоте Showcase, кнопка-плита кассы на каждом слоте ShowcaseButton (деньги берутся наступанием).
-- Остров строится заранее, здесь только дорисовка при запуске (идемпотентно). Верхние этажи достраивает FloorBuilder из тех же частей.
-- Подиум и кнопка несут атрибуты Slot (номер витрины 1..24) и BaseIndex; номер витрины k: этаж (k-1)//8+1, место на этаже (k-1)%8+1.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local cfg = require(ReplicatedStorage.Shared.Config.Showcase)
local Showcase = require(ReplicatedStorage.Shared.Showcase)
local MeshTemplate = require(script.Parent.MeshTemplate)

local M = {}

M.PER_FLOOR = 8
M.TAG = "CashButton"
M.onStep = nil :: ((Player, number, number) -> ())? -- задаёт сервис Shelf

-- Слоты острова нумерованы от дальнего края к воде, а игрок идёт от спавна у воды: внутри каждой четвёрки порядок зеркалится (инволюция).
function M.mirror(i: number): number
	return (i - 1) // 4 * 4 + 4 - (i - 1) % 4
end

local function prompt(parent: BasePart, object: string, action: string, key: Enum.KeyCode)
	local p = parent:FindFirstChildOfClass("ProximityPrompt") or Instance.new("ProximityPrompt")
	p.ObjectText = object
	p.ActionText = action
	p.KeyboardKeyCode = key
	p.HoldDuration = 0
	p.MaxActivationDistance = 10
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

-- Подиум номер k на базе baseIndex: подсказка «Поставить/Купить» (текст ставит ShelfVisuals).
function M.decoratePodium(podium: BasePart, k: number, baseIndex: number)
	podium:SetAttribute("Slot", k)
	podium:SetAttribute("BaseIndex", baseIndex)
	prompt(podium, "Подиум", "Поставить", Enum.KeyCode.F)
end

-- Кнопка кассы витрины k: игрок наступает на неё (Touched) и получает накопленные монеты, нажимать ничего не нужно.
-- Что делать при наступании, решает сервис: M.onStep(player, k) (владельца базы проверяет он).
function M.decorateButton(button: BasePart, k: number, baseIndex: number)
	button:SetAttribute("Slot", k)
	button:SetAttribute("BaseIndex", baseIndex)
	button.CanTouch = true
	for _, c in button:GetChildren() do
		if c:IsA("ProximityPrompt") then
			c:Destroy()
		end
	end
	CollectionService:AddTag(button, M.TAG)
	local last = 0
	button.Touched:Connect(function(hit: BasePart)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if not player then
			return
		end
		if M.onStep then
			M.onStep(player, k, baseIndex)
		end
		if baseIndex == player:GetAttribute("BaseIndex") and os.clock() - last > 0.5 then
			last = os.clock()
			button:SetAttribute("PressAt", workspace:GetServerTimeNow()) -- клиенты проигрывают продавливание (ButtonPress)
		end
	end)
end

local function baseIndexOf(slot: Instance): number
	return tonumber(string.match(slot.Parent.Name, "%d+")) or 1
end

function M.build()
	local tpl = MeshTemplate.load(cfg.Podium.mesh, cfg.Podium.tex, Showcase.podiumSize(cfg))
	for _, slot in MeshTemplate.slots("Showcase") do
		local n = tonumber(string.match(slot.Name, "%d+"))
		local k = n and M.mirror(n)
		local podium = slot:FindFirstChild("Podium") or (tpl and MeshTemplate.placeOnSlot(slot, tpl, "Podium"))
		if podium and k then
			M.decoratePodium(podium, k, baseIndexOf(slot))
		end
	end
	for _, slot in MeshTemplate.slots("ShowcaseButton") do
		local n = tonumber(string.match(slot.Name, "%d+"))
		local k = n and M.mirror(n)
		if k then
			M.decorateButton(slot, k, baseIndexOf(slot))
		end
	end
end

local function base(player: Player): Instance?
	local island = workspace:FindFirstChild("Island")
	return island and island:FindFirstChild("Bases") and island.Bases:FindFirstChild("Base" .. (player:GetAttribute("BaseIndex") or 1))
end

-- Папка с достроенными этажами игрока (создаёт FloorBuilder).
local function floorFolder(player: Player, floor: number): Instance?
	local floors = workspace:FindFirstChild("Floors")
	return floors and floors:FindFirstChild(player.UserId .. "_" .. floor)
end

-- Подиум и кнопка витрины k игрока (nil, пока этаж не достроен).
function M.podium(player: Player, k: number): BasePart?
	local floor, i = (k - 1) // M.PER_FLOOR + 1, (k - 1) % M.PER_FLOOR + 1
	if floor == 1 then
		local b = base(player)
		local slot = b and b:FindFirstChild("Showcase" .. M.mirror(i))
		return slot and slot:FindFirstChild("Podium")
	end
	local folder = floorFolder(player, floor)
	return folder and folder:FindFirstChild("Podium" .. k)
end

function M.button(player: Player, k: number): BasePart?
	local floor, i = (k - 1) // M.PER_FLOOR + 1, (k - 1) % M.PER_FLOOR + 1
	if floor == 1 then
		local b = base(player)
		return b and b:FindFirstChild("Button" .. M.mirror(i))
	end
	local folder = floorFolder(player, floor)
	return folder and folder:FindFirstChild("Button" .. k)
end

return M
