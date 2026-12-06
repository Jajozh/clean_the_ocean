-- HUD: топ сервера слева сверху (монеты теперь рядом с мешком, в Hud.client), кнопки-иконки окон вверху по центру (рюкзак, индекс, улучшения, магазин).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fmt = require(ReplicatedStorage:WaitForChild("Shared").Fmt)
local Leaderboard = require(ReplicatedStorage:WaitForChild("Shared").Leaderboard)
local Kit = require(script.Parent.Kit)

local M = {}

local BUTTONS = {
	{ "РЮКЗАК", "backpack", nil }, -- иконка: картинка из roachanomics или nil (тогда X)
	{ "ИНДЕКС", "index", nil },
	{ "УЛУЧШЕНИЯ", "upgrades", nil },
	{ "МАГАЗИН", "passes", "rbxassetid://86304306867986" }, -- значок Shop из roachanomics
}

function M.new(gui: ScreenGui, windows)
	-- Топ сервера по монетам (атрибут Coins есть у всех игроков)
	local board = Kit.tile(gui, Kit.DARK, UDim2.fromOffset(250, 150), UDim2.fromOffset(20, 20))
	Kit.autoScale(board, 300, 250)
	Kit.fitLabel(board, "Топ сервера", UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 4), 20, Kit.COLORS.yellow).ZIndex = 3
	local rows = {}
	for i = 1, 5 do
		local l = Kit.fitLabel(board, "", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 28 + (i - 1) * 24), 16)
		l.TextXAlignment, l.ZIndex = Enum.TextXAlignment.Left, 3
		rows[i] = l
	end
	local function refreshBoard()
		local list = {}
		for _, p in Players:GetPlayers() do
			table.insert(list, { name = p.DisplayName, coins = p:GetAttribute("Coins") })
		end
		local top = Leaderboard.top(list, 5)
		for i, l in rows do
			local r = top[i]
			l.Text = if r then string.upper(("%d. %s  %s"):format(i, r.name, Fmt.short(r.coins))) else ""
		end
	end
	task.spawn(function()
		while true do
			refreshBoard()
			task.wait(2)
		end
	end)

	local row = Instance.new("Frame")
	row.BackgroundTransparency, row.AnchorPoint, row.Position, row.Size = 1, Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 12), UDim2.fromOffset(#BUTTONS * 120, 100)
	row.Parent = gui
	Kit.autoScale(row, #BUTTONS * 120, 120)
	for i, b in BUTTONS do
		Kit.iconButton(row, b[3], b[1], UDim2.fromOffset((i - 0.5) * 120, 0), function()
			if windows[b[2]] then
				windows.toggle(b[2])
			end
		end)
	end
end

return M
