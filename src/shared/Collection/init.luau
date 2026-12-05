-- Индекс вещей (коллекция) без Roblox API. dex = { ключ вещи → лучшее качество 1..5, когда-либо выпавшее }.
local Items = require("./Items")

local Collection = {}

-- Все вещи каталога по порядку; best = лучшее выпавшее качество или nil (не найдена).
function Collection.entries(dex)
	local out = {}
	for _, it in Items.all() do
		table.insert(out, { key = it.key, name = it.name, rarity = it.rarity, best = dex[it.key] })
	end
	return out
end

-- Сколько найдено всего и по каждой редкости (have из total, complete = собраны все).
function Collection.progress(dex)
	local per, have, total = {}, 0, 0
	for _, e in Collection.entries(dex) do
		local r = per[e.rarity] or { have = 0, total = 0, complete = false }
		per[e.rarity] = r
		r.total += 1
		total += 1
		if e.best then
			r.have += 1
			have += 1
		end
	end
	for _, r in per do
		r.complete = r.have == r.total
	end
	return { have = have, total = total, perRarity = per }
end

-- Прибавка к доходу витрин: RarityBonus за каждую полностью собранную редкость.
function Collection.bonus(cfg, dex): number
	local done = 0
	for _, r in Collection.progress(dex).perRarity do
		if r.complete then
			done += 1
		end
	end
	return done * cfg.Collection.RarityBonus
end

-- Атрибут игрока Dex ("ключ:качество,…") → dex; чужие ключи и качество вне 1..5 отбрасываются.
function Collection.decode(s: any)
	local dex = {}
	if typeof(s) ~= "string" then
		return dex
	end
	for key, q in string.gmatch(s, "([%l_]+):(%d)") do
		local n = tonumber(q)
		if Items.get(key) and n and n >= 1 and n <= 5 then
			dex[key] = n
		end
	end
	return dex
end

return Collection
