--!strict
-- Viewport-based scaling. Every ScreenGui gets a full-screen "Root" frame whose
-- children are laid out in reference pixels (1280x720 design). A UIScale on the
-- root maps reference pixels to the real screen. Phones (short side < 500px)
-- use a smaller reference size so text and touch targets stay big enough.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiConfig = require(ReplicatedStorage.Shared.Config.Ui)
local Create = require(script.Parent.Parent.Ui.Create)

local MobileLayout = {}

-- Phone reference size: 840x400 reference px roughly fill a landscape phone at scale ~1.
local COMPACT_REFERENCE_W = 840
local COMPACT_REFERENCE_H = 400

type Screen = { gui: ScreenGui, root: Frame, scale: UIScale }

local screens: { [string]: Screen } = {}
local listeners: { () -> () } = {}
local compact = false

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui

local function viewport(): Vector2
	local camera = workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(UiConfig.referenceWidth, UiConfig.referenceHeight)
end

function MobileLayout.isCompact(): boolean
	return compact
end

function MobileLayout.scaleFor(size: Vector2): number
	local refW = if compact then COMPACT_REFERENCE_W else UiConfig.referenceWidth
	local refH = if compact then COMPACT_REFERENCE_H else UiConfig.referenceHeight
	return math.clamp(math.min(size.X / refW, size.Y / refH), UiConfig.minScale, UiConfig.maxScale)
end

local function layout(screen: Screen)
	local size = screen.gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local scale = MobileLayout.scaleFor(size)
	screen.scale.Scale = scale
	screen.root.Size = UDim2.fromOffset(size.X / scale, size.Y / scale)
end

local function refresh()
	local vp = viewport()
	compact = math.min(vp.X, vp.Y) < UiConfig.compactShortSide
	for _, screen in screens do
		layout(screen)
	end
	for _, listener in listeners do
		task.spawn(listener)
	end
end

-- Root frame of a named ScreenGui (created on first use).
function MobileLayout.root(name: string, displayOrder: number, ignoreInset: boolean?): Frame
	local existing = screens[name]
	if existing then
		return existing.root
	end
	local gui = Create("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = ignoreInset == true,
		DisplayOrder = displayOrder,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	local root = Create("Frame", {
		Name = "Root",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	local scale = Create("UIScale", { Parent = root })
	local screen = { gui = gui, root = root, scale = scale }
	screens[name] = screen
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		layout(screen)
	end)
	layout(screen)
	return root
end

-- Called whenever the viewport changes (and once right away).
function MobileLayout.onChanged(listener: () -> ())
	table.insert(listeners, listener)
	task.spawn(listener)
end

function MobileLayout.start()
	local function watchCamera()
		local camera = workspace.CurrentCamera
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
		end
		refresh()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	watchCamera()
end

-- Compute compact before any controller builds UI.
compact = math.min(viewport().X, viewport().Y) < UiConfig.compactShortSide

return MobileLayout
