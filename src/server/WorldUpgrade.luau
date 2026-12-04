-- Обновление мира в плейсе до версии кода. Рельеф (Terrain) и декор дна лежат в файле плейса, а он не в git: после пулла у
-- коллеги новый код, но старая пещера. Поэтому сервер при запуске сравнивает версию мира в плейсе (атрибут WorldVersion на
-- Terrain) с VERSION и, если она старее, пересобирает изменённое тем же кодом и в том же порядке, что и у нас в Studio.
-- Изменения в Play не сохраняются в файл: пока плейс не пересобран и не сохранён в Edit, это повторяется при каждом запуске (~10 с).
-- Меняешь рельеф или декор, который строится из кода, — подними VERSION и допиши шаги в upgrade.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")

local VERSION = 1
-- Версия 1 (ветка feat/cave-rocks): природная пещера в 1.5 раза больше, вход-щель, задний борт ямы, песок наверху, без висящих
-- кусков; океан у ямы (песчаные склоны) переписан с OCEAN_FROM_Z, пещера с CAVE_FROM_Z; декор дна с растениями пещеры;
-- убрана невидимая стена SwimSouth (из воды полки 1 можно уплыть на глубину).
local OCEAN_FROM_Z, CAVE_FROM_Z = 1380, 1630

local function upgrade(terrain: Terrain)
	local island = workspace:FindFirstChild("Island")
	if island then
		for _, d in island:GetDescendants() do
			if d.Name == "SwimSouth" and d:IsA("BasePart") then
				d:Destroy()
			end
		end
	end
	require(Shared.OceanBuilder).terrain(terrain, OCEAN_FROM_Z)
	require(Shared.CaveBuilder)(terrain, true, CAVE_FROM_Z)
	require(Shared.SeafloorBuilder).build()
end

-- Возвращает true, если мир пересобирался.
return function(): boolean
	local terrain = workspace.Terrain
	if (terrain:GetAttribute("WorldVersion") or 0) >= VERSION then
		return false
	end
	local t = os.clock()
	upgrade(terrain)
	terrain:SetAttribute("WorldVersion", VERSION)
	print(("[WorldUpgrade] мир обновлён до версии %d за %.1f с"):format(VERSION, os.clock() - t))
	return true
end
