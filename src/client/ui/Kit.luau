-- Набор для окон в стиле roachanomics: шрифт Fredoka заглавными с чёрной обводкой, тёмные квадратные рамки (9 px), цветные плитки с шахматкой, красная кнопка X.
-- Иконки: картинка или значок X, пока её нет. Звук клика на всех кнопках.
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiScale = require(ReplicatedStorage:WaitForChild("Shared").UiScale)

local Kit = {}

Kit.DARK = Color3.fromRGB(26, 28, 40)
Kit.CHECKER = "rbxassetid://117288373759580" -- та же шахматка, что в roachanomics
Kit.CLICK = "rbxassetid://15675032796"
Kit.COIN = "rbxassetid://115656995271022"
Kit.COLORS = {
	green = Color3.fromRGB(110, 200, 110),
	yellow = Color3.fromRGB(236, 200, 90),
	blue = Color3.fromRGB(90, 160, 235),
	purple = Color3.fromRGB(176, 112, 232),
	red = Color3.fromRGB(226, 80, 80),
	grey = Color3.fromRGB(150, 154, 170),
}
-- цвет плитки по редкости 1..6 (Common..Mythic)
Kit.RARITY = { Kit.COLORS.grey, Kit.COLORS.green, Kit.COLORS.blue, Kit.COLORS.purple, Kit.COLORS.yellow, Kit.COLORS.red }
Kit.RARITY_NAMES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }

function Kit.click()
	local s = Instance.new("Sound")
	s.SoundId, s.Volume = Kit.CLICK, 0.5
	s.Parent = SoundService
	s:Play()
	task.delay(1, s.Destroy, s)
end

local function stroke(parent: Instance, thickness: number, color: Color3?, miter: boolean?)
	local s = Instance.new("UIStroke")
	s.Thickness, s.Color = thickness, color or Color3.new(0, 0, 0)
	s.LineJoinMode = if miter then Enum.LineJoinMode.Miter else Enum.LineJoinMode.Round
	s.Parent = parent
	return s
end

-- Надпись Fredoka заглавными с чёрной обводкой.
function Kit.label(parent: Instance, text: string, size: UDim2, pos: UDim2, textSize: number, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Size, l.Position = 1, size, pos
	l.Text, l.TextSize, l.Font = string.upper(text), textSize, Enum.Font.FredokaOne
	l.TextColor3 = color or Color3.new(1, 1, 1)
	stroke(l, math.max(2, textSize / 12))
	l.Parent = parent
	return l
end

-- Надпись, сама подгоняющая размер под рамку (не больше maxSize).
function Kit.fitLabel(parent: Instance, text: string, size: UDim2, pos: UDim2, maxSize: number, color: Color3?): TextLabel
	local l = Kit.label(parent, text, size, pos, maxSize, color)
	l.TextScaled = true
	local lim = Instance.new("UITextSizeConstraint")
	lim.MaxTextSize = maxSize
	lim.Parent = l
	return l
end

-- Цветная плитка: заливка с градиентом, тёмная обводка, светлая шахматка.
function Kit.tile(parent: Instance, color: Color3, size: UDim2, pos: UDim2?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3, f.BorderSizePixel, f.Size, f.Position = color, 0, size, pos or UDim2.new()
	f.ClipsDescendants = true
	stroke(f, 6, Kit.DARK, true).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local shade = Instance.new("UIGradient")
	shade.Color, shade.Rotation = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(176, 176, 190)), 90
	shade.Parent = f
	local tiles = Instance.new("ImageLabel")
	tiles.BackgroundTransparency, tiles.BorderSizePixel, tiles.Size = 1, 0, UDim2.fromScale(1, 1)
	tiles.Image, tiles.ImageTransparency, tiles.ScaleType, tiles.ResampleMode = Kit.CHECKER, 0.8, Enum.ScaleType.Tile, Enum.ResamplerMode.Pixelated
	tiles.TileSize = UDim2.fromOffset(58, 58)
	tiles.ZIndex = 1
	tiles.Parent = f
	f.Parent = parent
	return f
end

-- Иконка: картинка или X, пока её нет.
function Kit.icon(parent: Instance, id: string?, size: UDim2, pos: UDim2?, anchor: Vector2?): GuiObject
	local obj: GuiObject
	if id then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency, img.Image, img.ScaleType = 1, id, Enum.ScaleType.Fit
		obj = img
	else
		local x = Kit.fitLabel(parent, "X", size, pos or UDim2.new(), 60, Color3.fromRGB(255, 90, 90))
		x.AnchorPoint = anchor or Vector2.zero
		x.Name = "Missing"
		return x
	end
	obj.Size, obj.Position, obj.AnchorPoint = size, pos or UDim2.new(), anchor or Vector2.zero
	obj.Parent = parent
	return obj
end

-- Кнопка: цветная плитка с подписью; onClick зовётся по нажатию. Возвращает плитку (у неё TextButton "Hit" и надпись "Label").
function Kit.button(parent: Instance, text: string, color: Color3, size: UDim2, pos: UDim2?, onClick: (() -> ())?): Frame
	local f = Kit.tile(parent, color, size, pos)
	local label = Kit.fitLabel(f, text, UDim2.new(1, -12, 1, -8), UDim2.fromOffset(6, 4), 26)
	label.Name = "Label"
	label.ZIndex = 3
	local hit = Instance.new("TextButton")
	hit.Name, hit.BackgroundTransparency, hit.Text, hit.Size, hit.ZIndex = "Hit", 1, "", UDim2.fromScale(1, 1), 5
	hit.Parent = f
	hit.Activated:Connect(function()
		Kit.click()
		if onClick then
			onClick()
		end
	end)
	return f
end

-- Кнопка-иконка без рамки, как значки справа в roachanomics: картинка (или X, пока её нет) и подпись снизу;
-- при наведении растёт до 1.1, при нажатии сжимается до 0.9 (UIScale, твин 0.12 / 0.06 с). Возвращает TextButton.
function Kit.iconButton(parent: Instance, id: string?, caption: string, pos: UDim2, onClick: (() -> ())?): TextButton
	local b = Instance.new("TextButton")
	b.Name, b.BackgroundTransparency, b.Text = caption, 1, ""
	b.AnchorPoint, b.Position, b.Size = Vector2.new(0.5, 0), pos, UDim2.fromOffset(110, 100)
	b.Parent = parent
	local pic = Kit.icon(b, id, UDim2.fromOffset(80, 70), UDim2.new(0.5, 0, 0, 0), Vector2.new(0.5, 0))
	pic.ZIndex = 2
	local cap = Kit.fitLabel(b, caption, UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 66), 24)
	cap.ZIndex = 3
	local scale = Instance.new("UIScale")
	scale.Parent = b
	local hovering, pressed = false, false
	local function apply()
		local goal = if pressed then 0.9 elseif hovering then 1.1 else 1
		TweenService:Create(scale, TweenInfo.new(if pressed then 0.06 else 0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = goal }):Play()
	end
	b.MouseEnter:Connect(function()
		hovering = true
		apply()
	end)
	b.MouseLeave:Connect(function()
		hovering, pressed = false, false
		apply()
	end)
	b.MouseButton1Down:Connect(function()
		pressed = true
		apply()
	end)
	b.MouseButton1Up:Connect(function()
		pressed = false
		apply()
	end)
	b.Activated:Connect(function()
		Kit.click()
		if onClick then
			onClick()
		end
	end)
	return b
end

-- Окно по центру: тёмная рамка, шахматный фон, полоса названия, красная кнопка X. Возвращает { root, body, close() }.
function Kit.window(gui: ScreenGui, title: string, size: Vector2, accent: Color3?)
	local root = Instance.new("Frame")
	root.Name = title
	root.AnchorPoint, root.Position, root.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(size.X, size.Y)
	root.BackgroundColor3, root.BorderSizePixel, root.Visible = Color3.fromRGB(58, 64, 92), 0, false
	stroke(root, 9, Kit.DARK, true).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(size.X, size.Y)
	limit.Parent = root
	local tiles = Instance.new("ImageLabel")
	tiles.BackgroundTransparency, tiles.Size, tiles.Image, tiles.ImageTransparency = 1, UDim2.fromScale(1, 1), Kit.CHECKER, 0.88
	tiles.ScaleType, tiles.ResampleMode, tiles.TileSize = Enum.ScaleType.Tile, Enum.ResamplerMode.Pixelated, UDim2.fromOffset(58, 58)
	tiles.Parent = root
	local band = Instance.new("Frame")
	band.BackgroundColor3, band.BackgroundTransparency, band.BorderSizePixel = (accent or Kit.COLORS.blue):Lerp(Color3.new(0, 0, 0), 0.6), 0.1, 0
	band.Size, band.ZIndex = UDim2.new(1, 0, 0, 64), 2
	band.Parent = root
	local head = Kit.fitLabel(band, title, UDim2.new(1, -140, 1, -10), UDim2.fromOffset(20, 5), 40)
	head.TextXAlignment, head.ZIndex = Enum.TextXAlignment.Left, 3
	local body = Instance.new("Frame")
	body.Name, body.BackgroundTransparency, body.Position, body.Size = "Body", 1, UDim2.fromOffset(16, 76), UDim2.new(1, -32, 1, -92)
	body.Parent = root
	Kit.autoScale(root, size.X, size.Y)
	local window = { root = root, body = body }
	function window.close()
		root.Visible = false
	end
	local x = Kit.button(root, "X", Kit.COLORS.red, UDim2.fromOffset(54, 46), UDim2.new(1, -66, 0, 9), window.close)
	x.ZIndex = 6
	root.Parent = gui
	return window
end

-- Подгоняет масштаб объекта под экран (телефон): объект w×h целиком помещается; следит за изменением размера экрана.
function Kit.autoScale(obj: GuiObject, w: number, h: number)
	local scale = Instance.new("UIScale")
	scale.Parent = obj
	local function fit()
		local cam = workspace.CurrentCamera
		if cam then
			scale.Scale = UiScale.fit(cam.ViewportSize.X, cam.ViewportSize.Y, w, h)
		end
	end
	fit()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
end

-- Ширина текста в пикселях (для подгонки значков рядом с надписью).
function Kit.textWidth(text: string, size: number): number
	return TextService:GetTextSize(text, size, Enum.Font.FredokaOne, Vector2.new(1000, 100)).X
end

return Kit
