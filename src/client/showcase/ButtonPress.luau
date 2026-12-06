-- Кнопка кассы продавливается в пол, когда на неё наступают: сервер ставит атрибут PressAt, клиент опускает плиту и возвращает (локально, у всех одинаково).
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local M = {}

local TAG = "CashButton" -- как ShowcaseBuilder.TAG
local DEPTH = 0.3 -- студы вниз
local DOWN, UP = TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local function hook(button: BasePart)
	local rest = button.CFrame
	button:GetAttributeChangedSignal("PressAt"):Connect(function()
		local down = TweenService:Create(button, DOWN, { CFrame = rest - Vector3.new(0, DEPTH, 0) })
		down.Completed:Connect(function()
			TweenService:Create(button, UP, { CFrame = rest }):Play()
		end)
		down:Play()
	end)
end

function M.start()
	for _, b in CollectionService:GetTagged(TAG) do
		hook(b)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(hook)
end

return M
