-- Сразу при входе грузим картинки воксельных кубиков гор (MaterialVariant IslandVoxel: цвет и выпуклость),
-- чтобы выпуклость не появлялась с задержкой. Остальным скриптам не мешает: ждёт только себя.
-- Скрипты игры не могут читать ColorMap/NormalMap у MaterialVariant, поэтому id берём из Config/IslandTextures.
-- Голые id PreloadAsync не грузит (Failure), а через ImageLabel грузит (Success).
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local tex = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("IslandTextures"))

local holders = {}
for _, id in { tex.voxel, tex.voxelNormal } do
	if type(id) == "string" and id ~= "" then
		local img = Instance.new("ImageLabel")
		img.Image = id
		table.insert(holders, img)
	end
end
ContentProvider:PreloadAsync(holders)
for _, img in holders do
	img:Destroy()
end
