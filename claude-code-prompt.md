# Night Market Heist: MVP build prompt for Claude Code

Paste everything below the line into Claude Code, started in an empty folder.

---

You are building the MVP of **Night Market Heist**, an original Roblox game, for a solo developer. Read this whole prompt before writing any code. It is long on purpose. Follow it literally. Where it says (GUESS), the number is a first guess that must live in config so it can be tuned later.

## 0. Rules for you, Claude Code

1. **Build only what is in this prompt.** Section 2 lists what is cut. If you think something cut is needed, stop and ask. Do not add features "while you're at it".
2. **You cannot run Roblox Studio.** You can write files and run CLI tools (Rojo, Selene, StyLua, Lune). At the end of every milestone, give me exact manual test steps for Studio and wait for me to report back before starting the next milestone.
3. **Work milestone by milestone** (section 16). After each one: list files changed, what to test, and any known gaps. Never start two milestones at once.
4. **Server decides everything.** The client only sends intent ("I want to buy crate X"). The client never sends prices, item ids it received, coin amounts, positions it claims to be at, or success flags. Section 5 is mandatory.
5. **Every number lives in `src/shared/Config/`.** No magic numbers in services or UI.
6. **Use `--!strict` in every Luau file** and export types from `Types.luau`. Fix every type error and every Selene warning before finishing a milestone.
7. **No frameworks except the ones named here.** UI is built in code with a tiny `Create` helper. No Roact, Fusion, Knit or similar. Keep the code boring and readable.
8. **Original content only.** Do not copy names, items, art, UI layouts, sounds or text from any existing Roblox game. All item names in section 8 are original; keep them.
9. **Check current docs before using an API you're unsure of.** Roblox APIs change. If you are unsure whether an API exists or how it behaves (for example `AnalyticsService`, `ProximityPrompt` properties, `ProfileStore`), say so and tell me what to verify, instead of guessing silently.
10. **When something in this prompt is contradictory or impossible, stop and say so.** Don't paper over it.

## 1. The game in one paragraph

Up to 8 players share a night market. Each player gets a stall. You buy mystery crates with coins, open them to get an item of a certain rarity, and put items on your stall's display slots, where they earn coins every second into your stall's cash register. You walk to the register to collect. You spend coins on better crates, more display slots and defences (lock, camera, guard pet). You can sneak into other players' stalls (or NPC merchant stalls), hold to grab an item, and carry it home to your own stall. The owner can tag you before you get home, which returns the item and sends you back to the plaza. While you're offline your stall earns a reduced rate.

The 60-second loop: **buy crate → open → place item → collect coins → upgrade or go steal → defend your stall.**

## 2. Cut list (do NOT build these)

- Trading, gifting, item drops between players.
- Weekly or limited items, events, the "market boss", rotating anything.
- Robux purchases, developer products, game passes, premium payouts.
- Crafting, item fusion, item levels, rebirth or prestige.
- Pets that follow players, pet inventories. (The guard pet is a stall upgrade, not a pet system.)
- Combat, weapons, damage, traps, ragdolls.
- Friends, parties, clans, private servers, teleporting between places.
- Global or persistent leaderboards (only the in-server `leaderstats`).
- Quests, daily rewards, login streaks, codes, badges.
- Settings menu, localisation, gamepad-specific UI (gamepad must not break, that's all).
- Custom meshes, animations, music. Everything is greybox Parts, Highlights, Beams and ParticleEmitters.
- Chat commands, admin panel (one exception: a Studio-only debug module, see section 15).

## 3. Tooling and project setup

- **Rojo 7.x** for syncing. **Rokit** as the toolchain manager (fall back to Aftman only if Rokit fails, and tell me).
- **Selene** (lint) and **StyLua** (format) configured for Roblox.
- **Lune** for running pure-Luau unit tests outside Roblox (economy math, odds, formatting). Tests must not depend on Roblox APIs.
- **ProfileStore** (by loleris, the successor to ProfileService) for saving, with session locking. Vendor it into `src/server/Packages/ProfileStore.luau` and note the version and source URL in a comment at the top. If you can't fetch it, stop and ask me to download it.
- Luau LSP settings for VS Code (`.vscode/settings.json`) pointing at the Rojo sourcemap.
- `README.md` with: install steps, how to `rojo serve`, how to connect from Studio, how to run tests, how to lint/format.
- Game settings I must set by hand in Studio (list them in README): Max players 8, StreamingEnabled **off** for the MVP (the map is small; this avoids nil-part bugs), API services enabled for Studio DataStore testing, Avatar R15.

### Folder structure

```
night-market-heist/
  default.project.json
  rokit.toml
  selene.toml
  stylua.toml
  README.md
  tests/                         -- Lune tests for pure modules
    Economy.spec.luau
    Odds.spec.luau
    Format.spec.luau
    run.luau
  src/
    shared/                      -> ReplicatedStorage.Shared
      Config/
        Items.luau               -- the 30 items (section 8)
        Crates.luau              -- crate prices and odds (section 8)
        Rarities.luau            -- names, colours, grab times, sort order
        Economy.luau             -- start values, offline rate, caps, sell multiplier
        Upgrades.luau            -- lock, camera, guard pet, display slot tables
        Steal.luau               -- carry speed, timers, cooldowns, ranges
        Map.luau                 -- stall positions, sizes, plaza layout
        Sounds.luau              -- sound ids (placeholders = 0)
        Ui.luau                  -- colours, fonts, sizes, z-indexes
      Types.luau
      Net.luau                   -- creates/finds all remotes by name (section 6)
      Util/
        Format.luau              -- 1.2K, 3.4M, 0:45 timers
        WeightedPick.luau        -- pure weighted random, takes a Random object
        Economy.luau             -- pure math: income, offline income, register cap, sell value
    server/                      -> ServerScriptService.Server
      init.server.luau           -- bootstraps services in order
      Packages/ProfileStore.luau
      Services/
        DataService.luau         -- profiles, schema, migrations, save, leaderstats
        MapService.luau          -- builds greybox map from Config/Map, tags parts
        StallService.luau        -- stall assignment, display models, register
        IncomeService.luau       -- 1 Hz income tick, offline income on join
        CrateService.luau        -- buying and rolling crates
        InventoryService.luau    -- place, store, sell items
        UpgradeService.luau      -- buying upgrades, applying effects
        LockService.luau         -- lock activation, barrier, ejecting intruders
        StealService.luau        -- grab, carry, deliver, tag, cancel, all anti-grief rules
        NpcStallService.luau     -- NPC merchant stalls in empty slots
        SecurityService.luau     -- intruder detection, camera alerts, movement sanity checks
        NotifyService.luau       -- sends toasts and announcements to clients
        AnalyticsService.luau    -- thin wrapper around Roblox AnalyticsService
        RateLimiter.luau         -- token bucket per player per remote
        DebugService.luau        -- Studio-only cheats (section 15)
    client/                      -> StarterPlayer.StarterPlayerScripts.Client
      init.client.luau
      State.luau                 -- client copy of the player's state, change signals
      Ui/
        Create.luau              -- tiny Instance builder helper
        Theme.luau               -- reads Config/Ui
        Components/              -- Button, Panel, ItemCard, Toast, ProgressRing, Tabs, Modal
      Controllers/
        HudController.luau
        CrateController.luau     -- crate shop + opening animation
        StallController.luau     -- stall panel: display, backpack, upgrades
        ShopController.luau
        StealController.luau     -- carry banner, victim alert, beams, highlights
        NotifyController.luau
        TutorialController.luau
        SoundController.luau
        MobileLayout.luau        -- viewport-based scaling and repositioning
```

Services are plain ModuleScripts with `init()` and `start()` functions. `init.server.luau` requires all of them, calls every `init()`, then every `start()`. No service-locator framework.

## 4. Data and saving

Use ProfileStore with session locking. Store name `PlayerData_v1`. Key `Player_<UserId>`.

### Schema (version 1)

```lua
type ItemInstance = {
  id: string,            -- key into Config/Items
  obtainedAt: number,    -- os.time()
  source: "crate" | "steal" | "starter" | "npc",
}

type PlayerData = {
  version: number,                    -- 1
  coins: number,
  register: number,                   -- uncollected coins in the stall register
  items: { [string]: ItemInstance },  -- key = uid from HttpService:GenerateGUID(false)
  display: { [number]: string },      -- slot index (1..10) -> uid; missing = empty
  upgrades: { lock: number, camera: number, guard: number, slots: number },
  shieldSecondsLeft: number,          -- new-player shield, counts down only while online
  tutorialDone: boolean,
  lastOnline: number,                 -- os.time() at last save
  stats: { cratesOpened: number, steals: number, timesRobbed: number, catches: number, coinsEarned: number },
}
```

Defaults: `coins = 250`, `register = 0`, one starter item `paper_lantern` placed in slot 1, `upgrades = {lock=1, camera=0, guard=0, slots=4}`, `shieldSecondsLeft = 600`, `tutorialDone = false`. (GUESS)

### Rules

- Item cap: max **40 items total** (display + backpack). A crate cannot be bought when at cap; show "Backpack full, sell something first".
- Migrations: `DataService` has a `migrate(data)` function keyed by version, even though only v1 exists. Missing fields get filled from defaults on load (`Reconcile`).
- Save on leave, on `game:BindToClose`, and let ProfileStore auto-save. After any item transfer between two players (a delivered steal), request a save for both profiles straight away.
- If a profile fails to load or the session lock can't be taken, kick the player with a clear message: "Your data couldn't load. Please rejoin." Never let a player play with unsaved default data.
- In-transit items (being carried by a thief) are **not** a separate saved state. The item stays in the victim's `items` table until delivery. See section 11.
- Clamp everything on load: coins >= 0, display slot indexes within `upgrades.slots`, every display uid must exist in `items`, unknown item ids are dropped and logged.
- `leaderstats`: `Coins` (formatted is fine to leave raw, Roblox shows the number) and `Steals`.

### Offline income

On join: `elapsed = clamp(os.time() - lastOnline, 0, 8 * 3600)`, `offline = floor(elapsed * incomePerSecond * 0.25)` (GUESS: 25%, 8 h cap). Add straight to `coins` (not the register). Show the welcome-back popup if `offline > 0`. Use server time only. Ignore negative elapsed (clock skew). `incomePerSecond` is computed from the saved display at load time.

## 5. Server authority and anti-exploit (mandatory)

1. **All remotes are validated**: argument count, types, string length (max 64), number is finite and an integer where expected, ids exist in config, uids exist in that player's data. Reject silently (log in Studio) on bad input. Never error on bad input.
2. **Rate limit every remote** with a token bucket per player per remote (`RateLimiter`). Default 5 requests/second, burst 10 (GUESS). Over the limit = drop the request.
3. **Steal, collect and tag are ProximityPrompts handled on the server** (`Triggered` on the server). No remote exists for "I stole" or "I collected". The server re-checks distance (<= `MaxActivationDistance + 2` studs from the HumanoidRootPart), ownership, locks, cooldowns and shields on every trigger.
4. **Grab duration is enforced by the server**: record `PromptButtonHoldBegan` time on the server and reject a `Triggered` that arrives earlier than the required hold time minus 0.2 s.
5. **Carry sanity check**: while a player carries a stolen item, sample their position every 0.5 s on the server. If they moved further than `carrySpeed * dt * 1.5 + 4` studs, cancel the steal and return the item. Don't kick; log it.
6. **Delivery is checked on the server**: the thief's HumanoidRootPart must be inside their own stall's drop zone (server-side `GetPartBoundsInBox` or a position-in-box check), not a client touch event.
7. **Locks are enforced twice**: the barrier is a collidable part, and the server also refuses grabs while locked and teleports non-owners out of a locked stall zone. Noclipping through the barrier must never allow a steal.
8. **Prices, odds, rewards and income are only read from config on the server.** The client gets a read-only copy of config for display.
9. **Crate rolls use a server `Random.new()`**. Never seed from anything the client controls.
10. **Coins can never go negative.** All spending goes through one `DataService.trySpend(player, amount, reason): boolean` function.
11. **No `loadstring`, no `require` by asset id, no `HttpService` calls** in the MVP.
12. Log suspicious events (speed, early grab, bad remote args) to the output in Studio and as analytics custom events in live games. No auto-bans in the MVP.

## 6. Networking

All remotes live in `ReplicatedStorage.Shared.Remotes` and are created by the server through `Net.luau`. Client-to-server calls that need an answer use RemoteFunctions that **return a result table** `{ ok: boolean, error: string?, ... }`. Server-to-client uses RemoteEvents.

Client → server:

| Remote | Type | Args | Server does |
| --- | --- | --- | --- |
| `BuyCrate` | RF | `crateId: string` | checks coins and item cap, spends, rolls, adds item to backpack, returns `{ok, uid, itemId}` |
| `PlaceItem` | RF | `uid: string, slot: number` | moves item from backpack to an empty display slot (or swaps if occupied) |
| `StoreItem` | RF | `uid: string` | moves item from display to backpack |
| `SellItem` | RF | `uid: string` | removes item, adds `sellValue`; refuses if it's the player's last item or being stolen |
| `BuyUpgrade` | RF | `upgradeId: "lock" \| "camera" \| "guard" \| "slots"` | checks next level exists and coins, spends, applies |
| `ActivateLock` | RF | none | starts lock if off cooldown |
| `TutorialStep` | RE | `step: number` | records funnel step; sets `tutorialDone` at last step |

Server → client:

| Remote | Payload | Used for |
| --- | --- | --- |
| `StateSync` | full public state of this player | on join and after reconnect of UI |
| `StateDelta` | `{ coins?, register?, items?, display?, upgrades?, shieldSecondsLeft?, incomePerSecond? }` | after every change; client merges |
| `Notify` | `{ kind: "info" \| "success" \| "warning" \| "danger", text: string }` | toasts |
| `Announce` | `{ text: string, rarity: string }` | server-wide Epic/Legendary pulls and big steals |
| `StealState` | `{ role: "thief" \| "victim", state: "started" \| "delivered" \| "caught" \| "cancelled", itemId, otherUserId, deadline? }` | carry banner, victim alert |
| `IntruderAlert` | `{ userId: number }` | camera upgrade |
| `OfflineEarnings` | `{ amount: number, seconds: number }` | welcome-back popup |

Stall ownership, lock state, lock cooldown end, shield state and "carrying" state are **Attributes** on the stall model and on the Player (e.g. `Player:SetAttribute("CarryingFrom", victimUserId)`), so all clients can render them without extra remotes.

## 7. Economy (all GUESS, all in config)

- **Income** of a player = sum of `incomePerSecond` of items in display slots. Items in the backpack earn nothing.
- **Tick**: once per second on the server, add income to `register`.
- **Register cap**: 15 minutes of current income (`incomePerSecond * 900`), minimum 100. When full, income stops and the register glows red. Collecting moves `register` into `coins`.
- **Collect**: ProximityPrompt "Collect" on the register (hold 0, owner only, 8 studs). Thieves can't take register coins in the MVP.
- **Sell value** = `floor(incomePerSecond * 15)`.
- **Starting coins** 250. Paper crate costs 100, so a new player opens 2 crates in the first minute.
- **Coin formatting**: below 1,000 show the whole number, then 1.2K, 3.4M, 5.6B.

Expected payback per crate with the odds below (useful for sanity checks in tests): Paper ~ 21 s, Lacquer ~ 80 s, Moon ~ 7 min. First Legendary expected after about 33 Moon crates (~830K coins). Write a Lune test that recomputes these from config and prints them, so retuning is easy.

## 8. Items and crates

### Rarities

| Rarity | Colour | Grab time | Announce server-wide |
| --- | --- | --- | --- |
| Common | `#B0B7C3` | 2 s | no |
| Uncommon | `#4CD964` | 3 s | no |
| Rare | `#3FA9F5` | 4 s | no |
| Epic | `#B36BFF` | 6 s | yes |
| Legendary | `#FFC83D` | 8 s | yes |

### Item table (30 items)

| id | Name | Rarity | Coins/s | Placeholder look |
| --- | --- | --- | --- | --- |
| paper_lantern | Paper Lantern | Common | 1.0 | red sphere with neon top |
| steamed_bun | Steamed Bun | Common | 1.2 | white squashed ball |
| fortune_cookie | Fortune Cookie | Common | 1.4 | tan wedge |
| glow_stick_bundle | Glow Stick Bundle | Common | 1.6 | 3 thin neon cylinders |
| rubber_duck_float | Rubber Duck Float | Common | 1.8 | yellow ball on a torus-ish ring |
| tin_robot | Tin Robot | Common | 2.0 | grey stacked blocks |
| spice_jar | Spice Jar | Common | 2.2 | orange cylinder, dark lid |
| candy_skewer | Candy Skewer | Common | 2.4 | 3 coloured balls on a stick |
| paper_fan | Paper Fan | Common | 2.7 | thin wedge, pink |
| sticker_sheet | Sticker Sheet | Common | 3.0 | flat card with coloured dots (Decal-free) |
| jade_frog | Jade Frog | Uncommon | 5.0 | green squat block with 2 eyes |
| neon_koi_bag | Neon Koi Bag | Uncommon | 5.5 | clear sphere with orange neon fish block |
| lucky_cat_bank | Lucky Cat Bank | Uncommon | 6.0 | white block, raised paw block |
| bubble_tea_tower | Bubble Tea Tower | Uncommon | 6.5 | 3 stacked cups |
| firecracker_crate | Firecracker Crate | Uncommon | 7.0 | red box with fuses |
| moon_cake_box | Moon Cake Box | Uncommon | 8.0 | gold flat box |
| hand_drum | Hand Drum | Uncommon | 9.0 | short wide cylinder |
| silk_kite | Silk Kite | Uncommon | 10.0 | diamond plate on a pole |
| spirit_mask | Spirit Mask | Rare | 20 | white oval, red neon eyes |
| clockwork_bird | Clockwork Bird | Rare | 24 | brass bird from blocks, spinning key |
| lava_lamp_dragon | Lava Lamp Dragon | Rare | 28 | tall glass cylinder, orange particles |
| star_map_scroll | Star Map Scroll | Rare | 32 | navy cylinder, sparkle particles |
| crystal_teapot | Crystal Teapot | Rare | 36 | glass ball with spout, transparency 0.3 |
| thunder_gong | Thunder Gong | Rare | 40 | bronze disc in a frame |
| phoenix_feather_lamp | Phoenix Feather Lamp | Epic | 100 | flame particles on a stand |
| golden_abacus | Golden Abacus | Epic | 115 | gold frame with bead rows |
| midnight_carousel | Midnight Carousel | Epic | 130 | small spinning platform with 4 posts |
| comet_in_a_jar | Comet in a Jar | Epic | 150 | glass jar, white trail particles |
| night_market_crown | Night Market Crown | Legendary | 500 | gold ring with neon gems, slow spin, light |
| moon_rabbit_statue | Moon Rabbit Statue | Legendary | 800 | white stone rabbit on a moon disc, glow |

Each item's placeholder model is built in code by an `ItemModels` builder from a small description table (parts, sizes, colours, materials, optional ParticleEmitter, optional PointLight, optional spin). Keep every model under 12 parts. Rare and above get a rarity-coloured `PointLight`; Epic and above also get a slow bob and a `Sparkles`-style ParticleEmitter. Every displayed item shows a BillboardGui above it with name (rarity colour) and `+X/s`, visible within 40 studs.

### Crates

| id | Name | Price | Common | Uncommon | Rare | Epic | Legendary |
| --- | --- | --- | --- | --- | --- | --- | --- |
| paper | Paper Crate | 100 | 75% | 20% | 4.5% | 0.5% | 0% |
| lacquer | Lacquer Crate | 1,500 | 30% | 45% | 20% | 4.5% | 0.5% |
| moon | Moon Crate | 25,000 | 0% | 30% | 50% | 17% | 3% |

Roll the rarity first, then pick uniformly among items of that rarity. Validate at server start that every crate's odds sum to exactly 100 and every rarity with odds > 0 has at least one item; error loudly if not. Store odds as integers in basis points (7500 = 75%) to avoid float drift. Odds are shown in the crate shop UI for every crate.

## 9. Map and stalls

Greybox map built in code by `MapService` from `Config/Map.luau`, so it lives in the repo. Every important part gets a CollectionService tag and a predictable name, so a hand-built map with the same names and tags can replace it later.

- **Plaza**: central square 80 x 80 studs, dark stone floor, `SpawnLocation` in the centre (neutral). The Crate Vendor booth (a counter with a big lantern sign) sits at the north edge of the plaza with a ProximityPrompt "Open Crate Shop" (it just opens the UI; the UI also has a HUD button).
- **Stalls**: 8 stalls, 4 along the west lane and 4 along the east lane, facing the central walkway. Walkway 24 studs wide between stall fronts. Stall footprint 28 x 22 studs (GUESS), 6 studs between neighbours.
- **Each stall model** (`Stall_1` ... `Stall_8`, tag `Stall`) contains:
  - `Floor` (coloured by owner: player's stall gets a random warm colour from a palette of 8; NPC stall is grey).
  - `Canopy` with a `SurfaceGui` sign showing the owner's display name and total `+X/s`.
  - `Entrance` gap 8 studs wide on the walkway side; the other 3 sides are walls 8 studs high (players can't jump over).
  - `Barrier` part filling the entrance, `CanCollide = false` and transparent unless locked; when locked it's neon red, semi-transparent, collidable.
  - `Zone` part (non-collidable, invisible) covering the stall interior, used for intruder detection.
  - `Slot_1` ... `Slot_10` display pedestals in two rows of 5. Slots above `upgrades.slots` show a dim "locked" pad with the price to unlock.
  - `Register` at the back wall with a BillboardGui showing register coins and a fill bar, and the Collect prompt.
  - `DropZone` 8 x 8 pad just inside the entrance, glowing faintly, where thieves deliver.
  - `GuardPetSpot` beside the entrance and `CameraMount` on the canopy (models appear when upgraded).
  - `OwnerSpawn` attachment point inside the stall.
- **Lighting**: `ClockTime = 0`, dark blue/purple ambient, `Atmosphere` with light haze, string lights between stalls as neon parts, warm `PointLight`s on lanterns. Keep total lights under 60.
- **Boundaries**: invisible walls around the map edges. No void falls.

### Stall assignment ("claiming")

- On join (after data loads), assign the lowest-numbered stall that is free or NPC-held. If it's NPC-held, evict the NPC stall instantly. Set stall attribute `OwnerUserId`.
- Teleport the player to their stall's `OwnerSpawn` on every character spawn (except after being caught, see section 11).
- On leave: cancel any steal involving them, save, clear the stall, and after 5 s put an NPC stall back in that slot.
- There's always a stall for every player because max players = 8.

## 10. Upgrades and defences (all GUESS)

| Upgrade | Level | Cost | Effect |
| --- | --- | --- | --- |
| Lock | 1 | free (start) | lock for 20 s, cooldown 90 s |
| Lock | 2 | 2,000 | 35 s, cooldown 75 s |
| Lock | 3 | 25,000 | 50 s, cooldown 60 s |
| Lock | 4 | 250,000 | 60 s, cooldown 45 s |
| Camera | 1 | 1,500 | toast + sound when a non-owner enters your stall zone |
| Camera | 2 | 15,000 | also highlights the intruder for you for 15 s and draws a beam to them |
| Guard pet | 1 | 5,000 | grabs in your stall take 1.5x as long; pet model appears and "barks" (sound + bounce) during a grab |
| Guard pet | 2 | 50,000 | grabs take 2.0x as long; thieves carrying your item move at 10 instead of 12 |
| Display slots | 5 / 6 / 7 / 8 / 9 / 10 | 500 / 2,500 / 10,000 / 40,000 / 150,000 / 500,000 | unlocks the next display slot |

- **Lock**: activated from the HUD Lock button (or a prompt on the register for the owner). While locked: barrier is solid, steal prompts in that stall are disabled, non-owners inside the zone are teleported to just outside the entrance. Cooldown starts when the lock ends. Lock state and end times are stall attributes so every client can show a countdown over the stall.
- **Camera**: `SecurityService` checks every 0.25 s which characters are inside each stall zone. On a new non-owner entry, fire `IntruderAlert` to the owner (if camera >= 1). Don't alert for the same intruder more than once per 20 s.
- **Guard pet**: a simple placeholder dog/lion-dog figure made of parts sitting at `GuardPetSpot`. No pathfinding. It only plays effects and modifies numbers.

## 11. Stealing (the core of the game)

### Who can be robbed

A display item can be grabbed only if **all** are true (server checks every one):

1. The thief is not the stall owner and is not already carrying an item.
2. The thief is not on steal cooldown (30 s after a successful delivery, 20 s after being caught).
3. The stall is not locked.
4. The owner's new-player shield is over (`shieldSecondsLeft == 0`). The shield counts down only while the owner is online. Shielded stalls show a blue bubble icon over the sign.
5. The stall is not on "recently robbed" protection: after a delivered steal from a stall, that stall can't be robbed again for 120 s.
6. The owner has at least 2 items in total (the last item can never be stolen).
7. The item isn't already being carried by someone.
8. The thief has room in their data (under the 40-item cap).

NPC stalls skip rules 4 to 6 but each thief can rob NPC stalls at most once per 60 s.

### Flow

1. Each display item has a server-created ProximityPrompt "Steal <Name>" with `HoldDuration` = rarity grab time x guard multiplier, `MaxActivationDistance` 7, `RequiresLineOfSight` false. The client hides the prompt for the owner and for players who can't steal it right now (purely cosmetic; the server still checks).
2. When a grab starts, the owner gets a `StealState` victim "started"-style warning only if they have camera level 1 or more (otherwise they find out when it's taken). The guard pet plays its effect.
3. On a valid `Triggered`: mark the item uid as in transit (server memory only), hide it on the victim's pedestal (show a "stolen!" ghost outline), attach a copy of the item model above the thief's head, set the thief's `WalkSpeed` to 12 (10 vs guard pet 2), disable jumping (`JumpPower`/`JumpHeight` 0), set `Player:SetAttribute("CarryingFrom", victimUserId)` and `CarryingItemId`, and start a 60 s delivery timer.
4. The thief sees the carry banner with a countdown and a Beam from their character to their own `DropZone`. The victim sees the victim banner and a Beam to the thief, and the thief gets a red `Highlight` visible to everyone.
5. **Delivery**: when the server sees the thief's HumanoidRootPart inside their own `DropZone`, it removes the item from the victim's data and adds it to the thief's data (new `source = "steal"`, same uid) in one synchronous function with no yields. Item goes to the first empty display slot, else backpack. Save both profiles. Update stats, `leaderstats.Steals`, analytics, notify both, and `Announce` server-wide if Epic or Legendary.
6. **Tag (catch)**: while a thief carries an item, a ProximityPrompt "Tag thief" appears on the thief's character, usable only by the victim (client hides it for others, server checks), hold 0, range 10 studs. On tag: item returns to the victim's pedestal, thief is teleported to the plaza spawn, gets a "Caught!" screen flash and 20 s steal cooldown, victim gets `stats.catches + 1` and a success toast.
7. **Cancel** (item returns to victim, no penalty except a 10 s cooldown for the thief): timer runs out, thief dies, thief leaves, victim leaves, movement sanity check fails, thief sits in a seat, or the server restarts. On cancel, restore walk speed and jump, remove the carried model, clear attributes, show the item back on the pedestal.
8. If the victim locks the stall during a carry, the carry continues (the item is already out).

### Anti-grief summary (keep all of these)

New-player shield (10 min online time), last-item rule, 120 s per-stall protection after a robbery, one carry at a time, thief slowed and highlighted, the victim can win it back, offline stalls are never robbable (they don't exist when you're offline).

## 12. NPC merchant stalls

- Any stall without a player is an NPC stall: grey floor, sign "Wandering Merchant", 3 display items.
- NPC items are rolled from the Paper crate odds, with a 10% chance per restock to roll from Lacquer odds instead (GUESS). Restock each empty NPC slot every 180 s.
- NPC stalls have no lock, no camera, no guard. A stolen NPC item is delivered like any other steal (source `npc`).
- NPC stalls never appear in stats as "victims" and can't be tagged back.

## 13. UI and HUD (build all of it)

General rules:

- Build every screen in code with `Create.luau`. One `ScreenGui` per area (`HudGui`, `PanelsGui`, `OverlayGui`, `ToastGui`) with `ResetOnSpawn = false` and `IgnoreGuiInset = true` only for full-screen overlays.
- Use Scale sizing plus `UIAspectRatioConstraint`, and a root `UIScale` computed from viewport size so the same layout works from phone to 1080p. Reference design size 1280 x 720.
- Touch targets at least 48 x 48 px at phone scale. Keep clear of Roblox's top-left menu buttons and the mobile thumbstick (bottom-left) and jump button (bottom-right).
- Theme: dark navy panels (`#14162B`, 92% opaque), 2 px border in `#2C2F55`, corner radius 10, accent warm orange `#FF8A3D`, text white/`#C9CCE8`, font `GothamBold` for numbers/titles and `Gotham` for body (or the current `Font.fromEnum` equivalents; check). Rarity colours from section 8.
- Only one panel open at a time. Every panel has a close button (top-right X) and closes on Escape/B. Opening a panel doesn't freeze the character.
- Every button has a pressed state (scale 0.95 tween), hover state on desktop, and a click sound.
- Every money action shows instant feedback: disabled state + "Not enough coins" toast if unaffordable, and the coin counter animates when it changes.

Screens:

1. **Top bar (always visible, top centre)**: coin icon + coins (animated count-up), and below it `+X/s` income in smaller text. To the right, a small shield badge with "Shield 7:12" while the new-player shield is active.
2. **Left button rail** (vertical, left middle): `Crates`, `My Stall`, `Upgrades`. Icon + label on desktop, icon only on phones. Each shows a red dot when there is something actionable (an affordable crate, an empty display slot, an affordable upgrade).
3. **Lock button** (right middle): big round button with a padlock icon. States: Ready (orange), Locked (red with radial countdown), Cooldown (grey with radial countdown and seconds). Tappable on mobile, keyboard shortcut `L` on desktop.
4. **Crate shop panel**: 3 crate cards side by side (stacked vertically on narrow screens), each with name, crate colour, price, a "Buy & Open" button, and an "Odds" toggle that expands the rarity odds list in rarity colours. Disable buy and show why when the backpack is full or coins are short.
5. **Crate opening overlay** (full-screen, dims the world): crate placeholder in the centre shakes for 1.2 s with rising pitch, bursts, then the item name and a rarity banner slide in with the rarity colour, `+X/s`, and a particle burst (bigger for Epic/Legendary, with a screen flash for Legendary). Buttons: `Place on stall` (if a slot is free), `Keep in backpack`, `Open another` (same crate, if affordable). Tap anywhere skips the animation to the result. The server result is already known before the animation starts; the animation is cosmetic only.
6. **My Stall panel** with two tabs:
   - **Display**: grid of 10 slot cards. Filled: item name, rarity colour edge, `+X/s`, `Store` button. Empty: `+` that opens the backpack picker. Locked: padlock and the unlock price with a `Buy` button.
   - **Backpack**: scrolling grid of item cards sorted by rarity then income, count `23/40` at the top. Each card: `Place`, `Sell for X`. Selling Rare or better asks for confirmation in a small modal ("Sell Spirit Mask for 300 coins?" with `Sell` and `Keep` buttons).
7. **Upgrades panel**: one row per upgrade (Lock, Camera, Guard pet, Display slots): icon, current level, what the next level does in plain words, price, `Upgrade` button, or "Max level".
8. **Steal prompts**: use Roblox ProximityPrompts with custom styling (`Style = Custom` and your own prompt UI) showing the action text, item name in rarity colour, and a circular hold progress ring. If custom styling turns out too costly, fall back to default style and tell me.
9. **Carry banner (thief)**: top-centre red banner "Carrying Spirit Mask. Get it to your stall! 0:42" with a countdown bar, plus a Beam + an on-screen arrow at the screen edge when the stall is off-screen.
10. **Victim alert**: top-centre flashing banner "Spirit Mask was stolen by <DisplayName>! Tag them!" with distance in studs, plus a Beam to the thief and an alarm sound. Disappears on catch, delivery or cancel.
11. **Intruder alert (camera)**: toast "<DisplayName> entered your stall" with a camera icon.
12. **Caught overlay**: brief red vignette flash and "Caught! Back to the plaza" for 2 s on the thief's screen.
13. **Toasts**: top-right stack (top-centre below the top bar on phones), max 3 visible, 3 s each, slide in/out, colour by kind. Examples: "Not enough coins", "Register full! Collect your coins", "You stole Jade Frog!", "Your Lucky Cat Bank was stolen", "You caught <Name>!".
14. **Announcement banner**: top-centre, rarity-coloured, 4 s: "<Name> pulled a Legendary Moon Rabbit Statue!" / "<Name> stole an Epic Golden Abacus from <Name>!".
15. **Welcome-back popup**: modal on join if offline income > 0: "While you were away (5h 12m) your stall earned 12.4K coins." Button `Collect`.
16. **Tutorial** (first session only, skippable with a "Skip" link): step 1 arrow to the Crates button "Open your first crate", step 2 "Place it on your stall", step 3 arrow/beam to the register "Collect your coins", step 4 "Lock your stall when thieves are near", done. Each step fires `TutorialStep`.
17. **World UI**: stall sign (owner name, `+X/s`, lock countdown, shield icon), register billboard (coins, fill bar, "FULL" in red), item billboards, a "Stolen!" ghost on emptied pedestals during a carry.

Mobile layout specifics: left rail stays left-middle, Lock button moves up to sit above the jump button with a 24 px gap, panels take 92% of screen width and use a single column, crate cards stack vertically, top bar stays centred and shrinks text but never below 14 px at reference scale.

## 14. Sound and VFX placeholders

All sound ids in `Config/Sounds.luau`, default `0` (no sound) so nothing breaks. Leave a comment saying to use only sounds from the Creator Store that are allowed for use, and list each with what it should sound like:

| Key | Use |
| --- | --- |
| uiClick | every button |
| coinCollect | register collect, small coin jingle |
| crateShake | rising rattle during opening |
| crateReveal | pop; separate `revealEpic` and `revealLegendary` with bigger stings |
| purchase | upgrade bought |
| lockOn / lockOff | lock start/end |
| intruder | short camera beep |
| guardBark | guard pet during a grab |
| stealGrab | item lifted |
| alarm | victim alert loop (stops on resolve) |
| caught | thief tagged |
| deliver | successful delivery |
| error | not enough coins / refused |
| ambience | low market chatter loop, quiet |

VFX (all built in code): rarity PointLights, sparkles on Epic+, Legendary column of light on reveal, red Highlight on carrying thieves, Beams for guidance, neon barrier for locks, coin burst particles on collect, register red pulse when full. Respect performance: max 1 ParticleEmitter per displayed item, low rates.

## 15. Debug tools (Studio only)

`DebugService` runs only when `RunService:IsStudio()` is true and exposes a small on-screen debug panel (client) with buttons: +10K coins, +1M coins, give random item of chosen rarity, clear shield, skip lock cooldown, fake `lastOnline` 2 hours ago, reset my data. These must not exist in live servers: check `IsStudio()` on the server for every debug remote.

## 16. Build order with acceptance criteria

Stop after each milestone, give me Studio test steps, wait for my "ok".

**M0. Tooling.** Rokit, Rojo, Selene, StyLua, Lune, folder structure, README, empty services that boot in order and print "Server ready".
- Accept: `rojo build` produces a place file; `selene src` and `stylua --check src` pass; Lune tests run (even if trivial); Studio connects via `rojo serve`.

**M1. Data and coins.** DataService with ProfileStore, schema, defaults, reconcile, migration hook, leaderstats, `trySpend`, kick on load failure, debug +coins button.
- Accept: join, gain coins via debug, leave, rejoin: coins persist. Two Studio sessions with the same account don't both load the profile (session lock). Bad data (negative coins) is clamped.

**M2. Map and stalls.** MapService greybox, plaza, 8 stalls with all named parts and tags, stall assignment and release, owner sign, spawn at own stall.
- Accept: with 3 test players (Studio "Clients and Servers"), each gets a different stall with their name on the sign and spawns there. Leaving frees the stall.

**M3. Items and crates.** Config items, rarities, crates with odds validation, `WeightedPick`, CrateService, `BuyCrate`, ItemModels builder, Lune odds test (100,000 rolls within 0.5% of the configured odds).
- Accept: buying a crate deducts coins and adds an item; refused without coins or at the 40 cap; odds test passes; every one of the 30 items renders a placeholder model.

**M4. Display, income, register.** Place/store/sell, display pedestals with billboards, IncomeService 1 Hz tick, register with cap and collect prompt, `StateSync`/`StateDelta`, basic top bar.
- Accept: placing items raises `+X/s`; register fills and stops at cap; collect moves coins; selling gives the right value and refuses the last item; all survives rejoin.

**M5. Offline income.** On-join calculation, welcome-back popup.
- Accept: with a debug override that fakes `lastOnline` 2 hours ago, the popup shows the correct amount (25% x 7,200 s x income) and the 8-hour cap holds.

**M6. Upgrades and lock.** UpgradeService, display slot unlocks, lock with barrier and ejection, camera alerts, guard pet effects and multipliers, Lock HUD button with states.
- Accept: each upgrade costs the right amount and applies its effect; locked stall can't be entered or robbed even with collisions disabled on the thief (test by setting the thief's parts `CanCollide = false` in the Studio command bar on the client); camera alerts fire once per 20 s per intruder.

**M7. Stealing.** Steal prompts, server-side hold check, carry state, slow, highlight, beams, delivery, tag, cancel paths, all anti-grief rules, cooldowns, steal analytics.
- Accept: run every case in section 17 "Stealing" with 2 to 3 players and get the expected result each time.

**M8. NPC stalls.** NpcStallService fills empty stalls, restocks, per-thief NPC cooldown.
- Accept: alone in a server, 7 NPC stalls exist with items; you can steal and deliver from them; a joining player replaces one instantly.

**M9. Full UI.** Every screen in section 13, mobile layout, tutorial, toasts, announcements, caught overlay.
- Accept: every screen opens, closes, and works with mouse, touch (Studio device emulator: a small phone and a tablet) and keyboard; nothing overlaps Roblox core buttons; no panel overflows the screen at the phone size.

**M10. Sound, VFX, analytics.** Sound config and controller, all VFX in section 14, analytics wrapper with economy events (coin sources: income, offline, sell, steal value; sinks: crates, upgrades) and the tutorial funnel.
- Accept: no errors with all sound ids at 0; events fire in Studio output (print-only in Studio).

**M11. Hardening and playtest pass.** Run the whole checklist in section 17, fix bugs, tidy code, final README update with "how to tune the economy".
- Accept: section 17 fully passes; no warnings in Output during a 15-minute 3-player session; server memory and heartbeat look stable in the Studio performance stats.

## 17. Testing checklist

Unit (Lune): odds sums and distribution, income sum, register cap, offline income with cap and negative elapsed, sell value, number formatting (999, 1,000 -> 1K, 1,250 -> 1.3K or 1.25K: pick one and test it, 1,000,000 -> 1M), payback printout.

Data:
- [ ] New player gets defaults (250 coins, starter lantern in slot 1, shield 600 s).
- [ ] Coins, items, display and upgrades survive rejoin.
- [ ] Profile load failure kicks with the message.
- [ ] Shutdown (stop the Studio server) saves everyone.

Economy:
- [ ] Can't buy anything without enough coins; coins never negative.
- [ ] Spam-clicking Buy (rate limit) never double-charges or double-rolls.
- [ ] Register stops at cap; collect works only for the owner.

Stealing:
- [ ] Owner can't steal own item. Shielded player can't be robbed. Locked stall can't be robbed.
- [ ] Last item can't be stolen. Item being carried can't be grabbed by a second thief.
- [ ] Releasing the hold early does nothing. A forged early `Triggered` is rejected.
- [ ] Delivered item moves to the thief (display or backpack), victim loses it, both saved, both notified, Epic+ announced.
- [ ] Tag within 10 studs returns the item and sends the thief to the plaza with a 20 s cooldown.
- [ ] Timer expiry, thief reset, thief leave, victim leave each return the item to the victim.
- [ ] Teleporting the thief with the command bar while carrying cancels the steal.
- [ ] Same stall can't be robbed again within 120 s.
- [ ] Guard pet multiplies hold time; level 2 slows the carrier to 10.
- [ ] Thief at 40 items can't start a grab.

NPC:
- [ ] Empty stalls are NPC stalls; restocks; 60 s per-thief limit holds.

UI and devices:
- [ ] Every panel at phone, tablet and 1080p sizes, no overflow, no overlap with core UI.
- [ ] All buttons have feedback and sounds hook in.
- [ ] Tutorial runs once, can be skipped, doesn't come back after rejoin.

Performance:
- [ ] 8 players' worth of items (use debug to fill 10 slots in each stall) keeps the client above 55 FPS on a mid laptop and server heartbeat at 60.

## 18. Definition of done for the MVP

A new player can join, open a crate within 30 seconds, place it, collect coins, buy an upgrade, steal from an NPC or player stall, get caught or deliver, leave, and come back to their saved stall with offline earnings, on both PC and phone, with no errors in Output, and every number tunable from `src/shared/Config/`.

Start with M0 now. Before writing code, reply with: (1) anything in this prompt you think is wrong or risky, (2) the exact tool versions you will install, (3) your plan for M0 only.
