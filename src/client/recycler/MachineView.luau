-- Анимация перерабатывающей машины на клиенте: по смене атрибута корпуса RunAt (серверное время попадания мешка в лоток) дверца приёмника открывается и закрывается.
-- Время берём из серверных часов, поэтому все игроки видят одно и то же. Движение: Config/RecyclerAnim. Мешок отдельно не рисуется: он уже упал в лоток.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local anim = require(Shared.Config.RecyclerAnim)
local cfg = require(Shared.Config.Recycler)
local Recycler = require(Shared.Recycler)

local M = {}

local function shift(machine: BasePart, off: { number }): Vector3
	return machine.CFrame:VectorToWorldSpace(Vector3.new(off[1], off[2], off[3]))
end

local function hook(slot: Instance)
	local machine = slot:WaitForChild("Machine", 60)
	local door = slot:WaitForChild("MachineDoor", 60)
	if not (machine and door) then
		return
	end
	local restDoor = door.CFrame
	local duration = Recycler.duration(cfg)
	local conn: RBXScriptConnection?

	local function start()
		if conn then
			conn:Disconnect()
		end
		local runAt = machine:GetAttribute("RunAt")
		conn = RunService.RenderStepped:Connect(function()
			local t = workspace:GetServerTimeNow() - runAt
			door.CFrame = restDoor + shift(machine, Recycler.doorOffset(cfg, anim, t))
			if t >= duration then
				conn:Disconnect()
				conn = nil
			end
		end)
	end
	machine:GetAttributeChangedSignal("RunAt"):Connect(start)
end

function M.start()
	task.spawn(function()
		local bases = workspace:WaitForChild("Island"):WaitForChild("Bases")
		for _, base in bases:GetChildren() do
			local slot = base:WaitForChild("Recycler", 60)
			if slot then
				task.spawn(hook, slot)
			end
		end
	end)
end

return M
