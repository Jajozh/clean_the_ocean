-- Вид мешка в руках по наполнению и размеры мусора внутри мешка. Без Roblox API.
local BagVisual = {}

-- empty: 0 мусора; tied: полный (завязан); full: всё между.
function BagVisual.stateFor(count: number, size: number): string
	if count <= 0 then
		return "empty"
	elseif count >= size then
		return "tied"
	end
	return "full"
end

-- Сколько предметов из набора «полного мешка» (total штук, снизу вверх) показать при count из size: мешок наполняется с каждым подобранным.
function BagVisual.shownItems(count: number, size: number, total: number): number
	if count <= 0 then
		return 0
	end
	return math.min(total, math.max(1, math.floor(count / size * total + 0.5)))
end

-- Масштаб предмета по имени модели: берём scale его типа из Config/Loot.
function BagVisual.scaleByModel(lootCfg): { [string]: number }
	local out = {}
	for _, t in lootCfg.Types do
		for _, name in t.models do
			out[name] = t.scale
		end
	end
	return out
end

-- Размер предмета в мешке (студы, оси Roblox): размер модели * scale типа * MPerStud * Unit.
function BagVisual.itemSize(bagCfg, models, scaleByModel, name: string): { number }
	local k = scaleByModel[name] * bagCfg.MPerStud * bagCfg.Unit
	local s = models[name].size
	return { s[1] * k, s[2] * k, s[3] * k }
end

return BagVisual
