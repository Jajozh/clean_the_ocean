-- Окно «Индекс»: коллекция всех 30 вещей по редкостям. Найденные показаны с лучшим выпавшим качеством, остальные тёмным силуэтом «?».
-- Все пять вещей редкости дают постоянную прибавку к доходу витрин. Данные: атрибут игрока Dex.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Collection = require(Shared.Collection)
local econ = require(Shared.Economy.Config)
local Kit = require(script.Parent.Kit)

local M = {}

local CARD_W, CARD_H, GAP = 150, 150, 10
local SECTION_H = 44 + CARD_H + 24

function M.new(gui: ScreenGui, windows)
	local player = Players.LocalPlayer
	local win = Kit.window(gui, "Индекс", Vector2.new(900, 640), Kit.COLORS.purple)
	local head = Kit.fitLabel(win.body, "", UDim2.new(1, -20, 0, 32), UDim2.fromOffset(10, 0), 26, Kit.COLORS.yellow)
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency, list.BorderSizePixel, list.Position, list.Size = 1, 0, UDim2.fromOffset(0, 40), UDim2.new(1, 0, 1, -40)
	list.AutomaticCanvasSize, list.CanvasSize, list.ScrollBarThickness = Enum.AutomaticSize.Y, UDim2.new(), 8
	list.Parent = win.body

	local function rebuild()
		for _, c in list:GetChildren() do
			c:Destroy()
		end
		local dex = Collection.decode(player:GetAttribute("Dex") or "")
		local progress = Collection.progress(dex)
		head.Text = string.upper(("Найдено %d/%d · бонус к доходу +%d%%"):format(progress.have, progress.total, math.floor(Collection.bonus(econ, dex) * 100 + 0.5)))
		local entries = Collection.entries(dex)
		for rarity, r in progress.perRarity do
			local y = (rarity - 1) * SECTION_H
			local title = Kit.fitLabel(list, ("%s · %d/%d%s"):format(Kit.RARITY_NAMES[rarity], r.have, r.total, if r.complete then " · +5%" else ""), UDim2.new(1, -20, 0, 36), UDim2.fromOffset(10, y + 4), 28, Kit.RARITY[rarity])
			title.TextXAlignment = Enum.TextXAlignment.Left
			local n = 0
			for _, e in entries do
				if e.rarity == rarity then
					n += 1
					local found = e.best ~= nil
					local card = Kit.tile(list, if found then Kit.RARITY[rarity] else Kit.DARK, UDim2.fromOffset(CARD_W, CARD_H), UDim2.fromOffset(10 + (n - 1) * (CARD_W + GAP), y + 44))
					if found then
						Kit.icon(card, require(Shared.Items).icon(e.key), UDim2.fromOffset(90, 90), UDim2.new(0.5, 0, 0, 8), Vector2.new(0.5, 0)).ZIndex = 3
						Kit.fitLabel(card, e.name, UDim2.new(1, -10, 0, 24), UDim2.new(0, 5, 0, 100), 20).ZIndex = 3
						Kit.fitLabel(card, econ.Quality.Names[e.best], UDim2.new(1, -10, 0, 18), UDim2.new(0, 5, 0, 126), 14).ZIndex = 3
					else
						Kit.fitLabel(card, "?", UDim2.fromScale(1, 0.7), UDim2.fromScale(0, 0.05), 70, Color3.fromRGB(110, 114, 140)).ZIndex = 3
						Kit.fitLabel(card, "???", UDim2.new(1, -10, 0, 22), UDim2.new(0, 5, 1, -30), 18, Color3.fromRGB(150, 154, 170)).ZIndex = 3
					end
				end
			end
		end
		list.CanvasSize = UDim2.fromOffset(0, #progress.perRarity * SECTION_H)
	end

	player:GetAttributeChangedSignal("Dex"):Connect(function()
		if win.root.Visible then
			rebuild()
		end
	end)
	local api = { win = win }
	function api.open()
		windows.show("index")
		rebuild()
	end
	return api
end

return M
