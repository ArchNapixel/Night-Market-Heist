--!strict
-- Chase visuals (cosmetic, every client), all read from replicated attributes:
--  * over every head: title, heat flames, and from 3 heat a glowing name + bounty
--  * screen-edge arrows: to the thief during Hot Pursuit, to every Most Wanted
--    player (smoke hides them, a decoy sack redirects them)
--  * a red speed trail on owners in Hot Pursuit (the chase music layer is MusicController's)
--  * paint footprints, and the tool moments: smoke, firecracker, grapple rope,
--    paint splat, net hit, alarm bell, decoy glitter, the REVENGE banner
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Chase = require(ReplicatedStorage.Shared.Config.Chase)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Create = require(script.Parent.Parent.Ui.Create)
local Theme = require(script.Parent.Parent.Ui.Theme)
local MobileLayout = require(script.Parent.MobileLayout)
local SoundController = require(script.Parent.SoundController)

local ChaseFxController = {}

local localPlayer = Players.LocalPlayer

local function now(): number
	return workspace:GetServerTimeNow()
end

local function num(p: Player, name: string): number
	local v = p:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

local function rootOf(p: Player?): BasePart?
	local root = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Where arrows should point for this player (nil while hidden in smoke).
function ChaseFxController.targetOf(p: Player): Vector3?
	local t = now()
	if t < num(p, "SmokedUntil") then
		return nil
	end
	local decoy = p:GetAttribute("DecoyPos")
	if t < num(p, "DecoyUntil") and typeof(decoy) == "Vector3" then
		return decoy
	end
	local root = rootOf(p)
	return if root then root.Position else nil
end

-- Overhead tags --------------------------------------------------------------------

type Tag = { gui: BillboardGui, title: TextLabel, flames: TextLabel, name: TextLabel }
local tags: { [Player]: Tag } = {}

local function tagFor(p: Player): Tag?
	local head = p.Character and p.Character:FindFirstChild("Head")
	if not head then
		return nil
	end
	local tag = tags[p]
	if tag and tag.gui.Parent == head then
		return tag
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "ChaseTag"
	gui.Size = UDim2.fromScale(6, 2.4)
	gui.StudsOffset = Vector3.new(0, 3.2, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 150
	gui.Parent = head
	local function line(y: number, h: number): TextLabel
		return Theme.label({
			Position = UDim2.fromScale(0, y),
			Size = UDim2.fromScale(1, h),
			TextScaled = true,
			FontFace = Theme.titleFont,
			TextStrokeTransparency = 0.3,
			Text = "",
			Parent = gui,
		})
	end
	local created: Tag = { gui = gui, title = line(0, 0.3), flames = line(0.3, 0.35), name = line(0.65, 0.35) }
	tags[p] = created
	return created
end

local function updateTag(p: Player)
	local tag = tagFor(p)
	if not tag then
		return
	end
	local title = p:GetAttribute("Title")
	tag.title.Text = if type(title) == "string" then "★ " .. title .. " ★" else ""
	tag.title.TextColor3 = Theme.colors.warning
	local heat = num(p, "Heat")
	tag.flames.Text = string.rep("🔥", heat)
	local bounty = num(p, "Bounty")
	if p:GetAttribute("MostWanted") == true then
		tag.name.Text = `MOST WANTED  {Theme.emoji("coin")} {Format.coins(bounty)}`
		tag.name.TextColor3 = Theme.colors.danger
	elseif heat >= Chase.heatBountyFrom then
		tag.name.Text = `{p.DisplayName}  {Theme.emoji("coin")} {Format.coins(bounty)}`
		tag.name.TextColor3 = Theme.hex("#FF8A3D") -- name glows orange
	else
		tag.name.Text = ""
	end
	tag.gui.Enabled = tag.title.Text ~= "" or heat > 0
end

-- Edge arrows ------------------------------------------------------------------------

local arrowRoot: Frame
local arrows: { [string]: TextLabel } = {}

local function arrow(key: string, color: Color3, label: string): TextLabel
	local a = arrows[key]
	if not a then
		a = Theme.label({
			Name = "Arrow_" .. key,
			Text = "➤",
			TextSize = 44,
			TextStrokeTransparency = 0.2,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(56, 56),
			Parent = arrowRoot,
		})
		Theme.label({
			Name = "Label",
			FontFace = Theme.titleFont,
			TextSize = 14,
			TextStrokeTransparency = 0.2,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromOffset(160, 18),
			Parent = a,
		})
		arrows[key] = a
	end
	local la = a :: TextLabel
	la.TextColor3 = color
	local text = la:FindFirstChild("Label") :: TextLabel
	text.Text = label
	text.TextColor3 = color
	return la
end

-- Pin an arrow to the screen edge pointing at a world position (hidden if on screen).
local function point(a: TextLabel, target: Vector3?, alwaysShow: boolean)
	local camera = workspace.CurrentCamera
	if not camera or not target then
		a.Visible = false
		return
	end
	local screen, onScreen = camera:WorldToScreenPoint(target)
	local gui = arrowRoot.Parent :: ScreenGui
	local center = gui.AbsoluteSize / 2
	local scale = arrowRoot.AbsoluteSize.X / math.max(arrowRoot.Size.X.Offset, 1)
	if onScreen then
		if not alwaysShow then
			a.Visible = false
			return
		end
		-- on screen: a downward arrow above the target
		a.Position = UDim2.fromOffset(screen.X / scale, (screen.Y - 70) / scale)
		a.Rotation = 90
		a.Visible = true
		return
	end
	local dir = Vector2.new(screen.X, screen.Y) - center
	if screen.Z < 0 then
		dir = -dir
	end
	if dir.Magnitude < 1 then
		dir = Vector2.new(0, -1)
	end
	dir = dir.Unit
	local margin = 70
	local halfW, halfH = center.X - margin, center.Y - margin
	local t = math.min(halfW / math.max(math.abs(dir.X), 1e-3), halfH / math.max(math.abs(dir.Y), 1e-3))
	local pos = center + dir * t
	a.Position = UDim2.fromOffset(pos.X / scale, pos.Y / scale)
	a.Rotation = math.deg(math.atan2(dir.Y, dir.X))
	a.Visible = true
end

local function updateArrows()
	local seen: { [string]: boolean } = {}
	-- Hot pursuit: the robbed owner always knows where the thief is, even through walls
	local pursuing = localPlayer:GetAttribute("PursuingUserId")
	local thief = if type(pursuing) == "number" then Players:GetPlayerByUserId(pursuing) else nil
	if thief then
		seen.pursuit = true
		point(arrow("pursuit", Theme.colors.danger, thief.DisplayName), ChaseFxController.targetOf(thief), true)
	end
	-- An NPC thief running off with my item
	local npcPos = localPlayer:GetAttribute("NpcThiefPos")
	if typeof(npcPos) == "Vector3" then
		seen.npc = true
		point(arrow("npc", Theme.colors.danger, "Thief"), npcPos, true)
	end
	-- Most Wanted: everyone sees them on their screen edge
	for _, p in Players:GetPlayers() do
		if p ~= localPlayer and p ~= thief and p:GetAttribute("MostWanted") == true then
			local key = "wanted" .. p.UserId
			seen[key] = true
			point(
				arrow(key, Theme.colors.warning, "MOST WANTED " .. p.DisplayName),
				ChaseFxController.targetOf(p),
				false
			)
		end
	end
	for key, a in arrows do
		if not seen[key] then
			a:Destroy()
			arrows[key] = nil
		end
	end
end

-- Pursuit trail --------------------------------------------------

local trails: { [Player]: Trail } = {}

local function updateTrail(p: Player)
	local active = p:GetAttribute("PursuingUserId") ~= nil
	local trail = trails[p]
	local root = rootOf(p)
	if active and root and (not trail or trail.Parent ~= root) then
		if trail then
			trail:Destroy()
		end
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 1, 0)
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -1, 0)
		a1.Parent = root
		local t = Instance.new("Trail")
		t.Name = "PursuitTrail"
		t.Attachment0 = a0
		t.Attachment1 = a1
		t.Color = ColorSequence.new(Theme.colors.danger)
		t.LightEmission = 1
		t.Transparency = NumberSequence.new(0.2, 1)
		t.Lifetime = 0.5
		t.Parent = root
		t.Destroying:Once(function()
			a0:Destroy()
			a1:Destroy()
		end)
		trails[p] = t
	elseif not active and trail then
		trail:Destroy()
		trails[p] = nil
	end
end

-- Paint footprints ------------------------------------------------------------------

local lastPrint: { [Player]: number } = {}

local function footprints()
	local t = now()
	for _, p in Players:GetPlayers() do
		local root = rootOf(p)
		if not root or t >= num(p, "PaintedUntil") then
			continue
		end
		local v = root.AssemblyLinearVelocity
		if Vector3.new(v.X, 0, v.Z).Magnitude < 2 or os.clock() - (lastPrint[p] or 0) < 0.3 then
			continue
		end
		lastPrint[p] = os.clock()
		local foot = Instance.new("Part")
		foot.Name = "Footprint"
		foot.Anchored = true
		foot.CanCollide = false
		foot.CanQuery = false
		foot.CanTouch = false
		foot.Material = Enum.Material.Neon
		foot.Color = Theme.hex("#FF3CAC")
		foot.Size = Vector3.new(0.8, 0.05, 1.2)
		foot.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.9, 0)) * root.CFrame.Rotation
		foot.Parent = workspace
		local fade = TweenService:Create(foot, TweenInfo.new(4), { Transparency = 1 })
		fade.Completed:Once(function()
			foot:Destroy()
		end)
		fade:Play()
	end
end

-- Moments -----------------------------------------------------------------------------

local banner: TextLabel

local function burstAt(position: Vector3, color: Color3, count: number, size: number)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Position = position
	holder.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.8
	e.Size = NumberSequence.new(size, 0)
	e.Speed = NumberRange.new(8, 16)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Lifetime = NumberRange.new(0.5, 1)
	e.Acceleration = Vector3.new(0, -15, 0)
	e.RotSpeed = NumberRange.new(-200, 200)
	e.Enabled = false
	e.Parent = holder
	e:Emit(count)
	task.delay(2, function()
		holder:Destroy()
	end)
end

local function rope(from: BasePart, to: Vector3)
	local a0 = Instance.new("Attachment")
	a0.Parent = from
	local a1 = Instance.new("Attachment")
	a1.WorldPosition = to
	a1.Parent = workspace.Terrain
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 0.15
	beam.Width1 = 0.15
	beam.Color = ColorSequence.new(Color3.fromRGB(120, 90, 60))
	beam.FaceCamera = true
	beam.Parent = from
	task.delay(0.6, function()
		beam:Destroy()
		a0:Destroy()
		a1:Destroy()
	end)
end

local function showBanner(text: string, color: Color3)
	banner.Text = text
	banner.TextColor3 = color
	banner.Visible = true
	local scale = banner:FindFirstChildOfClass("UIScale") :: UIScale
	scale.Scale = 2.5
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(2.5, function()
		if banner.Text == text then
			banner.Visible = false
		end
	end)
end

local function onMoment(m: Types.MomentPayload)
	local p = Players:GetPlayerByUserId(m.userId)
	local pos = m.position
	if m.kind == "smoke" and pos then
		SoundController.playAt("smokeBomb", pos)
	elseif m.kind == "firecracker" and pos then
		SoundController.playAt("firecracker", pos)
		for i = 1, 6 do
			task.delay(i * 0.25, function()
				burstAt(pos + Vector3.new(math.random(-2, 2), 0.5, math.random(-2, 2)), Theme.hex("#FFD93D"), 25, 0.4)
			end)
		end
	elseif m.kind == "grapple" and pos then
		local root = rootOf(p)
		if root then
			rope(root, pos)
		end
		SoundController.playAt("grapple", pos)
	elseif m.kind == "paint" and pos then
		burstAt(pos, Theme.hex("#FF3CAC"), 50, 0.8)
		SoundController.playAt("splat", pos)
	elseif m.kind == "netHit" and pos then
		burstAt(pos, Color3.new(1, 1, 1), 40, 0.5)
		SoundController.playAt("netThrow", pos)
	elseif m.kind == "bell" then
		SoundController.play("alarmBell") -- heard across the market
	elseif m.kind == "decoy" and pos then
		for _, hex in { "#FF3CAC", "#2EC5FF", "#FFD93D", "#B36BFF" } do
			burstAt(pos + Vector3.new(0, 2, 0), Theme.hex(hex), 40, 0.35)
		end
		SoundController.playAt("glitter", pos)
	elseif m.kind == "revenge" then
		SoundController.play("revenge")
		showBanner("REVENGE!", Theme.colors.danger)
	end
end

local function watch(p: Player)
	for _, name in { "Heat", "Bounty", "MostWanted", "Title" } do
		p:GetAttributeChangedSignal(name):Connect(function()
			updateTag(p)
		end)
	end
	p:GetAttributeChangedSignal("PursuingUserId"):Connect(function()
		updateTrail(p)
	end)
	p.CharacterAdded:Connect(function(character)
		character:WaitForChild("Head", 5)
		updateTag(p)
		updateTrail(p)
	end)
	if p.Character then
		updateTag(p)
	end
end

function ChaseFxController.start()
	arrowRoot = MobileLayout.root("ChaseArrows", 24)
	local bannerRoot = MobileLayout.root("ChaseBanner", 33)
	banner = Theme.label({
		Name = "Banner",
		FontFace = Theme.titleFont,
		TextSize = Theme.text.huge,
		TextStrokeTransparency = 0.1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.fromOffset(700, 80),
		Visible = false,
		Parent = bannerRoot,
	})
	Create("UIScale", { Parent = banner })
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(p)
		tags[p] = nil
		trails[p] = nil
		lastPrint[p] = nil
	end)
	Net.re("Moment").OnClientEvent:Connect(onMoment)
	RunService.Heartbeat:Connect(function()
		updateArrows()
		footprints()
	end)
end

return ChaseFxController
