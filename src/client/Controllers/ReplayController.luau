--!strict
-- Heist replay (3.7): after an Epic+ delivery or catch the server sends the people
-- involved the last few seconds of the chase (positions every 0.1 s). This plays
-- them back picture-in-picture with ghost figures over a light copy of the market.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Create = require(script.Parent.Parent.Ui.Create)
local Theme = require(script.Parent.Parent.Ui.Theme)
local MobileLayout = require(script.Parent.MobileLayout)

local ReplayController = {}

local frame: Frame
local playing = false

local function ghost(color: Color3, parent: Instance): Model
	local model = Instance.new("Model")
	local body = Instance.new("Part")
	body.Anchored = true
	body.Size = Vector3.new(2, 3, 1.2)
	body.Color = color
	body.Material = Enum.Material.Neon
	body.Transparency = 0.25
	body.Parent = model
	local head = Instance.new("Part")
	head.Anchored = true
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(1.6, 1.6, 1.6)
	head.Color = color
	head.Material = Enum.Material.Neon
	head.Transparency = 0.25
	head.Parent = model
	model.PrimaryPart = body
	model.Parent = parent
	return model
end

local function place(model: Model, position: Vector3, facing: Vector3)
	local cf = if facing.Magnitude > 0.05 then CFrame.lookAt(position, position + facing) else CFrame.new(position)
	local parts = model:GetChildren() :: { any }
	parts[1].CFrame = cf
	parts[2].CFrame = cf * CFrame.new(0, 2.3, 0)
end

-- Walls and floors of every stall, so the replay has somewhere to happen.
local function copyMarket(parent: Instance)
	for _, stall in CollectionService:GetTagged("Stall") do
		for _, child in stall:GetChildren() do
			if child:IsA("BasePart") and child.Transparency < 1 then
				local copy = child:Clone()
				copy:ClearAllChildren()
				copy.Parent = parent
			end
		end
	end
	local map = workspace:FindFirstChild("Map")
	for _, name in { "Walkway", "Plaza" } do
		local p = map and map:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			local copy = p:Clone()
			copy:ClearAllChildren()
			copy.Parent = parent
		end
	end
end

local function play(payload: Types.ReplayPayload)
	if playing or #payload.frames < 2 then
		return
	end
	playing = true
	local def = Items.byId[payload.itemId]
	local viewport = Create("ViewportFrame", {
		BackgroundColor3 = Color3.fromRGB(14, 12, 28),
		Size = UDim2.new(1, -8, 1, -34),
		Position = UDim2.fromOffset(4, 30),
		Ambient = Color3.fromRGB(150, 140, 180),
		LightColor = Color3.fromRGB(255, 230, 200),
		Parent = frame,
	})
	Theme.corner(viewport, 6)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 50
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	copyMarket(world)
	local thief = ghost(Theme.colors.danger, world)
	local victim = ghost(Theme.colors.info, world)
	local loot = Instance.new("Part")
	loot.Anchored = true
	loot.Shape = Enum.PartType.Ball
	loot.Size = Vector3.new(1.4, 1.4, 1.4)
	loot.Material = Enum.Material.Neon
	loot.Color = if def then Theme.rarity(def.rarity) else Color3.new(1, 1, 1)
	loot.Parent = world
	local title = frame:FindFirstChild("Title") :: TextLabel
	title.Text = if payload.kind == "catch" then "HEIST REPLAY: CAUGHT!" else "HEIST REPLAY: GOT AWAY!"
	frame.Visible = true

	local frames = payload.frames
	local t0, t1 = frames[1].t, frames[#frames].t
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = t0 + (os.clock() - start)
		local i = 1
		while i < #frames and frames[i + 1].t < t do
			i += 1
		end
		local a, b = frames[i], frames[math.min(i + 1, #frames)]
		local span = b.t - a.t
		local alpha = if span > 0 then math.clamp((t - a.t) / span, 0, 1) else 1
		local thiefPos = a.a:Lerp(b.a, alpha)
		place(thief, thiefPos, (b.a - a.a) * Vector3.new(1, 0, 1))
		loot.Position = thiefPos + Vector3.new(0, 4.5, 0)
		local victimPos: Vector3? = if a.b and b.b then a.b:Lerp(b.b, alpha) else a.b
		if victimPos then
			place(victim, victimPos, ((b.b or victimPos) - (a.b or victimPos)) * Vector3.new(1, 0, 1))
		end
		local focus = if victimPos then (thiefPos + victimPos) / 2 else thiefPos
		camera.CFrame = CFrame.lookAt(focus + Vector3.new(0, 28, 22), focus)
		if t >= t1 + 0.5 then
			conn:Disconnect()
			frame.Visible = false
			viewport:Destroy()
			playing = false
		end
	end)
end

function ReplayController.start()
	local root = MobileLayout.root("ReplayGui", 26)
	frame = Theme.panel({
		Name = "Replay",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -90),
		Size = UDim2.fromOffset(340, 220),
		Visible = false,
		Parent = root,
	})
	Theme.label({
		Name = "Title",
		FontFace = Theme.titleFont,
		TextSize = Theme.text.small,
		TextColor3 = Theme.colors.warning,
		Position = UDim2.fromOffset(8, 4),
		Size = UDim2.new(1, -16, 0, 24),
		Parent = frame,
	})
	Net.re("Replay").OnClientEvent:Connect(play)
end

return ReplayController
