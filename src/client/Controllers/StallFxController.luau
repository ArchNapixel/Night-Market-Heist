--!strict
-- Stall effects (cosmetic, every client):
--  * lock: shutters slam down over the entrance, chains rattle, a padlock snaps
--    shut and glows; when it ends the shutters roll up and the padlock drops
--  * register: the drawer pops open with a cha-ching on every collect and coins
--    fly to the owner; a FULL register rattles and spills coins
--  * guard pet: sleeps, wakes and growls at intruders, jumps and tugs during a
--    grab, level 2 chases a thief out of the stall, happy bounce after a catch
--  * security camera: sweeps, snaps to track an intruder, rec light blinks
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Anims = require(ReplicatedStorage.Shared.Config.Animations)
local Theme = require(script.Parent.Parent.Ui.Theme)
local SoundController = require(script.Parent.SoundController)
local CameraController = require(script.Parent.CameraController)

local StallFxController = {}

local fx = Anims.stallFx
local localPlayer = Players.LocalPlayer
local rng = Random.new()

local function find(stall: Model, name: string): BasePart?
	local p = stall:FindFirstChild(name, true)
	return if p and p:IsA("BasePart") then p else nil
end

local function ownerOf(stall: Model): number
	local id = stall:GetAttribute("OwnerUserId")
	return if type(id) == "number" then id else 0
end

local function rootOf(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function isInside(box: BasePart, position: Vector3): boolean
	local p = box.CFrame:PointToObjectSpace(position)
	local half = box.Size / 2
	return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

-- Where a thief's firecracker went off in this stall (pet and camera look there), if active.
local function distraction(stall: Model): Vector3?
	local untilTime = stall:GetAttribute("DistractedUntil")
	local pos = stall:GetAttribute("DistractPos")
	if type(untilTime) == "number" and workspace:GetServerTimeNow() < untilTime and typeof(pos) == "Vector3" then
		return pos
	end
	return nil
end

-- The first non-owner standing inside the stall, if any.
local function intruderIn(stall: Model): BasePart?
	local zone = find(stall, "Zone")
	if not zone then
		return nil
	end
	local owner = ownerOf(stall)
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if player.UserId ~= owner and root and isInside(zone, root.Position) then
			return root
		end
	end
	return nil
end

local function newPart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	for key, value in props do
		(p :: any)[key] = value
	end
	return p
end

-- Lock shutters ---------------------------------------------------------------

type Shutter = { slats: { Part }, padlock: Part, barrier: BasePart, down: boolean }
local shutters: { [Model]: Shutter } = {}

local function slatCFrame(s: Shutter, i: number, down: boolean): CFrame
	local b = s.barrier
	local h = b.Size.Y / fx.shutterSlats
	local y = if down then b.Size.Y / 2 - (i - 0.5) * h else b.Size.Y / 2 - h / 2
	return b.CFrame * CFrame.new(0, y, -b.Size.Z / 2 - 0.2)
end

local function shutterFor(stall: Model): Shutter?
	local existing = shutters[stall]
	if existing then
		return existing
	end
	local barrier = find(stall, "Barrier")
	if not barrier then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "ShutterFx"
	folder.Parent = stall
	local s: Shutter = { slats = {}, padlock = (nil :: any) :: Part, barrier = barrier, down = false }
	for i = 1, fx.shutterSlats do
		local slat = newPart({
			Name = "Slat",
			Size = Vector3.new(barrier.Size.X, barrier.Size.Y / fx.shutterSlats - 0.08, 0.3),
			Material = Enum.Material.DiamondPlate,
			Color = Theme.hex(fx.shutterColor),
			Transparency = 1,
			Parent = folder,
		})
		s.slats[i] = slat
		slat.CFrame = slatCFrame(s, i, false)
	end
	local padlock = newPart({
		Name = "Padlock",
		Size = Vector3.new(1, 1.2, 0.4),
		Material = Enum.Material.Neon,
		Color = Theme.hex(fx.padlockColor),
		Transparency = 1,
		Parent = folder,
	})
	local glow = Instance.new("PointLight")
	glow.Color = padlock.Color
	glow.Range = 10
	glow.Enabled = false
	glow.Parent = padlock
	s.padlock = padlock
	shutters[stall] = s
	return s
end

local function setShutter(stall: Model, down: boolean, animate: boolean)
	local s = shutterFor(stall)
	if not s or s.down == down then
		return
	end
	s.down = down
	local b = s.barrier
	local lockSpot = b.CFrame * CFrame.new(0, -b.Size.Y / 2 + 1.5, -b.Size.Z / 2 - 0.5)
	local glow = s.padlock:FindFirstChildOfClass("PointLight") :: PointLight
	if down then
		for i, slat in s.slats do
			slat.CFrame = slatCFrame(s, i, false)
			slat.Transparency = 0
			local tween = TweenService:Create(
				slat,
				TweenInfo.new(if animate then fx.shutterSeconds else 0, Enum.EasingStyle.Bounce),
				{ CFrame = slatCFrame(s, i, true) }
			)
			if animate then
				task.delay((i - 1) * 0.04, function()
					tween:Play()
				end)
			else
				tween:Play()
			end
		end
		s.padlock.CFrame = lockSpot * CFrame.new(0, 1.5, 0)
		s.padlock.Transparency = 0
		glow.Enabled = true
		TweenService:Create(s.padlock, TweenInfo.new(if animate then 0.25 else 0, Enum.EasingStyle.Back), {
			CFrame = lockSpot,
		}):Play()
		if animate then
			SoundController.playAt("shutterDown", b)
			SoundController.playAt("chains", b)
			if ownerOf(stall) == localPlayer.UserId then
				CameraController.shake("lock")
			end
		end
	else
		for i, slat in s.slats do
			local tween = TweenService:Create(slat, TweenInfo.new(0.5, Enum.EasingStyle.Quad), {
				CFrame = slatCFrame(s, i, false),
			})
			tween.Completed:Once(function()
				if not s.down then
					slat.Transparency = 1
				end
			end)
			tween:Play()
		end
		glow.Enabled = false
		-- the padlock drops off and fades
		TweenService:Create(s.padlock, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = lockSpot * CFrame.new(0, -1.2, -0.6) * CFrame.Angles(math.rad(70), 0, 0),
			Transparency = 1,
		}):Play()
		if animate then
			SoundController.playAt("shutterUp", b)
		end
	end
end

-- Register ---------------------------------------------------------------------

local registerBases: { [BasePart]: CFrame } = {}

local function onCollected(stall: Model)
	local drawer = find(stall, "RegisterDrawer")
	local register = find(stall, "Register")
	if drawer then
		local base = drawer.CFrame
		local look = stall:GetPivot().LookVector
		local out = TweenService:Create(drawer, TweenInfo.new(0.12, Enum.EasingStyle.Back), {
			CFrame = base + look * fx.drawerOut,
		})
		out:Play()
		task.delay(fx.drawerSeconds, function()
			TweenService:Create(drawer, TweenInfo.new(0.2), { CFrame = base }):Play()
		end)
	end
	if register then
		SoundController.playAt("coinCollect", register)
	end
	-- coins fly from the register to the owner
	local owner = Players:GetPlayerByUserId(ownerOf(stall))
	local target = owner and rootOf(owner)
	if register and target then
		for i = 1, fx.flyingCoins do
			local coin = newPart({
				Name = "FlyingCoin",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.15, 0.7, 0.7),
				Material = Enum.Material.Neon,
				Color = Theme.hex("#FFD93D"),
				Position = register.Position + Vector3.new(rng:NextNumber(-1, 1), 1.5, rng:NextNumber(-1, 1)),
				Parent = workspace,
			})
			task.delay(i * 0.04, function()
				local tween = TweenService:Create(
					coin,
					TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ Position = target.Position }
				)
				tween.Completed:Once(function()
					coin:Destroy()
				end)
				tween:Play()
			end)
		end
	end
end

local function updateRegister(stall: Model, t: number)
	local register = find(stall, "Register")
	if not register then
		return
	end
	local full = stall:GetAttribute("RegisterFull") == true
	local base = registerBases[register]
	if full and not base then
		registerBases[register] = register.CFrame
		base = register.CFrame
	end
	local spill = register:FindFirstChild("Spill")
	if full and not spill then
		local e = Instance.new("ParticleEmitter")
		e.Name = "Spill"
		e.Color = ColorSequence.new(Theme.hex("#FFD93D"))
		e.LightEmission = 0.5
		e.Size = NumberSequence.new(0.3)
		e.Speed = NumberRange.new(3, 6)
		e.SpreadAngle = Vector2.new(35, 35)
		e.Lifetime = NumberRange.new(0.6, 0.9)
		e.Acceleration = Vector3.new(0, -25, 0)
		e.Rate = fx.spillRate
		e.EmissionDirection = Enum.NormalId.Top
		e.Parent = register
	elseif not full and spill then
		spill:Destroy()
	end
	if base then
		if full then
			local r = fx.registerRattle
			register.CFrame = base
				* CFrame.new(rng:NextNumber(-r, r), 0, rng:NextNumber(-r, r))
				* CFrame.Angles(0, math.rad(math.sin(t * 40) * 2), 0)
		else
			register.CFrame = base
			registerBases[register] = nil
		end
	end
end

-- Guard pet --------------------------------------------------------------------

type Pet = { model: Model, base: CFrame, offsets: { [BasePart]: CFrame }, alert: boolean }
local pets: { [Model]: Pet } = {}
local happyUntil: { [Model]: number } = {}

local function petFor(stall: Model): Pet?
	local model = stall:FindFirstChild("GuardPet")
	if not model or not model:IsA("Model") or not model.PrimaryPart then
		return nil
	end
	local pet = pets[model]
	if pet then
		return pet
	end
	local base = model:GetPivot()
	local offsets: { [BasePart]: CFrame } = {}
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			offsets[p] = base:ToObjectSpace(p.CFrame)
		end
	end
	local created: Pet = { model = model, base = base, offsets = offsets, alert = false }
	pets[model] = created
	return created
end

local HEAD_PARTS = { Head = true, Mane = true, EarL = true, EarR = true, EyeL = true, EyeR = true, Helm = true }
local headPivot = CFrame.new(0, 1.9, 0.6)

local function updatePet(stall: Model, t: number, moveParts: { BasePart }, moveFrames: { CFrame })
	local pet = petFor(stall)
	if not pet then
		return
	end
	local index = stall:GetAttribute("StallIndex")
	local level = pet.model:GetAttribute("Level")
	local intruder = intruderIn(stall)
	local grabber: BasePart? = nil
	local chased: BasePart? = nil
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("GrabStall") == index and player:GetAttribute("GrabRarity") ~= nil then
			grabber = rootOf(player)
		end
		if type(level) == "number" and level >= 2 and player:GetAttribute("CarryingFromStall") == index then
			local root = rootOf(player)
			if root and (root.Position - pet.base.Position).Magnitude <= fx.petChaseRange then
				chased = root
			end
		end
	end
	local happy = (happyUntil[stall] or 0) > os.clock()
	local bang = distraction(stall)
	if bang then
		-- a firecracker: the pet forgets everyone and chases the noise
		grabber = nil
		intruder = nil
	end
	local awake = intruder ~= nil or grabber ~= nil or chased ~= nil or happy or bang ~= nil
	if awake and not pet.alert then
		SoundController.playAt("growl", pet.model.PrimaryPart :: BasePart)
	end
	pet.alert = awake

	local body = pet.base
	local headTilt = CFrame.identity
	local tail = CFrame.identity
	local ears = CFrame.identity
	local runTo: Vector3? = if bang then bang elseif chased then chased.Position else nil
	if runTo then
		-- level 2 chases a thief a few studs out (or any pet runs at a firecracker), then returns
		local flat = Vector3.new(runTo.X, pet.base.Position.Y, runTo.Z)
		local dir = flat - pet.base.Position
		local dist = math.min(dir.Magnitude, fx.petChaseStuds)
		local pos = pet.base.Position + (if dir.Magnitude > 0 then dir.Unit * dist else Vector3.zero)
		-- the pet's face is its +Z, so look away from the thief to face them
		body = (if dir.Magnitude > 0.1 then CFrame.lookAt(pos, pos - dir.Unit) else pet.base.Rotation + pos)
			+ Vector3.new(0, math.abs(math.sin(t * 12)) * 0.6, 0)
	elseif grabber then
		-- jumps and tugs towards the thief
		local dir = (grabber.Position - pet.base.Position) * Vector3.new(1, 0, 1)
		local tug = if dir.Magnitude > 0
			then dir.Unit * fx.petTugStuds * (0.5 + 0.5 * math.sin(t * 14))
			else Vector3.zero
		body = pet.base + tug + Vector3.new(0, math.abs(math.sin(t * 10)) * 0.7, 0)
		tail = CFrame.Angles(0, math.rad(math.sin(t * 20) * 30), 0)
	elseif happy then
		body = pet.base + Vector3.new(0, math.abs(math.sin(t * 9)) * 0.5, 0)
		tail = CFrame.Angles(0, math.rad(math.sin(t * 25) * 45), 0)
	elseif intruder then
		-- standing, growling, eyes on the intruder
		local dir = (intruder.Position - pet.base.Position) * Vector3.new(1, 0, 1)
		if dir.Magnitude > 0.1 then
			body = CFrame.lookAt(pet.base.Position, pet.base.Position - dir) -- the pet's face is +Z
		end
	else
		-- asleep: lying lower, head down, ears twitching, the odd yawn
		body = pet.base * CFrame.new(0, -fx.petSleepDrop, 0)
		local yawn = (t % fx.petYawnEvery) < 1.2
		headTilt = CFrame.Angles(math.rad(if yawn then -25 else 20), 0, 0)
		ears = CFrame.Angles(0, 0, math.rad(if (t * 1.3) % 3 < 0.12 then 25 else 0))
	end
	for p, offset in pet.offsets do
		local cf = body * offset
		if HEAD_PARTS[p.Name] then
			cf = body * headPivot * headTilt * headPivot:Inverse() * offset
			if p.Name == "EarL" or p.Name == "EarR" then
				cf *= ears
			end
		elseif p.Name == "Tail" then
			cf *= tail
		end
		table.insert(moveParts, p)
		table.insert(moveFrames, cf)
		if p.Name == "EyeL" or p.Name == "EyeR" then
			p.Color = if awake then Theme.hex("#FF2E2E") else Theme.hex("#111111")
		end
	end
end

-- Security camera --------------------------------------------------------------

type Cam = { model: Model, mount: Vector3, offsets: { [BasePart]: CFrame }, yaw: number }
local cams: { [Model]: Cam } = {}

local function updateCamera(stall: Model, t: number, dt: number, moveParts: { BasePart }, moveFrames: { CFrame })
	local model = stall:FindFirstChild("SecurityCamera")
	if not model or not model:IsA("Model") then
		return
	end
	local cam = cams[model]
	if not cam then
		local mount = find(stall, "CameraMount")
		local origin = if mount then mount.Position else model:GetPivot().Position
		local offsets: { [BasePart]: CFrame } = {}
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") then
				offsets[p] = CFrame.new(origin):ToObjectSpace(p.CFrame)
			end
		end
		cam = { model = model, mount = origin, offsets = offsets, yaw = 0 }
		cams[model] = cam
	end
	local c = cam :: Cam
	local target = math.rad(math.sin(t * fx.cameraSweepSpeed) * fx.cameraSweepDegrees)
	local intruderRoot = intruderIn(stall)
	local watch: Vector3? = distraction(stall) or (if intruderRoot then intruderRoot.Position else nil)
	local intruder = watch ~= nil
	if watch then
		-- snap to track: yaw from the camera's resting look direction to the intruder (or the bang)
		local body = c.model:FindFirstChild("Body") :: BasePart?
		local rest = if body then (CFrame.new(c.mount) * c.offsets[body]).LookVector else Vector3.zAxis
		local to = (watch - c.mount) * Vector3.new(1, 0, 1)
		local from = rest * Vector3.new(1, 0, 1)
		if to.Magnitude > 0.1 and from.Magnitude > 0.1 then
			target = math.atan2(from.Unit:Cross(to.Unit).Y, from.Unit:Dot(to.Unit))
		end
	end
	c.yaw += (target - c.yaw) * math.min(1, dt * (if intruder then 12 else 3))
	local turn = CFrame.new(c.mount) * CFrame.Angles(0, c.yaw, 0)
	for p, offset in c.offsets do
		table.insert(moveParts, p)
		table.insert(moveFrames, turn * offset)
		if p.Name == "RecLight" then
			p.Transparency = if (t % (fx.recBlinkSeconds * 2)) < fx.recBlinkSeconds then 0 else 0.9
		end
	end
end

-- Wiring --------------------------------------------------------------------------

local function watchStall(stall: Instance)
	if not stall:IsA("Model") then
		return
	end
	setShutter(stall, stall:GetAttribute("Locked") == true, false)
	stall:GetAttributeChangedSignal("Locked"):Connect(function()
		setShutter(stall, stall:GetAttribute("Locked") == true, true)
	end)
	stall:GetAttributeChangedSignal("CollectedAt"):Connect(function()
		onCollected(stall)
	end)
end

local function onMoment(m: Types.MomentPayload)
	if m.kind ~= "catch" or not m.otherUserId then
		return
	end
	-- the catcher's own guard pet does a happy bounce
	for _, stall in CollectionService:GetTagged("Stall") do
		if stall:IsA("Model") and ownerOf(stall) == m.otherUserId then
			happyUntil[stall] = os.clock() + fx.petHappySeconds
		end
	end
end

function StallFxController.start()
	for _, stall in CollectionService:GetTagged("Stall") do
		watchStall(stall)
	end
	CollectionService:GetInstanceAddedSignal("Stall"):Connect(watchStall)
	Net.re("Moment").OnClientEvent:Connect(onMoment)

	local moveParts: { BasePart } = {}
	local moveFrames: { CFrame } = {}
	RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()
		table.clear(moveParts)
		table.clear(moveFrames)
		for _, stall in CollectionService:GetTagged("Stall") do
			if stall:IsA("Model") then
				updateRegister(stall, t)
				updatePet(stall, t, moveParts, moveFrames)
				updateCamera(stall, t, dt, moveParts, moveFrames)
			end
		end
		if #moveParts > 0 then
			workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
	-- Upgrades rebuild pets and cameras; forget the old models.
	task.spawn(function()
		while true do
			task.wait(5)
			for model in pets do
				if not model.Parent then
					pets[model] = nil
				end
			end
			for model in cams do
				if not model.Parent then
					cams[model] = nil
				end
			end
		end
	end)
end

return StallFxController
