-- Загружено tools/make_textures.py через MCP upload_image (приватные ассеты аккаунта пользователя).
return {
	grass = "rbxassetid://132038777806627",
	dirt = "rbxassetid://121196236560213",
	sand = "rbxassetid://130841158157434",
	-- Картинки кубиков гор для предзагрузки (client/PreloadVoxel): скрипты игры не могут читать их из MaterialVariant.
	-- Должны совпадать с ColorMap и NormalMap в src/materials/IslandVoxel.model.json.
	voxel = "rbxassetid://77871268414577",
	voxelNormal = "rbxassetid://91350985047562",
}
