--!strict
-- First-session tutorial (skippable). Steps:
-- 1 open a crate, 2 place it, 3 collect from the register, 4 lock tip, 5 done.
-- Each completed step fires TutorialStep; the server sets tutorialDone at step 5.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local State = require(script.Parent.Parent.State)
local Create = require(script.Parent.Parent.Ui.Create)
local Theme = require(script.Parent.Parent.Ui.Theme)
local Button = require(script.Parent.Parent.Ui.Components.Button)
local MobileLayout = require(script.Parent.MobileLayout)
local HudController = require(script.Parent.HudController)

local TutorialController = {}

local DONE_STEP = 5

type Step = { text: string, target: (() -> GuiObject?)?, beam: boolean?, gotIt: boolean? }

local STEPS: { Step } = {
	{
		text = "Open your first crate",
		target = function()
			return HudController.railButtons["Crates"]
		end,
	},
	{
		text = "Place it on your stall",
		target = function()
			return HudController.railButtons["My Stall"]
		end,
	},
	{ text = "Collect your coins at your register", beam = true },
	{
		text = "Lock your stall when thieves are near",
		target = function()
			return HudController.lockButton
		end,
		gotIt = true,
	},
}

local root: Frame
local tip: Frame
local tipText: TextLabel
local gotIt: TextButton
local arrow: TextLabel
local step = 0
local beam: Beam? = nil
local beamAttachments: { Attachment } = {}
local baseline: { [string]: number } = {}
local stopState: (() -> ())? = nil
local heartbeat: RBXScriptConnection? = nil

local function clearBeam()
	if beam then
		beam:Destroy()
		beam = nil
	end
	for _, att in beamAttachments do
		att:Destroy()
	end
	table.clear(beamAttachments)
end

local function makeBeam()
	clearBeam()
	local character = Players.LocalPlayer.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local stall = State.myStall()
	local register = stall and stall:FindFirstChild("Register", true)
	if not hrp or not register then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Parent = hrp
	local a1 = Instance.new("Attachment")
	a1.Parent = register
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Color = ColorSequence.new(Theme.colors.accent)
	b.Width0 = Theme.config.worldBeamWidth
	b.Width1 = Theme.config.worldBeamWidth
	b.FaceCamera = true
	b.LightEmission = 1
	b.Parent = hrp
	beam = b
	beamAttachments = { a0, a1 }
end

-- Completed steps were already reported by complete(); this only sends "done".
local function finish(_skipped: boolean)
	if step == 0 then
		return
	end
	step = 0
	Net.re("TutorialStep"):FireServer(DONE_STEP)
	clearBeam()
	root.Visible = false
	if stopState then
		stopState()
		stopState = nil
	end
	if heartbeat then
		heartbeat:Disconnect()
		heartbeat = nil
	end
end

local function snapshot()
	local s = State.get()
	baseline.crates = if s then s.stats.cratesOpened else 0
	baseline.display = State.displayCount()
end

local function enter(index: number)
	if index > #STEPS then
		finish(false)
		return
	end
	step = index
	local def = STEPS[index]
	tipText.Text = `({index}/{#STEPS})  {def.text}`
	gotIt.Visible = def.gotIt == true
	clearBeam()
	if def.beam then
		makeBeam()
	end
	snapshot()
end

local function complete()
	if step == 0 then
		return
	end
	Net.re("TutorialStep"):FireServer(step)
	enter(step + 1)
end

local function placeArrow()
	local def = STEPS[step]
	local target = def and def.target and def.target()
	if not target or not target.Visible or target.AbsoluteSize.X == 0 then
		arrow.Visible = false
		return
	end
	local scale = root.AbsoluteSize.X / math.max(root.Size.X.Offset, 1)
	local pos = (target.AbsolutePosition - root.AbsolutePosition) / scale
	local size = target.AbsoluteSize / scale
	local bob = math.sin(os.clock() * 6) * 6
	local onRight = pos.X > root.Size.X.Offset / 2
	if onRight then
		arrow.Text = "➡"
		arrow.Position = UDim2.fromOffset(pos.X - 40 + bob, pos.Y + size.Y / 2)
	else
		arrow.Text = "⬅"
		arrow.Position = UDim2.fromOffset(pos.X + size.X + 40 + bob, pos.Y + size.Y / 2)
	end
	arrow.Visible = true
end

local function build()
	root = MobileLayout.root("TutorialGui", 15)
	tip = Theme.panel({
		Name = "Tip",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.fromOffset(520, 110),
		Parent = root,
	})
	tip.BackgroundColor3 = Theme.colors.panel:Lerp(Theme.colors.accent, 0.15)
	tipText = Theme.label({
		Name = "Text",
		FontFace = Theme.titleFont,
		TextSize = Theme.text.big,
		Position = UDim2.fromOffset(16, 8),
		Size = UDim2.new(1, -32, 0, 50),
		Parent = tip,
	})
	gotIt = Button.new({
		text = "Got it",
		size = UDim2.fromOffset(160, 48),
		position = UDim2.new(0.5, 0, 1, -8),
		anchor = Vector2.new(0.5, 1),
		parent = tip,
		onClick = complete,
	})
	local skip = Create("TextButton", {
		Name = "Skip",
		Text = "<u>Skip</u>",
		RichText = true,
		BackgroundTransparency = 1,
		TextColor3 = Theme.colors.subtext,
		FontFace = Theme.bodyFont,
		TextSize = Theme.text.small,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -10, 1, -6),
		Size = UDim2.fromOffset(60, 48),
		Parent = tip,
	})
	skip.Activated:Connect(function()
		finish(true)
	end)
	arrow = Theme.label({
		Name = "Arrow",
		Text = "⬅",
		TextSize = 48,
		TextColor3 = Theme.colors.accent,
		TextStrokeTransparency = 0.2,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(60, 60),
		Visible = false,
		Parent = root,
	})
	MobileLayout.onChanged(function()
		tip.Size = UDim2.fromOffset(if MobileLayout.isCompact() then 440 else 520, 110)
	end)
end

function TutorialController.start()
	build()
	root.Visible = false
	local s = State.wait()
	if s.tutorialDone then
		return
	end
	root.Visible = true
	enter(1)

	stopState = State.onChange(function(changed, previous)
		local cur = State.get()
		if not cur or step == 0 then
			return
		end
		local before = previous.register
		local opened = step == 1 and cur.stats.cratesOpened > (baseline.crates or 0)
		local placed = step == 2 and State.displayCount() > (baseline.display or 0)
		local collected = step == 3
			and changed.register == true
			and type(before) == "number"
			and cur.register < before - 0.5
		if opened or placed or collected then
			complete()
		end
	end)

	heartbeat = RunService.Heartbeat:Connect(function()
		if step == 0 then
			return
		end
		placeArrow()
		if step == 3 and not beam then
			makeBeam()
		end
		if step == 4 then
			local stall = State.myStall()
			if stall and stall:GetAttribute("Locked") == true then
				complete()
			end
		end
	end)
	Players.LocalPlayer.CharacterAdded:Connect(function()
		if step == 3 then
			task.wait(1)
			makeBeam()
		end
	end)
end

return TutorialController
