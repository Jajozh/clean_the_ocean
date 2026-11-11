-- Затемнение воды с глубиной: раз в 0.2 с, плавный lerp, свойства меняем только при заметном сдвиге.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DepthLight = require(Shared.DepthLight)
local flashCfg = require(Shared.Config.DepthLight).Flashlight
local player = game:GetService("Players").LocalPlayer
local SURFACE_Y = require(Shared.Config.Loot).SurfaceY

local STEP, LERP, EPS = 0.2, 0.15, 0.005

local atmosphere = Lighting:FindFirstChild("DepthAtmosphere") or Instance.new("Atmosphere")
atmosphere.Name = "DepthAtmosphere"
atmosphere.Parent = Lighting
local tint = Lighting:FindFirstChild("DepthTint") or Instance.new("ColorCorrectionEffect")
tint.Name = "DepthTint"
tint.Parent = Lighting

-- Исходные значения (над водой).
local surface = {
	brightness = Lighting.Brightness,
	ambient = Lighting.Ambient,
	outdoor = Lighting.OutdoorAmbient,
	fogEnd = Lighting.FogEnd,
	fogColor = Lighting.FogColor,
	density = atmosphere.Density,
	atmColor = atmosphere.Color,
	tintColor = tint.TintColor,
	tintBrightness = tint.Brightness,
	waterColor = workspace.Terrain.WaterColor,
	envDiffuse = Lighting.EnvironmentDiffuseScale,
	envSpecular = Lighting.EnvironmentSpecularScale,
}

local function c3(c)
	return Color3.new(c[1], c[2], c[3])
end

-- Текущее состояние (то, что реально применено) и цель.
local cur = table.clone(surface)
local function targetFor(depth: number, flashOn: boolean, range: number)
	if depth <= 0 then
		return surface
	end
	local v = DepthLight.at(depth)
	local ambient = c3(v.ambient)
	return {
		brightness = surface.brightness * v.brightness,
		ambient = ambient,
		outdoor = ambient,
		fogEnd = DepthLight.fogEndFor(v.fogEnd, range, flashOn),
		fogColor = c3(v.fogColor),
		density = v.atmosphereDensity,
		atmColor = c3(v.fogColor),
		tintColor = c3(v.tint),
		tintBrightness = DepthLight.tintBrightness(v.brightness, depth, flashOn),
		waterColor = c3(v.waterColor),
		envDiffuse = surface.envDiffuse * v.envScale,
		envSpecular = surface.envSpecular * v.envScale,
	}
end

local function lerpColor(a: Color3, b: Color3)
	return a:Lerp(b, LERP)
end

local function colorFar(a: Color3, b: Color3)
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) > EPS
end

local function apply(inst: Instance, prop: string, new: any, old: any)
	local far
	if typeof(new) == "Color3" then
		far = colorFar(new, old)
	else
		far = math.abs(new - old) > EPS * math.max(1, math.abs(old))
	end
	if far then
		(inst :: any)[prop] = new
	end
end

while true do
	task.wait(STEP)
	local camera = workspace.CurrentCamera
	if camera then
		local flashOn = player:GetAttribute("FlashlightOn") == true
		local level = flashCfg.Levels[player:GetAttribute("FlashlightLevel") or 1] or flashCfg.Levels[1]
		local t = targetFor(SURFACE_Y - camera.CFrame.Position.Y, flashOn, level.Range)
		local n = {}
		for k, v in cur do
			n[k] = if typeof(v) == "Color3" then lerpColor(v, t[k]) else v + (t[k] - v) * LERP
		end
		apply(Lighting, "Brightness", n.brightness, cur.brightness)
		apply(Lighting, "Ambient", n.ambient, cur.ambient)
		apply(Lighting, "OutdoorAmbient", n.outdoor, cur.outdoor)
		apply(Lighting, "FogEnd", n.fogEnd, cur.fogEnd)
		apply(Lighting, "FogColor", n.fogColor, cur.fogColor)
		apply(atmosphere, "Density", n.density, cur.density)
		apply(atmosphere, "Color", n.atmColor, cur.atmColor)
		apply(tint, "TintColor", n.tintColor, cur.tintColor)
		apply(tint, "Brightness", n.tintBrightness, cur.tintBrightness)
		apply(workspace.Terrain, "WaterColor", n.waterColor, cur.waterColor)
		apply(Lighting, "EnvironmentDiffuseScale", n.envDiffuse, cur.envDiffuse)
		apply(Lighting, "EnvironmentSpecularScale", n.envSpecular, cur.envSpecular)
		cur = n
	end
end
