--!strict
-- Builds the greybox map from Config/Map, unless Workspace already has a "Map"
-- folder (a hand-built map with the same names and tags replaces this one).
-- Then collects every named stall part and makes sure world UI exists.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapConfig = require(ReplicatedStorage.Shared.Config.Map)
local StealConfig = require(ReplicatedStorage.Shared.Config.Steal)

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

local function buildStall(index: number, parent: Instance)
	local cf = MapService.stallCFrame(index)
	local model = Instance.new("Model")
	model.Name = "Stall_" .. index
	model:SetAttribute("StallIndex", index)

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
	model.PrimaryPart = floor

	local wallColor = hex(MapConfig.wallColor)
	local sideW = (W - E) / 2
	part(
		{ Name = "WallBack", Size = Vector3.new(W, H, T), CFrame = at(0, H / 2, D / 2 - T / 2), Color = wallColor },
		model
	)
	part(
		{ Name = "WallLeft", Size = Vector3.new(T, H, D), CFrame = at(-W / 2 + T / 2, H / 2, 0), Color = wallColor },
		model
	)
	part(
		{ Name = "WallRight", Size = Vector3.new(T, H, D), CFrame = at(W / 2 - T / 2, H / 2, 0), Color = wallColor },
		model
	)
	part({
		Name = "WallFrontLeft",
		Size = Vector3.new(sideW, H, T),
		CFrame = at(-(E / 2 + sideW / 2), H / 2, -D / 2 + T / 2),
		Color = wallColor,
	}, model)
	part({
		Name = "WallFrontRight",
		Size = Vector3.new(sideW, H, T),
		CFrame = at(E / 2 + sideW / 2, H / 2, -D / 2 + T / 2),
		Color = wallColor,
	}, model)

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

	part({
		Name = "Canopy",
		Size = Vector3.new(W, 4, T),
		CFrame = at(0, H + 2, -D / 2 + T / 2),
		Color = Color3.fromRGB(40, 30, 60),
	}, model)
	part({
		Name = "Awning",
		Size = Vector3.new(W + 2, 0.4, 5),
		CFrame = at(0, H + 0.2, -D / 2 - 2) * CFrame.Angles(math.rad(-12), 0, 0),
		Color = hex(MapConfig.npcFloorColor),
		Material = Enum.Material.Fabric,
		CanCollide = false,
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

	local lantern = part({
		Name = "Lantern",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.6, 1.6, 1.6),
		CFrame = at(-W / 2 + 1.5, H + 5, -D / 2 + 0.5),
		Color = hex(MapConfig.lanternColor),
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, model)
	local light = Instance.new("PointLight")
	light.Color = hex(MapConfig.lanternColor)
	light.Range = MapConfig.lanternRange
	light.Brightness = MapConfig.lanternBrightness
	light.Parent = lantern

	CollectionService:AddTag(model, "Stall")
	model.Parent = parent
end

local function buildLighting()
	local l = MapConfig.lighting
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
		Material = Enum.Material.Slate,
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

	-- Crate Vendor booth at the north edge of the plaza
	local vendor = Instance.new("Model")
	vendor.Name = "CrateVendor"
	local vp = MapConfig.vendorPosition
	local counter = part({
		Name = "Counter",
		Tag = "CrateVendor",
		Size = Vector3.new(12, 3.5, 3),
		CFrame = CFrame.new(vp[1], top + 1.75, vp[2]),
		Color = hex(MapConfig.vendorColor),
		Material = Enum.Material.Wood,
	}, vendor)
	part({
		Name = "PostLeft",
		Size = Vector3.new(0.6, 10, 0.6),
		CFrame = CFrame.new(vp[1] - 5.5, top + 5, vp[2] - 1.5),
		Color = hex(MapConfig.vendorColor),
	}, vendor)
	part({
		Name = "PostRight",
		Size = Vector3.new(0.6, 10, 0.6),
		CFrame = CFrame.new(vp[1] + 5.5, top + 5, vp[2] - 1.5),
		Color = hex(MapConfig.vendorColor),
	}, vendor)
	local sign = part({
		Name = "LanternSign",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(4, 4, 4),
		CFrame = CFrame.new(vp[1], top + 11, vp[2] - 1.5),
		Color = hex(MapConfig.vendorSignColor),
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, vendor)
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
	vendor.Parent = map

	-- Plaza lanterns
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = map
	for i, pos in MapConfig.plazaLanterns do
		part({
			Name = "Post" .. i,
			Size = Vector3.new(0.5, 8, 0.5),
			CFrame = CFrame.new(pos[1], top + 4, pos[2]),
			Color = Color3.fromRGB(40, 35, 50),
		}, decor)
		local bulb = part({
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

	-- String lights across the walkway between facing stalls (neon only, no lights)
	for k = 1, MapConfig.stallsPerSide do
		local west = MapService.stallCFrame(k)
		local z = west.Position.Z
		local y = top + H + 4
		local x0 = -MapConfig.walkwayWidth / 2
		local x1 = MapConfig.walkwayWidth / 2
		part({
			Name = "StringWire" .. k,
			Size = Vector3.new(x1 - x0, 0.08, 0.08),
			CFrame = CFrame.new(0, y, z),
			Color = Color3.fromRGB(20, 20, 20),
			CanCollide = false,
		}, decor)
		local bulbs = MapConfig.stringLightBulbs
		for b = 1, bulbs do
			local t = b / (bulbs + 1)
			local colors = MapConfig.stringLightColors
			part({
				Name = "Bulb",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(0.5, 0.5, 0.5),
				CFrame = CFrame.new(x0 + (x1 - x0) * t, y - 0.35, z),
				Color = hex(colors[(b - 1) % #colors + 1]),
				Material = Enum.Material.Neon,
				CanCollide = false,
			}, decor)
		end
	end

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
	if not burst then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "CoinBurst"
		emitter.Enabled = false
		emitter.Color = ColorSequence.new(Color3.fromHex("#FFD93D"))
		emitter.LightEmission = 0.6
		emitter.Size = NumberSequence.new(0.35, 0)
		emitter.Speed = NumberRange.new(6, 10)
		emitter.SpreadAngle = Vector2.new(40, 40)
		emitter.Lifetime = NumberRange.new(0.6, 0.9)
		emitter.Acceleration = Vector3.new(0, -20, 0)
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.Parent = register
		burst = emitter
	end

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
