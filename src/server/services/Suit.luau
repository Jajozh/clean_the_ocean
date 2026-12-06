-- Гидрокостюм на персонаже (Config/Suit): вид по уровню костюма (атрибут SuitLevel), ласты только в воде. Строит сервер, поэтому
-- костюм видят все игроки. Тело перекрашивается, одежда аватара снимается (при «без костюма» возвращается), поверх — детали без
-- коллизий и массы, приваренные к частям тела. В Studio вид можно выбрать вручную: отладочное действие "suitLook" (атрибут SuitLook).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local cfg = require(Shared.Config.Suit)
local Oxygen = require(Shared.Oxygen)
local oxygenCfg = require(Shared.Oxygen.Config)
local SURFACE_Y = require(Shared.Config.Loot).SurfaceY
local Actions = require(script.Parent.Parent.Actions)

local M = {}

local stash = {} -- [Model персонажа] = что сняли и как было: вернуть при смене вида
local fins = {} -- [Model персонажа] = { Part }

local function rgb(c): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- Вид 0..3: ручной выбор в Studio (SuitLook), иначе по уровню костюма.
local function tierOf(player: Player): number
	local look = player:GetAttribute("SuitLook")
	if typeof(look) == "number" then
		return look
	end
	local level, tier = player:GetAttribute("SuitLevel") or 0, 1
	for i, from in cfg.TierFrom do
		if level >= from then
			tier = i
		end
	end
	return tier
end

-- Деталь костюма, приваренная к части тела to со сдвигом cf (в осях части).
local function add(folder: Folder, to: BasePart, name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.CastShadow = false, false, false, false, true, false
	p.CFrame = to.CFrame * cf
	local w = Instance.new("Weld")
	w.Part0, w.Part1, w.C0 = to, p, cf
	w.Parent = p
	p.Parent = folder
	return p
end

-- Цилиндр Roblox вытянут по X: поворот, чтобы ось шла по Y (вертикально) или по Z (вперёд).
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)
local FORWARD = CFrame.Angles(0, math.pi / 2, 0)

local LIMBS = { "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" }
local UPPER = { UpperTorso = true, LowerTorso = true, LeftUpperArm = true, RightUpperArm = true, LeftUpperLeg = true, RightUpperLeg = true }

-- Вернуть персонажу его вид: одежду, цвета и текстуры тела, видимость аксессуаров; убрать детали костюма.
local function restore(char: Model)
	local s = stash[char]
	if not s then
		return
	end
	stash[char], fins[char] = nil, nil
	for inst, parent in s.clothes do
		if parent.Parent then
			inst.Parent = parent
		end
	end
	for part, v in s.parts do
		part.Color, part.TextureID = v[1], v[2]
	end
	for handle, t in s.hidden do
		handle.Transparency = t
	end
	if s.folder then
		s.folder:Destroy()
	end
end

-- Надеть вид tier (1..3) на персонажа.
local function dress(char: Model, tier: number)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local t = cfg.Tiers[tier]
	if not (hum and t and hum.RigType == Enum.HumanoidRigType.R15) then
		return
	end
	local s = { clothes = {}, parts = {}, hidden = {} }
	stash[char] = s
	-- одежда аватара и цвета тела (BodyColors перекрашивал бы обратно)
	for _, c in char:GetChildren() do
		if c:IsA("Shirt") or c:IsA("Pants") or c:IsA("ShirtGraphic") or c:IsA("BodyColors") then
			s.clothes[c] = char
			c.Parent = nil
		end
	end
	-- аксессуары: слои одежды прячем всегда, с закрытым костюмом и шлемом — все (волосы и шапки торчали бы из капюшона/шлема)
	for _, a in char:GetChildren() do
		if a:IsA("Accessory") then
			local handle = a:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") and (tier >= 2 or handle:FindFirstChildOfClass("WrapLayer")) then
				s.hidden[handle] = handle.Transparency
				handle.Transparency = 1
			end
		end
	end
	local function paint(part: Instance?, color)
		if part and part:IsA("MeshPart") and color then
			s.parts[part] = { part.Color, part.TextureID }
			part.Color, part.TextureID = rgb(color), ""
		end
	end
	for _, name in { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg" } do
		paint(char:FindFirstChild(name), t.body)
	end
	for _, name in { "LeftLowerArm", "RightLowerArm", "LeftLowerLeg", "RightLowerLeg" } do
		paint(char:FindFirstChild(name), t.limbs)
	end
	for _, name in { "LeftHand", "RightHand" } do
		paint(char:FindFirstChild(name), t.hands)
	end
	for _, name in { "LeftFoot", "RightFoot" } do
		paint(char:FindFirstChild(name), t.feet)
	end

	local folder = Instance.new("Folder")
	folder.Name = "DivingSuit"
	s.folder = folder
	local trim = rgb(t.trim)
	local head = char:FindFirstChild("Head") :: BasePart
	local upper = char:FindFirstChild("UpperTorso") :: BasePart
	local lower = char:FindFirstChild("LowerTorso") :: BasePart
	local B = Enum.PartType.Block
	local glass = Color3.fromRGB(150, 210, 230)

	if tier == 1 then
		-- края короткого костюма: манжеты на плечах и бёдрах, полоса через грудь
		for name in UPPER do
			local p = char:FindFirstChild(name) :: BasePart?
			if p and name ~= "LowerTorso" then
				local sz = p.Size
				local y = if name == "UpperTorso" then sz.Y * 0.12 else -sz.Y * 0.42
				add(folder, p, "Trim", B, Vector3.new(sz.X * 1.06, sz.Y * (if name == "UpperTorso" then 0.14 else 0.12), sz.Z * 1.06), CFrame.new(0, y, 0), trim)
			end
		end
	else
		-- полосы по внешней стороне рук и ног, молния спереди
		for _, name in LIMBS do
			local p = char:FindFirstChild(name) :: BasePart?
			if p then
				local side = if string.find(name, "Left") then -1 else 1
				add(folder, p, "Stripe", B, Vector3.new(0.06, p.Size.Y * 0.92, p.Size.Z * 0.32), CFrame.new(side * (p.Size.X / 2 + 0.01), 0, 0), trim)
			end
		end
		if upper then
			add(folder, upper, "Zip", B, Vector3.new(0.1, upper.Size.Y * 0.9, 0.04), CFrame.new(0, 0, -upper.Size.Z / 2 - 0.01), trim)
		end
		-- манжеты на запястьях и щиколотках
		for _, name in { "LeftLowerArm", "RightLowerArm", "LeftLowerLeg", "RightLowerLeg" } do
			local p = char:FindFirstChild(name) :: BasePart?
			if p then
				add(folder, p, "Cuff", B, Vector3.new(p.Size.X * 1.08, p.Size.Y * 0.1, p.Size.Z * 1.08), CFrame.new(0, -p.Size.Y * 0.45, 0), trim)
			end
		end
	end

	if head then
		local h = head.Size
		local d = math.max(h.X, h.Y, h.Z)
		if t.mask == "snorkel" then
			-- маска на глаза с резинкой и трубка справа
			add(folder, head, "Mask", B, Vector3.new(h.X * 0.8, h.Y * 0.26, 0.16), CFrame.new(0, h.Y * 0.1, -h.Z / 2 - 0.05), glass, Enum.Material.Glass, 0.25)
			add(folder, head, "MaskFrame", B, Vector3.new(h.X * 0.86, h.Y * 0.32, 0.1), CFrame.new(0, h.Y * 0.1, -h.Z / 2 + 0.02), trim)
			add(folder, head, "Strap", B, Vector3.new(h.X * 1.04, h.Y * 0.1, h.Z * 1.04), CFrame.new(0, h.Y * 0.1, 0.02), Color3.fromRGB(25, 25, 30))
			add(folder, head, "Snorkel", Enum.PartType.Cylinder, Vector3.new(h.Y * 1.1, 0.16, 0.16), CFrame.new(h.X / 2 + 0.1, h.Y * 0.35, -h.Z * 0.15) * UPRIGHT, trim)
		elseif t.mask == "full" then
			-- капюшон (шар вокруг головы) и полнолицевая маска с дыхательным клапаном
			add(folder, head, "Hood", Enum.PartType.Ball, Vector3.one * d * 1.15, CFrame.new(0, h.Y * 0.04, 0.02), rgb(t.body))
			add(folder, head, "Mask", B, Vector3.new(h.X * 0.82, h.Y * 0.62, 0.14), CFrame.new(0, h.Y * 0.06, -d * 0.575 - 0.02), glass, Enum.Material.Glass, 0.2)
			add(folder, head, "MaskFrame", B, Vector3.new(h.X * 0.92, h.Y * 0.72, 0.1), CFrame.new(0, h.Y * 0.06, -d * 0.575 + 0.05), Color3.fromRGB(20, 20, 24))
			add(folder, head, "Valve", Enum.PartType.Cylinder, Vector3.new(0.22, 0.34, 0.34), CFrame.new(0, -h.Y * 0.32, -d * 0.6 - 0.05) * FORWARD, trim)
		elseif t.mask == "helmet" then
			-- латунный шлем: сфера, большой иллюминатор спереди и два по бокам, на плечах воротник-манишка
			local brass = rgb(t.brass)
			local D = d * 1.75
			local c = CFrame.new(0, h.Y * 0.12, 0)
			add(folder, head, "Helmet", Enum.PartType.Ball, Vector3.one * D, c, brass, Enum.Material.Metal)
			add(folder, head, "PortRing", Enum.PartType.Cylinder, Vector3.new(0.16, D * 0.58, D * 0.58), c * CFrame.new(0, 0, -D * 0.44) * FORWARD, brass, Enum.Material.Metal)
			add(folder, head, "Port", Enum.PartType.Cylinder, Vector3.new(0.12, D * 0.46, D * 0.46), c * CFrame.new(0, 0, -D * 0.46) * FORWARD, Color3.fromRGB(90, 150, 170), Enum.Material.Glass, 0.15)
			for _, side in { -1, 1 } do
				add(folder, head, "SidePort", Enum.PartType.Cylinder, Vector3.new(0.12, D * 0.3, D * 0.3), c * CFrame.new(side * D * 0.47, 0, 0), Color3.fromRGB(90, 150, 170), Enum.Material.Glass, 0.15)
				add(folder, head, "Bolt", Enum.PartType.Ball, Vector3.one * D * 0.1, c * CFrame.new(side * D * 0.3, -D * 0.32, -D * 0.3), brass, Enum.Material.Metal)
			end
			add(folder, head, "TopValve", Enum.PartType.Cylinder, Vector3.new(D * 0.18, D * 0.16, D * 0.16), c * CFrame.new(0, D * 0.52, 0) * UPRIGHT, brass, Enum.Material.Metal)
			if upper then
				local u = upper.Size
				add(folder, upper, "Collar", Enum.PartType.Cylinder, Vector3.new(u.Y * 0.18, u.X * 1.22, u.X * 1.22), CFrame.new(0, u.Y * 0.48, 0) * UPRIGHT, brass, Enum.Material.Metal)
				-- грузы на груди и пояс
				add(folder, upper, "ChestWeight", B, Vector3.new(u.X * 0.62, u.Y * 0.3, 0.3), CFrame.new(0, -u.Y * 0.08, -u.Z / 2 - 0.12), Color3.fromRGB(70, 70, 76), Enum.Material.Metal)
			end
			if lower then
				add(folder, lower, "Belt", B, Vector3.new(lower.Size.X * 1.1, lower.Size.Y * 0.35, lower.Size.Z * 1.1), CFrame.new(0, lower.Size.Y * 0.15, 0), Color3.fromRGB(40, 32, 26), Enum.Material.Leather)
			end
			-- тяжёлые боты с латунными носками
			for _, name in { "LeftFoot", "RightFoot" } do
				local f = char:FindFirstChild(name) :: BasePart?
				if f then
					add(folder, f, "Boot", B, f.Size * Vector3.new(1.25, 1.35, 1.2), CFrame.new(0, 0.05, 0), rgb(t.feet), Enum.Material.Metal)
					add(folder, f, "BootToe", B, Vector3.new(f.Size.X * 1.28, f.Size.Y * 0.5, f.Size.Z * 0.3), CFrame.new(0, -f.Size.Y * 0.3, -f.Size.Z * 0.5), brass, Enum.Material.Metal)
				end
			end
		end
	end

	-- баллоны за спиной (у шлема два и шланг к шлему)
	if t.tank and upper then
		local u = upper.Size
		local n = #t.tank
		local dia = u.X * (if n == 1 then 0.4 else 0.32)
		for i, col in t.tank do
			local x = if n == 1 then 0 else (i - 1.5) * dia * 1.05
			local cf = CFrame.new(x, -u.Y * 0.05, u.Z / 2 + dia / 2)
			add(folder, upper, "Tank", Enum.PartType.Cylinder, Vector3.new(u.Y * 1.25, dia, dia), cf * UPRIGHT, rgb(col), Enum.Material.Metal)
			add(folder, upper, "TankCap", Enum.PartType.Cylinder, Vector3.new(0.25, dia * 0.45, dia * 0.45), cf * CFrame.new(0, u.Y * 0.68, 0) * UPRIGHT, Color3.fromRGB(30, 30, 34), Enum.Material.Metal)
		end
		add(folder, upper, "Harness", B, Vector3.new(u.X * 1.04, u.Y * 0.1, u.Z * 1.04), CFrame.new(0, u.Y * 0.2, 0), Color3.fromRGB(25, 25, 30))
		if t.mask == "helmet" and head then
			local from = (upper.CFrame * CFrame.new(0, u.Y * 0.62, u.Z / 2 + dia / 2)).Position
			local to = head.Position + head.CFrame.LookVector * -head.Size.Z * 0.8
			local mid, len = (from + to) / 2, (to - from).Magnitude
			local hose = upper.CFrame:ToObjectSpace(CFrame.lookAt(mid, to) * CFrame.Angles(0, math.pi / 2, 0))
			add(folder, upper, "Hose", Enum.PartType.Cylinder, Vector3.new(len, 0.2, 0.2), hose, Color3.fromRGB(30, 30, 34), Enum.Material.Rubber)
		end
	end

	-- ласты: пластина вперёд от носка; видны только в воде (show)
	local f = cfg.Fin
	local list = {}
	for _, name in { "LeftFoot", "RightFoot" } do
		local foot = char:FindFirstChild(name) :: BasePart?
		if foot then
			local fs = foot.Size
			local fin = add(folder, foot, "Fin", B, Vector3.new(f.width * fs.X / 0.8, 0.12, f.length), CFrame.new(0, -fs.Y / 2 + 0.06, -fs.Z / 2 - f.length / 2 + 0.3), rgb(f.color), Enum.Material.SmoothPlastic, 1)
			local strap = add(folder, foot, "FinStrap", B, Vector3.new(fs.X * 1.15, fs.Y * 0.5, fs.Z * 0.5), CFrame.new(0, -fs.Y * 0.1, -fs.Z * 0.1), rgb(f.color), Enum.Material.SmoothPlastic, 1)
			table.insert(list, fin)
			table.insert(list, strap)
		end
	end
	fins[char] = list
	folder.Parent = char
end

local function apply(player: Player)
	local char = player.Character
	if not char then
		return
	end
	restore(char)
	local tier = tierOf(player)
	if tier >= 1 then
		dress(char, tier)
	end
end

-- Ласты: в воде (голова под поверхностью) или в плавании — видны, на суше — нет.
local function updateFins()
	for char, list in fins do
		if not char.Parent then
			fins[char], stash[char] = nil, nil
			continue
		end
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char:FindFirstChildOfClass("Humanoid")
		local wet = root and (Oxygen.isUnderwater(SURFACE_Y, root.Position.Y + oxygenCfg.HeadOffset) or (hum and hum:GetState() == Enum.HumanoidStateType.Swimming))
		local t = if wet then 0 else 1
		for _, p in list do
			if p.Transparency ~= t then
				p.Transparency = t
			end
		end
	end
end

function M.Init(_remotes: Folder)
	-- только в Studio: вид костюма вручную, -1 — снова по уровню костюма
	Actions.debug("suitLook", function(player: Player, n)
		local v = Actions.num(n)
		if v then
			v = math.floor(v)
			player:SetAttribute("SuitLook", if v >= 0 and v <= #cfg.Tiers then v else nil)
		end
	end)
end

function M.Start()
	local function onPlayer(player: Player)
		local function onCharacter(char: Model)
			if not player:HasAppearanceLoaded() then
				player.CharacterAppearanceLoaded:Wait()
			end
			if player.Character == char then
				apply(player)
			end
		end
		player.CharacterAdded:Connect(onCharacter)
		if player.Character then
			task.spawn(onCharacter, player.Character)
		end
		player:GetAttributeChangedSignal("SuitLevel"):Connect(function()
			apply(player)
		end)
		player:GetAttributeChangedSignal("SuitLook"):Connect(function()
			apply(player)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	task.spawn(function()
		while true do
			task.wait(0.2)
			updateFins()
		end
	end)
end

return M
