-- Подсказки, открывающие окна: прилавок здания «Улучшения» → окно улучшений, «Магазин» → магазин за Robux, полировочная машина базы → полировка.
-- Окно открывает клиент по remote Open. Идемпотентно (подсказка уже есть, пропускаем).
local M = {}

local function prompt(part: BasePart, object: string, action: string, kind: string, open: RemoteEvent, onlyOwner: boolean)
	if part:FindFirstChildOfClass("ProximityPrompt") then
		return
	end
	local p = Instance.new("ProximityPrompt")
	p.ObjectText, p.ActionText = object, action
	p.KeyboardKeyCode = Enum.KeyCode.F
	p.MaxActivationDistance = 10
	p.RequiresLineOfSight = false
	p.Parent = part
	p.Triggered:Connect(function(player: Player)
		local base = part:GetAttribute("BaseIndex")
		if onlyOwner and base and base ~= player:GetAttribute("BaseIndex") then
			return -- чужую машину не открыть
		end
		open:FireClient(player, kind)
	end)
end

function M.build(open: RemoteEvent)
	local island = workspace:FindFirstChild("Island")
	local hub = island and island:FindFirstChild("Hub")
	for _, building in if hub then hub:GetChildren() else {} do
		local counter = building:FindFirstChild("Counter")
		if counter and building.Name == "Upgrades" then
			prompt(counter, "Улучшения", "Открыть", "upgrades", open, false)
		elseif counter and building.Name == "Shop" then
			prompt(counter, "Магазин", "Открыть", "passes", open, false)
		end
	end
	for _, base in if island then island.Bases:GetChildren() else {} do
		local slot = base:FindFirstChild("Polisher")
		local machine = slot and slot:FindFirstChild("Machine")
		if machine then
			machine:SetAttribute("BaseIndex", tonumber(string.match(base.Name, "%d+")))
			prompt(machine, "Полировка", "Открыть", "polish", open, true)
		end
	end
end

return M
