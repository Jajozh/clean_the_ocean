-- Затемнение воды с глубиной: раз в 0.2 с, плавный подход к цели (с прилипанием к цели, чтобы тьма на глубине была полной).
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DepthLight = require(Shared.DepthLight)
local SURFACE_Y = require(Shared.Config.Loot).SurfaceY
local Cave = require(Shared.Cave)
local caveCfg = require(Shared.Config.Cave)
local SLAB_TOP = SURFACE_Y - caveCfg.Top[2] -- глубина верха плиты 1

local STEP, LERP, SNAP = 0.2, 0.15, 0.002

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
local function targetFor(depth: number)
	if depth <= 0 then
		return surface
	end
	local v = DepthLight.at(depth)
	local ambient = c3(v.ambient)
	return {
		brightness = surface.brightness * v.brightness,
		ambient = ambient,
		outdoor = ambient,
		fogEnd = v.fogEnd,
		fogColor = c3(v.fogColor),
		density = v.atmosphereDensity,
		atmColor = c3(v.fogColor),
		tintColor = c3(v.tint),
		tintBrightness = DepthLight.tintBrightness(v.brightness),
		waterColor = c3(v.waterColor),
		envDiffuse = surface.envDiffuse * v.envScale,
		envSpecular = surface.envSpecular * v.envScale,
	}
end

local function stepValue(cur: any, target: any)
	if typeof(cur) == "Color3" then
		return Color3.new(
			DepthLight.approach(cur.R, target.R, LERP, SNAP),
			DepthLight.approach(cur.G, target.G, LERP, SNAP),
			DepthLight.approach(cur.B, target.B, LERP, SNAP)
		)
	end
	return DepthLight.approach(cur, target, LERP, SNAP)
end

-- Пишем свойство, как только значение изменилось (иначе остаток зависает и глубина остаётся видимой).
local function apply(inst: Instance, prop: string, new: any, old: any)
	if new ~= old then
		(inst :: any)[prop] = new
	end
end

while true do
	task.wait(STEP)
	local camera = workspace.CurrentCamera
	if camera then
		local p = camera.CFrame.Position
		local depth = DepthLight.shaftDepth(SURFACE_Y - p.Y, Cave.shaft(caveCfg, p.X, p.Z), SLAB_TOP, caveCfg.Shaft.Slow)
		local t = targetFor(depth)
		local n = {}
		for k, v in cur do
			n[k] = stepValue(v, t[k])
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
