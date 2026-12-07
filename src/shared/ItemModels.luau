--!strict
-- Builds greybox item models from Config/Items model descriptions.
-- Every model: an invisible "Root" (PrimaryPart) at the base + described parts
-- named "Part<i>", standing on a rarity pedestal ("Display*" parts, Rarities.display).
-- Epic+ bob and get sparkles unless they already have their own particle.
-- Spin, bob, idle personalities and Legendary orbits run on the client (WorldController).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local MapConfig = require(ReplicatedStorage.Shared.Config.Map)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Format = require(ReplicatedStorage.Shared.Util.Format)

type PartDesc = Types.PartDesc

local ItemModels = {}

ItemModels.ANIM_TAG = "ItemAnim"
ItemModels.LIGHT_TAG = "ItemLight" -- culled by distance on the client

local function vec(values: { number }): Vector3
	return Vector3.new(values[1], values[2], values[3])
end

local function newPart(desc: PartDesc): BasePart
	local part: BasePart
	if desc.shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local p = Instance.new("Part")
		p.Shape = if desc.shape == "Ball"
			then Enum.PartType.Ball
			elseif desc.shape == "Cylinder" then Enum.PartType.Cylinder
			else Enum.PartType.Block
		part = p
	end
	part.Size = vec(desc.size)
	part.Color = Color3.fromHex(desc.color)
	local material = desc.material and (Enum.Material :: any)[desc.material]
	part.Material = material or Enum.Material.SmoothPlastic
	part.Transparency = desc.transparency or 0
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function topOf(desc: Types.ModelDesc): number
	local top = 1
	for _, p in desc.parts do
		top = math.max(top, p.offset[2] + p.size[2] / 2)
	end
	return top
end

local function itemLight(parent: Instance, className: string, color: Color3): Light
	local light = Instance.new(className) :: Light
	light.Color = color
	light.Brightness = MapConfig.itemLightBrightness;
	(light :: any).Range = MapConfig.itemLightRange
	CollectionService:AddTag(light, ItemModels.LIGHT_TAG)
	light.Parent = parent
	return light
end

local function displayPart(model: Model, name: string, props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		(p :: any)[key] = value
	end
	p.Parent = model
	return p
end

-- The rarity pedestal: crate, glass case, velvet cushion, floating platform, golden pedestal.
local function buildDisplay(model: Model, root: BasePart, rarityId: string, itemTop: number)
	local d = Rarities.display[rarityId]
	local color = Color3.fromHex(d.color)
	local rarityColor = Color3.fromHex(Rarities.byId[rarityId].color)
	local lift = d.lift
	if d.kind == "crate" then
		displayPart(model, "DisplayCrate", {
			Size = Vector3.new(2.2, lift, 2.2),
			CFrame = CFrame.new(0, lift / 2, 0),
			Material = Enum.Material.WoodPlanks,
			Color = color,
		})
	elseif d.kind == "glassCase" then
		displayPart(model, "DisplayBase", {
			Size = Vector3.new(2.4, lift, 2.4),
			CFrame = CFrame.new(0, lift / 2, 0),
			Material = Enum.Material.Marble,
			Color = color:Lerp(Color3.new(0, 0, 0), 0.6),
		})
		local h = itemTop + 0.3
		displayPart(model, "DisplayGlass", {
			Size = Vector3.new(2.4, h, 2.4),
			CFrame = CFrame.new(0, lift + h / 2, 0),
			Material = Enum.Material.Glass,
			Color = color,
			Transparency = d.glassTransparency,
		})
	elseif d.kind == "cushion" then
		displayPart(model, "DisplayCushion", {
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(2.2, lift * 1.6, 2.2),
			CFrame = CFrame.new(0, lift / 2, 0),
			Material = Enum.Material.Fabric,
			Color = color,
		})
		local att = Instance.new("Attachment")
		att.Name = "Spotlight"
		att.Position = Vector3.new(0, d.spotHeight, 0)
		att.Parent = root
		local spot = itemLight(att, "SpotLight", rarityColor) :: SpotLight
		spot.Face = Enum.NormalId.Bottom
		spot.Angle = 40
		spot.Brightness = d.spotBrightness
		spot.Range = d.spotHeight + 3
	elseif d.kind == "floating" then
		displayPart(model, "DisplayPlatform", {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.2, 2.4, 2.4),
			CFrame = CFrame.new(0, lift - 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Neon,
			Color = color,
			Transparency = 0.3,
		})
		itemLight(root, "PointLight", rarityColor)
	else -- golden: pedestal, beam of light, orbiting particles, hum
		displayPart(model, "DisplayPedestal", {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(lift, 2.2, 2.2),
			CFrame = CFrame.new(0, lift / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Metal,
			Color = color,
		})
		displayPart(model, "DisplayRing", {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.12, 2.5, 2.5),
			CFrame = CFrame.new(0, lift, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Neon,
			Color = color,
		})
		local a0 = Instance.new("Attachment")
		a0.Name = "BeamBottom"
		a0.Position = Vector3.new(0, lift, 0)
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Name = "BeamTop"
		a1.Position = Vector3.new(0, d.beamHeight, 0)
		a1.Parent = root
		local beam = Instance.new("Beam")
		beam.Name = "LightBeam"
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Width0 = d.beamWidth
		beam.Width1 = d.beamWidth * 1.4
		beam.Color = ColorSequence.new(color)
		beam.LightEmission = 1
		beam.Transparency = NumberSequence.new(0.55, 1)
		beam.FaceCamera = true
		beam.Parent = root
		for i = 1, 2 do
			local orbit = Instance.new("Attachment")
			orbit.Name = "Orbit"
			orbit:SetAttribute("Phase", i * math.pi)
			orbit:SetAttribute("Radius", d.orbitRadius)
			orbit:SetAttribute("Speed", d.orbitSpeed)
			orbit:SetAttribute("Height", lift + itemTop * 0.6)
			orbit.Position = Vector3.new(d.orbitRadius, lift + itemTop * 0.6, 0)
			orbit.Parent = root
			local e = Instance.new("ParticleEmitter")
			e.Color = ColorSequence.new(color)
			e.LightEmission = 1
			e.Rate = 12
			e.Lifetime = NumberRange.new(0.6)
			e.Speed = NumberRange.new(0)
			e.Size = NumberSequence.new(0.25, 0)
			e.Parent = orbit
		end
		itemLight(root, "PointLight", rarityColor)
		local hum = Sounds.legendaryHum
		if hum.id ~= 0 then
			local sound = Instance.new("Sound")
			sound.Name = "Hum"
			sound.SoundId = "rbxassetid://" .. hum.id
			sound.Volume = hum.volume
			sound.Looped = true
			sound.RollOffMaxDistance = d.humDistance
			sound.Playing = true
			sound.Parent = root
		end
	end
end

-- Builds the model at the origin. Caller pivots it into place.
-- opts.carried: unanchored, massless, welded to Root (for carrying above a head).
-- opts.visual: a bare client-side copy (no pedestal, label, light or tags) for effects.
function ItemModels.build(itemId: string, opts: { carried: boolean?, visual: boolean? }?): Model
	local def = Items.byId[itemId]
	assert(def, "unknown item " .. itemId)
	local rarity = Rarities.byId[def.rarity]
	local carried = opts ~= nil and opts.carried == true
	local bare = carried or (opts ~= nil and opts.visual == true)
	local lift = if bare then 0 else Rarities.display[def.rarity].lift

	local model = Instance.new("Model")
	model.Name = def.id
	model:SetAttribute("ItemId", def.id)

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 0.2, 1)
	root.Transparency = 1
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Anchored = not carried
	root.Massless = true
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root

	for i, desc in def.model.parts do
		local part = newPart(desc)
		part.Name = "Part" .. i
		local rot = desc.rotation or { 0, 0, 0 }
		part.CFrame = CFrame.new(vec(desc.offset) + Vector3.new(0, lift, 0))
			* CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
		if carried then
			part.Anchored = false
			part.Massless = true
			-- Classic Weld with a fixed offset (like accessories): no dependency on
			-- where the parts happen to be when the weld becomes active.
			local weld = Instance.new("Weld")
			weld.Part0 = root
			weld.Part1 = part
			weld.C0 = part.CFrame -- root sits at the origin here, so this is the offset
			weld.Parent = part
		end
		part.Parent = model
	end

	local color = Color3.fromHex(rarity.color)

	if not bare then
		buildDisplay(model, root, def.rarity, topOf(def.model))
	end

	local particle = def.model.particle
	local fancy = rarity.sortOrder >= Rarities.fancyFromSortOrder
	if particle or fancy then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "Effect"
		if particle then
			emitter.Color = ColorSequence.new(Color3.fromHex(particle.color))
			emitter.Rate = particle.rate
			emitter.Speed = NumberRange.new(particle.speed)
			emitter.Lifetime = NumberRange.new(particle.lifetime)
			emitter.Size = NumberSequence.new(particle.size, 0)
			emitter.SpreadAngle = Vector2.new(15, 15)
			emitter.Acceleration = Vector3.new(0, 1, 0)
		else
			-- Sparkles-style emitter in the rarity colour
			emitter.Color = ColorSequence.new(color)
			emitter.Rate = 4
			emitter.Speed = NumberRange.new(0.5, 1)
			emitter.Lifetime = NumberRange.new(0.8, 1.4)
			emitter.Size = NumberSequence.new(0.2, 0)
			emitter.SpreadAngle = Vector2.new(180, 180)
		end
		emitter.Transparency = NumberSequence.new(0.2, 1)
		emitter.LightEmission = 0.8
		-- Emit from the visual centre of the item
		local att = Instance.new("Attachment")
		att.Name = "EffectPoint"
		att.Position = Vector3.new(0, lift + topOf(def.model) * 0.6, 0)
		att.Parent = root
		emitter.Parent = att
	end

	if opts and opts.visual then
		return model
	end
	if not carried then
		model:SetAttribute("Spin", def.model.spin or 0)
		model:SetAttribute("Bob", fancy)
		CollectionService:AddTag(model, ItemModels.ANIM_TAG)
	end

	-- Name in rarity colour and +X/s, visible within 40 studs.
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "ItemBillboard"
	billboard.Size = UDim2.fromScale(6, 1.4)
	billboard.StudsOffset = Vector3.new(0, topOf(def.model) + lift + 1, 0)
	billboard.MaxDistance = MapConfig.itemBillboardDistance
	billboard.LightInfluence = 0
	billboard.Adornee = root
	local name = Instance.new("TextLabel")
	name.Name = "ItemName"
	name.BackgroundTransparency = 1
	name.Size = UDim2.fromScale(1, 0.55)
	name.Text = def.name
	name.TextColor3 = color
	name.TextScaled = true
	name.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	name.TextStrokeTransparency = 0.4
	name.Parent = billboard
	local income = Instance.new("TextLabel")
	income.Name = "Income"
	income.BackgroundTransparency = 1
	income.Position = UDim2.fromScale(0, 0.55)
	income.Size = UDim2.fromScale(1, 0.45)
	income.Text = Format.perSecond(def.incomePerSecond)
	income.TextColor3 = Color3.fromHex("#FFD93D")
	income.TextScaled = true
	income.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	income.TextStrokeTransparency = 0.4
	income.Parent = billboard
	billboard.Parent = root

	return model
end

-- "Stolen!" ghost outline shown on a pedestal while its item is carried away.
function ItemModels.ghost(itemId: string): Model
	local def = Items.byId[itemId]
	local model = Instance.new("Model")
	model.Name = "StolenGhost"
	local box = Instance.new("Part")
	box.Name = "Root"
	local height = if def then topOf(def.model) else 2
	box.Size = Vector3.new(2, height, 2)
	box.CFrame = CFrame.new(0, height / 2, 0)
	box.Anchored = true
	box.CanCollide = false
	box.CanTouch = false
	box.CanQuery = false
	box.Material = Enum.Material.ForceField
	box.Color = Color3.fromHex("#FF4D4D")
	box.Transparency = 0.3
	box.Parent = model
	model.PrimaryPart = box
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromScale(5, 1.2)
	billboard.StudsOffset = Vector3.new(0, height / 2 + 1, 0)
	billboard.MaxDistance = MapConfig.itemBillboardDistance
	billboard.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = "Stolen!"
	label.TextColor3 = Color3.fromHex("#FF4D4D")
	label.TextScaled = true
	label.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	label.TextStrokeTransparency = 0.3
	label.Parent = billboard
	billboard.Parent = box
	return model
end

return ItemModels
