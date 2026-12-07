--!strict
-- Quality levels (high / medium / low): scale every particle emitter's rate, how
-- far item lights stay on, and shadows. Starts from the player's Roblox graphics
-- level, steps down when FPS drops below Map.qualityDownFps, and back up after
-- a long stretch of smooth frames.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MapConfig = require(ReplicatedStorage.Shared.Config.Map)
local WorldController = require(script.Parent.WorldController)

local QualityController = {}

local level = "high"

local function scaleEmitter(e: ParticleEmitter)
	local base = e:GetAttribute("BaseRate")
	if type(base) ~= "number" then
		base = e.Rate
		e:SetAttribute("BaseRate", base)
	end
	e.Rate = (base :: number) * MapConfig.quality[level].particleScale
end

local function apply()
	local q = MapConfig.quality[level]
	for _, inst in workspace:GetDescendants() do
		if inst:IsA("ParticleEmitter") then
			scaleEmitter(inst)
		elseif inst:IsA("PointLight") or inst:IsA("SpotLight") then
			local base = inst:GetAttribute("BaseShadows")
			if type(base) ~= "boolean" then
				base = inst.Shadows
				inst:SetAttribute("BaseShadows", base)
			end
			inst.Shadows = q.shadows and base == true
		end
	end
	Lighting.GlobalShadows = q.shadows
	WorldController.setLightCullDistance(q.lightCullDistance)
end

function QualityController.get(): string
	return level
end

function QualityController.set(name: string)
	if MapConfig.quality[name] and name ~= level then
		level = name
		apply()
	end
end

local function step(direction: number)
	local i = table.find(MapConfig.qualityOrder, level) or #MapConfig.qualityOrder
	local nextLevel = MapConfig.qualityOrder[math.clamp(i + direction, 1, #MapConfig.qualityOrder)]
	QualityController.set(nextLevel)
end

function QualityController.start()
	-- Start from the player's own Roblox graphics setting (Automatic counts as high)
	local ok, saved = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if ok and type(saved) == "number" and saved > 0 then
		level = if saved <= 3 then "low" elseif saved <= 6 then "medium" else "high"
	end
	apply()
	workspace.DescendantAdded:Connect(function(inst)
		if inst:IsA("ParticleEmitter") then
			task.defer(scaleEmitter, inst)
		end
	end)

	local frames, elapsed, smooth = 0, 0, 0
	RunService.RenderStepped:Connect(function(dt)
		frames += 1
		elapsed += dt
		if elapsed < MapConfig.qualitySampleSeconds then
			return
		end
		local fps = frames / elapsed
		frames, elapsed = 0, 0
		if fps < MapConfig.qualityDownFps then
			smooth = 0
			step(-1)
		elseif fps > MapConfig.qualityUpFps then
			smooth += 1
			if smooth >= MapConfig.qualityUpSamples then
				smooth = 0
				step(1)
			end
		else
			smooth = 0
		end
	end)
end

return QualityController
