--!strict
-- Character animations, carry poses and camera feel (all cosmetic, client-side).
--
-- Each animation has an asset `id`: publish it from the Animation Editor (or Moon
-- Animator) and paste the number. While `id` is 0 the AnimationController plays
-- the procedural `keys` below instead, on every character, so the game reads well
-- before any animation is published. Asset animations play on your own character
-- only; Roblox replicates them to everyone else.
--
-- Keys: `t` in seconds. Joint rotations are degrees {x, y, z} on R15 Motor6Ds
-- (+x on a shoulder raises the arm forward, -x on a knee bends it, -x on the
-- Waist leans forward, +y on the Neck looks left). "RootOffset" moves the whole
-- body in studs (+z is backwards). `additive` adds on top of the default
-- walk/run instead of replacing the joints it names.

export type Pose = { [string]: { number } }
export type Key = { t: number, pose: Pose }
export type AnimDef = { id: number, loop: boolean, additive: boolean?, keys: { Key } }

local CROUCH: Pose = {
	RootOffset = { 0, -1.1, 0 },
	Waist = { -25, 0, 0 },
	LeftHip = { 55, 0, 0 },
	RightHip = { 55, 0, 0 },
	LeftKnee = { -95, 0, 0 },
	RightKnee = { -95, 0, 0 },
}

-- CROUCH plus extra joints.
local function crouch(extra: Pose): Pose
	local pose = table.clone(CROUCH)
	for joint, value in extra do
		pose[joint] = value
	end
	return pose
end

local function anim(id: number, loop: boolean, keys: { Key }, additive: boolean?): AnimDef
	return { id = id, loop = loop, keys = keys, additive = additive }
end

local animations: { [string]: AnimDef } = {
	-- 2.1 The grab
	grabStart = anim(0, false, {
		{ t = 0, pose = {} },
		{ t = 0.15, pose = crouch({ Neck = { 0, 40, 0 } }) },
		{ t = 0.32, pose = crouch({ Neck = { 0, -40, 0 } }) },
		{
			t = 0.6,
			pose = crouch({
				Neck = { -15, 0, 0 },
				LeftShoulder = { 70, 0, 0 },
				RightShoulder = { 70, 0, 0 },
				LeftElbow = { 20, 0, 0 },
				RightElbow = { 20, 0, 0 },
			}),
		},
	}),
	grabWork = anim(0, true, { -- hands working at the item (picking, lifting, untying)
		{
			t = 0,
			pose = crouch({
				Neck = { -20, 0, 0 },
				LeftShoulder = { 60, 0, 0 },
				RightShoulder = { 78, 0, 0 },
				LeftElbow = { 70, 0, 0 },
				RightElbow = { 40, 0, 0 },
			}),
		},
		{
			t = 0.25,
			pose = crouch({
				Neck = { -20, 0, 0 },
				LeftShoulder = { 78, 0, 0 },
				RightShoulder = { 60, 0, 0 },
				LeftElbow = { 40, 0, 0 },
				RightElbow = { 70, 0, 0 },
			}),
		},
		{
			t = 0.5,
			pose = crouch({
				Neck = { -20, 0, 0 },
				LeftShoulder = { 60, 0, 0 },
				RightShoulder = { 78, 0, 0 },
				LeftElbow = { 70, 0, 0 },
				RightElbow = { 40, 0, 0 },
			}),
		},
	}),
	grabCareful = anim(0, true, { -- careful lift, glancing over the shoulder
		{ t = 0, pose = crouch({ Neck = { -15, 0, 0 }, LeftShoulder = { 65, 0, 0 }, RightShoulder = { 65, 0, 0 } }) },
		{ t = 0.6, pose = crouch({ Neck = { -15, 0, 0 }, LeftShoulder = { 82, 0, 0 }, RightShoulder = { 82, 0, 0 } }) },
		{ t = 0.85, pose = crouch({ Neck = { 0, 75, 0 }, LeftShoulder = { 80, 0, 0 }, RightShoulder = { 80, 0, 0 } }) },
		{ t = 1.15, pose = crouch({ Neck = { 0, 75, 0 }, LeftShoulder = { 80, 0, 0 }, RightShoulder = { 80, 0, 0 } }) },
		{ t = 1.6, pose = crouch({ Neck = { -15, 0, 0 }, LeftShoulder = { 65, 0, 0 }, RightShoulder = { 65, 0, 0 } }) },
	}),
	grabBrace = anim(0, true, { -- Epic: the item fights back, both hands braced
		{
			t = 0,
			pose = crouch({
				Waist = { 5, 0, -4 },
				Neck = { -10, 0, 0 },
				LeftShoulder = { 88, 0, -10 },
				RightShoulder = { 88, 0, 10 },
			}),
		},
		{
			t = 0.15,
			pose = crouch({
				Waist = { 5, 0, 4 },
				Neck = { -10, 0, 0 },
				LeftShoulder = { 84, 0, -6 },
				RightShoulder = { 84, 0, 6 },
			}),
		},
		{
			t = 0.3,
			pose = crouch({
				Waist = { 5, 0, -4 },
				Neck = { -10, 0, 0 },
				LeftShoulder = { 88, 0, -10 },
				RightShoulder = { 88, 0, 10 },
			}),
		},
	}),
	grabStruggle = anim(0, true, { -- Legendary: full struggle, leaning back and pulling
		{
			t = 0,
			pose = crouch({
				RootOffset = { 0, -0.9, 0.3 },
				Waist = { 22, 0, 0 },
				Neck = { 10, 8, 0 },
				LeftShoulder = { 100, 0, 0 },
				RightShoulder = { 100, 0, 0 },
			}),
		},
		{
			t = 0.2,
			pose = crouch({
				RootOffset = { 0, -1, 0.5 },
				Waist = { 28, 0, 0 },
				Neck = { 10, -8, 0 },
				LeftShoulder = { 95, 0, 0 },
				RightShoulder = { 95, 0, 0 },
			}),
		},
		{
			t = 0.4,
			pose = crouch({
				RootOffset = { 0, -0.9, 0.3 },
				Waist = { 22, 0, 0 },
				Neck = { 10, 8, 0 },
				LeftShoulder = { 100, 0, 0 },
				RightShoulder = { 100, 0, 0 },
			}),
		},
	}),
	grabSuccess = anim(0, false, { -- yank it up and over the head
		{ t = 0, pose = crouch({ LeftShoulder = { 80, 0, 0 }, RightShoulder = { 80, 0, 0 } }) },
		{
			t = 0.15,
			pose = {
				Waist = { 10, 0, 0 },
				Neck = { 15, 0, 0 },
				LeftShoulder = { 170, 0, -15 },
				RightShoulder = { 170, 0, 15 },
			},
		},
		{
			t = 0.4,
			pose = {
				Waist = { 10, 0, 0 },
				Neck = { 15, 0, 0 },
				LeftShoulder = { 170, 0, -15 },
				RightShoulder = { 170, 0, 15 },
			},
		},
	}),
	grabInterrupted = anim(0, false, { -- flinch back
		{ t = 0, pose = CROUCH },
		{
			t = 0.1,
			pose = {
				RootOffset = { 0, -0.4, 0.8 },
				Waist = { 20, 0, 0 },
				LeftShoulder = { 60, 0, -40 },
				RightShoulder = { 60, 0, 40 },
				LeftElbow = { 90, 0, 0 },
				RightElbow = { 90, 0, 0 },
			},
		},
		{ t = 0.35, pose = {} },
	}),

	-- 2.2 Carrying (arms replace, legs keep walking)
	carrySmall = anim(0, true, {
		{ t = 0, pose = { RightShoulder = { 55, 0, 0 }, RightElbow = { 85, 0, 0 }, LeftShoulder = { 25, 0, 0 } } },
		{ t = 0.35, pose = { RightShoulder = { 55, 0, 0 }, RightElbow = { 85, 0, 0 }, LeftShoulder = { -15, 0, 0 } } },
		{ t = 0.7, pose = { RightShoulder = { 55, 0, 0 }, RightElbow = { 85, 0, 0 }, LeftShoulder = { 25, 0, 0 } } },
	}),
	carryMedium = anim(0, true, { -- hugged with both arms
		{
			t = 0,
			pose = {
				LeftShoulder = { 55, 0, 0 },
				RightShoulder = { 55, 0, 0 },
				LeftElbow = { 75, 0, 0 },
				RightElbow = { 75, 0, 0 },
			},
		},
	}),
	carryLarge = anim(0, true, { -- hoisted overhead, leaning back under the weight
		{
			t = 0,
			pose = {
				Waist = { 12, 0, 0 },
				LeftShoulder = { 168, 0, -12 },
				RightShoulder = { 168, 0, 12 },
				LeftElbow = { 25, 0, 0 },
				RightElbow = { 25, 0, 0 },
			},
		},
	}),
	carryRun = anim(0, true, { -- hunched sneaky fast-shuffle (added while moving)
		{ t = 0, pose = { RootOffset = { 0, -0.35, 0 }, Waist = { -24, 0, -4 }, Neck = { 16, 0, 0 } } },
		{ t = 0.17, pose = { RootOffset = { 0, -0.5, 0 }, Waist = { -26, 0, 4 }, Neck = { 16, 0, 0 } } },
		{ t = 0.34, pose = { RootOffset = { 0, -0.35, 0 }, Waist = { -24, 0, -4 }, Neck = { 16, 0, 0 } } },
	}, true),

	-- 2.3 Delivery
	deliverSlam = anim(0, false, {
		{ t = 0, pose = {} },
		{
			t = 0.22,
			pose = {
				RootOffset = { 0, 2.5, 0 },
				Waist = { 10, 0, 0 },
				LeftShoulder = { 170, 0, 0 },
				RightShoulder = { 170, 0, 0 },
			},
		},
		{
			t = 0.4,
			pose = crouch({
				RootOffset = { 0, -0.9, 0 },
				Waist = { -40, 0, 0 },
				LeftShoulder = { 50, 0, 0 },
				RightShoulder = { 50, 0, 0 },
			}),
		},
		{ t = 0.6, pose = crouch({ Waist = { -30, 0, 0 } }) },
	}),
	celebrateFist = anim(0, false, {
		{ t = 0, pose = {} },
		{ t = 0.2, pose = { RightShoulder = { 160, 0, 10 }, RightElbow = { 20, 0, 0 } } },
		{ t = 0.4, pose = { RightShoulder = { 140, 0, 10 }, RightElbow = { 100, 0, 0 } } },
		{ t = 0.6, pose = { RightShoulder = { 165, 0, 10 }, RightElbow = { 10, 0, 0 } } },
		{ t = 0.8, pose = { RightShoulder = { 140, 0, 10 }, RightElbow = { 100, 0, 0 } } },
		{ t = 1, pose = {} },
	}),
	celebrateArms = anim(0, false, {
		{ t = 0, pose = {} },
		{ t = 0.25, pose = { LeftShoulder = { 165, 0, -30 }, RightShoulder = { 165, 0, 30 }, Neck = { 15, 0, 0 } } },
		{ t = 0.5, pose = { LeftShoulder = { 165, 0, -10 }, RightShoulder = { 165, 0, 10 }, Neck = { 15, 0, 0 } } },
		{ t = 0.75, pose = { LeftShoulder = { 165, 0, -30 }, RightShoulder = { 165, 0, 30 }, Neck = { 15, 0, 0 } } },
		{ t = 1, pose = {} },
	}),
	celebrateSpin = anim(0, false, {
		{ t = 0, pose = { Root = { 0, 0, 0 } } },
		{ t = 0.8, pose = { Root = { 0, 360, 0 }, LeftShoulder = { 90, 0, -70 }, RightShoulder = { 90, 0, 70 } } },
		{ t = 1, pose = { Root = { 0, 360, 0 } } },
	}),

	-- 2.4 The tag
	tackle = anim(0, false, {
		{ t = 0, pose = {} },
		{
			t = 0.15,
			pose = {
				Root = { -70, 0, 0 },
				RootOffset = { 0, -1.4, -2 },
				LeftShoulder = { 170, 0, 0 },
				RightShoulder = { 170, 0, 0 },
			},
		},
		{
			t = 0.4,
			pose = {
				Root = { -80, 0, 0 },
				RootOffset = { 0, -2, -3 },
				LeftShoulder = { 170, 0, 0 },
				RightShoulder = { 170, 0, 0 },
			},
		},
	}),
	caughtSpin = anim(0, false, {
		{ t = 0, pose = { Root = { 0, 0, 0 } } },
		{ t = 0.5, pose = { Root = { 0, 720, 0 }, LeftShoulder = { 60, 0, -60 }, RightShoulder = { 60, 0, 60 } } },
	}),
	dizzy = anim(0, true, {
		{ t = 0, pose = { Root = { 0, 0, 5 }, Waist = { 0, 0, -8 }, Neck = { 0, 0, 15 } } },
		{ t = 0.5, pose = { Root = { 0, 0, -5 }, Waist = { 0, 0, 8 }, Neck = { 0, 0, -15 } } },
		{ t = 1, pose = { Root = { 0, 0, 5 }, Waist = { 0, 0, -8 }, Neck = { 0, 0, 15 } } },
	}, true),

	-- 3.1 Chase moves
	dash = anim(0, false, {
		{ t = 0, pose = {} },
		{ t = 0.08, pose = { Waist = { -30, 0, 0 }, LeftShoulder = { -40, 0, 0 }, RightShoulder = { -40, 0, 0 } } },
		{ t = 0.25, pose = { Waist = { -20, 0, 0 }, LeftShoulder = { -20, 0, 0 }, RightShoulder = { -20, 0, 0 } } },
	}),
	vault = anim(0, false, { -- one hand down, legs tucked to the side
		{ t = 0, pose = {} },
		{
			t = 0.15,
			pose = {
				Root = { 0, 0, -25 },
				RightShoulder = { 40, 0, 30 },
				LeftHip = { 80, 0, 0 },
				RightHip = { 80, 0, 0 },
				LeftKnee = { -100, 0, 0 },
				RightKnee = { -100, 0, 0 },
			},
		},
		{ t = 0.45, pose = {} },
	}),
	climb = anim(0, false, {
		{ t = 0, pose = {} },
		{ t = 0.12, pose = { LeftShoulder = { 170, 0, 0 }, RightShoulder = { 170, 0, 0 }, LeftHip = { 70, 0, 0 } } },
		{ t = 0.35, pose = { LeftShoulder = { 60, 0, 0 }, RightShoulder = { 60, 0, 0 }, RightHip = { 70, 0, 0 } } },
		{ t = 0.5, pose = {} },
	}),
	slide = anim(0, false, { -- leaning back, legs out in front
		{ t = 0, pose = {} },
		{
			t = 0.1,
			pose = {
				RootOffset = { 0, -1.6, 0 },
				Root = { 55, 0, 0 },
				Waist = { -20, 0, 0 },
				LeftHip = { 35, 0, 0 },
				RightHip = { 35, 0, 0 },
				LeftShoulder = { 30, 0, -30 },
				RightShoulder = { 30, 0, 30 },
			},
		},
		{
			t = 0.6,
			pose = {
				RootOffset = { 0, -1.6, 0 },
				Root = { 55, 0, 0 },
				Waist = { -20, 0, 0 },
				LeftHip = { 35, 0, 0 },
				RightHip = { 35, 0, 0 },
				LeftShoulder = { 30, 0, -30 },
				RightShoulder = { 30, 0, 30 },
			},
		},
		{ t = 0.75, pose = {} },
	}),

	-- NPC thieves have no Animate script: this walk cycle runs while they move (Phase 6)
	npcWalk = anim(0, true, {
		{
			t = 0,
			pose = {
				LeftHip = { 30, 0, 0 },
				RightHip = { -30, 0, 0 },
				RightKnee = { -30, 0, 0 },
				LeftShoulder = { -25, 0, 0 },
				RightShoulder = { 25, 0, 0 },
				Waist = { -10, 0, 0 },
			},
		},
		{
			t = 0.3,
			pose = {
				LeftHip = { -30, 0, 0 },
				RightHip = { 30, 0, 0 },
				LeftKnee = { -30, 0, 0 },
				LeftShoulder = { 25, 0, 0 },
				RightShoulder = { -25, 0, 0 },
				Waist = { -10, 0, 0 },
			},
		},
		{
			t = 0.6,
			pose = {
				LeftHip = { 30, 0, 0 },
				RightHip = { -30, 0, 0 },
				RightKnee = { -30, 0, 0 },
				LeftShoulder = { -25, 0, 0 },
				RightShoulder = { 25, 0, 0 },
				Waist = { -10, 0, 0 },
			},
		},
	}),

	-- 2.5 Locking
	lockSlap = anim(0, false, {
		{ t = 0, pose = {} },
		{ t = 0.2, pose = { RightShoulder = { 150, 0, 0 }, RightElbow = { 30, 0, 0 } } },
		{ t = 0.32, pose = { Waist = { -15, 0, 0 }, RightShoulder = { 60, 0, 0 }, RightElbow = { 0, 0, 0 } } },
		{ t = 0.5, pose = {} },
	}),
	shoved = anim(0, false, { -- short tumble, no damage
		{ t = 0, pose = {} },
		{
			t = 0.15,
			pose = {
				Root = { 45, 0, 0 },
				RootOffset = { 0, -0.5, 1.5 },
				LeftShoulder = { 120, 0, -40 },
				RightShoulder = { 120, 0, 40 },
			},
		},
		{
			t = 0.4,
			pose = {
				Root = { 80, 0, 0 },
				RootOffset = { 0, -2, 2.5 },
				LeftShoulder = { 160, 0, 0 },
				RightShoulder = { 160, 0, 0 },
			},
		},
		{ t = 0.6, pose = {} },
	}),
}

return {
	animations = animations,
	celebrations = { "celebrateFist", "celebrateArms", "celebrateSpin" },

	-- Which grab loop each rarity plays (Common is a quick snatch: grabWork at double speed).
	grabLoop = {
		Common = { name = "grabWork", speed = 2 },
		Uncommon = { name = "grabCareful", speed = 1 },
		Rare = { name = "grabCareful", speed = 1 },
		Epic = { name = "grabBrace", speed = 1 },
		Legendary = { name = "grabStruggle", speed = 1 },
	} :: { [string]: { name: string, speed: number } },

	-- Carry poses by item size. Not listed = medium.
	carrySize = {
		thunder_gong = "large",
		midnight_carousel = "large",
		moon_rabbit_statue = "large",
		silk_kite = "large",
		bubble_tea_tower = "large",
		fortune_cookie = "small",
		steamed_bun = "small",
		spice_jar = "small",
		paper_fan = "small",
		sticker_sheet = "small",
		jade_frog = "small",
		spirit_mask = "small",
		comet_in_a_jar = "small",
	} :: { [string]: string },
	-- Where the carried item sits, relative to the head, per size
	carryOffset = {
		small = { 0.9, -2.3, -1.1 },
		medium = { 0, -2.1, -1.4 },
		large = { 0, 2.4, 0 },
	} :: { [string]: { number } },
	wobbleDegrees = 6, -- carried item sway per step
	wobbleBounce = 0.15, -- studs
	wobbleSpeed = 9,

	-- Timings (seconds)
	grabStartSeconds = 0.6,
	grabResultWindow = 0.25, -- after a hold ends, wait this long for the carry to start before flinching
	grabSuccessSeconds = 0.4,
	slamSeconds = 0.6,
	celebrateSeconds = 1,
	tackleSeconds = 0.4,
	dizzySeconds = 2,
	slowMoSeconds = 0.5,
	sweatSeconds = 10, -- panic marks in the last N seconds of a carry
	itemFlySeconds = 0.7,
	poofSeconds = 0.8,

	-- Loot trail
	trailLifetime = 1.2,
	trailWidth = 0.6,

	-- Legendary grab drama
	legendaryAlarmRange = 120, -- owner hears the rising alarm within this many studs
	legendaryVignette = 0.35, -- edge darkness at 100%

	-- Stall effects (StallFxController)
	stallFx = {
		shutterSlats = 6,
		shutterSeconds = 0.35, -- each slat's drop; they slam down one after another
		shutterColor = "#6B6E78",
		padlockColor = "#FFC83D",
		drawerOut = 0.9, -- studs the register drawer pops open
		drawerSeconds = 0.5,
		flyingCoins = 8, -- 3D coins from the register to the owner
		registerRattle = 0.06, -- studs of jitter while FULL
		spillRate = 6, -- coins per second spilling out while FULL
		petSleepDrop = 0.35, -- the sleeping lion-dog lies lower
		petYawnEvery = 7,
		petChaseStuds = 8, -- level 2 chases a thief this far out of the stall
		petChaseRange = 30, -- and only while the thief is this close
		petHappySeconds = 2,
		petTugStuds = 1.6, -- lunges this far towards a thief during a grab
		cameraSweepDegrees = 35,
		cameraSweepSpeed = 0.5,
		recBlinkSeconds = 0.5,
	},

	-- Camera feel (2.10). reduceMotion tones shake and FOV kicks down for motion-sensitive players.
	camera = {
		reduceMotion = false,
		reducedScale = 0.25,
		shake = { grab = 0.4, slam = 0.8, tackle = 1, lock = 0.5, legendary = 1 }, -- degrees
		shakeSeconds = 0.35,
		carryFovKick = 10, -- degrees wider while carrying
		slowMoFov = -18, -- degrees narrower in the tackle slow-mo
		fovTweenSeconds = 0.4,
		dramaCam = true,
		dramaCamOffset = { 0, -1.2, 0 }, -- Humanoid.CameraOffset while carrying
		dramaCamMinZoom = 14, -- camera sits further back while carrying
	},
}
