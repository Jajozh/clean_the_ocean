-- Ассеты вещей: иконки окон и 3D-модели по качеству. Файл собирает tools/gen_item_assets.py из assets/items_manifest.json (загрузка в Roblox); не править руками.
-- models[key][q] = { mesh, color, size {x,y,z} в студах меша }; у вещи без записи в игре стоит значок ❌.
return {
	icons = {},
	models = {
		compass = {
			{ mesh = "rbxassetid://118447388998531", color = "rbxassetid://121487806472170", size = { 151.33, 190.34, 40.09 } },
			{ mesh = "rbxassetid://118447388998531", color = "rbxassetid://103740054993911", size = { 151.33, 190.34, 40.09 } },
			{ mesh = "rbxassetid://118447388998531", color = "rbxassetid://113331899647494", size = { 151.33, 190.34, 40.09 } },
			{ mesh = "rbxassetid://118447388998531", color = "rbxassetid://82213260814935", size = { 151.33, 190.34, 40.09 } },
			{ mesh = "rbxassetid://118447388998531", color = "rbxassetid://70520247425622", size = { 151.33, 190.34, 40.09 } },
		},
	},
}
