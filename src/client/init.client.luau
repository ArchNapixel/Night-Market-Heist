--!strict
-- Client bootstrap: start state sync first, then layout, sound and every controller.
local State = require(script.State)
local Controllers = script.Controllers

State.start()

type Controller = { start: () -> () }

local order: { Controller } = {
	require(Controllers.MobileLayout),
	require(Controllers.SoundController),
	require(Controllers.WorldController),
	require(Controllers.CameraController),
	require(Controllers.AnimationController),
	require(Controllers.MomentController),
	require(Controllers.StallFxController),
	require(Controllers.NotifyController),
	require(Controllers.HudController),
	require(Controllers.CrateController),
	require(Controllers.StallController),
	require(Controllers.ShopController),
	require(Controllers.StealController),
	require(Controllers.ChaseController),
	require(Controllers.ChaseFxController),
	require(Controllers.ReplayController),
	require(Controllers.MusicController),
	require(Controllers.EventController),
	require(Controllers.FeedController),
	require(Controllers.SummaryController),
	require(Controllers.QualityController),
	require(Controllers.TutorialController),
	require(Controllers.DebugController),
}

for _, controller in order do
	task.spawn(controller.start)
end

print("Client ready")
