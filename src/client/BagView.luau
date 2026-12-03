-- 3D-мешок (сетка + мусор из игры) по состоянию empty/full/tied. Меши грузятся один раз, дальше Clone.
-- build возвращает Model: PrimaryPart = сетка, pivot в центре мешка; все детали склеены WeldConstraint, не сталкиваются и не весят.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local cfg = require(Shared.Config.BagModels)
local models = require(Shared.Config.TrashModels)
local BagVisual = require(Shared.BagVisual)

local scaleOf = BagVisual.scaleByModel(require(Shared.Config.Loot))
local templates = {} -- [имя модели | "shell:"..ключ] = MeshPart | false
local loading = 0

local function load(key: string, meshId: string, tex: string)
	loading += 1
	task.spawn(function()
		local ok, mp = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(meshId))
		end)
		if ok then
			mp.TextureID = tex
			mp.Anchored, mp.CanCollide, mp.CanQuery, mp.CanTouch, mp.CastShadow, mp.Massless = false, false, false, false, false, true
		end
		templates[key] = if ok then mp else false
		loading -= 1
	end)
end

for key, s in cfg.Shells do
	load("shell:" .. key, s.mesh, cfg.Texture)
end
for _, st in cfg.States do
	for _, it in st.items do
		if templates[it[1]] == nil then
			templates[it[1]] = false -- помечаем, чтобы не грузить дважды
			load(it[1], models[it[1]].mesh, models[it[1]].tex)
		end
	end
end

local BagView = {}

-- Предметы открытого мешка снизу вверх: мешок наполняется от дна.
local fillOrder = table.clone(cfg.States.full.items)
table.sort(fillOrder, function(a, b)
	return a[3] < b[3]
end)
BagView.total = #fillOrder

function BagView.waitReady()
	while loading > 0 do
		task.wait()
	end
end

-- shown: сколько предметов лежит в открытом мешке (для tied мусор фиксирован, для empty 0).
function BagView.build(state: string, anchored: boolean, shown: number): Model?
	local st = cfg.States[state]
	local tpl = templates["shell:" .. st.shell]
	if not tpl then
		return nil
	end
	local U = cfg.Unit
	local sh = cfg.Shells[st.shell]
	local model = Instance.new("Model")
	model.Name = "Bag_" .. state
	local shell = tpl:Clone()
	local c = Vector3.new(sh.center[1], sh.center[2], sh.center[3]) * U
	shell.Size = Vector3.new(sh.size[1], sh.size[2], sh.size[3]) * U
	shell.CFrame = CFrame.new(c)
	shell.PivotOffset = CFrame.new(-c) -- pivot модели = центр мешка из Blender
	shell.Anchored = anchored
	shell.Parent = model
	model.PrimaryPart = shell
	local items = if state == "tied" then st.items elseif state == "full" then table.move(fillOrder, 1, shown, 1, {}) else {}
	for _, it in items do
		local t = templates[it[1]]
		if t then
			local p = t:Clone()
			local s = BagVisual.itemSize(cfg, models, scaleOf, it[1])
			p.Size = Vector3.new(s[1], s[2], s[3])
			-- it[5..13] = матрица поворота по строкам (r1..r9): столбцы = оси
			p.CFrame = CFrame.fromMatrix(
				Vector3.new(it[2], it[3], it[4]) * U,
				Vector3.new(it[5], it[8], it[11]),
				Vector3.new(it[6], it[9], it[12]),
				Vector3.new(it[7], it[10], it[13])
			)
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = shell, p
			w.Parent = p
			p.Parent = model
		end
	end
	return model
end

return BagView
