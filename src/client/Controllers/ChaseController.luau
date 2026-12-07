--!strict
-- Chase input and HUD (3.1, 3.4, 3.5): sprint (Shift / button), dash (Q), slide
-- (C), vault or climb (jump next to a crate), the stamina bar and the tool hotbar
-- (keys 1-8). Every move is asked of the server first ("Move"); only an approved
-- move is applied to the character here.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Chase = require(ReplicatedStorage.Shared.Config.Chase)
local State = require(script.Parent.Parent.State)
local Create = require(script.Parent.Parent.Ui.Create)
local Theme = require(script.Parent.Parent.Ui.Theme)
local Button = require(script.Parent.Parent.Ui.Components.Button)
local MobileLayout = require(script.Parent.MobileLayout)
local SoundController = require(script.Parent.SoundController)
local NotifyController = require(script.Parent.NotifyController)
local AnimationController = require(script.Parent.AnimationController)

local ChaseController = {}

local player = Players.LocalPlayer
local busy = false

local function parts(): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return humanoid, if root and root:IsA("BasePart") then root else nil
end

local function ask(action: string): boolean
	local result = Net.rf("Move"):InvokeServer(action)
	return type(result) == "table" and result.ok == true
end

local function flatForward(humanoid: Humanoid, root: BasePart): Vector3
	local dir = humanoid.MoveDirection
	if dir.Magnitude < 0.1 then
		dir = root.CFrame.LookVector
	end
	dir = Vector3.new(dir.X, 0, dir.Z)
	return if dir.Magnitude > 0 then dir.Unit else Vector3.zAxis
end

-- Push the character along `dir` for `seconds` (Humanoid would otherwise brake it).
local function burst(dir: Vector3, speed: number, seconds: number)
	local _, root = parts()
	if not root then
		return
	end
	local stop = os.clock() + seconds
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		if os.clock() > stop or not root.Parent then
			conn:Disconnect()
			return
		end
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(dir.X * speed, v.Y, dir.Z * speed)
	end)
end

-- Moves --------------------------------------------------------------------------

local sprinting = false
local function setSprint(on: boolean)
	if on == sprinting then
		return
	end
	sprinting = on
	task.spawn(ask, if on then "sprintOn" else "sprintOff")
end

local function dash()
	local humanoid, root = parts()
	if busy or not humanoid or not root then
		return
	end
	busy = true
	if ask("dash") then
		SoundController.play("dash")
		AnimationController.play(player, "dash")
		burst(flatForward(humanoid, root), Chase.dashSpeed, Chase.dashSeconds)
	end
	busy = false
end

local function nearTagged(position: Vector3, tagName: string, range: number): boolean
	for _, inst in CollectionService:GetTagged(tagName) do
		if inst:IsA("BasePart") then
			local p = inst.CFrame:PointToObjectSpace(position)
			local half = inst.Size / 2
			local clamped = Vector3.new(
				math.clamp(p.X, -half.X, half.X),
				math.clamp(p.Y, -half.Y, half.Y),
				math.clamp(p.Z, -half.Z, half.Z)
			)
			if (p - clamped).Magnitude <= range then
				return true
			end
		end
	end
	return false
end

-- Jump next to a crate: climb a Climbable stack, or vault a Vaultable one.
local function hop()
	local humanoid, root = parts()
	if busy or not humanoid or not root then
		return
	end
	local action = if nearTagged(root.Position, "Climbable", Chase.climbRange - 0.5)
		then "climb"
		elseif nearTagged(root.Position, "Vaultable", Chase.vaultRange - 0.5) then "vault"
		else nil
	if not action then
		return
	end
	busy = true
	if ask(action) then
		local forward = flatForward(humanoid, root)
		local up = if action == "climb" then Chase.climbUp else Chase.vaultUp
		local ahead = if action == "climb" then Chase.climbForward else Chase.vaultForward
		root.AssemblyLinearVelocity = forward * ahead + Vector3.new(0, up, 0)
		burst(forward, ahead, 0.3)
		SoundController.play("vault")
		AnimationController.play(player, action)
	end
	task.wait(0.2)
	busy = false
end

local function setCollisionGroup(group: string)
	local character = player.Character
	if character then
		for _, p in character:GetDescendants() do
			if p:IsA("BasePart") then
				pcall(function() -- the group is registered by the server (MapService)
					p.CollisionGroup = group
				end)
			end
		end
	end
end

local function slide()
	local humanoid, root = parts()
	if busy or not humanoid or not root then
		return
	end
	busy = true
	if ask("slide") then
		local hip = humanoid.HipHeight
		humanoid.HipHeight = hip * 0.35
		setCollisionGroup("Sliding") -- MapService: passes under SlideBlock banners
		SoundController.play("slide")
		AnimationController.play(player, "slide")
		burst(flatForward(humanoid, root), Chase.slideSpeed, Chase.slideSeconds)
		task.wait(Chase.slideSeconds)
		if humanoid.Parent then
			humanoid.HipHeight = hip
		end
		setCollisionGroup("Default")
	end
	busy = false
end

-- Tools ----------------------------------------------------------------------------

local toolBar: Frame

function ChaseController.useTool(id: string)
	local camera = workspace.CurrentCamera
	local aim = if camera then camera.CFrame.LookVector else Vector3.zero
	local result = Net.rf("UseTool"):InvokeServer(id, aim)
	if type(result) == "table" and not result.ok then
		SoundController.play("error")
		NotifyController.toast("warning", result.error or "That didn't work")
	end
end

local function renderTools()
	for _, child in toolBar:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local s = State.get()
	if not s then
		return
	end
	for i, id in Chase.toolOrder do
		local count = s.tools[id] or 0
		if count <= 0 then
			continue
		end
		local def = Chase.tools[id]
		local button = Button.new({
			name = id,
			text = def.icon,
			size = UDim2.fromOffset(64, 64),
			color = Theme.colors.surface,
			textSize = 30,
			layoutOrder = i,
			parent = toolBar,
			onClick = function()
				ChaseController.useTool(id)
			end,
		})
		Theme.stroke(button, if def.side == "thief" then Theme.colors.danger else Theme.colors.info)
		Theme.label({
			Text = "x" .. count,
			FontFace = Theme.titleFont,
			TextSize = 14,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -4, 1, -2),
			Size = UDim2.fromOffset(30, 16),
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = button,
		})
		if not UserInputService.TouchEnabled then
			Theme.label({
				Text = tostring(i),
				TextSize = 13,
				TextColor3 = Theme.colors.subtext,
				Position = UDim2.fromOffset(4, 2),
				Size = UDim2.fromOffset(16, 16),
				Parent = button,
			})
		end
	end
end

-- HUD -------------------------------------------------------------------------------

local staminaFrame: Frame
local staminaFill: Frame

local function buildHud()
	local root = MobileLayout.root("ChaseGui", 2)
	staminaFrame = Create("Frame", {
		Name = "Stamina",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.fromOffset(260, 14),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.4,
		Visible = false,
		Parent = root,
	})
	Theme.round(staminaFrame)
	Theme.stroke(staminaFrame)
	staminaFill = Create("Frame", {
		Name = "Fill",
		BackgroundColor3 = Theme.colors.success,
		Size = UDim2.fromScale(1, 1),
		Parent = staminaFrame,
	})
	Theme.round(staminaFill)

	toolBar = Create("Frame", {
		Name = "Tools",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -42),
		Size = UDim2.fromOffset(600, 64),
		Parent = root,
	})
	Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = toolBar,
	})

	-- Touch: sprint (toggle), dash and slide buttons on the right
	if UserInputService.TouchEnabled then
		local pad = Create("Frame", {
			Name = "MovePad",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -150, 1, -150),
			Size = UDim2.fromOffset(64, 3 * 72),
			Parent = root,
		})
		Create("UIListLayout", { Padding = UDim.new(0, 8), Parent = pad })
		local sprintButton: TextButton
		sprintButton = Button.new({
			text = "🏃",
			size = UDim2.fromOffset(64, 64),
			color = Theme.colors.surface,
			textSize = 28,
			parent = pad,
			onClick = function()
				setSprint(not sprinting)
				Button.setColor(sprintButton, if sprinting then Theme.colors.accent else Theme.colors.surface)
			end,
		})
		Button.new({
			text = "💨",
			size = UDim2.fromOffset(64, 64),
			color = Theme.colors.surface,
			textSize = 28,
			parent = pad,
			onClick = function()
				task.spawn(dash)
			end,
		})
		Button.new({
			text = "⤵",
			size = UDim2.fromOffset(64, 64),
			color = Theme.colors.surface,
			textSize = 28,
			parent = pad,
			onClick = function()
				task.spawn(slide)
			end,
		})
	end
end

local function updateStamina()
	local stamina = player:GetAttribute("Stamina")
	local value = if type(stamina) == "number" then stamina else Chase.staminaMax
	local ratio = value / Chase.staminaMax
	staminaFrame.Visible = ratio < 0.999 or player:GetAttribute("Sprinting") == true
	staminaFill.Size = UDim2.fromScale(ratio, 1)
	staminaFill.BackgroundColor3 = if ratio < 0.25 then Theme.colors.danger else Theme.colors.success
end

function ChaseController.start()
	buildHud()
	State.onChange(function(changed)
		if changed.tools then
			renderTools()
		end
	end)
	task.spawn(function()
		State.wait()
		renderTools()
	end)
	player:GetAttributeChangedSignal("Stamina"):Connect(updateStamina)
	player:GetAttributeChangedSignal("Sprinting"):Connect(updateStamina)

	local toolKeys = {
		Enum.KeyCode.One,
		Enum.KeyCode.Two,
		Enum.KeyCode.Three,
		Enum.KeyCode.Four,
		Enum.KeyCode.Five,
		Enum.KeyCode.Six,
		Enum.KeyCode.Seven,
		Enum.KeyCode.Eight,
	}
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.LeftShift or key == Enum.KeyCode.ButtonL3 then
			setSprint(true)
		elseif key == Enum.KeyCode.Q or key == Enum.KeyCode.ButtonX then
			task.spawn(dash)
		elseif key == Enum.KeyCode.C or key == Enum.KeyCode.ButtonY then
			task.spawn(slide)
		else
			local index = table.find(toolKeys, key)
			local id = index and Chase.toolOrder[index]
			local s = State.get()
			if id and s and (s.tools[id] or 0) > 0 then
				task.spawn(ChaseController.useTool, id)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.LeftShift then
			setSprint(false)
		end
	end)
	UserInputService.JumpRequest:Connect(function()
		task.spawn(hop)
	end)
	player.CharacterAdded:Connect(function()
		sprinting = false
		busy = false
	end)
end

return ChaseController
