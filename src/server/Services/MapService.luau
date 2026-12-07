--!strict
-- Builds the greybox map from Config/Map, unless Workspace already has a "Map"
-- folder (a hand-built map with the same names and tags replaces this one).
-- Then collects every named stall part and makes sure world UI exists.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapConfig = require(ReplicatedStorage.Shared.Config.Map)
local StealConfig = require(ReplicatedStorage.Shared.Config.Steal)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)

export type StallParts = {
	index: number,
	model: Model,
	cframe: CFrame, -- stall origin on the ground; LookVector points out of the entrance
	floor: BasePart,
	canopy: BasePart,
	barrier: BasePart,
	zone: BasePart,
	slots: { BasePart },
	register: BasePart,
	dropZone: BasePart,
	guardSpot: BasePart,
	cameraMount: BasePart,
	ownerSpawn: Attachment,
	collectPoint: Attachment,
	lockPoint: Attachment,
	-- world UI
	ownerLabel: TextLabel,
	incomeLabel: TextLabel,
	statusLabel: TextLabel,
	shieldGui: BillboardGui,
	registerAmount: TextLabel,
	registerFill: Frame,
	registerFull: TextLabel,
	coinBurst: ParticleEmitter,
}

local MapService = {}

-- Collision groups for slide-only banners: "Sliding" characters pass through "SlideBlock".
MapService.SLIDE_BLOCK = "SlideBlock"
MapService.SLIDING = "Sliding"

MapService.stalls = {} :: { StallParts }
MapService.plazaSpawn = (nil :: any) :: BasePart
MapService.vendorPrompt = (nil :: any) :: ProximityPrompt

local W, D, H = MapConfig.stallWidth, MapConfig.stallDepth, MapConfig.wallHeight
local T = MapConfig.wallThickness
local E = MapConfig.entranceWidth

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local function part(props: { [string]: any }, parent: Instance): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		if key ~= "ClassName" and key ~= "Tag" then
			(p :: any)[key] = value
		end
	end
	if props.Tag then
		CollectionService:AddTag(p, props.Tag)
	end
	p.Parent = parent
	return p
end

local function label(props: { [string]: any }, parent: Instance): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextScaled = true
	l.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	l.TextColor3 = hex(MapConfig.signTextColor)
	l.TextStrokeTransparency = 0.5
	for key, value in props do
		(l :: any)[key] = value
	end
	l.Parent = parent
	return l
end

-- Stall i: 1..4 on the west side, 5..8 on the east side, numbered from the plaza.
function MapService.stallCFrame(index: number): CFrame
	local perSide = MapConfig.stallsPerSide
	local k = (index - 1) % perSide
	local west = index <= perSide
	local z = MapConfig.plazaSize / 2 + MapConfig.laneMargin + W / 2 + k * (W + MapConfig.stallGap)
	local x = MapConfig.walkwayWidth / 2 + D / 2
	local pos = Vector3.new(if west then -x else x, MapConfig.groundTop, z)
	local facing = Vector3.new(if west then 1 else -1, 0, 0)
	return CFrame.lookAt(pos, pos + facing)
end

local function marketLength(): number
	local perSide = MapConfig.stallsPerSide
	return MapConfig.laneMargin * 2 + perSide * W + (perSide - 1) * MapConfig.stallGap
end

local function tag(inst: Instance, name: string): Instance
	CollectionService:AddTag(inst, name)
	return inst
end

local function deco(props: { [string]: any }, parent: Instance): BasePart
	props.CanCollide = if props.CanCollide == nil then false else props.CanCollide
	props.CanQuery = false
	props.CanTouch = false
	props.CastShadow = if props.CastShadow == nil then false else props.CastShadow
	return part(props, parent)
end

local function pick<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- Client-side sway (WorldController): rotate around `pivot` (part-local) on X.
local function sway(p: BasePart, pivot: Vector3, degrees: number, speed: number)
	p:SetAttribute("SwayPivot", pivot)
	p:SetAttribute("SwayDegrees", degrees)
	p:SetAttribute("SwaySpeed", speed)
	tag(p, "Sway")
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.LightEmission = 0.3
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

-- Steam always rises, whatever the parent part's rotation.
local function steam(parent: BasePart, rate: number)
	local att = Instance.new("Attachment")
	att.Name = "SteamPoint"
	att.Parent = parent
	att.WorldCFrame = CFrame.new(parent.Position)
	emitter(att, {
		Name = "Steam",
		Color = ColorSequence.new(Color3.fromRGB(220, 220, 230)),
		Transparency = NumberSequence.new(0.6, 1),
		Size = NumberSequence.new(0.6, 2.5),
		Speed = NumberRange.new(2, 4),
		Lifetime = NumberRange.new(1.5, 2.5),
		Rate = rate,
		SpreadAngle = Vector2.new(10, 10),
		EmissionDirection = Enum.NormalId.Top,
		LightEmission = 0,
	})
end

-- The modular stall kit: canopy, counters, shelves, back wall, sign trim, maybe a
-- steaming pot. Rebuilt on every claim (StallService) so stalls look different.
-- Only code-built stalls (attribute Kit) are dressed; hand-built maps keep theirs.
function MapService.dressStall(model: Model, rng: Random)
	if model:GetAttribute("Kit") ~= true then
		return
	end
	local old = model:FindFirstChild("Kit")
	if old then
		old:Destroy()
	end
	local kit = Instance.new("Folder")
	kit.Name = "Kit"
	local cf = (model.PrimaryPart :: BasePart).CFrame * CFrame.new(0, -0.15, 0)
	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x, y, z)
	end
	local K = MapConfig.kit

	-- Canopy over the entrance. "StallTint" parts take the owner's colour.
	local canopy = pick(rng, K.canopies)
	model:SetAttribute("Canopy", canopy)
	if canopy == "cloth" then
		local cloth = deco({
			Name = "Awning",
			Size = Vector3.new(W + 2, 0.3, 5),
			CFrame = at(0, H + 0.2, -D / 2 - 2) * CFrame.Angles(math.rad(-14), 0, 0),
			Material = Enum.Material.Fabric,
			Color = hex(MapConfig.npcFloorColor),
		}, kit)
		tag(cloth, "StallTint")
		sway(cloth, Vector3.new(0, 0, 2.5), K.swayDegrees, K.swaySpeed)
		for i = -3, 3 do -- scalloped edge
			local flap = deco({
				Name = "Flap",
				Size = Vector3.new(3.6, 0.8, 0.15),
				CFrame = at(i * 4.2, H - 0.8, -D / 2 - 4.4),
				Material = Enum.Material.Fabric,
				Color = hex(MapConfig.npcFloorColor),
			}, kit)
			tag(flap, "StallTint")
			sway(flap, Vector3.new(0, 0.4, 0), K.swayDegrees * 2, K.swaySpeed * 1.4)
		end
	elseif canopy == "tin" then
		for i = 0, 6 do -- corrugated look: alternating strips
			deco({
				Name = "TinStrip",
				Size = Vector3.new((W + 2) / 7, 0.3, 7),
				CFrame = at(-W / 2 - 1 + (i + 0.5) * (W + 2) / 7, H + 0.4 + (i % 2) * 0.12, -D / 2 - 1.5)
					* CFrame.Angles(math.rad(-9), 0, 0),
				Material = Enum.Material.CorrodedMetal,
				Color = hex(K.tinColor),
				CastShadow = true,
			}, kit)
		end
		tag(
			deco({
				Name = "TinTrim",
				Size = Vector3.new(W + 2, 0.6, 0.3),
				CFrame = at(0, H - 0.2, -D / 2 - 5),
				Material = Enum.Material.Fabric,
				Color = hex(MapConfig.npcFloorColor),
			}, kit),
			"StallTint"
		)
	else -- paper umbrellas either side of the entrance
		for _, side in { -1, 1 } do
			local x = side * (E / 2 + 4)
			deco({
				Name = "UmbrellaPole",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(H + 1, 0.3, 0.3),
				CFrame = at(x, (H + 1) / 2, -D / 2 - 2.5) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(60, 40, 30),
				CanCollide = true,
			}, kit)
			local top = deco({
				Name = "Umbrella",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.4, 9, 9),
				CFrame = at(x, H + 1.2, -D / 2 - 2.5) * CFrame.Angles(0, 0, math.rad(90 + side * 6)),
				Material = Enum.Material.Fabric,
				Color = hex(pick(rng, K.umbrellaColors)),
			}, kit)
			sway(top, Vector3.new(0, 0, 0), K.swayDegrees, K.swaySpeed)
		end
	end

	-- Side counters along both side walls (clear of the pedestals)
	local counter = pick(rng, K.counters)
	local counterMaterial = if counter == "stone"
		then Enum.Material.Slate
		elseif counter == "lacquer" then Enum.Material.SmoothPlastic
		else Enum.Material.WoodPlanks
	local counterColor = hex((K.counterColors :: any)[counter])
	for _, side in { -1, 1 } do
		deco({
			Name = "Counter",
			Size = Vector3.new(1.6, 3, 11),
			CFrame = at(side * (W / 2 - T - 0.8), 1.8, 2.5),
			Material = counterMaterial,
			Color = counterColor,
			CanCollide = true,
			CastShadow = true,
		}, kit)
	end

	-- Shelves on the back wall, with a few jars
	local shelves = pick(rng, K.shelves)
	for s = 1, shelves do
		local y = 3.5 + s * 1.8
		deco({
			Name = "Shelf",
			Size = Vector3.new(W - 8, 0.25, 1.2),
			CFrame = at(0, y, D / 2 - T - 0.6),
			Material = Enum.Material.Wood,
			Color = hex(K.shelfColor),
		}, kit)
		for j = 1, 4 do
			deco({
				Name = "Jar",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.9, 0.6, 0.6),
				CFrame = at(-7 + j * 2.8 + rng:NextNumber(-0.5, 0.5), y + 0.55, D / 2 - T - 0.6)
					* CFrame.Angles(0, 0, math.rad(90)),
				Material = Enum.Material.Glass,
				Color = hex(pick(rng, MapConfig.signNeonColors)),
				Transparency = 0.3,
			}, kit)
		end
	end

	-- Back wall material
	local back = model:FindFirstChild("WallBack")
	if back and back:IsA("BasePart") then
		local style = pick(rng, K.backWalls)
		back.Material = (Enum.Material :: any)[style.material]
		back.Color = hex(style.color)
	end

	-- Neon trim around the sign; the label glows in the same colour
	local neon = pick(rng, MapConfig.signNeonColors)
	model:SetAttribute("SignColor", neon)
	local signY, signZ = H + 2, -D / 2 - 0.15
	for _, bar in
		{
			{ Vector3.new(W, 0.2, 0.2), Vector3.new(0, 2, 0) },
			{ Vector3.new(W, 0.2, 0.2), Vector3.new(0, -2, 0) },
			{ Vector3.new(0.2, 4, 0.2), Vector3.new(-W / 2, 0, 0) },
			{ Vector3.new(0.2, 4, 0.2), Vector3.new(W / 2, 0, 0) },
		}
	do
		tag(
			deco({
				Name = "SignNeon",
				Size = bar[1],
				CFrame = at(bar[2].X, signY + bar[2].Y, signZ),
				Material = Enum.Material.Neon,
				Color = hex(neon),
			}, kit),
			"SignNeon"
		)
	end

	-- Food stalls steam
	if rng:NextNumber() < K.steamChance then
		local pot = deco({
			Name = "SteamPot",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1.2, 1.4, 1.4),
			CFrame = at(-(W / 2 - T - 0.8), 3.9, 6) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Metal,
			Color = Color3.fromRGB(60, 60, 70),
		}, kit)
		steam(pot, 6)
	end

	kit.Parent = model
end

local function buildStall(index: number, parent: Instance)
	local cf = MapService.stallCFrame(index)
	local model = Instance.new("Model")
	model.Name = "Stall_" .. index
	model:SetAttribute("StallIndex", index)
	model:SetAttribute("Kit", true)

	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x, y, z)
	end

	local floor = part({
		Name = "Floor",
		Size = Vector3.new(W, 0.3, D),
		CFrame = at(0, 0.15, 0),
		Color = hex(MapConfig.npcFloorColor),
		Material = Enum.Material.WoodPlanks,
	}, model)
	tag(floor, "StallTint")
	model.PrimaryPart = floor

	local wallColor = hex(MapConfig.wallColor)
	local sideW = (W - E) / 2
	local function wall(name: string, size: Vector3, cframe: CFrame)
		part(
			{ Name = name, Size = size, CFrame = cframe, Color = wallColor, Material = Enum.Material.WoodPlanks },
			model
		)
	end
	wall("WallBack", Vector3.new(W, H, T), at(0, H / 2, D / 2 - T / 2))
	wall("WallLeft", Vector3.new(T, H, D), at(-W / 2 + T / 2, H / 2, 0))
	wall("WallRight", Vector3.new(T, H, D), at(W / 2 - T / 2, H / 2, 0))
	wall("WallFrontLeft", Vector3.new(sideW, H, T), at(-(E / 2 + sideW / 2), H / 2, -D / 2 + T / 2))
	wall("WallFrontRight", Vector3.new(sideW, H, T), at(E / 2 + sideW / 2, H / 2, -D / 2 + T / 2))
	-- Chunky corner posts
	for _, x in { -W / 2, W / 2 } do
		for _, z in { -D / 2, D / 2 } do
			part({
				Name = "Post",
				Size = Vector3.new(1.4, H + 1, 1.4),
				CFrame = at(x, (H + 1) / 2, z),
				Color = Color3.fromRGB(43, 20, 22),
				Material = Enum.Material.Wood,
			}, model)
		end
	end

	part({
		Name = "Barrier",
		Tag = "Barrier",
		Size = Vector3.new(E, H, T),
		CFrame = at(0, H / 2, -D / 2 + T / 2),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Color = Color3.fromRGB(255, 40, 40),
		Material = Enum.Material.Neon,
	}, model)

	part({
		Name = "Zone",
		Tag = "StallZone",
		Size = Vector3.new(W - 2 * T, H, D - 2 * T),
		CFrame = at(0, H / 2, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, model)

	-- The sign board (its SurfaceGui is the owner's glowing name)
	part({
		Name = "Canopy",
		Size = Vector3.new(W, 4, T),
		CFrame = at(0, H + 2, -D / 2 + T / 2),
		Color = Color3.fromRGB(27, 20, 36),
		Material = Enum.Material.Wood,
	}, model)

	local pedestalSize = MapConfig.pedestalSize
	for i, pos in MapConfig.slotPositions do
		local slot = part({
			Name = "Slot_" .. i,
			Tag = "DisplaySlot",
			Size = Vector3.new(pedestalSize[1], pedestalSize[2], pedestalSize[3]),
			CFrame = at(pos[1], 0.3 + pedestalSize[2] / 2, pos[2]),
			Color = hex(MapConfig.pedestalColor),
			Material = Enum.Material.Slate,
		}, model)
		slot:SetAttribute("SlotIndex", i)
	end

	local rs = MapConfig.registerSize
	local register = part({
		Name = "Register",
		Tag = "Register",
		Size = Vector3.new(rs[1], rs[2], rs[3]),
		CFrame = at(MapConfig.registerPosition[1], 0.3 + rs[2] / 2, MapConfig.registerPosition[2]),
		Color = Color3.fromRGB(150, 110, 40),
		Material = Enum.Material.Metal,
	}, model)
	-- Drawer that pops open on collect (client-side, StallFxController)
	deco({
		Name = "RegisterDrawer",
		Size = Vector3.new(rs[1] * 0.8, 0.6, 0.5),
		CFrame = at(MapConfig.registerPosition[1], 0.3 + rs[2] * 0.35, MapConfig.registerPosition[2] - rs[3] / 2 - 0.2),
		Color = Color3.fromRGB(200, 160, 60),
		Material = Enum.Material.Metal,
	}, model)
	local collect = Instance.new("Attachment")
	collect.Name = "CollectPoint"
	collect.Position = Vector3.new(-1.2, 0.5, -rs[3] / 2 - 0.2)
	collect.Parent = register
	local lockPoint = Instance.new("Attachment")
	lockPoint.Name = "LockPoint"
	lockPoint.Position = Vector3.new(1.2, -0.5, -rs[3] / 2 - 0.2)
	lockPoint.Parent = register

	local dz = MapConfig.dropZoneSize
	part({
		Name = "DropZone",
		Tag = "DropZone",
		Size = Vector3.new(dz, 0.1, dz),
		CFrame = at(MapConfig.dropZoneCenter[1], 0.35, MapConfig.dropZoneCenter[2]),
		Color = Color3.fromRGB(255, 200, 80),
		Material = Enum.Material.Neon,
		Transparency = 0.8,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, model)

	part({
		Name = "GuardPetSpot",
		Size = Vector3.new(2, 0.2, 2),
		CFrame = at(MapConfig.guardPetSpot[1], 0.4, MapConfig.guardPetSpot[2]),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, model)
	part({
		Name = "CameraMount",
		Size = Vector3.new(1, 1, 1),
		CFrame = at(MapConfig.cameraMount[1], H + 4.5, MapConfig.cameraMount[2]),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, model)

	local spawnAtt = Instance.new("Attachment")
	spawnAtt.Name = "OwnerSpawn"
	spawnAtt.Position = Vector3.new(MapConfig.ownerSpawn[1], 3, MapConfig.ownerSpawn[2])
	spawnAtt.Parent = floor

	-- Hero lantern on the stall corner (real light)
	local lantern = deco({
		Name = "Lantern",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.6, 1.6, 1.6),
		CFrame = at(-W / 2 + 1.5, H + 5, -D / 2 + 0.5),
		Color = hex(MapConfig.lanternColor),
		Material = Enum.Material.Neon,
	}, model)
	tag(lantern, "Bob")
	local light = Instance.new("PointLight")
	light.Color = hex(MapConfig.lanternColor)
	light.Range = MapConfig.lanternRange
	light.Brightness = MapConfig.lanternBrightness
	light.Shadows = true
	light.Parent = lantern

	MapService.dressStall(model, Random.new(index))
	CollectionService:AddTag(model, "Stall")
	model.Parent = parent
end

local function buildLighting()
	local l = MapConfig.lighting
	local post = MapConfig.post
	Lighting.ClockTime = l.clockTime
	Lighting.Brightness = l.brightness
	Lighting.Ambient = hex(l.ambient)
	Lighting.OutdoorAmbient = hex(l.outdoorAmbient)
	Lighting.FogColor = hex(l.fogColor)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = l.atmosphereDensity
	atmosphere.Haze = l.atmosphereHaze
	atmosphere.Color = hex(l.atmosphereColor)
	atmosphere.Decay = hex(l.atmosphereDecay)
	atmosphere.Parent = Lighting

	local function effect(className: string, name: string): Instance
		local existing = Lighting:FindFirstChild(name)
		if existing then
			return existing
		end
		local inst = Instance.new(className)
		inst.Name = name
		inst.Parent = Lighting
		return inst
	end
	local bloom = effect("BloomEffect", "Bloom") :: BloomEffect
	bloom.Intensity = post.bloomIntensity
	bloom.Size = post.bloomSize
	bloom.Threshold = post.bloomThreshold
	local grade = effect("ColorCorrectionEffect", "Grade") :: ColorCorrectionEffect
	grade.TintColor = hex(post.tint)
	grade.Contrast = post.contrast
	grade.Saturation = post.saturation
	grade.Brightness = post.brightness
	local rays = effect("SunRaysEffect", "SunRays") :: SunRaysEffect
	rays.Enabled = false -- night
	local dof = effect("DepthOfFieldEffect", "CinematicDoF") :: DepthOfFieldEffect
	dof.Enabled = false -- clients turn it on during cinematics only
	dof.FocusDistance = post.cinematicFocusDistance
	dof.InFocusRadius = post.cinematicInFocusRadius
	dof.FarIntensity = post.cinematicFarIntensity
	local sky = effect("Sky", "NightSky") :: Sky
	sky.StarCount = post.starCount
	sky.MoonAngularSize = post.moonAngularSize
	sky.CelestialBodiesShown = true
end

-- A wire between two points with lanterns hanging along it.
local function lanternString(a: Vector3, b: Vector3, parent: Instance)
	local cfg = MapConfig.lanternString
	local length = (b - a).Magnitude
	deco({
		Name = "Wire",
		Size = Vector3.new(0.08, 0.08, length),
		CFrame = CFrame.lookAt((a + b) / 2, b),
		Color = Color3.fromRGB(20, 20, 20),
	}, parent)
	local n = cfg.lanternsPerSegment
	for j = 1, n do
		local t = (j - 0.5) / n
		local sag = math.sin(t * math.pi) * 1.2
		local pos = a:Lerp(b, t) - Vector3.new(0, 0.7 + sag, 0)
		local hero = j == math.ceil(n / 2)
		local lantern = deco({
			Name = if hero then "HeroLantern" else "Lantern",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(cfg.lanternSize, cfg.lanternSize * 1.25, cfg.lanternSize),
			CFrame = CFrame.new(pos),
			Color = hex(cfg.colors[(j - 1) % #cfg.colors + 1]),
			Material = Enum.Material.Neon,
		}, parent)
		lantern:SetAttribute("BobPhase", j)
		tag(lantern, "Bob")
		if hero then
			local light = Instance.new("PointLight")
			light.Color = hex(MapConfig.lanternColor)
			light.Range = cfg.heroRange
			light.Brightness = cfg.heroBrightness
			light.Parent = lantern
			emitter(lantern, {
				Name = "Moths",
				Color = ColorSequence.new(Color3.fromRGB(240, 230, 200)),
				Size = NumberSequence.new(0.08),
				Speed = NumberRange.new(0.5, 1.5),
				Lifetime = NumberRange.new(1, 2),
				Rate = MapConfig.ambient.mothRate,
				SpreadAngle = Vector2.new(180, 180),
				RotSpeed = NumberRange.new(-200, 200),
				Drag = 3,
			})
		end
	end
end

local function buildDragon(parent: Instance)
	local cfg = MapConfig.dragon
	local top = MapConfig.groundTop
	local dragon = Instance.new("Model")
	dragon.Name = "PaperDragon"
	local n = cfg.segments
	-- Coiled around the spawn, open towards the market (south, +Z), head facing the vendor
	local function point(i: number): Vector3
		local angle = math.rad(120) + (i / n) * math.rad(300)
		local y = top + cfg.height + math.sin(i * 0.9) * cfg.wave
		return Vector3.new(math.cos(angle) * cfg.radius, y, math.sin(angle) * cfg.radius)
	end
	for i = 1, n do
		local p = point(i)
		local size = cfg.segmentSize * (0.6 + 0.4 * (i / n))
		deco({
			Name = "Segment",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(size, size, size),
			CFrame = CFrame.new(p),
			Material = Enum.Material.Fabric,
			Color = hex(if i % 2 == 0 then cfg.bodyColor else cfg.bellyColor),
			CastShadow = true,
		}, dragon)
		deco({
			Name = "Stick",
			Size = Vector3.new(0.35, p.Y - top, 0.35),
			CFrame = CFrame.new(p.X, (p.Y + top) / 2, p.Z),
			Material = Enum.Material.Wood,
			Color = Color3.fromRGB(60, 40, 30),
			CanCollide = true,
		}, dragon)
	end
	local headPos = point(n) + Vector3.new(0, 1, 0)
	local facing = (headPos - point(n - 1)) * Vector3.new(1, 0, 1)
	local head = deco({
		Name = "Head",
		Size = Vector3.new(4, 3, 4.5),
		CFrame = CFrame.lookAt(headPos, headPos + facing),
		Material = Enum.Material.Fabric,
		Color = hex(cfg.bodyColor),
		CastShadow = true,
	}, dragon)
	for _, x in { -1, 1 } do
		deco({
			Name = "Eye",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.8, 0.8, 0.8),
			CFrame = head.CFrame * CFrame.new(x * 1.2, 0.6, -2.2),
			Material = Enum.Material.Neon,
			Color = hex(cfg.eyeColor),
		}, dragon)
		deco({
			Name = "Horn",
			ClassName = "WedgePart",
			Size = Vector3.new(0.4, 1.8, 1.2),
			CFrame = head.CFrame * CFrame.new(x * 1.2, 2.2, 1),
			Material = Enum.Material.Metal,
			Color = hex(cfg.bellyColor),
		}, dragon)
	end
	deco({
		Name = "Jaw",
		Size = Vector3.new(3.6, 0.6, 2),
		CFrame = head.CFrame * CFrame.new(0, -1.6, -1.6) * CFrame.Angles(math.rad(15), 0, 0),
		Material = Enum.Material.Fabric,
		Color = hex(cfg.bellyColor),
	}, dragon)
	local glow = Instance.new("PointLight")
	glow.Color = hex(cfg.bodyColor)
	glow.Range = cfg.lightRange
	glow.Brightness = 1.5
	glow.Parent = head
	dragon.Parent = parent
end

local function buildVendor(parent: Instance)
	local top = MapConfig.groundTop
	local vp = MapConfig.vendorPosition
	local vendor = Instance.new("Model")
	vendor.Name = "CrateVendor"
	local base = CFrame.new(vp[1], top, vp[2])
	local function at(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	local counter = part({
		Name = "Counter",
		Tag = "CrateVendor",
		Size = Vector3.new(12, 3.5, 3),
		CFrame = at(0, 1.75, 0),
		Color = hex(MapConfig.vendorColor),
		Material = Enum.Material.Wood,
	}, vendor)
	-- Shopfront: back wall, sides, sloped roof (north of the counter, -Z)
	part({
		Name = "BackWall",
		Size = Vector3.new(14, 11, 1),
		CFrame = at(0, 5.5, -5),
		Color = hex(MapConfig.vendorWallColor),
		Material = Enum.Material.WoodPlanks,
	}, vendor)
	for _, x in { -7, 7 } do
		part({
			Name = "SideWall",
			Size = Vector3.new(1, 11, 6),
			CFrame = at(x, 5.5, -2.5),
			Color = hex(MapConfig.vendorWallColor),
			Material = Enum.Material.WoodPlanks,
		}, vendor)
	end
	part({
		Name = "Roof",
		Size = Vector3.new(16, 0.6, 9),
		CFrame = at(0, 11.5, -2) * CFrame.Angles(math.rad(14), 0, 0),
		Color = hex(MapConfig.vendorRoofColor),
		Material = Enum.Material.Fabric,
	}, vendor)
	-- The hooded merchant
	local robe = hex(MapConfig.merchantRobeColor)
	deco({
		Name = "MerchantBody",
		Size = Vector3.new(2.6, 5, 1.8),
		CFrame = at(0, 2.5, -2.6),
		Material = Enum.Material.Fabric,
		Color = robe,
		CanCollide = true,
		CastShadow = true,
	}, vendor)
	deco({
		Name = "MerchantHood",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2.4, 2.6, 2.4),
		CFrame = at(0, 6, -2.6),
		Material = Enum.Material.Fabric,
		Color = robe,
		CastShadow = true,
	}, vendor)
	deco({
		Name = "MerchantFace",
		Size = Vector3.new(1.4, 1.4, 0.3),
		CFrame = at(0, 5.9, -1.45),
		Color = Color3.new(0, 0, 0),
	}, vendor)
	for _, x in { -0.35, 0.35 } do
		deco({
			Name = "MerchantEye",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.25, 0.25, 0.25),
			CFrame = at(x, 6.05, -1.3),
			Material = Enum.Material.Neon,
			Color = hex(MapConfig.merchantEyeColor),
		}, vendor)
	end
	-- Crates piled on the counter, one per crate tier
	for i, crate in Crates.list do
		local size = 1.2 + i * 0.3
		deco({
			Name = "Crate_" .. crate.id,
			Size = Vector3.new(size, size, size),
			CFrame = at(-4.5 + (i - 1) * 2.6, 3.5 + size / 2, 0) * CFrame.Angles(0, math.rad((i - 2) * 15), 0),
			Material = Enum.Material.WoodPlanks,
			Color = hex(crate.color),
		}, vendor)
	end
	deco({
		Name = "Crate_stack",
		Size = Vector3.new(1.2, 1.2, 1.2),
		CFrame = at(4.4, 5.3, 0) * CFrame.Angles(0, math.rad(30), 0),
		Material = Enum.Material.WoodPlanks,
		Color = hex(Crates.list[1].color),
	}, vendor)
	-- Big swinging lantern sign hanging from the roof edge
	deco({
		Name = "SignChain",
		Size = Vector3.new(0.15, 2.5, 0.15),
		CFrame = at(0, 13.3, 1.5),
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(30, 30, 30),
	}, vendor)
	local sign = deco({
		Name = "LanternSign",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(4, 4, 4),
		CFrame = at(0, 10, 1.5),
		Color = hex(MapConfig.vendorSignColor),
		Material = Enum.Material.Neon,
	}, vendor)
	sway(sign, Vector3.new(0, 4, 0), MapConfig.vendorSignSwingDegrees, MapConfig.vendorSignSwingSpeed)
	local signLight = Instance.new("PointLight")
	signLight.Color = hex(MapConfig.vendorSignColor)
	signLight.Range = 24
	signLight.Brightness = 2
	signLight.Parent = sign
	local signGui = Instance.new("BillboardGui")
	signGui.Size = UDim2.fromScale(10, 2.5)
	signGui.StudsOffset = Vector3.new(0, 3.5, 0)
	signGui.LightInfluence = 0
	signGui.Parent = sign
	label({ Size = UDim2.fromScale(1, 1), Text = "CRATES", TextColor3 = hex(MapConfig.vendorSignColor) }, signGui)
	vendor.PrimaryPart = counter
	vendor.Parent = parent
end

-- Back-alley catwalks, crate stairs, vaultables, steam vents.
local function buildChaseRoutes(parent: Instance, zEnd: number)
	local top = MapConfig.groundTop
	local roof = MapConfig.rooftop
	local folder = Instance.new("Folder")
	folder.Name = "ChaseRoutes"
	local alleyX = MapConfig.walkwayWidth / 2 + D + (MapConfig.plazaSize / 2 - MapConfig.walkwayWidth / 2 - D) / 2
	local half = MapConfig.plazaSize / 2
	local step = MapConfig.climbStepHeight
	local stairDepth = 2
	local walkStart = half + 2 * stairDepth
	local walkEnd = zEnd - 2 * stairDepth
	for _, side in { -1, 1 } do
		local x = side * alleyX
		part({
			Name = "Catwalk",
			Tag = "Rooftop",
			Size = Vector3.new(roof.width, 0.5, walkEnd - walkStart),
			CFrame = CFrame.new(x, top + roof.height - 0.25, (walkStart + walkEnd) / 2),
			Color = hex(roof.color),
			Material = Enum.Material.WoodPlanks,
		}, folder)
		local postX = side * (half - 0.4)
		local z = walkStart
		while z <= walkEnd do
			part({
				Name = "CatwalkPost",
				Size = Vector3.new(0.6, roof.height, 0.6),
				CFrame = CFrame.new(postX, top + roof.height / 2, z),
				Color = Color3.fromRGB(43, 20, 22),
				Material = Enum.Material.Wood,
			}, folder)
			z += roof.postSpacing
		end
		-- Crate stairs at both ends, against the outer edge so the alley stays open
		local stairX = side * (half - 1.25)
		for i, zStair in { half + stairDepth / 2, zEnd - stairDepth / 2 } do
			for s = 1, 2 do
				local height = step * (if i == 1 then s else 3 - s)
				local zs = if i == 1 then zStair + (s - 1) * stairDepth else zStair - (2 - s) * stairDepth
				local crate = part({
					Name = "ClimbCrate",
					Tag = "Climbable",
					Size = Vector3.new(2.5, height, stairDepth),
					CFrame = CFrame.new(stairX, top + height / 2, zs),
					Color = Color3.fromRGB(120, 80, 45),
					Material = Enum.Material.WoodPlanks,
				}, folder)
				crate:SetAttribute("TopY", top + height)
			end
		end
	end
	for _, v in MapConfig.vaultables do
		local h = MapConfig.vaultableHeight
		local isBarrel = v.kind == "barrel"
		part({
			Name = if isBarrel then "Barrel" else "Crate",
			Tag = "Vaultable",
			Shape = if isBarrel then Enum.PartType.Cylinder else Enum.PartType.Block,
			Size = Vector3.new(h, h, h),
			CFrame = CFrame.new(v.x, top + h / 2, v.z)
				* (if isBarrel then CFrame.Angles(0, 0, math.rad(90)) else CFrame.Angles(0, math.rad(v.z % 40), 0)),
			Color = if isBarrel then Color3.fromRGB(90, 50, 30) else Color3.fromRGB(140, 95, 55),
			Material = if isBarrel then Enum.Material.Wood else Enum.Material.WoodPlanks,
		}, folder)
	end
	-- Slide-only shortcuts: banners collide with everyone except a sliding character
	for _, gap in MapConfig.slideBannerGaps do
		local z = MapService.stallCFrame(gap).Position.Z + W / 2 + MapConfig.stallGap / 2
		local h = MapConfig.slideBannerTop - MapConfig.slideBannerBottom
		for _, side in { -1, 1 } do
			local banner = part({
				Name = "SlideBanner",
				Tag = "Slideable",
				Size = Vector3.new(0.3, h, MapConfig.stallGap),
				CFrame = CFrame.new(
					side * (MapConfig.walkwayWidth / 2 + D / 2),
					top + MapConfig.slideBannerBottom + h / 2,
					z
				),
				Color = hex(MapConfig.slideBannerColor),
				Material = Enum.Material.Fabric,
				CollisionGroup = MapService.SLIDE_BLOCK,
			}, folder)
			sway(banner, Vector3.new(0, h / 2, 0), 4, 1.1)
		end
	end
	for _, v in MapConfig.steamVents do
		local grate = deco({
			Name = "SteamVent",
			Size = Vector3.new(2.5, 0.15, 2.5),
			CFrame = CFrame.new(v[1], top + 0.08, v[2]),
			Material = Enum.Material.DiamondPlate,
			Color = Color3.fromRGB(50, 50, 55),
		}, folder)
		steam(grate, 10)
	end
	folder.Parent = parent
end

local function buildGroundDetail(parent: Instance, zEnd: number)
	local top = MapConfig.groundTop
	local rng = Random.new(42)
	local half = MapConfig.plazaSize / 2
	local folder = Instance.new("Folder")
	folder.Name = "Puddles"
	for _ = 1, MapConfig.puddles do
		local size = rng:NextNumber(MapConfig.puddleMinSize, MapConfig.puddleMaxSize)
		local onLane = rng:NextNumber() < 0.6
		local x = if onLane
			then rng:NextNumber(-MapConfig.walkwayWidth / 2 + 2, MapConfig.walkwayWidth / 2 - 2)
			else rng:NextNumber(-half + 4, half - 4)
		local z = if onLane then rng:NextNumber(half + 2, zEnd - 2) else rng:NextNumber(-half + 4, half - 4)
		deco({
			Name = "Puddle",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.04, size, size),
			CFrame = CFrame.new(x, top + 0.07, z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = hex(MapConfig.puddleColor),
			Reflectance = MapConfig.puddleReflectance,
			Transparency = 0.15,
		}, folder)
	end
	-- Paper scraps blowing down the lane
	local scraps = deco({
		Name = "PaperScraps",
		Size = Vector3.new(MapConfig.walkwayWidth, 1, zEnd - half),
		CFrame = CFrame.new(0, top + 1, (half + zEnd) / 2),
		Transparency = 1,
	}, folder)
	emitter(scraps, {
		Name = "Scraps",
		Color = ColorSequence.new(Color3.fromRGB(240, 230, 210)),
		Size = NumberSequence.new(0.25),
		Speed = NumberRange.new(3, 6),
		Lifetime = NumberRange.new(3, 5),
		Rate = MapConfig.ambient.paperScrapRate,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-180, 180),
		EmissionDirection = Enum.NormalId.Front,
		Acceleration = Vector3.new(0, -0.5, 0),
		LightEmission = 0,
	})
	folder.Parent = parent
end

local function buildMap(): Folder
	local map = Instance.new("Folder")
	map.Name = "Map"

	local half = MapConfig.plazaSize / 2
	local zStart = -half
	local zEnd = half + marketLength()
	local length = zEnd - zStart
	local zMid = (zStart + zEnd) / 2
	local top = MapConfig.groundTop

	part({
		Name = "Ground",
		Size = Vector3.new(MapConfig.plazaSize, 2, length),
		CFrame = CFrame.new(0, top - 1, zMid),
		Color = hex(MapConfig.groundColor),
		Material = Enum.Material.Cobblestone,
	}, map)
	part({
		Name = "Plaza",
		Size = Vector3.new(MapConfig.plazaSize, 0.1, MapConfig.plazaSize),
		CFrame = CFrame.new(0, top, 0),
		Color = hex(MapConfig.plazaColor),
		Material = Enum.Material.Cobblestone,
	}, map)
	part({
		Name = "Walkway",
		Size = Vector3.new(MapConfig.walkwayWidth, 0.1, marketLength()),
		CFrame = CFrame.new(0, top, half + marketLength() / 2),
		Color = hex(MapConfig.walkwayColor),
		Material = Enum.Material.Cobblestone,
	}, map)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PlazaSpawn"
	spawn.Size = Vector3.new(6, 0.4, 6)
	spawn.CFrame = CFrame.new(0, top + 0.2, 0)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(70, 60, 110)
	spawn.Material = Enum.Material.Neon
	spawn.Transparency = 0.5
	spawn.TopSurface = Enum.SurfaceType.Smooth
	CollectionService:AddTag(spawn, "PlazaSpawn")
	spawn.Parent = map

	-- Invisible boundary walls: no leaving the map, no void falls.
	local bh = MapConfig.boundaryHeight
	local boundaries = Instance.new("Folder")
	boundaries.Name = "Boundaries"
	boundaries.Parent = map
	local walls = {
		{ Vector3.new(2, bh, length + 4), Vector3.new(-half - 1, bh / 2, zMid) },
		{ Vector3.new(2, bh, length + 4), Vector3.new(half + 1, bh / 2, zMid) },
		{ Vector3.new(MapConfig.plazaSize + 4, bh, 2), Vector3.new(0, bh / 2, zStart - 1) },
		{ Vector3.new(MapConfig.plazaSize + 4, bh, 2), Vector3.new(0, bh / 2, zEnd + 1) },
		{ Vector3.new(MapConfig.plazaSize + 4, 2, length + 4), Vector3.new(0, bh + 1, zMid) },
	}
	for i, w in walls do
		part({ Name = "Boundary" .. i, Size = w[1], CFrame = CFrame.new(w[2]), Transparency = 1 }, boundaries)
	end

	buildVendor(map)

	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = map
	buildDragon(decor)

	-- Plaza lanterns
	for i, pos in MapConfig.plazaLanterns do
		part({
			Name = "Post" .. i,
			Size = Vector3.new(0.5, 8, 0.5),
			CFrame = CFrame.new(pos[1], top + 4, pos[2]),
			Color = Color3.fromRGB(40, 35, 50),
		}, decor)
		local bulb = deco({
			Name = "Lantern" .. i,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.8, 1.8, 1.8),
			CFrame = CFrame.new(pos[1], top + 8.5, pos[2]),
			Color = hex(MapConfig.lanternColor),
			Material = Enum.Material.Neon,
		}, decor)
		local pl = Instance.new("PointLight")
		pl.Color = hex(MapConfig.lanternColor)
		pl.Range = MapConfig.lanternRange
		pl.Brightness = MapConfig.lanternBrightness
		pl.Parent = bulb
	end

	local stallsFolder = Instance.new("Folder")
	stallsFolder.Name = "Stalls"
	stallsFolder.Parent = map
	for i = 1, MapConfig.stallCount do
		buildStall(i, stallsFolder)
	end

	-- Zig-zag lantern strings over the walkway
	local ls = MapConfig.lanternString
	local strings = Instance.new("Folder")
	strings.Name = "LanternStrings"
	strings.Parent = decor
	local x = MapConfig.walkwayWidth / 2
	local z = half + MapConfig.laneMargin
	local side = -1
	while z + ls.zigZagStep <= zEnd - MapConfig.laneMargin do
		local a = Vector3.new(side * x, top + ls.height, z)
		local b = Vector3.new(-side * x, top + ls.height, z + ls.zigZagStep)
		lanternString(a, b, strings)
		z += ls.zigZagStep
		side = -side
	end

	buildChaseRoutes(map, zEnd)
	buildGroundDetail(map, zEnd)

	map.Parent = workspace
	buildLighting()
	return map
end

local function child(parent: Instance, name: string): any
	local inst = parent:FindFirstChild(name, true)
	assert(inst, `{parent:GetFullName()} is missing "{name}"`)
	return inst
end

-- Creates the stall world UI (sign, status bubble, register billboard, coin burst).
local function ensureWorldUi(model: Model): (
	TextLabel,
	TextLabel,
	TextLabel,
	BillboardGui,
	TextLabel,
	Frame,
	TextLabel,
	ParticleEmitter
)
	local canopy = child(model, "Canopy") :: BasePart
	local register = child(model, "Register") :: BasePart
	for _, name in { "SignGui", "StatusGui" } do
		local old = canopy:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local oldRegister = register:FindFirstChild("RegisterGui")
	if oldRegister then
		oldRegister:Destroy()
	end

	local signGui = Instance.new("SurfaceGui")
	signGui.Name = "SignGui"
	signGui.Face = Enum.NormalId.Front
	signGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	signGui.PixelsPerStud = 40
	signGui.LightInfluence = 0
	signGui.Parent = canopy
	local owner = label({ Name = "Owner", Size = UDim2.fromScale(1, 0.55), Text = "" }, signGui)
	MapService.colorSign(model, owner)
	local income = label({
		Name = "Income",
		Size = UDim2.fromScale(1, 0.4),
		Position = UDim2.fromScale(0, 0.58),
		Text = "",
		TextColor3 = Color3.fromHex("#FFD93D"),
	}, signGui)

	local statusGui = Instance.new("BillboardGui")
	statusGui.Name = "StatusGui"
	statusGui.Size = UDim2.fromScale(8, 2)
	statusGui.StudsOffset = Vector3.new(0, 3.5, 0)
	statusGui.LightInfluence = 0
	statusGui.MaxDistance = 120
	statusGui.Parent = canopy
	local status = label({ Name = "Status", Size = UDim2.fromScale(1, 1), Text = "" }, statusGui)

	local shieldGui = Instance.new("BillboardGui")
	shieldGui.Name = "ShieldGui"
	shieldGui.Size = UDim2.fromScale(2.5, 2.5)
	shieldGui.StudsOffset = Vector3.new(0, 6, 0)
	shieldGui.LightInfluence = 0
	shieldGui.MaxDistance = 120
	shieldGui.Enabled = false
	shieldGui.Parent = canopy
	local bubble = Instance.new("Frame")
	bubble.Size = UDim2.fromScale(1, 1)
	bubble.BackgroundColor3 = Color3.fromHex("#5BC0FF")
	bubble.BackgroundTransparency = 0.35
	bubble.Parent = shieldGui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = bubble
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(220, 245, 255)
	stroke.Thickness = 2
	stroke.Parent = bubble
	label({ Size = UDim2.fromScale(1, 1), Text = "🛡" }, bubble)

	local registerGui = Instance.new("BillboardGui")
	registerGui.Name = "RegisterGui"
	registerGui.Size = UDim2.fromScale(5, 2)
	registerGui.StudsOffset = Vector3.new(0, 3, 0)
	registerGui.MaxDistance = 60
	registerGui.LightInfluence = 0
	registerGui.Parent = register
	local amount = label({ Name = "Amount", Size = UDim2.fromScale(1, 0.55), Text = "💰 0" }, registerGui)
	local barBack = Instance.new("Frame")
	barBack.Name = "Bar"
	barBack.Position = UDim2.fromScale(0.1, 0.62)
	barBack.Size = UDim2.fromScale(0.8, 0.18)
	barBack.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
	barBack.Parent = registerGui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromHex("#FFD93D")
	fill.BorderSizePixel = 0
	fill.Parent = barBack
	local full = label({
		Name = "Full",
		Position = UDim2.fromScale(0, 0.8),
		Size = UDim2.fromScale(1, 0.2),
		Text = "FULL",
		TextColor3 = Color3.fromHex("#E5484D"),
		Visible = false,
	}, registerGui)

	local burst = register:FindFirstChild("CoinBurst")
		or emitter(register, {
			Name = "CoinBurst",
			Enabled = false,
			Color = ColorSequence.new(Color3.fromHex("#FFD93D")),
			LightEmission = 0.6,
			Size = NumberSequence.new(0.35, 0),
			Speed = NumberRange.new(6, 10),
			SpreadAngle = Vector2.new(40, 40),
			Lifetime = NumberRange.new(0.6, 0.9),
			Acceleration = Vector3.new(0, -20, 0),
			EmissionDirection = Enum.NormalId.Top,
		})

	return owner, income, status, shieldGui, amount, fill, full, burst :: ParticleEmitter
end

local function collectStall(model: Model): StallParts
	local index = model:GetAttribute("StallIndex")
	assert(type(index) == "number", model:GetFullName() .. " needs a StallIndex attribute")
	local floor = child(model, "Floor") :: BasePart
	local slots: { BasePart } = {}
	for i = 1, #MapConfig.slotPositions do
		slots[i] = child(model, "Slot_" .. i)
	end
	local register = child(model, "Register") :: BasePart
	local owner, income, status, shieldGui, amount, fill, full, burst = ensureWorldUi(model)
	return {
		index = index,
		model = model,
		cframe = floor.CFrame * CFrame.new(0, -floor.Size.Y / 2, 0),
		floor = floor,
		canopy = child(model, "Canopy"),
		barrier = child(model, "Barrier"),
		zone = child(model, "Zone"),
		slots = slots,
		register = register,
		dropZone = child(model, "DropZone"),
		guardSpot = child(model, "GuardPetSpot"),
		cameraMount = child(model, "CameraMount"),
		ownerSpawn = child(model, "OwnerSpawn"),
		collectPoint = child(register, "CollectPoint"),
		lockPoint = child(register, "LockPoint"),
		ownerLabel = owner,
		incomeLabel = income,
		statusLabel = status,
		shieldGui = shieldGui,
		registerAmount = amount,
		registerFill = fill,
		registerFull = full,
		coinBurst = burst,
	}
end

-- The owner's name glows in the stall's neon trim colour.
function MapService.colorSign(model: Model, owner: TextLabel)
	local neon = model:GetAttribute("SignColor")
	if type(neon) == "string" then
		owner.TextColor3 = Color3.fromHex(neon):Lerp(Color3.new(1, 1, 1), 0.35)
		owner.TextStrokeColor3 = Color3.fromHex(neon)
		owner.TextStrokeTransparency = 0.2
	end
end

-- Is a world position inside this part's box?
function MapService.isInside(box: BasePart, position: Vector3): boolean
	local p = box.CFrame:PointToObjectSpace(position)
	local half = box.Size / 2
	return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

-- Delivery check: inside the drop pad's footprint and up to dropZoneHeight above it.
function MapService.inDropZone(stall: StallParts, position: Vector3): boolean
	local pad = stall.dropZone
	local p = pad.CFrame:PointToObjectSpace(position)
	return math.abs(p.X) <= pad.Size.X / 2
		and math.abs(p.Z) <= pad.Size.Z / 2
		and p.Y >= -1
		and p.Y <= MapConfig.dropZoneHeight
end

-- Just outside a stall's entrance, facing the walkway.
function MapService.outsideEntrance(stall: StallParts): CFrame
	return stall.cframe * CFrame.new(0, 3, -D / 2 - StealConfig.lockEjectDistance)
end

function MapService.init()
	PhysicsService:RegisterCollisionGroup(MapService.SLIDE_BLOCK)
	PhysicsService:RegisterCollisionGroup(MapService.SLIDING)
	PhysicsService:CollisionGroupSetCollidable(MapService.SLIDE_BLOCK, MapService.SLIDING, false)
	local map = workspace:FindFirstChild("Map")
	if not map then
		map = buildMap()
	end
	assert(map, "no map")

	local stalls = CollectionService:GetTagged("Stall")
	local byIndex: { [number]: StallParts } = {}
	for _, model in stalls do
		if model:IsA("Model") and model:IsDescendantOf(map) then
			local parts = collectStall(model)
			byIndex[parts.index] = parts
		end
	end
	for i = 1, MapConfig.stallCount do
		assert(byIndex[i], "map is missing Stall_" .. i)
		MapService.stalls[i] = byIndex[i]
	end

	local spawn = CollectionService:GetTagged("PlazaSpawn")[1]
	assert(spawn and spawn:IsA("BasePart"), "map is missing a PlazaSpawn-tagged SpawnLocation")
	MapService.plazaSpawn = spawn

	local counter = CollectionService:GetTagged("CrateVendor")[1]
	assert(counter and counter:IsA("BasePart"), "map is missing a CrateVendor-tagged part")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenCrateShop"
	prompt.ActionText = "Open Crate Shop"
	prompt.ObjectText = "Crate Vendor"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = StealConfig.vendorDistance
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt:SetAttribute("Kind", "vendor")
	prompt.Parent = counter
	MapService.vendorPrompt = prompt
end

function MapService.start() end

return MapService
