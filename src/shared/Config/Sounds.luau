--!strict
-- Sound ids. 0 = no sound (nothing breaks). Only use sounds from the Creator
-- Store that are allowed for use in your experience. Paste the numeric asset id.
export type SoundDef = { id: number, volume: number, looped: boolean, desc: string }

local sounds: { [string]: SoundDef } = {
	uiClick = { id = 0, volume = 0.4, looped = false, desc = "Soft, short UI tick for every button" },
	coinCollect = { id = 0, volume = 0.6, looped = false, desc = "Small coin jingle on register collect" },
	crateShake = { id = 0, volume = 0.6, looped = false, desc = "Rising wooden rattle during crate opening" },
	crateReveal = { id = 0, volume = 0.7, looped = false, desc = "Bright pop when a crate opens" },
	revealEpic = { id = 0, volume = 0.8, looped = false, desc = "Bigger magical sting for Epic pulls" },
	revealLegendary = { id = 0, volume = 0.9, looped = false, desc = "Huge fanfare sting for Legendary pulls" },
	purchase = { id = 0, volume = 0.6, looped = false, desc = "Cash-register cha-ching when an upgrade is bought" },
	lockOn = { id = 0, volume = 0.6, looped = false, desc = "Heavy padlock clunk when the lock starts" },
	lockOff = { id = 0, volume = 0.5, looped = false, desc = "Light unlatch click when the lock ends" },
	intruder = { id = 0, volume = 0.6, looped = false, desc = "Short double camera beep" },
	guardBark = { id = 0, volume = 0.7, looped = false, desc = "Small dog/lion-dog bark during a grab" },
	stealGrab = { id = 0, volume = 0.6, looped = false, desc = "Whoosh as an item is lifted" },
	alarm = { id = 0, volume = 0.5, looped = true, desc = "Shop alarm loop for the victim, stops on resolve" },
	caught = { id = 0, volume = 0.7, looped = false, desc = "Whistle/buzzer when a thief is tagged" },
	deliver = { id = 0, volume = 0.7, looped = false, desc = "Triumphant short jingle on delivery" },
	error = { id = 0, volume = 0.5, looped = false, desc = "Soft low buzz for refused actions" },
	-- Phase 2 drama
	vaultHum = { id = 0, volume = 0.5, looped = true, desc = "Low vault-alarm hum that builds during a Legendary grab" },
	risingAlarm = { id = 0, volume = 0.6, looped = true, desc = "Rising alarm the owner hears during a Legendary grab" },
	beamShatter = { id = 0, volume = 0.8, looped = false, desc = "Glass-shatter flash when a Legendary beam breaks" },
	slam = { id = 0, volume = 0.8, looped = false, desc = "Heavy thump of the delivery slam-dunk" },
	whoosh = { id = 0, volume = 0.6, looped = false, desc = "Fast whoosh for the tackle dive" },
	poof = { id = 0, volume = 0.6, looped = false, desc = "Cartoon smoke poof" },
	chains = { id = 0, volume = 0.5, looped = false, desc = "Chains rattling as shutters slam" },
	shutterDown = { id = 0, volume = 0.7, looped = false, desc = "Metal shutter slamming down with a clang" },
	shutterUp = { id = 0, volume = 0.5, looped = false, desc = "Shutter rolling back up" },
	growl = { id = 0, volume = 0.5, looped = false, desc = "Lion-dog growl when someone enters" },
	heartbeat = { id = 0, volume = 0.8, looped = false, desc = "Single heavy heartbeat (Legendary crate reveal)" },
	confetti = { id = 0, volume = 0.5, looped = false, desc = "Party popper" },
	lidPop = { id = 0, volume = 0.6, looped = false, desc = "Crate lid flying off" },
	-- Phase 3 chases
	dash = { id = 0, volume = 0.5, looped = false, desc = "Quick swoosh for a dash" },
	vault = { id = 0, volume = 0.5, looped = false, desc = "Hand slap and hop over a crate" },
	slide = { id = 0, volume = 0.5, looped = false, desc = "Cloth/gravel slide scrape" },
	smokeBomb = { id = 0, volume = 0.7, looped = false, desc = "Smoke bomb hiss" },
	firecracker = { id = 0, volume = 0.8, looped = false, desc = "String of firecracker bangs" },
	grapple = { id = 0, volume = 0.6, looped = false, desc = "Grappling hook zip" },
	splat = { id = 0, volume = 0.7, looped = false, desc = "Wet paint splat" },
	netThrow = { id = 0, volume = 0.6, looped = false, desc = "Net launcher thunk" },
	alarmBell = { id = 0, volume = 0.9, looped = false, desc = "Big brass alarm bell heard across the market" },
	glitter = { id = 0, volume = 0.7, looped = false, desc = "Glitter explosion sparkle" },
	revenge = { id = 0, volume = 0.8, looped = false, desc = "Dramatic REVENGE sting" },
	-- Phase 4 events
	gong = { id = 0, volume = 0.8, looped = false, desc = "Big temple gong announcing an event" },
	generator = { id = 0, volume = 0.7, looped = false, desc = "Generator spluttering back to life" },
	powerDown = { id = 0, volume = 0.6, looped = false, desc = "Electrical buzz as the lights die" },
	whistle = { id = 0, volume = 0.7, looped = false, desc = "Guard's whistle when the patrol catches someone" },
	-- Music (MusicController cross-fades between these)
	musicBase = {
		id = 0,
		volume = 0.3,
		looped = true,
		desc = "Calm layer: soft market melody (stem 1 of the base track)",
	},
	-- Stems of the same track (same length and tempo as musicBase), faded in by game state
	stemPercussion = { id = 0, volume = 0.35, looped = true, desc = "Tension layer: percussion" },
	stemDrums = { id = 0, volume = 0.4, looped = true, desc = "Chase layer: full drums" },
	stemBrass = { id = 0, volume = 0.35, looped = true, desc = "Chase layer: brass" },
	stemTicking = { id = 0, volume = 0.45, looped = true, desc = "Last 10 s of a carry: ticking clock" },
	stemHeartbeat = { id = 0, volume = 0.5, looped = true, desc = "Last 10 s of a carry: heartbeat" },
	-- Stingers: short music hits
	stingerGrab = { id = 0, volume = 0.7, looped = false, desc = "Short hit on a successful grab" },
	stingerDeliver = { id = 0, volume = 0.7, looped = false, desc = "Short triumphant hit on delivery" },
	stingerCatch = { id = 0, volume = 0.7, looped = false, desc = "Short hit on a catch" },
	stingerLegendary = { id = 0, volume = 0.8, looped = false, desc = "Big hit on a Legendary pull" },
	-- Voice-style reactions (non-verbal), played from the character
	voiceHey = { id = 0, volume = 0.8, looped = false, desc = 'Shouted "hey!" from the one who tags' },
	voiceGrunt = { id = 0, volume = 0.6, looped = false, desc = "Effort grunt as a grab starts" },
	voiceGasp = { id = 0, volume = 0.7, looped = false, desc = "Gasp from a thief who gets caught" },
	musicBlackout = { id = 0, volume = 0.35, looped = true, desc = "Tense, sparse music for the Blackout" },
	musicPatrol = { id = 0, volume = 0.35, looped = true, desc = "Sneaky pizzicato for the Night Patrol" },
	musicGoldenCrate = { id = 0, volume = 0.35, looped = true, desc = "Urgent race music for the Golden Crate" },
	musicFestival = { id = 0, volume = 0.35, looped = true, desc = "Joyful festival music" },
	musicSmugglers = { id = 0, volume = 0.35, looped = true, desc = "Rollicking cart-chase music" },
	-- Ambient bed: every "ambience*" loop starts on join (SoundController)
	ambience = { id = 0, volume = 0.15, looped = true, desc = "Quiet low market chatter loop" },
	ambienceSizzle = { id = 0, volume = 0.08, looped = true, desc = "Sizzling food stalls loop" },
	ambienceMusic = { id = 0, volume = 0.06, looped = true, desc = "Distant market music loop" },
	ambienceChimes = { id = 0, volume = 0.05, looped = true, desc = "Wind chimes loop" },
	legendaryHum = { id = 0, volume = 0.4, looped = true, desc = "Low magical hum near a Legendary on display" },
	firework = { id = 0, volume = 0.3, looped = false, desc = "Distant firework pop" },
}

return sounds
