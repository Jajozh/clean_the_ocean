-- Геймпассы и покупки за Robux: владение пассами (атрибуты игрока Pass_<ключ>), выдача покупок по чекам (ProcessReceipt) без двойной выдачи.
-- Пасс или продукт с id 0 ещё не создан в Dashboard и нигде не срабатывает. Что даёт каждый, считают Shared/Monetize и сервисы Money/Shelf/Crate/Trash/Polish по атрибутам.
-- Атрибуты игрока для клиента: Pass_double/luck/bigbag/night/auto, LuckUntil (секунды Unix), Tokens ("sure1,sure2,sure3"), Starter (куплен ли стартовый набор).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local econ = require(Shared.Economy.Config)
local Economy = require(Shared.Economy)
local Items = require(Shared.Items)
local ShelfLogic = require(Shared.Shelf)
local Monetize = require(Shared.Monetize)
local cfg = require(Shared.Monetize.Config)
local Events = require(script.Parent.Parent.Events)
local Profile = require(script.Parent.Profile)
local Money = require(script.Parent.Money)

local M = {}

local rng = Random.new()

local function publish(player: Player)
	local p = Profile.get(player)
	if p then
		player:SetAttribute("LuckUntil", p.luckUntil)
		player:SetAttribute("Tokens", ("%d,%d,%d"):format(p.tokens.sure1, p.tokens.sure2, p.tokens.sure3))
		player:SetAttribute("Starter", p.starter)
	end
	Profile.publish(player)
end

local function checkPasses(player: Player)
	for key, pass in cfg.Passes do
		if pass.id > 0 then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
			if ok and owns then
				player:SetAttribute("Pass_" .. key, true)
			end
		end
	end
	Events.StatsChanged:Fire(player) -- «Большой мешок» меняет вместимость
end

-- Выдать купленное. Возвращает, удалось ли (false — чек не обрабатываем, Roblox повторит).
local function grant(player: Player, p, found): boolean
	local kind = found.kind
	local now = os.time()
	if kind == "pack" then
		local income = ShelfLogic.totalIncome(econ, p.shelf, 1) -- без «×2 монеты»: иначе владелец пасса получал бы двойные паки
		return Money.add(player, Monetize.packCoins(found.pack, income))
	elseif kind == "starter" then
		if p.starter then
			return true
		end
		p.starter = true
		Money.add(player, cfg.Products.starter.coins)
		local item = Items.pick(econ, cfg.Products.starter.rarity, rng:NextNumber())
		table.insert(p.inv, Items.new(item.key, Economy.qualityRoll(econ, rng:NextNumber())))
		p.luckUntil = math.max(now, p.luckUntil) + cfg.Products.potion.minutes * 60
		return true
	elseif kind == "potion" then
		p.luckUntil = math.max(now, p.luckUntil) + cfg.Products.potion.minutes * 60
		return true
	elseif p.tokens[kind] ~= nil then
		p.tokens[kind] = math.min(99, p.tokens[kind] + 1)
		return true
	end
	return false
end

local function onReceipt(info): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local p = player and Profile.get(player)
	if not (player and p) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local receipt = tostring(info.PurchaseId)
	if Monetize.seen(p.receipts, receipt) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local found = Monetize.byProductId(info.ProductId)
	if not (found and grant(player, p, found)) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	Monetize.remember(p.receipts, receipt)
	publish(player)
	Events.StatsChanged:Fire(player)
	if not Profile.saveNow(player) then -- сначала в хранилище, потом подтверждаем Roblox
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function M.Start()
	MarketplaceService.ProcessReceipt = onReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, id: number, purchased: boolean)
		if purchased then
			for key, pass in cfg.Passes do
				if pass.id == id then
					player:SetAttribute("Pass_" .. key, true)
				end
			end
			Events.StatsChanged:Fire(player)
		end
	end)
	Events.ProfileLoaded:Connect(function(player)
		publish(player)
		task.spawn(checkPasses, player)
	end)
end

return M
