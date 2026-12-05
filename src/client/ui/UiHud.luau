-- HUD: монеты и доход витрин слева сверху, кнопки окон внизу по центру (рюкзак, индекс, магазин).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fmt = require(ReplicatedStorage:WaitForChild("Shared").Fmt)
local Kit = require(script.Parent.Kit)

local M = {}

local BUTTONS = {
	{ "РЮКЗАК", "backpack", Kit.COLORS.blue },
	{ "ИНДЕКС", "index", Kit.COLORS.purple },
	{ "УЛУЧШЕНИЯ", "upgrades", Kit.COLORS.green },
	{ "МАГАЗИН", "passes", Kit.COLORS.yellow },
}

function M.new(gui: ScreenGui, windows)
	local player = Players.LocalPlayer
	local coins = Kit.tile(gui, Kit.DARK, UDim2.fromOffset(250, 52), UDim2.fromOffset(20, 20))
	Kit.autoScale(coins, 300, 90)
	Kit.icon(coins, Kit.COIN, UDim2.fromOffset(40, 40), UDim2.new(0, 8, 0.5, 0), Vector2.new(0, 0.5)).ZIndex = 3
	local amount = Kit.fitLabel(coins, "0", UDim2.new(1, -60, 0, 30), UDim2.fromOffset(54, 2), 28, Kit.COLORS.yellow)
	amount.TextXAlignment, amount.ZIndex = Enum.TextXAlignment.Left, 3
	local income = Kit.fitLabel(coins, "", UDim2.new(1, -60, 0, 16), UDim2.fromOffset(54, 30), 14)
	income.TextXAlignment, income.ZIndex = Enum.TextXAlignment.Left, 3

	local function refresh()
		amount.Text = Fmt.commas(player:GetAttribute("Coins") or 0)
		income.Text = ("+%s/МИН"):format(Fmt.short(player:GetAttribute("Income") or 0))
	end
	player:GetAttributeChangedSignal("Coins"):Connect(refresh)
	player:GetAttributeChangedSignal("Income"):Connect(refresh)
	refresh()

	local row = Instance.new("Frame")
	row.BackgroundTransparency, row.AnchorPoint, row.Position, row.Size = 1, Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -16), UDim2.fromOffset(#BUTTONS * 170, 52)
	row.Parent = gui
	Kit.autoScale(row, #BUTTONS * 170, 70)
	for i, b in BUTTONS do
		Kit.button(row, b[1], b[3], UDim2.fromOffset(160, 50), UDim2.fromOffset((i - 1) * 170, 0), function()
			if windows[b[2]] then
				windows.toggle(b[2])
			end
		end)
	end
end

return M
