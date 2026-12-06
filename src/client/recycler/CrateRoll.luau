-- Плавный выезд коробки: сервер кладёт коробку у выхода машины с атрибутами RollTo (куда), RollAt (серверное время начала), RollTime.
-- Клиент двигает её сам каждый кадр по серверным часам (серверный твин дёргался бы на частоте репликации); в конце сервер ставит её на то же место.
local RunService = game:GetService("RunService")

local M = {}

local function roll(box: BasePart)
	local to, at, duration = box:GetAttribute("RollTo"), box:GetAttribute("RollAt"), box:GetAttribute("RollTime")
	if not (to and at and duration) then
		return
	end
	local from = box.CFrame
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if not box.Parent then
			conn:Disconnect()
			return
		end
		local a = math.clamp((workspace:GetServerTimeNow() - at) / duration, 0, 1)
		box.CFrame = from:Lerp(to, a * a * (3 - 2 * a)) -- плавный разгон и торможение по прямой
		if a >= 1 then
			conn:Disconnect()
		end
	end)
end

function M.start()
	task.spawn(function()
		local crates = workspace:WaitForChild("Crates")
		crates.ChildAdded:Connect(function(box)
			if box:IsA("BasePart") then
				task.defer(roll, box) -- атрибуты ставятся до Parent, к этому моменту уже пришли
			end
		end)
	end)
end

return M
