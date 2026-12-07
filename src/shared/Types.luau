--!strict
-- Shared types. Pure: no Roblox APIs, so Lune tests can load it too.

-- Plain strings so config maps can be indexed dynamically under --!strict.
export type RarityId = string -- "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"
export type ItemSource = "crate" | "steal" | "starter" | "npc"
export type UpgradeId = string -- "lock" | "camera" | "guard" | "slots"
export type NotifyKind = "info" | "success" | "warning" | "danger"

export type ItemInstance = {
	id: string,
	obtainedAt: number,
	source: ItemSource,
}

-- Keys: lock, camera, guard, slots (an indexer type so upgrades[id] works under --!strict).
export type Upgrades = { [string]: number }

export type Stats = {
	cratesOpened: number,
	steals: number,
	timesRobbed: number,
	catches: number,
	coinsEarned: number,
}

-- `display` keys are slot numbers stored as strings ("1".."10"). DataStores (and
-- RemoteEvents) cannot hold numeric tables with gaps, so string keys are required.
export type PlayerData = {
	version: number,
	coins: number,
	register: number,
	items: { [string]: ItemInstance },
	display: { [string]: string },
	upgrades: Upgrades,
	shieldSecondsLeft: number,
	tutorialDone: boolean,
	lastOnline: number,
	stats: Stats,
	tools: { [string]: number }, -- Chase.tools id -> how many you carry
}

-- What the client receives (StateSync, and any subset in StateDelta).
export type PublicState = {
	coins: number,
	register: number,
	items: { [string]: ItemInstance },
	display: { [string]: string },
	upgrades: Upgrades,
	shieldSecondsLeft: number,
	incomePerSecond: number,
	registerCap: number,
	tutorialDone: boolean,
	stats: Stats,
	tools: { [string]: number },
}

export type StateDelta = {
	coins: number?,
	register: number?,
	items: { [string]: ItemInstance }?,
	display: { [string]: string }?,
	upgrades: Upgrades?,
	shieldSecondsLeft: number?,
	incomePerSecond: number?,
	registerCap: number?,
	tutorialDone: boolean?,
	stats: Stats?,
	tools: { [string]: number }?,
}

export type RarityDef = {
	id: RarityId,
	name: string,
	color: string, -- hex "#RRGGBB"
	grabTime: number,
	announce: boolean,
	sortOrder: number, -- 1 = Common ... 5 = Legendary
}

-- Placeholder model description. Offsets/sizes are in studs relative to the
-- model's base (the pedestal top centre). Colours are hex, materials Enum.Material names.
export type PartDesc = {
	shape: "Block" | "Ball" | "Cylinder" | "Wedge",
	size: { number },
	offset: { number },
	rotation: { number }?, -- degrees x, y, z
	color: string,
	material: string?,
	transparency: number?,
}

export type ParticleDesc = {
	color: string,
	rate: number,
	speed: number,
	lifetime: number,
	size: number,
}

-- Client-side idle motion for some of an item's parts (its "personality").
-- style: sway | tilt | turn | flap | wave | spin | crank | bounce | hop | slide | vibrate | twitch
-- amount: degrees for rotations, studs for moves. pivot: rotation point, offset from the part centre.
export type IdleDesc = {
	style: string,
	parts: { number },
	amount: number,
	speed: number,
	pivot: { number }?,
}

export type ModelDesc = {
	parts: { PartDesc },
	particle: ParticleDesc?,
	spin: number?, -- degrees per second around Y
	idle: { IdleDesc }?,
}

export type ItemDef = {
	id: string,
	name: string,
	rarity: RarityId,
	incomePerSecond: number,
	model: ModelDesc,
}

export type CrateDef = {
	id: string,
	name: string,
	price: number,
	color: string,
	odds: { [RarityId]: number }, -- basis points, must sum to 10000
}

export type UpgradeLevel = {
	cost: number,
	text: string, -- plain-words description of what this level does
	duration: number?, -- lock
	cooldown: number?, -- lock
	grabMultiplier: number?, -- guard
	carrySpeed: number?, -- guard
}

export type UpgradeDef = {
	id: UpgradeId,
	name: string,
	icon: string,
	startLevel: number,
	maxLevel: number,
	levels: { [number]: UpgradeLevel },
}

export type Result = { ok: boolean, error: string? }

export type BuyCrateResult = { ok: boolean, error: string?, uid: string?, itemId: string? }

export type NotifyPayload = { kind: NotifyKind, text: string }
export type AnnouncePayload = { text: string, rarity: string }

export type StealStatePayload = {
	role: "thief" | "victim",
	state: "grabbing" | "started" | "delivered" | "caught" | "cancelled",
	itemId: string,
	otherUserId: number, -- 0 when the other side is an NPC merchant
	deadline: number?, -- workspace:GetServerTimeNow() based
}

-- Broadcast to everyone so every client can play the drama. Cosmetic only.
-- kind "deliver": userId = thief, otherUserId = victim (0 = NPC), stallIndex = thief's stall, slot = where it landed
-- kind "catch": userId = thief, otherUserId = catcher, stallIndex/slot = where the item goes back
-- kind "legendaryPull": userId = the player who pulled it
export type MomentPayload = {
	kind: string,
	userId: number,
	otherUserId: number?,
	itemId: string?,
	stallIndex: number?,
	slot: number?,
	position: Vector3?,
}

-- Heist replay: thief (a) and victim (b) positions over the last few seconds.
export type ReplayPayload = {
	kind: string, -- "deliver" | "catch"
	itemId: string,
	frames: { { t: number, a: Vector3, b: Vector3? } },
}

-- End-of-night summary (every 15 minutes). Any field is nil if nobody qualified.
export type SummaryEntry = { userId: number, name: string, count: number?, itemId: string? }
export type SummaryPayload = {
	bestThief: SummaryEntry?,
	bestDefender: SummaryEntry?,
	biggestSteal: SummaryEntry?,
}

export type OfflinePayload = { amount: number, seconds: number }
export type IntruderPayload = { userId: number }

-- Minimal Random interface so pure code can take a Roblox Random or a test fake.
export type Rng = {
	NextInteger: (self: any, min: number, max: number) -> number,
}

return {}
