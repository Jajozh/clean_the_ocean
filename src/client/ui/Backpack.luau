-- Окно «Рюкзак»: сетка вещей (рамка по редкости), справа подробности выбранной и кнопки «Поставить», «Продать», «Полировать», «Продать всё».
-- Открывается кнопкой, клавишей B или подсказкой «Поставить» у подиума (тогда знает номер витрины slot): выбранная вещь ставится туда.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local econ = require(Shared.Economy.Config)
local Fmt = require(Shared.Fmt)
local Remotes = require(Shared.Remotes)
local Kit = require(script.Parent.Kit)

local M = {}

local CARD = Vector2.new(138, 168)

local function itemsOf(player: Player)
	return Items.decodeList(player:GetAttribute("Inventory") or "")
end

function M.new(gui: ScreenGui, windows)
	local player = Players.LocalPlayer
	local act = Remotes.get():WaitForChild("Act")
	local win = Kit.window(gui, "Рюкзак", Vector2.new(900, 600), Kit.COLORS.blue)
	local state = { selected = 1, slot = nil :: number? }

	local grid = Instance.new("ScrollingFrame")
	grid.BackgroundTransparency, grid.BorderSizePixel, grid.Size = 1, 0, UDim2.new(1, -300, 1, 0)
	grid.CanvasSize, grid.AutomaticCanvasSize, grid.ScrollBarThickness = UDim2.new(), Enum.AutomaticSize.Y, 8
	grid.Parent = win.body
	local layout = Instance.new("UIGridLayout")
	layout.CellSize, layout.CellPadding = UDim2.fromOffset(CARD.X, CARD.Y), UDim2.fromOffset(10, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingLeft = UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = grid

	local side = Instance.new("Frame")
	side.BackgroundTransparency, side.Position, side.Size = 1, UDim2.new(1, -280, 0, 0), UDim2.new(0, 280, 1, 0)
	side.Parent = win.body
	local empty = Kit.fitLabel(grid, "Пока пусто. Брось полный мешок в машину!", UDim2.new(1, -20, 0, 80), UDim2.fromOffset(10, 20), 28)
	empty.Visible = false

	local rebuild
	local function detail(list)
		for _, c in side:GetChildren() do
			c:Destroy()
		end
		local rec = list[state.selected]
		if not rec then
			return
		end
		local info = Items.get(rec.k)
		local tile = Kit.tile(side, Kit.RARITY[rec.r], UDim2.new(1, -12, 0, 210), UDim2.fromOffset(6, 6))
		Kit.icon(tile, Items.icon(rec.k), UDim2.fromOffset(150, 150), UDim2.new(0.5, 0, 0, 12), Vector2.new(0.5, 0)).ZIndex = 3
		Kit.fitLabel(tile, info.name, UDim2.new(1, -16, 0, 36), UDim2.new(0, 8, 1, -42), 28).ZIndex = 3
		Kit.fitLabel(side, ("%s · %s"):format(Kit.RARITY_NAMES[rec.r], econ.Quality.Names[rec.q]), UDim2.new(1, -12, 0, 28), UDim2.fromOffset(6, 224), 22)
		Kit.fitLabel(side, ("%s монет/мин"):format(Fmt.commas(Items.income(econ, rec))), UDim2.new(1, -12, 0, 28), UDim2.fromOffset(6, 254), 22, Kit.COLORS.yellow)
		local y = 292
		if state.slot then
			Kit.button(side, "Поставить на витрину " .. state.slot, Kit.COLORS.green, UDim2.new(1, -12, 0, 48), UDim2.fromOffset(6, y), function()
				act:FireServer("place", state.slot, state.selected)
				win.close()
			end)
			y += 58
			local onShelf = string.split(player:GetAttribute("Shelf") or "", ",")
			if (onShelf[state.slot] or "") ~= "" then -- на этой витрине уже стоит вещь: её можно снять
				Kit.button(side, "Снять с витрины", Kit.COLORS.red, UDim2.new(1, -12, 0, 44), UDim2.fromOffset(6, y), function()
					act:FireServer("take", state.slot)
					win.close()
				end)
				y += 54
			end
		end
		Kit.button(side, "Продать · " .. Fmt.commas(Items.sell(econ, rec)), Kit.COLORS.yellow, UDim2.new(1, -12, 0, 48), UDim2.fromOffset(6, y), function()
			act:FireServer("sell", state.selected)
		end)
		y += 58
		Kit.button(side, "Полировать", Kit.COLORS.purple, UDim2.new(1, -12, 0, 48), UDim2.fromOffset(6, y), function()
			if windows.polish then
				windows.polish.open({ index = state.selected })
			end
		end)
		y += 58
		Kit.button(side, "Продать всё до Rare", Kit.COLORS.grey, UDim2.new(1, -12, 0, 40), UDim2.fromOffset(6, y), function()
			act:FireServer("sellAll")
		end)
	end

	function rebuild()
		for _, c in grid:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		local list = itemsOf(player)
		state.selected = math.clamp(state.selected, 1, math.max(1, #list))
		empty.Visible = #list == 0
		for i, rec in list do
			local info = Items.get(rec.k)
			local card = Kit.tile(grid, Kit.RARITY[rec.r], UDim2.new())
			card.LayoutOrder = i
			Kit.icon(card, Items.icon(rec.k), UDim2.fromOffset(96, 96), UDim2.new(0.5, 0, 0, 8), Vector2.new(0.5, 0)).ZIndex = 3
			Kit.fitLabel(card, info.name, UDim2.new(1, -10, 0, 26), UDim2.new(0, 5, 0, 106), 22).ZIndex = 3
			Kit.fitLabel(card, econ.Quality.Names[rec.q], UDim2.new(1, -10, 0, 20), UDim2.new(0, 5, 0, 136), 16).ZIndex = 3
			if i == state.selected then
				local mark = Instance.new("UIStroke")
				mark.Thickness, mark.Color = 4, Color3.new(1, 1, 1)
				mark.Parent = card
			end
			local hit = Instance.new("TextButton")
			hit.BackgroundTransparency, hit.Text, hit.Size, hit.ZIndex = 1, "", UDim2.fromScale(1, 1), 6
			hit.Parent = card
			hit.Activated:Connect(function()
				Kit.click()
				state.selected = i
				rebuild()
			end)
		end
		detail(list)
	end

	player:GetAttributeChangedSignal("Inventory"):Connect(function()
		if win.root.Visible then
			rebuild()
		end
	end)

	local api = {}
	-- ctx.slot — номер витрины, на которую ставим; ctx.index — выбрать вещь с этим номером.
	function api.open(ctx)
		state.slot = ctx and ctx.slot or nil
		state.selected = ctx and ctx.index or 1
		windows.show("backpack")
		rebuild()
	end
	api.win = win
	function api.selected()
		return itemsOf(player)[state.selected], state.selected
	end
	return api
end

return M
