--!strict
-- Client-side world motion (cosmetic only): item spin/bob/idle personalities,
-- Legendary orbit particles, swaying canopies and signs, bobbing lanterns, the
-- sign flicker when an owner joins, distance culling of item lights, the red
-- pulse on full registers and distant fireworks.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Items = require(ReplicatedStorage.Shared.Config.Items)
local MapConfig = require(ReplicatedStorage.Shared.Config.Map)
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(script.Parent.Parent.Ui.Theme)
local SoundController = require(script.Parent.SoundController)

local WorldController = {}

local rng = Random.new()

-- Items ---------------------------------------------------------------------

type AnimPart = { part: BasePart, offset: CFrame, motions: { Types.IdleDesc }, phase: number }
type ItemAnim = { root: BasePart, parts: { AnimPart }, orbits: { Attachment } }

local itemAnims: { [Model]: ItemAnim } = {}

local function setupItem(model: Model): ItemAnim?
	local root = model.PrimaryPart
	local def = Items.byId[model.Name]
	if not root or not def then
		return nil
	end
	local byPart: { [number]: { Types.IdleDesc } } = {}
	local idle: { Types.IdleDesc } = def.model.idle or {}
	for _, motion in idle do
		for _, i in motion.parts do
			byPart[i] = byPart[i] or {}
			table.insert(byPart[i], motion)
		end
	end
	local anim: ItemAnim = { root = root, parts = {}, orbits = {} }
	for i in def.model.parts do
		local p = model:FindFirstChild("Part" .. i)
		if p and p:IsA("BasePart") then
			table.insert(anim.parts, {
				part = p,
				offset = root.CFrame:ToObjectSpace(p.CFrame),
				motions = byPart[i] or {},
				phase = i * 0.7,
			})
		end
	end
	for _, child in root:GetChildren() do
		if child:IsA("Attachment") and child.Name == "Orbit" then
			table.insert(anim.orbits, child)
		end
	end
	return anim
end

-- One idle motion as a part-local transform at time t.
local function idleTransform(m: Types.IdleDesc, t: number, phase: number): CFrame
	local a, w = m.amount, m.speed
	local s = math.sin(t * w * 2 + phase)
	local style = m.style
	local rot: CFrame? = nil
	if style == "sway" then
		rot = CFrame.Angles(0, 0, math.rad(a * s))
	elseif style == "tilt" then
		rot = CFrame.Angles(math.rad(a * s), 0, 0)
	elseif style == "turn" then
		rot = CFrame.Angles(0, math.rad(a * s), 0)
	elseif style == "flap" then
		rot = CFrame.Angles(math.rad(a * math.abs(s)), 0, 0)
	elseif style == "wave" then
		rot = CFrame.Angles(0, 0, math.rad(a * math.max(0, s)))
	elseif style == "spin" then
		rot = CFrame.Angles(0, math.rad(a * w * t), 0)
	elseif style == "crank" then
		rot = CFrame.Angles(math.rad(a * w * t), 0, 0)
	elseif style == "twitch" then
		-- still most of the time, a quick flick every ~2 s
		local cycle = (t * w + phase) % 2
		rot = CFrame.Angles(math.rad(if cycle < 0.15 then a * math.sin(cycle / 0.15 * math.pi) else 0), 0, 0)
	elseif style == "bounce" then
		return CFrame.new(0, a * math.abs(s), 0)
	elseif style == "hop" then
		local cycle = (t * w + phase * 0.1) % 1
		return CFrame.new(0, if cycle < 0.2 then a * math.sin(cycle / 0.2 * math.pi) else 0, 0)
	elseif style == "slide" then
		return CFrame.new(a * s, 0, 0)
	elseif style == "vibrate" then
		return CFrame.new(rng:NextNumber(-a, a), rng:NextNumber(-a, a), rng:NextNumber(-a, a))
	end
	if not rot then
		return CFrame.identity
	end
	local pivot = m.pivot
	if pivot then
		local p = CFrame.new(pivot[1], pivot[2], pivot[3])
		return p * rot * p:Inverse()
	end
	return rot
end

local movedParts: { BasePart } = {}
local movedFrames: { CFrame } = {}

local function queue(p: BasePart, cf: CFrame)
	table.insert(movedParts, p)
	table.insert(movedFrames, cf)
end

local function animateItems(t: number, eye: Vector3)
	local maxDistance = MapConfig.itemAnimDistance
	for _, model in CollectionService:GetTagged("ItemAnim") do
		if not model:IsA("Model") then
			continue
		end
		local anim = itemAnims[model]
		if not anim then
			local created = setupItem(model)
			if not created then
				continue
			end
			itemAnims[model] = created
			anim = created
		end
		local base = anim.root.CFrame
		if (base.Position - eye).Magnitude > maxDistance then
			continue
		end
		local spin = model:GetAttribute("Spin")
		local angle = if type(spin) == "number" then math.rad(spin) * t else 0
		local lift = if model:GetAttribute("Bob") == true then 0.25 + math.sin(t * 2) * 0.25 else 0
		local item = base * CFrame.new(0, lift, 0) * CFrame.Angles(0, angle, 0)
		local shake = model:GetAttribute("Shake") -- set during an Epic+ grab (MomentController)
		if type(shake) == "number" then
			item *= CFrame.new(
				rng:NextNumber(-shake, shake),
				rng:NextNumber(-shake, shake),
				rng:NextNumber(-shake, shake)
			) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-shake, shake) * 40))
		end
		for _, ap in anim.parts do
			local cf = item * ap.offset
			for _, m in ap.motions do
				cf *= idleTransform(m, t, ap.phase)
			end
			queue(ap.part, cf)
		end
		for _, orbit in anim.orbits do
			local r = orbit:GetAttribute("Radius") :: number
			local a = math.rad((orbit:GetAttribute("Speed") :: number) * t) + (orbit:GetAttribute("Phase") :: number)
			orbit.Position = Vector3.new(math.cos(a) * r, orbit:GetAttribute("Height") :: number, math.sin(a) * r)
		end
	end
end

-- Sway and bob --------------------------------------------------------------

local bases: { [BasePart]: CFrame } = {}

local function baseOf(p: BasePart): CFrame
	local base = bases[p]
	if not base then
		base = p.CFrame
		bases[p] = base
	end
	return base :: CFrame
end

local function animateDecor(t: number)
	for _, inst in CollectionService:GetTagged("Sway") do
		if inst:IsA("BasePart") then
			local pivot = inst:GetAttribute("SwayPivot")
			local degrees = inst:GetAttribute("SwayDegrees")
			local speed = inst:GetAttribute("SwaySpeed")
			if typeof(pivot) == "Vector3" and type(degrees) == "number" and type(speed) == "number" then
				local p = CFrame.new(pivot)
				local phase = inst.Position.Z * 0.1
				queue(
					inst,
					baseOf(inst)
						* p
						* CFrame.Angles(math.rad(degrees * math.sin(t * speed + phase)), 0, 0)
						* p:Inverse()
				)
			end
		end
	end
	local ls = MapConfig.lanternString
	for _, inst in CollectionService:GetTagged("Bob") do
		if inst:IsA("BasePart") then
			local phase = inst:GetAttribute("BobPhase")
			local offset = math.sin(t * ls.bobSpeed + (if type(phase) == "number" then phase else 0)) * ls.bobStuds
			queue(inst, baseOf(inst) + Vector3.new(0, offset, 0))
		end
	end
end

-- Registers -------------------------------------------------------------------

local function pulseRegisters(t: number)
	for _, stall in CollectionService:GetTagged("Stall") do
		local register = stall:FindFirstChild("Register", true)
		if register and register:IsA("BasePart") then
			local full = stall:GetAttribute("RegisterFull") == true
			local glow = register:FindFirstChild("FullGlow")
			if full and not glow then
				local light = Instance.new("PointLight")
				light.Name = "FullGlow"
				light.Color = Theme.colors.danger
				light.Range = 10
				light.Parent = register
				glow = light
			elseif not full and glow then
				glow:Destroy()
				glow = nil
			end
			if glow and glow:IsA("PointLight") then
				glow.Brightness = 1.5 + math.sin(t * 6) * 1.5
			end
		end
	end
end

-- Signs flicker on when a new owner claims the stall ------------------------

local function flickerSign(stall: Model)
	local canopy = stall:FindFirstChild("Canopy", true)
	local gui = canopy and canopy:FindFirstChild("SignGui")
	local neon: { BasePart } = {}
	for _, inst in stall:GetDescendants() do
		if inst:IsA("BasePart") and CollectionService:HasTag(inst, "SignNeon") then
			table.insert(neon, inst)
		end
	end
	task.spawn(function()
		local stop = os.clock() + MapConfig.signFlickerSeconds
		while os.clock() < stop do
			local on = rng:NextNumber() < 0.45
			if gui and gui:IsA("SurfaceGui") then
				gui.Enabled = on
			end
			for _, p in neon do
				p.Transparency = if on then 0 else 0.85
			end
			task.wait(rng:NextNumber(0.04, 0.14))
		end
		if gui and gui:IsA("SurfaceGui") then
			gui.Enabled = true
		end
		for _, p in neon do
			p.Transparency = 0
		end
	end)
end

local function watchStall(stall: Instance)
	if not stall:IsA("Model") then
		return
	end
	stall:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
		local owner = stall:GetAttribute("OwnerUserId")
		if type(owner) == "number" and owner ~= 0 then
			task.wait(0.2) -- let the re-rolled kit replicate
			flickerSign(stall)
		end
	end)
end

-- Item lights: only the ones near the camera stay on ------------------------

local cullDistance = MapConfig.itemLightCullDistance

-- QualityController shortens this on lower quality levels.
function WorldController.setLightCullDistance(distance: number)
	cullDistance = distance
end

local function cullLights()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local range = cullDistance
	for _, light in CollectionService:GetTagged("ItemLight") do
		local holder = light.Parent
		local position = if holder and holder:IsA("Attachment")
			then holder.WorldPosition
			elseif holder and holder:IsA("BasePart") then holder.Position
			else nil
		if light:IsA("Light") and position then
			light.Enabled = (position - eye).Magnitude <= range
		end
	end
end

-- Fireworks -----------------------------------------------------------------

-- A burst of sparks at a world position (also used for the Legendary delivery).
function WorldController.firework(position: Vector3, color: Color3?)
	local a = MapConfig.ambient
	local c = color or Theme.hex(a.fireworkColors[rng:NextInteger(1, #a.fireworkColors)])
	local holder = Instance.new("Part")
	holder.Name = "Firework"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Position = position
	holder.Parent = workspace
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(c)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(1.2, 0)
	sparks.Speed = NumberRange.new(30, 45)
	sparks.Drag = 2
	sparks.Lifetime = NumberRange.new(1.2, 1.8)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Acceleration = Vector3.new(0, -12, 0)
	sparks.Enabled = false
	sparks.Parent = holder
	local flash = Instance.new("PointLight")
	flash.Color = c
	flash.Range = 60
	flash.Brightness = 4
	flash.Parent = holder
	sparks:Emit(120)
	SoundController.play("firework")
	task.delay(0.3, function()
		flash:Destroy()
	end)
	task.delay(2.5, function()
		holder:Destroy()
	end)
end

-- A rocket that rises from a spot with a trail, then bursts (Legendary delivery).
function WorldController.launchFirework(from: Vector3, color: Color3)
	local rocket = Instance.new("Part")
	rocket.Name = "Rocket"
	rocket.Shape = Enum.PartType.Ball
	rocket.Size = Vector3.new(0.6, 0.6, 0.6)
	rocket.Material = Enum.Material.Neon
	rocket.Color = color
	rocket.Anchored = true
	rocket.CanCollide = false
	rocket.CanQuery = false
	rocket.CanTouch = false
	rocket.Position = from
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0.3, 0, 0)
	a0.Parent = rocket
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(-0.3, 0, 0)
	a1.Parent = rocket
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(color)
	trail.LightEmission = 1
	trail.Lifetime = 0.5
	trail.Parent = rocket
	rocket.Parent = workspace
	local top = from + Vector3.new(0, MapConfig.ambient.rocketHeight, 0)
	local tween = TweenService:Create(rocket, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = top,
	})
	tween.Completed:Once(function()
		WorldController.firework(top, color)
		rocket:Destroy()
	end)
	tween:Play()
end

local function fireworksLoop()
	local a = MapConfig.ambient
	local perSide = MapConfig.stallsPerSide
	local market = MapConfig.plazaSize / 2
		+ 2 * MapConfig.laneMargin
		+ perSide * MapConfig.stallWidth
		+ (perSide - 1) * MapConfig.stallGap
	while true do
		task.wait(rng:NextNumber(a.fireworksMinSeconds, a.fireworksMaxSeconds))
		for _ = 1, rng:NextInteger(3, 6) do
			WorldController.firework(
				Vector3.new(
					rng:NextNumber(-80, 80),
					a.fireworksHeight + rng:NextNumber(-20, 20),
					market + a.fireworksDistance
				)
			)
			task.wait(rng:NextNumber(0.2, 0.6))
		end
	end
end

function WorldController.start()
	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local t = os.clock()
		table.clear(movedParts)
		table.clear(movedFrames)
		animateItems(t, camera.CFrame.Position)
		animateDecor(t)
		if #movedParts > 0 then
			workspace:BulkMoveTo(movedParts, movedFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
		pulseRegisters(t)
	end)
	CollectionService:GetInstanceRemovedSignal("ItemAnim"):Connect(function(model)
		itemAnims[model :: Model] = nil
	end)
	for _, tagName in { "Sway", "Bob" } do
		CollectionService:GetInstanceRemovedSignal(tagName):Connect(function(inst)
			bases[inst :: BasePart] = nil
		end)
	end
	for _, stall in CollectionService:GetTagged("Stall") do
		watchStall(stall)
	end
	CollectionService:GetInstanceAddedSignal("Stall"):Connect(watchStall)
	task.spawn(function()
		while true do
			cullLights()
			task.wait(MapConfig.itemLightCullInterval)
		end
	end)
	task.spawn(fireworksLoop)
end

return WorldController
