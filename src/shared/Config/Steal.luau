--!strict
-- Stealing, carrying and security tuning (GUESS).
return {
	-- Prompts
	grabDistance = 7, -- MaxActivationDistance of steal prompts
	tagDistance = 10,
	collectDistance = 8,
	lockPromptDistance = 8,
	vendorDistance = 10,
	distanceSlack = 2, -- server accepts up to MaxActivationDistance + this
	holdTolerance = 0.2, -- server accepts a Triggered this much earlier than the hold time

	-- Carry
	carrySpeed = 12, -- guard pet level 2 overrides this (Upgrades.guard)
	normalWalkSpeed = 16,
	deliverySeconds = 60,
	carryHeight = 3.5, -- studs above the thief's head
	caughtFreezeSeconds = 0.5, -- a tagged thief stands still (spinning) before the poof to the plaza

	-- Cooldowns (seconds)
	cooldownAfterDeliver = 30,
	cooldownAfterCaught = 20,
	cooldownAfterCancel = 10,
	robbedProtectSeconds = 120, -- per-stall protection after a delivered steal
	npcPerThiefCooldown = 60,
	minOwnerItems = 2, -- the last item can never be stolen

	-- Server checks
	loopInterval = 0.1, -- delivery / deadline check
	sanityInterval = 0.5,
	sanityMultiplier = 1.5,
	sanitySlack = 4,
	intruderInterval = 0.25,
	lockEjectDistance = 5, -- studs outside the entrance
}
