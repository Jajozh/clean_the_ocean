-- HUD: кнопки-иконки окон вверху по центру (рюкзак, индекс, улучшения, магазин).
local Kit = require(script.Parent.Kit)

local M = {}

local BUTTONS = {
	{ "РЮКЗАК", "backpack", nil }, -- иконка: картинка из roachanomics или nil (тогда X)
	{ "ИНДЕКС", "index", nil },
	{ "УЛУЧШЕНИЯ", "upgrades", nil },
	{ "МАГАЗИН", "passes", "rbxassetid://86304306867986" }, -- значок Shop из roachanomics
}

function M.new(gui: ScreenGui, windows)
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
