--!strict
-- Camera feel (client-only): small shakes on big moments, an FOV kick while
-- carrying, the lower "drama cam" while carrying, the tackle slow-mo pull-in and
-- the cinematic depth of field. Animations.camera.reduceMotion tones it down.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Anims = require(ReplicatedStorage.Shared.Config.Animations)

local CameraController = {}

local cfg = Anims.camera
local player = Players.LocalPlayer
local reduceMotion = cfg.reduceMotion

local shakeStrength = 0
local shakeEnds = 0
local baseFov = 70
local fovOffsets: { [string]: number? } = {}
local savedMinZoom: number? = nil

local function motionScale(): number
	return if reduceMotion then cfg.reducedScale else 1
end

-- For a future settings toggle (the MVP has no settings menu yet).
function CameraController.setReduceMotion(on: boolean)
	reduceMotion = on
end

-- kind: grab | slam | tackle | lock | legendary
function CameraController.shake(kind: string)
	local strength = ((cfg.shake :: any)[kind] or 0.5) * motionScale()
	if strength > shakeStrength or os.clock() > shakeEnds then
		shakeStrength = strength
	end
	shakeEnds = os.clock() + cfg.shakeSeconds
end

local function applyFov()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local total = baseFov
	for _, offset in fovOffsets do
		total += (offset or 0) * motionScale()
	end
	TweenService:Create(
		camera,
		TweenInfo.new(cfg.fovTweenSeconds, Enum.EasingStyle.Quad),
		{ FieldOfView = math.clamp(total, 30, 110) }
	):Play()
end

-- Named FOV offsets stack (carry kick + slow-mo pull-in). nil removes one.
function CameraController.setFov(name: string, offset: number?)
	fovOffsets[name] = offset
	applyFov()
end

-- The 0.5 s tackle moment for the owner and the thief: FOV pulls in, then back.
function CameraController.slowMo(seconds: number)
	CameraController.setFov("slowMo", cfg.slowMoFov)
	task.delay(seconds, function()
		CameraController.setFov("slowMo", nil)
	end)
end

function CameraController.cinematic(on: boolean)
	local dof = Lighting:FindFirstChild("CinematicDoF")
	if dof and dof:IsA("DepthOfFieldEffect") then
		dof.Enabled = on
	end
end

local function onCarryChanged()
	local carrying = player:GetAttribute("CarryingItemId") ~= nil
	CameraController.setFov("carry", if carrying then cfg.carryFovKick else nil)
	if carrying then
		CameraController.shake("grab")
	end
	if not cfg.dramaCam then
		return
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local o = cfg.dramaCamOffset
		humanoid.CameraOffset = if carrying then Vector3.new(o[1], o[2], o[3]) else Vector3.zero
	end
	if carrying and savedMinZoom == nil then
		savedMinZoom = player.CameraMinZoomDistance
		player.CameraMinZoomDistance = math.max(player.CameraMinZoomDistance, cfg.dramaCamMinZoom)
	elseif not carrying and savedMinZoom ~= nil then
		player.CameraMinZoomDistance = savedMinZoom
		savedMinZoom = nil
	end
end

function CameraController.start()
	local camera = workspace.CurrentCamera
	if camera then
		baseFov = camera.FieldOfView
	end
	RunService:BindToRenderStep("NightMarketShake", Enum.RenderPriority.Camera.Value + 1, function()
		local cam = workspace.CurrentCamera
		local left = shakeEnds - os.clock()
		if not cam or left <= 0 then
			return
		end
		local power = shakeStrength * (left / cfg.shakeSeconds)
		local t = os.clock() * 40
		cam.CFrame *= CFrame.Angles(
			math.rad(math.noise(t, 0) * power),
			math.rad(math.noise(0, t) * power),
			math.rad(math.noise(t, t) * power * 0.5)
		)
	end)
	player:GetAttributeChangedSignal("CarryingItemId"):Connect(onCarryChanged)
	player.CharacterAdded:Connect(function()
		fovOffsets = {}
		applyFov()
		if savedMinZoom ~= nil then
			player.CameraMinZoomDistance = savedMinZoom
			savedMinZoom = nil
		end
	end)
end

return CameraController
