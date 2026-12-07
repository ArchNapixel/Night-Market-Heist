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
	ambience = { id = 0, volume = 0.15, looped = true, desc = "Quiet low market chatter loop" },
}

return sounds
