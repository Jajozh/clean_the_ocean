-- Шаблон MeshPart из ассетов (меш + текстура) нужного размера в студах: меш подгружается один раз, дальше :Clone().
local AssetService = game:GetService("AssetService")

local M = {}

function M.load(mesh: string, tex: string, size: { number }): MeshPart?
	local ok, mp = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(mesh))
	end)
	if not ok then
		warn("[builders] mesh " .. mesh .. " failed: " .. tostring(mp))
		return nil
	end
	mp.TextureID = tex
	mp.Anchored = true
	mp.Size = Vector3.new(size[1], size[2], size[3])
	return mp
end

-- Вещь встаёт на землю под слотом (центр слота по x и z), повёрнута как слот (плюс yaw, радианы; offset сдвигает от центра слота в осях слота); плита слота прячется (она только метка места).
function M.placeOnSlot(slot: BasePart, tpl: MeshPart, name: string, yaw: number?, offset: Vector3?): MeshPart
	local part = tpl:Clone()
	part.Name = name
	local ground = slot.Position.Y - slot.Size.Y / 2
	local shift = slot.CFrame:VectorToWorldSpace(offset or Vector3.zero)
	part.CFrame = CFrame.new(slot.Position.X + shift.X, ground + part.Size.Y / 2, slot.Position.Z + shift.Z) * (slot.CFrame - slot.Position) * CFrame.Angles(0, yaw or 0, 0)
	part.Parent = slot
	slot.Transparency = 1
	slot.CanCollide = false
	for _, d in slot:GetChildren() do
		if d:IsA("SurfaceGui") then
			d:Destroy()
		end
	end
	return part
end

-- Слоты базы нужного типа (SlotType) на всех базах острова.
function M.slots(slotType: string): { BasePart }
	local out = {}
	local bases = workspace:FindFirstChild("Island") and workspace.Island:FindFirstChild("Bases")
	for _, base in if bases then bases:GetChildren() else {} do
		for _, slot in base:GetChildren() do
			if slot:GetAttribute("SlotType") == slotType then
				table.insert(out, slot)
			end
		end
	end
	return out
end

return M
