-- Вид витрин: надпись над подиумом и кнопкой кассы, вещь на подиуме (модель или ❌, пока модели нет). Всё серверное, чтобы базы друг друга видели все игроки.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Items = require(Shared.Items)
local econ = require(Shared.Economy.Config)
local Fmt = require(Shared.Fmt)
local MeshTemplate = require(script.Parent.MeshTemplate)

local M = {}

local ITEM_HEIGHT, ITEM_WIDTH = 3.2, 3.8 -- студы: вещь на подиуме влезает в эту высоту и ширину
local GAP = 0.4
local COLORS = { Color3.fromRGB(190, 190, 200), Color3.fromRGB(110, 210, 110), Color3.fromRGB(90, 160, 240), Color3.fromRGB(180, 110, 240), Color3.fromRGB(255, 190, 70), Color3.fromRGB(255, 90, 110) }

M.TAG = "ShelfItem" -- клиент крутит все вещи с этим тегом

local templates = {}

local function label(adornee: BasePart, name: string, offsetY: number): TextLabel
	local gui = adornee:FindFirstChild(name)
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Name = name
		gui.Size = UDim2.fromOffset(220, 64)
		gui.StudsOffset = Vector3.new(0, offsetY, 0)
		gui.MaxDistance = 90
		gui.AlwaysOnTop = false
		gui.Adornee = adornee
		local l = Instance.new("TextLabel")
		l.Name = "Text"
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.TextColor3 = Color3.new(1, 1, 1)
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Parent = l
		l.Parent = gui
		gui.Parent = adornee
	end
	return gui.Text
end

-- Вещь на подиуме: убрать прежнюю и поставить rec (запись Items) или ничего.
function M.setItem(podium: BasePart, rec)
	local holder = podium.Parent
	local name = "Item_" .. podium.Name
	local old = holder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	if not rec then
		return
	end
	local top = podium.Position.Y + podium.Size.Y / 2
	local model, own = Items.model(rec.k, rec.q)
	local part: BasePart
	if model then
		local key = model.mesh .. model.color
		local s = model.size
		local k = math.min(ITEM_HEIGHT / s[2], ITEM_WIDTH / math.max(s[1], s[3]))
		local size = { s[1] * k, s[2] * k, s[3] * k }
		templates[key] = templates[key] or MeshTemplate.load(model.mesh, model.color, size)
		local tpl = templates[key]
		if tpl then
			part = tpl:Clone()
			part.Size = Vector3.new(size[1], size[2], size[3])
			local t = if own then { 1, 1, 1 } else Items.tint(rec.q) -- своей модели этого качества нет: затемняем модель качества 1
			part.Color = Color3.new(t[1], t[2], t[3])
		end
	end
	if not part then -- модели нет: значок ❌ над подиумом
		part = Instance.new("Part")
		part.Size = Vector3.new(2.4, 2.4, 2.4)
		part.Transparency = 1
		local l = label(part, "Missing", 0)
		l.Text = "❌"
	end
	part.Name = name
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Position = Vector3.new(podium.Position.X, top + GAP + part.Size.Y / 2, podium.Position.Z)
	part:SetAttribute("Rarity", rec.r)
	part.Parent = holder
	CollectionService:AddTag(part, M.TAG)
end

-- view.state: "locked" (замок), "buyable" (следующая к покупке), "owned"; у owned: item запись или nil, income монет/мин.
function M.podium(podium: BasePart, view)
	local text = label(podium, "Label", podium.Size.Y / 2 + 5.5)
	if view.state == "owned" then
		podium.Transparency = 0
		if view.item then
			text.Text = ("%s\n%s/мин"):format(Items.get(view.item.k).name, Fmt.short(view.income))
			text.TextColor3 = COLORS[view.item.r]
		else
			text.Text = "Пусто"
			text.TextColor3 = Color3.new(1, 1, 1)
		end
	elseif view.state == "buyable" then
		podium.Transparency = 0.5
		text.Text = "Купить: " .. Fmt.commas(view.price)
		text.TextColor3 = Color3.fromRGB(255, 220, 90)
	else
		podium.Transparency = 0.8
		text.Text = if view.price then "🔒 " .. Fmt.commas(view.price) else "🔒"
		text.TextColor3 = Color3.new(1, 1, 1)
	end
	local prompt = podium:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Enabled = view.state ~= "locked"
		prompt.ActionText = if view.state == "owned" then (if view.item then "Заменить" else "Поставить") else "Купить"
	end
end

-- Надпись кассы на кнопке: сколько накоплено из лимита; пустая витрина и закрытая не показывают.
function M.button(button: BasePart, view)
	local text = label(button, "Label", 3)
	if view.state ~= "owned" or not view.item then
		text.Text = ""
		return
	end
	text.TextColor3 = if view.cash >= view.cap - 0.5 then Color3.fromRGB(255, 120, 90) else Color3.fromRGB(255, 225, 100)
	text.Text = if view.cash >= view.cap - 0.5 then "Касса полна!" else ("%s / %s"):format(Fmt.short(view.cash), Fmt.short(view.cap))
	local prompt = button:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Enabled = view.cash >= 1
	end
end

M.econ = econ
return M
