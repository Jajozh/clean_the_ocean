-- Вещи на подиумах всех баз медленно крутятся (их ставит сервер и помечает тегом ShelfItem); окна и HUD строит ui/Windows.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Windows = require(script.Parent.Parent.ui.Windows)
local spin = require(ReplicatedStorage:WaitForChild("Shared").Config.Showcase).Spin

local M = {}

function M.start()
	local items: { [BasePart]: Vector3 } = {}
	local function add(part: Instance)
		if part:IsA("BasePart") then
			items[part] = part.Position
		end
	end
	CollectionService:GetInstanceAddedSignal("ShelfItem"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("ShelfItem"):Connect(function(part)
		items[part] = nil
	end)
	for _, part in CollectionService:GetTagged("ShelfItem") do
		add(part)
	end
	RunService.RenderStepped:Connect(function()
		local angle = os.clock() * spin
		for part, pos in items do
			if part.Parent then
				part.CFrame = CFrame.new(pos) * CFrame.Angles(0, angle, 0)
			end
		end
	end)
	Windows.start()
end

return M
