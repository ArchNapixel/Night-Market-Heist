--!strict
-- Always-visible HUD: top bar (coins with count-up, income, shield badge),
-- left button rail with red "something to do" dots, and the Lock button
-- (Ready / Locked / Cooldown, radial countdown, L key, above the jump button on phones).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local State = require(script.Parent.Parent.State)
local Create = require(script.Parent.Parent.Ui.Create)
local Theme = require(script.Parent.Parent.Ui.Theme)
local Button = require(script.Parent.Parent.Ui.Components.Button)
local Panel = require(script.Parent.Parent.Ui.Components.Panel)
local ProgressRing = require(script.Parent.Parent.Ui.Components.ProgressRing)
local MobileLayout = require(script.Parent.MobileLayout)
local SoundController = require(script.Parent.SoundController)
local NotifyController = require(script.Parent.NotifyController)

local HudController = {}

-- Exposed for the tutorial arrows.
HudController.railButtons = {} :: { [string]: TextButton }
HudController.lockButton = (nil :: any) :: TextButton

local LOCK_SIZE = 104

local coinsValue = Instance.new("NumberValue")
local coinsLabel: TextLabel
local incomeLabel: TextLabel
local shieldBadge: Frame
local shieldLabel: TextLabel
local dots: { [string]: Frame } = {}
local lockRing: ProgressRing.Ring
local lockIcon: TextLabel
local lockText: TextLabel
local lockStroke: UIStroke

local function buildTopBar(root: Frame)
	local bar = Theme.panel({
		Name = "TopBar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(250, 76),
		ZIndex = Theme.z.hud,
		Parent = root,
	})
	Theme.label({
		Name = "CoinIcon",
		Text = "🪙",
		TextSize = 34,
		Position = UDim2.fromOffset(10, 4),
		Size = UDim2.fromOffset(44, 44),
		Parent = bar,
	})
	coinsLabel = Theme.label({
		Name = "Coins",
		Text = "0",
		FontFace = Theme.titleFont,
		TextSize = Theme.text.title,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(58, 4),
		Size = UDim2.new(1, -66, 0, 44),
		Parent = bar,
	})
	incomeLabel = Theme.label({
		Name = "Income",
		Text = "+0/s",
		TextColor3 = Theme.hex("#FFD93D"),
		FontFace = Theme.titleFont,
		TextSize = Theme.text.small,
		Position = UDim2.fromOffset(0, 48),
		Size = UDim2.new(1, 0, 0, 22),
		Parent = bar,
	})

	shieldBadge = Theme.panel({
		Name = "ShieldBadge",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(1, 8, 0, 14),
		Size = UDim2.fromOffset(150, 46),
		Visible = false,
		Parent = bar,
	})
	shieldBadge.BackgroundColor3 = Theme.colors.shield:Lerp(Color3.new(0, 0, 0), 0.55)
	shieldLabel = Theme.label({
		Name = "Text",
		Text = "🛡 Shield 0:00",
		FontFace = Theme.titleFont,
		TextSize = Theme.text.small,
		TextColor3 = Theme.colors.shield:Lerp(Color3.new(1, 1, 1), 0.5),
		Size = UDim2.fromScale(1, 1),
		Parent = shieldBadge,
	})

	coinsValue.Changed:Connect(function(value)
		coinsLabel.Text = Format.coins(value)
	end)
end

local RAIL = {
	{ name = "Crates", icon = "📦", panel = "CrateShop" },
	{ name = "My Stall", icon = "🏮", panel = "MyStall" },
	{ name = "Upgrades", icon = "⬆️", panel = "Upgrades" },
}

local function buildRail(root: Frame)
	local rail = Create("Frame", {
		Name = "Rail",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(160, 3 * 72),
		Parent = root,
	})
	local list = Create("UIListLayout", {
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = rail,
	})
	local _ = list
	for i, entry in RAIL do
		local button = Button.new({
			name = entry.name,
			text = entry.icon .. "  " .. entry.name,
			size = UDim2.fromOffset(160, 60),
			color = Theme.colors.panel,
			layoutOrder = i,
			parent = rail,
			onClick = function()
				Panel.toggle(entry.panel)
			end,
		})
		button.TextXAlignment = Enum.TextXAlignment.Left
		Theme.stroke(button)
		Create("UIPadding", { PaddingLeft = UDim.new(0, 12), Parent = button })
		local dot = Create("Frame", {
			Name = "Dot",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -4, 0, 4),
			Size = UDim2.fromOffset(18, 18),
			BackgroundColor3 = Theme.colors.notifyDot,
			Visible = false,
			Parent = button,
		})
		Theme.round(dot)
		dots[entry.name] = dot
		HudController.railButtons[entry.name] = button
	end

	MobileLayout.onChanged(function()
		local compact = MobileLayout.isCompact()
		local w = if compact then 64 else 160
		rail.Size = UDim2.fromOffset(w, 3 * 72)
		for i, entry in RAIL do
			local button = HudController.railButtons[entry.name]
			button.Size = UDim2.fromOffset(w, if compact then 64 else 60)
			button.Text = if compact then entry.icon else entry.icon .. "  " .. entry.name
			button.TextXAlignment = if compact then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
			button.TextSize = if compact then 30 else Theme.text.body
			local pad = button:FindFirstChildOfClass("UIPadding")
			if pad then
				pad.PaddingLeft = UDim.new(0, if compact then 0 else 12)
			end
			local _ = i
		end
	end)
end

local function lockLevel(): (number, number)
	local s = State.get()
	local level = Upgrades.byId.lock.levels[if s then s.upgrades.lock else 1]
	return level.duration or 20, level.cooldown or 90
end

local function activateLock()
	local stall = State.myStall()
	if not stall then
		return
	end
	local now = workspace:GetServerTimeNow()
	if stall:GetAttribute("Locked") == true then
		NotifyController.toast("info", "Your stall is already locked")
		SoundController.play("error")
		return
	end
	local cd = stall:GetAttribute("LockCooldownEndsAt")
	if type(cd) == "number" and now < cd then
		NotifyController.toast("warning", "Lock ready in " .. Format.timer(cd - now))
		SoundController.play("error")
		return
	end
	SoundController.play("uiClick")
	task.spawn(function()
		local result = Net.rf("ActivateLock"):InvokeServer()
		if type(result) == "table" and not result.ok and result.error then
			NotifyController.toast("warning", result.error)
		end
	end)
end
HudController.activateLock = activateLock

local function placeLockButton(root: Frame)
	local button = HudController.lockButton
	local compact = MobileLayout.isCompact()
	local placed = false
	if compact and UserInputService.TouchEnabled then
		local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local touchGui = playerGui and playerGui:FindFirstChild("TouchGui")
		local jump = touchGui and touchGui:FindFirstChild("JumpButton", true)
		if touchGui and touchGui:IsA("ScreenGui") and jump and jump:IsA("GuiObject") and jump.AbsoluteSize.X > 0 then
			local inset = GuiService:GetGuiInset().Y
			local hud = root:FindFirstAncestorOfClass("ScreenGui")
			local jumpTop = jump.AbsolutePosition.Y + (if touchGui.IgnoreGuiInset then 0 else inset)
			local jumpCenterX = jump.AbsolutePosition.X + jump.AbsoluteSize.X / 2
			local rootTop = root.AbsolutePosition.Y + (if hud and hud.IgnoreGuiInset then 0 else inset)
			local scale = root.AbsoluteSize.X / math.max(root.Size.X.Offset, 1)
			local gap = Theme.config.lockButtonJumpGap
			button.AnchorPoint = Vector2.new(0.5, 1)
			button.Position =
				UDim2.fromOffset((jumpCenterX - root.AbsolutePosition.X) / scale, (jumpTop - rootTop - gap) / scale)
			placed = true
		end
	end
	if not placed then
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, -16, 0.5, 0)
	end
end

local function buildLockButton(root: Frame)
	local button = Create("TextButton", {
		Name = "LockButton",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Theme.colors.panel,
		Size = UDim2.fromOffset(LOCK_SIZE, LOCK_SIZE),
		Parent = root,
	})
	Theme.round(button)
	lockStroke = Theme.stroke(button, Theme.colors.lockReady, 3)
	lockRing = ProgressRing.new(Theme.colors.lockActive, Theme.colors.panel, 0.22)
	lockRing.frame.Parent = button
	lockIcon = Theme.label({
		Name = "Icon",
		Text = "🔓",
		TextSize = 40,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(0.6, 0.5),
		ZIndex = 3,
		Parent = button,
	})
	lockText = Theme.label({
		Name = "Text",
		Text = "LOCK",
		FontFace = Theme.titleFont,
		TextSize = Theme.text.small,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.75),
		Size = UDim2.fromScale(0.8, 0.25),
		ZIndex = 3,
		Parent = button,
	})
	local scale = Create("UIScale", { Parent = button })
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.1), { Scale = Theme.config.pressScale }):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)
	button.MouseEnter:Connect(function()
		lockStroke.Thickness = 5
	end)
	button.MouseLeave:Connect(function()
		lockStroke.Thickness = 3
		TweenService:Create(scale, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)
	button.Activated:Connect(activateLock)
	HudController.lockButton = button
	MobileLayout.onChanged(function()
		placeLockButton(root)
	end)
end

local function updateLockButton()
	local stall = State.myStall()
	local now = workspace:GetServerTimeNow()
	local duration, cooldown = lockLevel()
	local locked = stall ~= nil and stall:GetAttribute("Locked") == true
	local lockEnds = stall and stall:GetAttribute("LockEndsAt")
	local cdEnds = stall and stall:GetAttribute("LockCooldownEndsAt")
	if locked and type(lockEnds) == "number" then
		local left = math.max(0, lockEnds - now)
		lockRing.setColor(Theme.colors.lockActive)
		lockRing.set(left / duration)
		lockIcon.Text = "🔒"
		lockText.Text = Format.timer(left)
		lockStroke.Color = Theme.colors.lockActive
		HudController.lockButton.BackgroundColor3 = Theme.colors.lockActive:Lerp(Theme.colors.panel, 0.6)
	elseif type(cdEnds) == "number" and now < cdEnds then
		local left = cdEnds - now
		lockRing.setColor(Theme.colors.lockCooldown)
		lockRing.set(left / cooldown)
		lockIcon.Text = "🔒"
		lockText.Text = math.ceil(left) .. "s"
		lockStroke.Color = Theme.colors.lockCooldown
		HudController.lockButton.BackgroundColor3 = Theme.colors.panel
	else
		lockRing.set(0)
		lockIcon.Text = "🔓"
		lockText.Text = "LOCK"
		lockStroke.Color = Theme.colors.lockReady
		HudController.lockButton.BackgroundColor3 = Theme.colors.lockReady:Lerp(Theme.colors.panel, 0.45)
	end
end

local function updateDots()
	local s = State.get()
	if not s then
		return
	end
	local cheapest = math.huge
	for _, crate in Crates.list do
		cheapest = math.min(cheapest, crate.price)
	end
	dots["Crates"].Visible = s.coins >= cheapest and not State.isFull()
	local backpackHasItems = next(State.backpack()) ~= nil
	dots["My Stall"].Visible = State.firstEmptySlot() ~= nil and backpackHasItems
	local affordable = false
	for _, id in Upgrades.order do
		local def = Upgrades.byId[id]
		local level = def.levels[s.upgrades[id] + 1]
		if level and s.upgrades[id] < def.maxLevel and s.coins >= level.cost then
			affordable = true
		end
	end
	dots["Upgrades"].Visible = affordable
end

local function updateTop(animate: boolean)
	local s = State.get()
	if not s then
		return
	end
	if animate then
		TweenService
			:Create(coinsValue, TweenInfo.new(Theme.config.countUpTime, Enum.EasingStyle.Quad), { Value = s.coins })
			:Play()
	else
		coinsValue.Value = s.coins
	end
	incomeLabel.Text = Format.perSecond(s.incomePerSecond)
	shieldBadge.Visible = s.shieldSecondsLeft > 0
	shieldLabel.Text = "🛡 Shield " .. Format.timer(s.shieldSecondsLeft)
end

function HudController.start()
	local root = MobileLayout.root("HudGui", 1)
	buildTopBar(root)
	buildRail(root)
	buildLockButton(root)

	State.onChange(function(changed)
		updateTop(changed.coins == true and not changed.items)
		updateDots()
	end)
	local s = State.get()
	if s then
		updateTop(false)
		updateDots()
	end

	-- Lock sounds when my stall locks/unlocks
	local lastLocked = false
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.1 then
			return
		end
		elapsed = 0
		updateLockButton()
		local stall = State.myStall()
		local locked = stall ~= nil and stall:GetAttribute("Locked") == true
		if locked ~= lastLocked then
			SoundController.play(if locked then "lockOn" else "lockOff")
			lastLocked = locked
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.L then
			activateLock()
		end
	end)
	-- The touch jump button can appear after the character loads.
	Players.LocalPlayer.CharacterAdded:Connect(function()
		task.wait(1)
		placeLockButton(root)
	end)
end

return HudController
