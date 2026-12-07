--!strict
-- Circular progress ring from two clipped half-discs with hard-stop UIGradients.
-- set(0..1) fills clockwise from 12 o'clock.
local Create = require(script.Parent.Parent.Create)

export type Ring = {
	frame: Frame,
	set: (progress: number) -> (),
	setColor: (color: Color3) -> (),
}

local ProgressRing = {}

local HARD_STEP = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 1),
	NumberSequenceKeypoint.new(0.501, 0),
	NumberSequenceKeypoint.new(1, 0),
})

-- thickness: ring width as a fraction of the radius (0..1).
function ProgressRing.new(color: Color3, background: Color3, thickness: number): Ring
	local frame = Create("Frame", { Name = "ProgressRing", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })

	local function half(isRight: boolean): UIGradient
		local clip = Create("Frame", {
			Name = if isRight then "Right" else "Left",
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Position = UDim2.fromScale(if isRight then 0.5 else 0, 0),
			Size = UDim2.fromScale(0.5, 1),
			Parent = frame,
		})
		local disc = Create("Frame", {
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(if isRight then -1 else 0, 0),
			Size = UDim2.fromScale(2, 1),
			Parent = clip,
		})
		Create("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = disc })
		return Create("UIGradient", { Transparency = HARD_STEP, Parent = disc })
	end

	local right = half(true)
	local left = half(false)

	local hole = Create("Frame", {
		Name = "Hole",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1 - thickness, 1 - thickness),
		BackgroundColor3 = background,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = frame,
	})
	Create("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = hole })

	local function set(progress: number)
		local degrees = math.clamp(progress, 0, 1) * 360
		right.Rotation = math.clamp(degrees, 0, 180) - 180
		left.Rotation = math.clamp(degrees, 180, 360) - 180
	end
	set(0)

	return {
		frame = frame,
		set = set,
		setColor = function(c: Color3)
			for _, d in frame:GetDescendants() do
				if
					d:IsA("Frame")
					and d.Name ~= "Hole"
					and d.Parent
					and d.Parent:IsA("Frame")
					and d.Parent.ClipsDescendants
				then
					d.BackgroundColor3 = c
				end
			end
		end,
	}
end

return ProgressRing
