-- Переработка мешка: по Events.BagRecycled запускает машину (клиенты играют анимацию дверцы по атрибуту RunAt корпуса), а когда анимация
-- кончается, из машины выкатывается коробка к выходу; владелец открывает её по F. Иногда пусто, иначе выпадает вещь (Events.FindMade).
-- Шанс и состав находки считает чистый Showcase.rollFind; игрок получает короткое уведомление (remote Note).
-- Коробки (стопка и мешки, ещё идущие в переработку) сохраняются в DataStore: при выходе или кике, закрытии сервера и вскоре после каждого изменения; при входе возвращаются к выходу машины.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local lootCfg = require(Shared.Config.Loot)
local showcaseCfg = require(Shared.Config.Showcase)
local Showcase = require(Shared.Showcase)
local Recycler = require(Shared.Recycler)
local recyclerCfg = require(Shared.Config.Recycler)
local Events = require(script.Parent.Parent.Events)
local RecyclerBuilder = require(script.Parent.Parent.builders.RecyclerBuilder)
local Persist = require(script.Parent.Parent.Persist)
local CrateSave = require(Shared.CrateSave)

local M = {}

local BOX_SIZE = 3 -- под размер машины
local STORE = "Crates_v1"
local SAVE_DELAY = 2 -- секунд: изменения копятся и пишутся одной записью (лимит DataStore)
local LOAD_WAIT = 30 -- секунд ждать, пока у игрока появится база и машина, чтобы вернуть коробки
local noteRemote: RemoteEvent
local crates: Folder
local rng = Random.new()

local stacks: { [Player]: Part } = {} -- коробка игрока у выхода машины: следующие мешки не выкатывают новых коробок, а прибавляются к счёту над ней («x2», «x3»)
local queues: { [Part]: { number } } = setmetatable({}, { __mode = "k" }) -- размеры мешков, из которых сделаны коробки в стопке (в порядке прихода)

local function setLabel(box: Part)
	local gui = box:FindFirstChild("Count")
	local n = #queues[box]
	if gui then
		gui.Enabled = n > 1
		gui.Label.Text = "x" .. n
	end
end

local pending: { [Player]: { number } } = {} -- мешки, которые сейчас перерабатываются (коробки ещё нет): при выходе игрока они не должны пропасть
local loaded: { [Player]: boolean } = {} -- данные игрока прочитаны: только после этого можно писать (иначе пустая запись затёрла бы сохранённое)
local dirty: { [Player]: boolean } = {}

-- Всё, что сейчас стоит у игрока: стопка коробок и идущие в переработку мешки.
local function snapshot(player: Player): { number }
	local out = {}
	local box = stacks[player]
	for _, c in if box and box.Parent then queues[box] else {} do
		table.insert(out, c)
	end
	for _, c in pending[player] or {} do
		table.insert(out, c)
	end
	return out
end

local function saveNow(player: Player)
	if loaded[player] then
		dirty[player] = nil
		Persist.save(STORE, player.UserId, CrateSave.encode(snapshot(player)))
	end
end

-- Изменения копятся SAVE_DELAY секунд и пишутся одной записью.
local function saveSoon(player: Player)
	if not loaded[player] or dirty[player] then
		return
	end
	dirty[player] = true
	task.delay(SAVE_DELAY, function()
		if dirty[player] and player.Parent then
			saveNow(player)
		end
	end)
end

-- Одна открытая коробка из стопки: первая по очереди; стопка кончилась, коробка исчезает.
local function open(player: Player, box: Part)
	local q = queues[box]
	local count = table.remove(q, 1)
	if #q == 0 then
		box:Destroy()
		stacks[player] = nil
	else
		setLabel(box)
	end
	saveSoon(player)
	local name, quality = Showcase.rollFind(showcaseCfg, count, lootCfg.BagSize, function()
		return rng:NextNumber()
	end)
	if name then
		Events.FindMade:Fire(player, name, quality)
		noteRemote:FireClient(player, "Из коробки: " .. Showcase.label(showcaseCfg, { name = name, q = quality }))
	else
		noteRemote:FireClient(player, "Коробка пуста")
	end
end

-- Подпись над коробкой: сколько коробок в стопке (видна от двух).
local function addLabel(box: Part)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Count"
	gui.Size = UDim2.fromOffset(70, 36)
	gui.StudsOffset = Vector3.new(0, BOX_SIZE / 2 + 1.5, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 80
	gui.Enabled = false
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	gui.Adornee = box
	gui.Parent = box
end

-- Коробка у выхода машины: roll = выкатывается по скамье от выхода, иначе сразу стоит на месте (возвращена после входа). counts — мешки в стопке.
local function spawnBox(player: Player, machine: BasePart, counts: { number }, roll: boolean)
	local rotation = machine.CFrame - machine.Position
	local target = CFrame.new(RecyclerBuilder.output(machine) + Vector3.new(0, BOX_SIZE / 2, 0)) * rotation
	local box = Instance.new("Part")
	box.Name = "Crate"
	box.Size = Vector3.one * BOX_SIZE
	box.Color = Color3.fromRGB(176, 124, 68)
	box.Material = Enum.Material.WoodPlanks
	box.Anchored = true
	box.CFrame = if roll then CFrame.new(RecyclerBuilder.exit(machine)) * rotation else target
	box:SetAttribute("Owner", player.UserId)
	queues[box] = counts
	stacks[player] = box
	addLabel(box)
	setLabel(box)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Коробка"
	prompt.ActionText = "Открыть"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Enabled = not roll
	prompt.Parent = box
	prompt.Triggered:Connect(function(who: Player)
		if who == player and box.Parent then -- открывает только владелец
			open(player, box)
		end
	end)
	box.Parent = crates
	if roll then
		local tween = TweenService:Create(box, TweenInfo.new(recyclerCfg.Timing.RollTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = target })
		tween.Completed:Connect(function()
			prompt.Enabled = true
		end)
		tween:Play()
	end
end

-- Мешок переработан: первая коробка выкатывается из машины, а если у игрока уже есть коробка (даже ещё в пути), новая не выезжает: мешок прибавляется к её счёту.
local function rollOut(player: Player, machine: BasePart, count: number)
	local list = pending[player]
	local i = list and table.find(list, count)
	if i then
		table.remove(list, i)
	end
	if not (player.Parent and machine.Parent) then
		return
	end
	local base = stacks[player]
	if base and base.Parent then
		table.insert(queues[base], count)
		setLabel(base)
	else
		spawnBox(player, machine, { count }, true)
	end
	saveSoon(player)
end

-- Запуск: клиенты видят анимацию дверцы по атрибуту RunAt корпуса, через Recycler.duration коробка выкатывается.
local function run(player: Player, count: number)
	local machine = RecyclerBuilder.machineFor(player)
	if not machine then
		return
	end
	pending[player] = pending[player] or {}
	table.insert(pending[player], count) -- пока коробки нет, мешок хранится в списке «в переработке»
	saveSoon(player)
	machine:SetAttribute("RunAt", workspace:GetServerTimeNow()) -- последним: клиент по его смене начинает показ
	task.delay(Recycler.duration(recyclerCfg), rollOut, player, machine, count)
end

function M.Init(remotes: Folder)
	noteRemote = remotes.Note
	crates = workspace:FindFirstChild("Crates") or Instance.new("Folder")
	crates.Name = "Crates"
	crates.Parent = workspace
end

-- Вернуть сохранённые коробки: ждём, пока у игрока появится база и машина (их строит и выдаёт Bases), и ставим коробку у выхода.
local function restore(player: Player)
	local ok, data = Persist.load(STORE, player.UserId)
	if not ok then
		warn("[crate] не удалось прочитать коробки игрока " .. player.UserId .. ": запись отключена, чтобы не затереть сохранённое")
		return
	end
	local counts = CrateSave.decode(data)
	local deadline = os.clock() + LOAD_WAIT
	local machine = RecyclerBuilder.machineFor(player)
	while #counts > 0 and not (machine and machine.Parent) and player.Parent and os.clock() < deadline do
		task.wait(0.5)
		machine = RecyclerBuilder.machineFor(player)
	end
	if not player.Parent then
		return
	end
	loaded[player] = true
	saveSoon(player) -- мешки, переработанные за время загрузки, тоже должны попасть в запись
	if #counts == 0 then
		return
	end
	local base = stacks[player]
	if base and base.Parent then -- за время загрузки уже выехала новая коробка: старые прибавляем к ней
		for _, c in counts do
			table.insert(queues[base], c)
		end
		setLabel(base)
	elseif machine then
		spawnBox(player, machine, counts, false)
	else
		warn("[crate] нет машины для возврата коробок игрока " .. player.UserId)
		loaded[player] = nil -- не пишем поверх сохранённого
	end
end

function M.Start()
	Events.BagRecycled:Connect(run)
	Players.PlayerAdded:Connect(function(p)
		task.spawn(restore, p)
	end)
	for _, p in Players:GetPlayers() do
		task.spawn(restore, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		saveNow(p) -- до удаления коробок: в запись попадёт всё, что у игрока было
		stacks[p], pending[p], loaded[p], dirty[p] = nil, nil, nil, nil
		for _, c in crates:GetChildren() do
			if c:GetAttribute("Owner") == p.UserId then
				c:Destroy()
			end
		end
	end)
	game:BindToClose(function() -- сервер закрывается: записать всех, кто остался
		for _, p in Players:GetPlayers() do
			saveNow(p)
		end
	end)
end

return M
