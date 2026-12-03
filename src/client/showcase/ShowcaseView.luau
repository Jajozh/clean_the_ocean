-- Редкая находка игрока на подиуме его базы: вещь стоит над подиумом и медленно крутится; ступень износа = текстура.
-- Что показывать, говорит сервер атрибутом игрока ShowcaseItem ("compass:3"); пока на базе одна точка показа: слот Showcase1 базы 1.
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local cfg = require(Shared.Config.Showcase)
local Quality = require(Shared.Quality)
local Showcase = require(Shared.Showcase)
local ownBase = require(script.Parent.Parent.OwnBase)

local M = {}

local ATTR = "ShowcaseItem"

local function buildItem(): MeshPart?
	local ok, item = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(cfg.Compass.mesh))
	end)
	if not ok then
		warn("[showcase] compass mesh failed: " .. tostring(item))
		return nil
	end
	local s = Showcase.itemSize(cfg)
	item.Size = Vector3.new(s[1], s[2], s[3])
	item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch, item.CastShadow = true, false, false, false, true
	return item
end

function M.start()
	local player = Players.LocalPlayer
	task.spawn(function()
		local island = workspace:WaitForChild("Island")
		local slot = island:WaitForChild("Bases"):WaitForChild("Base" .. ownBase(player)):WaitForChild("Showcase1")
		local podium = slot:WaitForChild("Podium", 60) -- его дорисовывает сервер при запуске
		local item = buildItem()
		if not (podium and item) then
			return
		end
		item.Name = "ShowcaseItem"
		local offset = Showcase.itemOffsetY(cfg)

		local function refresh()
			local name, q = Quality.decode(player:GetAttribute(ATTR) or "")
			if name == "compass" then
				item.TextureID = cfg.Compass.Textures[q]
				item.Parent = slot
			else
				item.Parent = nil
			end
		end
		player:GetAttributeChangedSignal(ATTR):Connect(refresh)
		refresh()

		RunService.RenderStepped:Connect(function()
			if item.Parent then
				item.CFrame = podium.CFrame * CFrame.new(0, offset, 0) * CFrame.Angles(0, os.clock() * cfg.Spin, 0)
			end
		end)
	end)
end

return M
