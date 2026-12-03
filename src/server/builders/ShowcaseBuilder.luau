-- Подиумы на базах: меш подиума на каждом слоте Showcase (остров строится заранее, здесь только дорисовка при запуске).
-- Идемпотентно: слот, на котором подиум уже есть, пропускается. У подиума подсказка «Поставить»: меню открывает клиент.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local cfg = require(ReplicatedStorage.Shared.Config.Showcase)
local Showcase = require(ReplicatedStorage.Shared.Showcase)
local MeshTemplate = require(script.Parent.MeshTemplate)

local M = {}

local function addPrompt(podium: MeshPart)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Подиум"
	prompt.ActionText = "Поставить"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = podium
end

function M.build()
	local tpl = MeshTemplate.load(cfg.Podium.mesh, cfg.Podium.tex, Showcase.podiumSize(cfg))
	if not tpl then
		return
	end
	for _, slot in MeshTemplate.slots("Showcase") do
		if not slot:FindFirstChild("Podium") then
			addPrompt(MeshTemplate.placeOnSlot(slot, tpl, "Podium"))
		end
	end
end

-- Подиум базы игрока (слот Showcase1): базу выдаёт services/Bases (атрибут BaseIndex), без неё берётся база 1.
function M.podiumFor(player: Player): BasePart?
	local island = workspace:FindFirstChild("Island")
	local base = island and island:FindFirstChild("Bases") and island.Bases:FindFirstChild("Base" .. (player:GetAttribute("BaseIndex") or 1))
	local slot = base and base:FindFirstChild("Showcase1")
	return slot and slot:FindFirstChild("Podium")
end

return M
