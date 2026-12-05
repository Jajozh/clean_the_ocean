-- Полировочные машины: на слоте Polisher каждой базы стоит меш (Machine). Идемпотентно.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local cfg = require(ReplicatedStorage.Shared.Config.Polisher)
local MeshTemplate = require(script.Parent.MeshTemplate)

local M = {}

function M.build()
	local tpl = MeshTemplate.load(cfg.mesh, cfg.tex, cfg.Size)
	if not tpl then
		return
	end
	local shift = Vector3.new(table.unpack(cfg.Offset))
	for _, slot in MeshTemplate.slots("Polisher") do
		if not slot:FindFirstChild("Machine") then
			MeshTemplate.placeOnSlot(slot, tpl, "Machine", cfg.Yaw, shift)
		end
	end
end

-- Полировочная машина базы игрока (базу выдаёт services/Bases, атрибут BaseIndex).
function M.machineFor(player: Player): BasePart?
	local island = workspace:FindFirstChild("Island")
	local base = island and island:FindFirstChild("Bases") and island.Bases:FindFirstChild("Base" .. (player:GetAttribute("BaseIndex") or 1))
	local slot = base and base:FindFirstChild("Polisher")
	return slot and slot:FindFirstChild("Machine")
end

return M
