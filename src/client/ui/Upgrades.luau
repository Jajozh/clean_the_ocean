-- Окно «Улучшения»: ласты, баллон, мешок, перчатки, фонарик и костюм. В строке уровень, текущее → следующее значение и кнопка с ценой.
-- Данные берутся из атрибутов игрока (Coins, Up_<id>, SuitLevel), покупку делает сервер (Act "buy").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local econ = require(Shared.Economy.Config)
local Fmt = require(Shared.Fmt)
local Remotes = require(Shared.Remotes)
local Logic = require(Shared.Upgrades)
local Kit = require(script.Parent.Kit)

local M = {}

local ROW_H = 78
local ROW_COLORS = { fins = Kit.COLORS.blue, tank = Kit.COLORS.green, bag = Kit.COLORS.yellow, gloves = Kit.COLORS.purple, flashlight = Kit.COLORS.grey, suit = Kit.COLORS.red }

-- профиль для Logic.row из атрибутов игрока
local function profileOf(player: Player)
	local up = {}
	for id in econ.Upgrades do
		up[id] = player:GetAttribute("Up_" .. id) or 0
	end
	return { coins = player:GetAttribute("Coins") or 0, up = up, suit = player:GetAttribute("SuitLevel") or 0 }
end

function M.new(gui: ScreenGui, windows)
	local player = Players.LocalPlayer
	local act = Remotes.get():WaitForChild("Act")
	local win = Kit.window(gui, "Улучшения", Vector2.new(760, 620), Kit.COLORS.green)
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency, list.BorderSizePixel, list.Size = 1, 0, UDim2.fromScale(1, 1)
	list.AutomaticCanvasSize, list.CanvasSize, list.ScrollBarThickness = Enum.AutomaticSize.Y, UDim2.new(), 8
	list.Parent = win.body

	local function rebuild()
		for _, c in list:GetChildren() do
			c:Destroy()
		end
		local p = profileOf(player)
		local ids = { table.unpack(Logic.IDS) }
		table.insert(ids, "suit")
		for i, id in ids do
			local row = Logic.row(econ, p, id)
			local tile = Kit.tile(list, ROW_COLORS[id], UDim2.new(1, -16, 0, ROW_H - 8), UDim2.fromOffset(4, (i - 1) * ROW_H + 4))
			Kit.fitLabel(tile, ("%s · ур. %d/%d"):format(row.name, row.level, row.max), UDim2.new(0.55, 0, 0, 30), UDim2.fromOffset(12, 6), 26).ZIndex = 3
			local detail = if id == "suit" then row.text or "Максимальный уровень" else ("%s: %s → %s"):format(row.hint, tostring(row.cur), if row.nextValue then tostring(row.nextValue) else "макс.")
			local sub = Kit.fitLabel(tile, detail, UDim2.new(0.62, 0, 0, 22), UDim2.fromOffset(12, 38), 18)
			sub.TextXAlignment, sub.ZIndex = Enum.TextXAlignment.Left, 3
			local cost = row.cost
			local canBuy = cost ~= nil and p.coins >= cost
			local label = if cost then Fmt.commas(cost) else "МАКС"
			local btn = Kit.button(tile, label, if canBuy then Kit.COLORS.green elseif cost then Kit.COLORS.grey else Kit.COLORS.blue, UDim2.fromOffset(200, 48), UDim2.new(1, -212, 0.5, -24), function()
				if cost then
					act:FireServer("buy", id)
				end
			end)
			btn.ZIndex = 4
			if cost then
				Kit.icon(btn, Kit.COIN, UDim2.fromOffset(30, 30), UDim2.new(0, 8, 0.5, 0), Vector2.new(0, 0.5)).ZIndex = 6
			end
		end
	end

	for _, name in { "Coins", "SuitLevel" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if win.root.Visible then
				rebuild()
			end
		end)
	end
	for id in econ.Upgrades do
		player:GetAttributeChangedSignal("Up_" .. id):Connect(function()
			if win.root.Visible then
				rebuild()
			end
		end)
	end

	local api = { win = win }
	function api.open()
		windows.show("upgrades")
		rebuild()
	end
	return api
end

return M
