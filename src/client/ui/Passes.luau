-- Окно «Магазин» (за Robux): геймпассы, паки монет, зелье, стартовый набор и верные полировки. Карточки без созданного id помечены X и «скоро».
-- Покупку ведёт MarketplaceService (диалог Roblox), выдаёт сервер (services/Passes).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fmt = require(Shared.Fmt)
local Monetize = require(Shared.Monetize)
local cfg = require(Shared.Monetize.Config)
local Kit = require(script.Parent.Kit)

local M = {}

local ROBUX = "rbxassetid://102668299811802" -- значок Robux из roachanomics
local CARD_W, CARD_H, GAP = 270, 190, 12

function M.new(gui: ScreenGui, windows)
	local player = Players.LocalPlayer
	local win = Kit.window(gui, "Магазин", Vector2.new(900, 660), Kit.COLORS.yellow)
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency, list.BorderSizePixel, list.Size = 1, 0, UDim2.fromScale(1, 1)
	list.AutomaticCanvasSize, list.CanvasSize, list.ScrollBarThickness = Enum.AutomaticSize.Y, UDim2.new(), 8
	list.Parent = win.body

	local y = 0
	local function section(title: string)
		local l = Kit.fitLabel(list, title, UDim2.new(1, -20, 0, 36), UDim2.fromOffset(10, y + 4), 28, Kit.COLORS.yellow)
		l.TextXAlignment = Enum.TextXAlignment.Left
		y += 48
	end

	-- card = { name, desc, robux, id, color, icon, owned, kind = "pass" | "product", extra = подпись }
	local function cards(items)
		for i, c in items do
			local col, row = (i - 1) % 3, (i - 1) // 3
			local tile = Kit.tile(list, c.color, UDim2.fromOffset(CARD_W, CARD_H), UDim2.fromOffset(10 + col * (CARD_W + GAP), y + row * (CARD_H + GAP)))
			Kit.fitLabel(tile, c.name, UDim2.new(1, -12, 0, 30), UDim2.fromOffset(6, 6), 24).ZIndex = 3
			Kit.icon(tile, c.icon, UDim2.fromOffset(54, 54), UDim2.fromOffset(8, 40)).ZIndex = 3
			local d = Kit.fitLabel(tile, c.desc, UDim2.new(1, -76, 0, 54), UDim2.fromOffset(68, 40), 16)
			d.TextWrapped, d.TextXAlignment, d.ZIndex = true, Enum.TextXAlignment.Left, 3
			local label, color
			if c.owned then
				label, color = "КУПЛЕНО", Kit.COLORS.blue
			elseif c.id <= 0 then
				label, color = "СКОРО", Kit.COLORS.grey
			else
				label, color = tostring(c.robux), Kit.COLORS.green
			end
			local b = Kit.button(tile, label, color, UDim2.new(1, -20, 0, 44), UDim2.new(0, 10, 1, -54), function()
				if c.owned or c.id <= 0 then
					return
				end
				if c.kind == "pass" then
					MarketplaceService:PromptGamePassPurchase(player, c.id)
				else
					MarketplaceService:PromptProductPurchase(player, c.id)
				end
			end)
			if not c.owned and c.id > 0 then
				Kit.icon(b, ROBUX, UDim2.fromOffset(30, 30), UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5)).ZIndex = 6
			end
			if c.extra then
				Kit.fitLabel(tile, c.extra, UDim2.new(1, -12, 0, 18), UDim2.fromOffset(6, 100), 16, Kit.COLORS.yellow).ZIndex = 3
			end
		end
		y += math.ceil(#items / 3) * (CARD_H + GAP) + 8
	end

	local function rebuild()
		for _, c in list:GetChildren() do
			c:Destroy()
		end
		y = 0
		section("Геймпассы")
		local passes = {}
		for _, key in cfg.PassOrder do
			local p = cfg.Passes[key]
			table.insert(passes, { name = p.name, desc = p.desc, robux = p.robux, id = p.id, color = Kit.COLORS.green, kind = "pass", owned = player:GetAttribute("Pass_" .. key) == true })
		end
		cards(passes)
		section("Монеты")
		local income = player:GetAttribute("Income") or 0
		local packs = {}
		for _, pack in cfg.Packs do
			table.insert(packs, {
				name = pack.name, desc = pack.minutes >= 60 and ("%d ч дохода витрин"):format(pack.minutes // 60) or ("%d мин дохода витрин"):format(pack.minutes),
				robux = pack.robux, id = pack.id, color = Kit.COLORS.yellow, kind = "product", icon = Kit.COIN, extra = Fmt.commas(Monetize.packCoins(pack, income)) .. " монет",
			})
		end
		cards(packs)
		section("Другое")
		local other = {}
		local p = cfg.Products
		if not player:GetAttribute("Starter") then
			table.insert(other, { name = p.starter.name, desc = p.starter.desc, robux = p.starter.robux, id = p.starter.id, color = Kit.COLORS.red, kind = "product" })
		end
		table.insert(other, { name = p.potion.name, desc = p.potion.desc, robux = p.potion.robux, id = p.potion.id, color = Kit.COLORS.purple, kind = "product" })
		for _, key in { "sure1", "sure2", "sure3", "extra" } do
			table.insert(other, { name = p[key].name, desc = p[key].desc, robux = p[key].robux, id = p[key].id, color = Kit.COLORS.blue, kind = "product" })
		end
		cards(other)
		list.CanvasSize = UDim2.fromOffset(0, y)
	end

	for _, name in { "Starter", "Income" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if win.root.Visible then
				rebuild()
			end
		end)
	end
	for _, key in cfg.PassOrder do
		player:GetAttributeChangedSignal("Pass_" .. key):Connect(function()
			if win.root.Visible then
				rebuild()
			end
		end)
	end
	local api = { win = win }
	function api.open()
		windows.show("passes")
		rebuild()
	end
	return api
end

return M
