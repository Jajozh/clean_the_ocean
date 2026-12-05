-- Окна и HUD в стиле roachanomics: один ScreenGui, реестр окон (открыто одно), горячие клавиши, открытие по просьбе сервера (remote Open) и по подсказке подиума.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)
local Backpack = require(script.Parent.Backpack)
local Upgrades = require(script.Parent.Upgrades)
local PolishWindow = require(script.Parent.Polish)
local Index = require(script.Parent.Index)
local Passes = require(script.Parent.Passes)
local UiHud = require(script.Parent.UiHud)

local M = {}

function M.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder = "Windows", false, true, 20
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- дети поверх родителя: на этом построен Kit
	gui.Parent = player:WaitForChild("PlayerGui")

	local windows = {}
	local wins = {} -- имя → окно { win = { root, close } }
	function windows.show(name: string)
		for n, w in wins do
			w.win.root.Visible = n == name
		end
	end
	function windows.toggle(name: string, ctx)
		local w = wins[name]
		if w.win.root.Visible then
			w.win.close()
		else
			w.open(ctx)
		end
	end
	windows.backpack = Backpack.new(gui, windows)
	wins.backpack = windows.backpack
	-- остальные окна добавляют свои итерации: windows.register("shop", module)
	function windows.register(name: string, w)
		windows[name] = w
		wins[name] = w
	end
	windows.register("upgrades", Upgrades.new(gui, windows))
	windows.register("polish", PolishWindow.new(gui, windows))
	windows.register("index", Index.new(gui, windows))
	windows.register("passes", Passes.new(gui, windows))
	UiHud.new(gui, windows)

	Remotes.get():WaitForChild("Open").OnClientEvent:Connect(function(kind: string)
		local w = wins[kind]
		if w then
			w.open()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local part = prompt.Parent
		local k = part and part:GetAttribute("Slot")
		if k and string.sub(part.Name, 1, 6) ~= "Button" and part:GetAttribute("BaseIndex") == player:GetAttribute("BaseIndex") and k <= (player:GetAttribute("Own") or 0) then
			windows.backpack.open({ slot = k })
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.B then
			windows.toggle("backpack")
		elseif input.KeyCode == Enum.KeyCode.Escape then
			for _, w in wins do
				w.win.close()
			end
		end
	end)
end

return M
