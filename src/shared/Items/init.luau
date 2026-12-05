-- Вещи без Roblox API: каталог, выбор вещи редкости, запись предмета { k ключ, r редкость, q качество 1..5, tries, ups, streak (полировка) } и её строка для сохранения.
local catalog = require("@self/Config")
local assets = require("@self/Assets")
local Economy = require("./Economy")

local Items = {}

Items.MAX_LIST = 600 -- потолок списка вещей в записи: защита от раздутого DataStore

local byKey = {}
for _, it in catalog do
	byKey[it.key] = it
end

function Items.all()
	return catalog
end

function Items.get(key: string)
	return byKey[key]
end

-- Вещь редкости rarity по броску roll: все пять равновероятны.
function Items.pick(cfg, rarity: number, roll: number)
	local same = {}
	for _, it in catalog do
		if it.rarity == rarity then
			table.insert(same, it)
		end
	end
	return same[Economy.itemRoll(roll)]
end

-- Иконка вещи для окон (nil, пока не загружена: на её месте рисуется ❌).
function Items.icon(key: string): string?
	return assets.icons[key]
end

-- Модель вещи качества q: ({ mesh, color, size } или nil, своя ли она). Нет модели этого качества: берётся качество 1, а показ затемняет её (Items.tint).
function Items.model(key: string, q: number)
	local byQuality = assets.models[key]
	if not byQuality then
		return nil, false
	end
	return byQuality[q] or byQuality[1], byQuality[q] ~= nil
end

-- Оттенок модели качества q, когда своей модели нет: чем хуже качество, тем темнее и «ржавее» (множитель цвета текстуры, 0..1).
local TINTS = { { 1, 1, 1 }, { 0.93, 0.92, 0.9 }, { 0.82, 0.78, 0.72 }, { 0.72, 0.6, 0.5 }, { 0.55, 0.5, 0.42 } }
function Items.tint(q: number): { number }
	return TINTS[q] or TINTS[1]
end

function Items.new(key: string, q: number)
	return { k = key, r = byKey[key].rarity, q = q, tries = 0, ups = 0, streak = 0 }
end

-- Для полировки и доходов запись совместима с Polish (поля r, q, tries, ups, streak).
function Items.income(cfg, rec): number
	return Economy.itemIncome(cfg, rec.r, rec.q)
end

function Items.sell(cfg, rec): number
	return Economy.sellPrice(cfg, rec.r, rec.q)
end

-- «Корона (Новый)» для уведомлений и карточек.
function Items.label(cfg, rec): string
	return ("%s (%s)"):format(byKey[rec.k].name, cfg.Quality.Names[rec.q])
end

function Items.encode(rec): string
	return ("%s:%d:%d:%d:%d"):format(rec.k, rec.q, rec.tries, rec.ups, rec.streak)
end

-- Строка → запись; nil для мусора (чужая вещь, качество вне 1..5, лишние части). Короткая "ключ:качество" читается как предмет без полировок.
function Items.decode(s: any)
	if typeof(s) ~= "string" then
		return nil
	end
	local parts = string.split(s, ":")
	if #parts ~= 2 and #parts ~= 5 then
		return nil
	end
	local it = byKey[parts[1]]
	local q, tries, ups, streak = tonumber(parts[2]), tonumber(parts[3] or "0"), tonumber(parts[4] or "0"), tonumber(parts[5] or "0")
	if not (it and q and tries and ups and streak) then
		return nil
	end
	if q ~= math.floor(q) or q < 1 or q > 5 or tries ~= math.floor(tries) or tries < 0 or tries > 3 then
		return nil
	end
	if ups ~= math.floor(ups) or ups < 0 or ups > 2 or streak ~= math.floor(streak) or streak < 0 or streak > 99 then
		return nil
	end
	return { k = it.key, r = it.rarity, q = q, tries = tries, ups = ups, streak = streak }
end

function Items.encodeList(list): string
	local parts = {}
	for i, rec in list do
		if i > Items.MAX_LIST then
			break
		end
		table.insert(parts, Items.encode(rec))
	end
	return table.concat(parts, ";")
end

function Items.decodeList(s: any)
	local out = {}
	if typeof(s) ~= "string" then
		return out
	end
	for part in string.gmatch(s, "[^;]+") do
		local rec = Items.decode(part)
		if rec and #out < Items.MAX_LIST then
			table.insert(out, rec)
		end
	end
	return out
end

return Items
