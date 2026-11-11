-- Клиент личного мусора: локальные детали только рядом с игроком, сбор по E.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Loot = require(Shared.Loot)
local Layout = require(Shared.Layout)
local cfg = require(Shared.Config.Loot)
local islandCfg = require(Shared.Config.Island)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local collectRemote = remotes:WaitForChild("Collect")
local bagUpdate = remotes:WaitForChild("BagUpdate")

local SHOW_RADIUS, MAX_ACTIVE, REFRESH = 80, 150, 0.3
local player = Players.LocalPlayer

local list = Loot.generate(cfg, Layout.new(islandCfg):swim(), Loot.seedFor(player.UserId, 1))
local collected = {} -- подтверждено сервером
local pending = {} -- предсказано, ждём ответ
local colors = {}
for _, t in cfg.Types do
	colors[t.id] = Color3.fromRGB(t.color[1], t.color[2], t.color[3])
end

local folder = Instance.new("Folder")
folder.Name = "LocalTrash"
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
		part.Size = Vector3.one * 1.5
		part.Material = Enum.Material.SmoothPlastic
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

-- Подсказка «E» на ближайшем.
local hint = Instance.new("BillboardGui")
hint.Size = UDim2.fromOffset(40, 40)
hint.StudsOffset = Vector3.new(0, 2, 0)
hint.AlwaysOnTop = true
local hintLabel = Instance.new("TextLabel")
hintLabel.Size = UDim2.fromScale(1, 1)
hintLabel.BackgroundColor3 = Color3.new(0, 0, 0)
hintLabel.BackgroundTransparency = 0.3
hintLabel.TextColor3 = Color3.new(1, 1, 1)
hintLabel.Font = Enum.Font.GothamBold
hintLabel.TextScaled = true
hintLabel.Text = "E"
hintLabel.Parent = hint

local function hidden(id: number)
	return collected[id] or pending[id]
end

local function rootPos(): Vector3?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root and root.Position
end

local function refresh()
	local pos = rootPos()
	if not pos then
		return
	end
	local r2, count = SHOW_RADIUS * SHOW_RADIUS, 0
	local want = {}
	-- ponytail: линейный проход ~1900 штук раз в 0.3 с; сетка, если понадобится больше деталей.
	for _, item in list do
		local dx, dy, dz = item.x - pos.X, item.y - pos.Y, item.z - pos.Z
		if dx * dx + dy * dy + dz * dz <= r2 and not hidden(item.id) and count < MAX_ACTIVE then
			want[item.id] = item
			count += 1
		end
	end
	for id in active do
		if not want[id] then
			release(id)
		end
	end
	for id, item in want do
		if not active[id] then
			local part = acquire()
			part.Color = colors[item.type]
			part.Position = Vector3.new(item.x, item.y, item.z)
			active[id] = part
		end
	end
	local near = Loot.nearest(cfg, list, setmetatable({}, { __index = function(_, id) return hidden(id) end }), { x = pos.X, y = pos.Y, z = pos.Z })
	if near and active[near.id] then
		hint.Adornee = active[near.id]
		hint.Parent = workspace
	else
		hint.Adornee = nil
		hint.Parent = nil
	end
end

-- HUD
local gui = Instance.new("ScreenGui")
gui.Name = "TrashHud"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local hud = Instance.new("TextLabel")
hud.Size = UDim2.new(0, 300, 0, 50)
hud.Position = UDim2.new(0.5, -150, 0, 10)
hud.BackgroundTransparency = 0.4
hud.BackgroundColor3 = Color3.new(0, 0, 0)
hud.TextColor3 = Color3.new(1, 1, 1)
hud.Font = Enum.Font.GothamBold
hud.TextSize = 20
hud.Parent = gui

local bag, bagSize = 0, cfg.BagSize
local waterTime = 0
local function renderHud()
	local t = math.floor(waterTime)
	hud.Text = string.format("Мешок %d/%d\nв воде %02d:%02d", bag, bagSize, t // 60, t % 60)
end
renderHud()

local fullPrinted = false
bagUpdate.OnClientEvent:Connect(function(newBag: number, size: number, collectedId: number?)
	bag, bagSize = newBag, size
	if collectedId then
		collected[collectedId] = true
		pending[collectedId] = nil
	else
		table.clear(pending) -- отказ или сброс: возвращаем предсказанные детали
	end
	if bag >= bagSize and not fullPrinted then
		fullPrinted = true
		print(string.format("[Trash] bag full after %.1f s in water", waterTime))
	elseif bag < bagSize then
		fullPrinted = false
	end
	renderHud()
	refresh()
end)

local function collect(_, state)
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	local pos = rootPos()
	if not pos or bag >= bagSize then
		return Enum.ContextActionResult.Sink
	end
	local near = Loot.nearest(cfg, list, setmetatable({}, { __index = function(_, id) return hidden(id) end }), { x = pos.X, y = pos.Y, z = pos.Z })
	if near then
		pending[near.id] = true
		if active[near.id] then
			release(near.id)
		end
		collectRemote:FireServer(near.id)
		refresh()
	end
	return Enum.ContextActionResult.Sink
end
ContextActionService:BindAction("CollectTrash", collect, true, Enum.KeyCode.E)
ContextActionService:SetTitle("CollectTrash", "E")

-- Цикл: пересчёт деталей и таймер воды раз в REFRESH.
local last = os.clock()
while true do
	task.wait(REFRESH)
	local now = os.clock()
	local pos = rootPos()
	if pos and pos.Y < cfg.SurfaceY then
		waterTime += now - last
	elseif waterTime > 0 then
		waterTime = 0
	end
	last = now
	renderHud()
	refresh()
end
