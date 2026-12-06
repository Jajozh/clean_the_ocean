-- Перерабатывающие машины: на слоте Recycler каждой базы корпус (Machine) и дверца приёмника (MachineDoor); дверца движется на клиентах.
-- Идемпотентно. Точки приёма и выхода считаются от положения корпуса.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local cfg = require(ReplicatedStorage.Shared.Config.Recycler)
local Recycler = require(ReplicatedStorage.Shared.Recycler)
local MeshTemplate = require(script.Parent.MeshTemplate)

local M = {}

local function load(name: string): MeshPart?
	return MeshTemplate.load(cfg.Parts[name].mesh, cfg.tex, Recycler.partSize(cfg, name))
end

function M.build()
	local body, door = load("Body"), load("Door")
	if not (body and door) then
		return
	end
	local shift = Vector3.new(table.unpack(cfg.Offset))
	for _, slot in MeshTemplate.slots("Recycler") do
		if not slot:FindFirstChild("Machine") then
			local machine = MeshTemplate.placeOnSlot(slot, body, "Machine", cfg.Yaw, shift)
			local lid = door:Clone()
			lid.Name = "MachineDoor"
			local o = Recycler.partOffset(cfg, "Door")
			lid.CFrame = machine.CFrame * CFrame.new(o[1], o[2], o[3])
			lid.CanCollide = false
			lid.Parent = slot
		end
	end
end

local function world(machine: BasePart, p: { number }): Vector3
	return machine.CFrame:PointToWorldSpace(Vector3.new(p[1], p[2], p[3]))
end

-- Машина базы игрока (её корпус): базу выдаёт services/Bases (атрибут BaseIndex), без неё берётся база 1.
function M.machineFor(player: Player): BasePart?
	local island = workspace:FindFirstChild("Island")
	local base = island and island:FindFirstChild("Bases") and island.Bases:FindFirstChild("Base" .. (player:GetAttribute("BaseIndex") or 1))
	local slot = base and base:FindFirstChild("Recycler")
	return slot and slot:FindFirstChild("Machine")
end

function M.intake(machine: BasePart): Vector3
	return world(machine, Recycler.intake(cfg))
end

function M.output(machine: BasePart): Vector3
	return world(machine, Recycler.output(cfg))
end

-- Верх стола у выхода коробки: луч сверху вниз по мешу корпуса в точке выхода коробки; нет попадания: высота точки Output.
function M.tableY(machine: BasePart): number
	local o = M.output(machine)
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { machine }
	local hit = workspace:Raycast(o + Vector3.new(0, 10, 0), Vector3.new(0, -20, 0), params)
	return if hit then hit.Position.Y else o.Y
end

function M.exit(machine: BasePart): Vector3
	return world(machine, Recycler.exit(cfg))
end

return M
