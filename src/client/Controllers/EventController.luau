--!strict
-- Market events on the client: the 15 s warning banner with a gong and a
-- countdown, the event banner while it runs, the Blackout (lanterns flicker and
-- die, neon signs stay on, a generator splutters back at the end), Festival
-- fireworks, and the Night Patrol's catches.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local MapConfig = require(ReplicatedStorage.Shared.Config.Map)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Theme = require(script.Parent.Parent.Ui.Theme)
local MobileLayout = require(script.Parent.MobileLayout)
local SoundController = require(script.Parent.SoundController)
local WorldController = require(script.Parent.WorldController)

local EventController = {}

local banner: Frame
local bannerTitle: TextLabel
local bannerText: TextLabel
local rng = Random.new()

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Blackout ---------------------------------------------------------------------------

type Saved = { light: Light, enabled: boolean }
local saved: { Saved } = {}
local savedParts: { [BasePart]: Enum.Material } = {}
local savedAmbient: Color3? = nil

-- Every lantern on the map and its light (neon signs and items stay lit).
local function lanterns(): ({ BasePart }, { Light })
	local parts: { BasePart } = {}
	local lights: { Light } = {}
	local map = workspace:FindFirstChild("Map")
	if not map then
		return parts, lights
	end
	for _, inst in map:GetDescendants() do
		if inst:IsA("BasePart") and string.find(inst.Name, "Lantern") and inst.Name ~= "LanternSign" then
			table.insert(parts, inst)
			local light = inst:FindFirstChildWhichIsA("Light")
			if light then
				table.insert(lights, light)
			end
		end
	end
	return parts, lights
end

local function setBlackout(on: boolean)
	if on then
		SoundController.play("powerDown")
		local parts, lights = lanterns()
		task.spawn(function()
			-- flicker, then die
			for _ = 1, 8 do
				for _, light in lights do
					light.Enabled = rng:NextNumber() < 0.5
				end
				task.wait(rng:NextNumber(0.05, 0.2))
			end
			table.clear(saved)
			for _, light in lights do
				table.insert(saved, { light = light, enabled = true })
				light.Enabled = false
			end
			for _, p in parts do
				if p.Material == Enum.Material.Neon then
					savedParts[p] = p.Material
					p.Material = Enum.Material.SmoothPlastic
				end
			end
			savedAmbient = Lighting.Ambient
			TweenService:Create(Lighting, TweenInfo.new(1), { Ambient = Theme.hex(Events.blackoutAmbient) }):Play()
		end)
	else
		-- the generator splutters back to life
		SoundController.play("generator")
		task.spawn(function()
			for i = 1, 6 do
				for _, s in saved do
					s.light.Enabled = i % 2 == 0
				end
				task.wait(0.15 + i * 0.05)
			end
			for _, s in saved do
				s.light.Enabled = s.enabled
			end
			for p, material in savedParts do
				p.Material = material
			end
			table.clear(saved)
			table.clear(savedParts)
			if savedAmbient then
				TweenService:Create(Lighting, TweenInfo.new(1), { Ambient = savedAmbient }):Play()
				savedAmbient = nil
			end
		end)
	end
end

-- Banners ---------------------------------------------------------------------------

local function showBanner(title: string, text: string, color: Color3)
	bannerTitle.Text = title
	bannerTitle.TextColor3 = color
	bannerText.Text = text
	banner.Visible = true
	local stroke = banner:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = color
	end
end

local currentEvent: string? = nil

local function onEventChanged()
	local id = workspace:GetAttribute("Event")
	local event = if type(id) == "string" then id else nil
	if currentEvent == "blackout" and event ~= "blackout" then
		setBlackout(false)
	end
	currentEvent = event
	if event == "blackout" then
		setBlackout(true)
	end
	if event then
		showBanner(Events.names[event] or event, Events.blurbs[event] or "", Theme.colors.warning)
		task.delay(4, function()
			if workspace:GetAttribute("NextEvent") == nil then
				banner.Visible = false
			end
		end)
	end
end

local function onNextEvent()
	local id = workspace:GetAttribute("NextEvent")
	if type(id) == "string" then
		SoundController.play("gong")
		showBanner(Events.names[id] or id, Events.blurbs[id] or "", Theme.colors.accent)
	end
end

local lastFirework = 0

local function update()
	local next = workspace:GetAttribute("NextEvent")
	local at = workspace:GetAttribute("NextEventAt")
	if type(next) == "string" and type(at) == "number" then
		bannerTitle.Text = `{Events.names[next] or next} in {math.max(0, math.ceil(at - now()))}s`
	end
	-- Festival fireworks over the market
	if currentEvent == "festival" and os.clock() - lastFirework >= Events.festivalFireworkEvery then
		lastFirework = os.clock()
		local market = MapConfig.plazaSize / 2 + 90
		WorldController.firework(
			Vector3.new(rng:NextNumber(-50, 50), MapConfig.ambient.fireworksHeight * 0.5, rng:NextNumber(0, market))
		)
	end
	local ends = workspace:GetAttribute("EventEndsAt")
	if currentEvent and type(ends) == "number" and banner.Visible and workspace:GetAttribute("NextEvent") == nil then
		bannerText.Text = `{Events.blurbs[currentEvent] or ""}  ({Format.timer(ends - now())})`
	end
end

local function onMoment(m: Types.MomentPayload)
	if m.kind == "patrolCatch" and m.position then
		SoundController.playAt("whistle", m.position)
		SoundController.playAt("poof", m.position)
	end
end

function EventController.start()
	local root = MobileLayout.root("EventGui", 27)
	banner = Theme.panel({
		Name = "EventBanner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 210),
		Size = UDim2.fromOffset(560, 74),
		Visible = false,
		Parent = root,
	})
	bannerTitle = Theme.label({
		Name = "Title",
		FontFace = Theme.titleFont,
		TextSize = Theme.text.big,
		Position = UDim2.fromOffset(10, 4),
		Size = UDim2.new(1, -20, 0, 32),
		Parent = banner,
	})
	bannerText = Theme.label({
		Name = "Text",
		TextSize = Theme.text.small,
		TextColor3 = Theme.colors.subtext,
		Position = UDim2.fromOffset(10, 38),
		Size = UDim2.new(1, -20, 0, 30),
		Parent = banner,
	})
	workspace:GetAttributeChangedSignal("Event"):Connect(onEventChanged)
	workspace:GetAttributeChangedSignal("NextEvent"):Connect(onNextEvent)
	Net.re("Moment").OnClientEvent:Connect(onMoment)
	RunService.Heartbeat:Connect(update)
	onEventChanged()
	onNextEvent()
end

return EventController
