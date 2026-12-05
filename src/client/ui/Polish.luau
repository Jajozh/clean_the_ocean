-- Окно «Полировка» у машины: слева вещи рюкзака, справа выбранная: качество сейчас и после, доход до и после, шанс, цена, сколько попыток осталось.
-- «Полировать» шлёт Act "polish"; сервер применяет итог сразу, а окно 3 секунды крутит значок (атрибут PolishDone) и потом показывает уведомление с итогом.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local econ = require(Shared.Economy.Config)
local Fmt = require(Shared.Fmt)
local Polish = require(Shared.Polish)
local Monetize = require(Shared.Monetize)
local Remotes = require(Shared.Remotes)
local Kit = require(script.Parent.Kit)

local M = {}

local function itemsOf(player: Player)
	return Items.decodeList(player:GetAttribute("Inventory") or "")
end

function M.new(gui: ScreenGui, windows)
	local player = Players.LocalPlayer
	local act = Remotes.get():WaitForChild("Act")
	local win = Kit.window(gui, "Полировка", Vector2.new(900, 600), Kit.COLORS.purple)
	local state = { selected = 1 }

	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency, list.BorderSizePixel, list.Size = 1, 0, UDim2.new(0, 330, 1, 0)
	list.AutomaticCanvasSize, list.CanvasSize, list.ScrollBarThickness = Enum.AutomaticSize.Y, UDim2.new(), 8
	list.Parent = win.body
	local side = Instance.new("Frame")
	side.BackgroundTransparency, side.Position, side.Size = 1, UDim2.fromOffset(345, 0), UDim2.new(1, -345, 1, 0)
	side.Parent = win.body

	local spinner: GuiObject? = nil
	local rebuild
	local function busy(): boolean
		return (player:GetAttribute("PolishDone") or 0) > workspace:GetServerTimeNow()
	end

	local function detail(inv)
		for _, c in side:GetChildren() do
			c:Destroy()
		end
		spinner = nil
		local rec = inv[state.selected]
		if not rec then
			Kit.fitLabel(side, "Выбери вещь слева", UDim2.new(1, 0, 0, 60), UDim2.fromOffset(0, 40), 30)
			return
		end
		local v = Polish.preview(econ, rec)
		local tile = Kit.tile(side, Kit.RARITY[rec.r], UDim2.new(1, -12, 0, 230), UDim2.fromOffset(6, 0))
		spinner = Kit.icon(tile, Items.icon(rec.k), UDim2.fromOffset(160, 160), UDim2.new(0.5, 0, 0, 14), Vector2.new(0.5, 0))
		spinner.ZIndex = 3
		Kit.fitLabel(tile, Items.get(rec.k).name, UDim2.new(1, -16, 0, 36), UDim2.new(0, 8, 1, -44), 28).ZIndex = 3
		Kit.fitLabel(side, ("Полировок: %d/%d"):format(rec.tries, econ.Polish.Tries), UDim2.new(1, -12, 0, 26), UDim2.fromOffset(6, 238), 20)
		if v.can then
			Kit.fitLabel(side, ("%s → %s"):format(econ.Quality.Names[rec.q], econ.Quality.Names[v.target]), UDim2.new(1, -12, 0, 30), UDim2.fromOffset(6, 266), 24)
			Kit.fitLabel(side, ("Доход: %s → %s/мин"):format(Fmt.commas(v.incomeBefore), Fmt.commas(v.incomeAfter)), UDim2.new(1, -12, 0, 26), UDim2.fromOffset(6, 298), 20, Kit.COLORS.yellow)
			Kit.fitLabel(side, ("Шанс: %d%%"):format(math.floor(v.chance * 100 + 0.5)), UDim2.new(1, -12, 0, 26), UDim2.fromOffset(6, 328), 22, Kit.COLORS.green)
			local can = (player:GetAttribute("Coins") or 0) >= v.cost
			local b = Kit.button(side, "Полировать · " .. Fmt.commas(v.cost), if can then Kit.COLORS.green else Kit.COLORS.grey, UDim2.new(1, -12, 0, 56), UDim2.fromOffset(6, 366), function()
				if not busy() then
					act:FireServer("polish", state.selected)
				end
			end)
			Kit.icon(b, Kit.COIN, UDim2.fromOffset(32, 32), UDim2.new(0, 8, 0.5, 0), Vector2.new(0, 0.5)).ZIndex = 6
			-- жетон «верной полировки» нужной группы редкости: попытка со 100% успехом
			local kinds = { sure1 = 1, sure2 = 2, sure3 = 3 }
			local kind = Monetize.sureKind(rec.r)
			local tokens = string.split(player:GetAttribute("Tokens") or "0,0,0", ",")
			if (tonumber(tokens[kinds[kind]]) or 0) > 0 then
				Kit.button(side, "Верная полировка (жетонов: " .. tokens[kinds[kind]] .. ")", Kit.COLORS.yellow, UDim2.new(1, -12, 0, 44), UDim2.fromOffset(6, 428), function()
					if not busy() then
						act:FireServer("polish", state.selected, true)
					end
				end)
			end
		else
			Kit.fitLabel(side, if rec.q == 1 then "Уже «Новый»" else "Полировка закрыта", UDim2.new(1, -12, 0, 40), UDim2.fromOffset(6, 280), 28, Kit.COLORS.grey)
		end
	end

	function rebuild()
		for _, c in list:GetChildren() do
			c:Destroy()
		end
		local inv = itemsOf(player)
		state.selected = math.clamp(state.selected, 1, math.max(1, #inv))
		for i, rec in inv do
			local row = Kit.tile(list, Kit.RARITY[rec.r], UDim2.new(1, -16, 0, 56), UDim2.fromOffset(4, (i - 1) * 62 + 4))
			Kit.icon(row, Items.icon(rec.k), UDim2.fromOffset(44, 44), UDim2.new(0, 6, 0.5, 0), Vector2.new(0, 0.5)).ZIndex = 3
			local name = Kit.fitLabel(row, Items.get(rec.k).name .. " · " .. econ.Quality.Names[rec.q], UDim2.new(1, -66, 1, -10), UDim2.fromOffset(56, 5), 20)
			name.TextXAlignment, name.ZIndex = Enum.TextXAlignment.Left, 3
			if i == state.selected then
				local mark = Instance.new("UIStroke")
				mark.Thickness, mark.Color = 4, Color3.new(1, 1, 1)
				mark.Parent = row
			end
			local hit = Instance.new("TextButton")
			hit.BackgroundTransparency, hit.Text, hit.Size, hit.ZIndex = 1, "", UDim2.fromScale(1, 1), 6
			hit.Parent = row
			hit.Activated:Connect(function()
				Kit.click()
				state.selected = i
				rebuild()
			end)
		end
		detail(inv)
	end

	-- пока крутится анимация, итог скрыт: окно перерисуется, когда она закончится
	player:GetAttributeChangedSignal("Inventory"):Connect(function()
		if win.root.Visible and not busy() then
			rebuild()
		end
	end)
	player:GetAttributeChangedSignal("PolishDone"):Connect(function()
		task.spawn(function()
			while busy() do
				task.wait(0.1)
			end
			if win.root.Visible then
				rebuild()
			end
		end)
	end)
	RunService.RenderStepped:Connect(function()
		if spinner and spinner.Parent and busy() then
			spinner.Rotation = (os.clock() * 360) % 360
		elseif spinner and spinner.Parent then
			spinner.Rotation = 0
		end
	end)

	local api = { win = win }
	function api.open(ctx)
		state.selected = ctx and ctx.index or state.selected
		windows.show("polish")
		rebuild()
	end
	return api
end

return M
