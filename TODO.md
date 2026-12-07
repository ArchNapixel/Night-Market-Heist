# To do: making Night Market Heist look good and feel dramatic

The MVP works but is deliberately greybox: plain blocks, no animations, one way to play (steal or defend). This plan turns it into a game that **looks** like a glowing night market and **feels** like a heist movie: every grab is tense, every chase is loud, and every catch or escape is a moment players want to replay.

Work through the phases in order. Each phase is playable on its own, so you can stop, playtest and adjust between them.

---

## Design rules for everything below

1. **Anticipation → tension → payoff.** Every big moment has a wind-up (the hold, the alarm), a struggle (the chase), and a loud ending (the slam-dunk delivery or the tackle). Never skip the payoff.
2. **Readable in one second.** From across the market, a player must instantly see: who is carrying loot, whose stall is locked, where the chase is going. Drama that confuses isn't drama.
3. **Rarity scales everything.** A Common steal is a quick snatch. A Legendary steal shakes the whole server: louder, longer, brighter, announced to everyone.
4. **The server still decides.** Animations, camera moves and effects are cosmetic and run on the client. Gameplay numbers (speeds, timings, cooldowns) stay in `src/shared/Config/` and are enforced on the server, exactly as now.
5. **Phones first.** Budget every effect for a mid-range phone: if it drops below 50 FPS on a phone with 8 players, cut it down.
6. **Every number in config.** New systems get their own config file (e.g. `Config/Animations.luau`, `Config/Chase.luau`, `Config/Events.luau`).

---

## Phase 1: Art direction and the world

Goal: the screenshot looks like a real game, not a grey prototype.

### 1.1 Art direction (decide first, write it down)
- [x] **Style:** stylised, chunky shapes, slightly exaggerated proportions (fits Roblox avatars). Not realistic.
- [x] **Palette:** deep indigo night sky, warm lantern orange and red as the main light, neon pink/cyan/green accents for signs. Rarity colours stay as they are (they are the game's "language").
- [ ] **Mood board:** collect 15 to 20 reference images (night markets in Taipei, Hong Kong, Bangkok; neon alleys; heist film posters). Keep them in a `docs/art/` folder. *Shot list in `docs/art/moodboard/README.md`; the images themselves need collecting by hand.*
- [x] **One hero shot:** paint or mock up a single image of "the perfect moment" (a thief sprinting down the lane with a glowing Legendary, lanterns swinging, the owner chasing). Every art decision should move the game towards that image.

### 1.2 The market map
- [ ] **Replace the greybox** with a hand-built map that keeps the same part names and tags (`Stall`, `DropZone`, `Register`, `Barrier`, `Slot_1..10`, etc.). `MapService` already uses a hand-built `Workspace.Map` automatically if one exists. *The code-built map is now a dressed night market with the same names and tags; a hand-built Studio map is still to do.*
- [x] **Modular stall kit:** one stall model with swappable pieces: canopy shapes (cloth awning, tin roof, paper umbrella), counters, shelves, back walls. Each player's stall gets a random combination so stalls look different.
- [x] **Cloth canopies** that gently sway (client-side, sine-wave CFrame on bones or a simple rotation).
- [x] **Lantern strings** zig-zagging over the walkway, lanterns bob slightly. Some lanterns are brighter "hero" lanterns that cast real light; the rest are neon only (light budget).
- [x] **Neon signage** above each stall: the owner's name in a glowing sign that flickers on when they join.
- [x] **Plaza centrepiece:** a fountain or a giant paper dragon statue that is the spawn point and the "catch landing" spot.
- [x] **Crate Vendor booth:** a proper shopfront: a mysterious hooded merchant NPC behind a counter piled with crates, with a big swinging lantern sign.
- [x] **Chase routes (very important for later phases):**
  - Back alleys running behind each row of stalls (narrow, dark, with steam vents).
  - Low crates and barrels that can be vaulted (see Phase 3).
  - One or two rooftop routes reachable by crate stacks, so a chase can go up.
  - Shortcuts that connect the lanes, so thieves have choices and owners can cut them off.
- [x] **Ambient life:** steam rising from food stalls, paper scraps blowing, moths around lanterns, distant fireworks every few minutes. All cheap particle effects.
- [x] **Ground:** cobblestone with wet puddles that reflect neon (use `Glass`/`SmoothPlastic` decals or `SurfaceAppearance` with low roughness).

### 1.3 Lighting and post-processing
- [x] `Lighting.Technology = Future` (real light shadows from lanterns). Test on phone; fall back to `ShadowMap` if too slow.
- [x] `BloomEffect` (glow on neon and lanterns), `ColorCorrectionEffect` (slight warm tint, raised contrast), `SunRaysEffect` off (night), mild `DepthOfFieldEffect` only during cinematics.
- [ ] Moon + stars sky (`Sky` object with a custom moon), light fog in the distance. *Stars, moon size and fog are set; the custom moon texture needs an uploaded image (`MoonTextureId`).*
- [x] Light budget: hero lanterns + item lights ≤ 60 active lights near any one player. Items far away turn their lights off (client-side distance check).

### 1.4 Items (30 real models)
- [ ] Model all 30 items as meshes (Blender → `MeshPart`), replacing the block placeholders in `Config/Items.luau`. Keep the same ids. *Blender work; the block placeholders are still in place.*
- [x] **Rarity presentation on the pedestal:**
  - Common: sits on a plain wooden crate.
  - Uncommon: green glass display case.
  - Rare: blue velvet cushion + spotlight.
  - Epic: purple floating platform, item slowly spins and bobs, sparkles.
  - Legendary: golden pedestal, item hovers inside a beam of light, orbiting particles, a low hum audible nearby.
- [x] Each item gets an "idle personality": the Clockwork Bird flaps, the Lucky Cat waves, the Thunder Gong vibrates, the Moon Rabbit's ears twitch. Small, cheap, client-side.

### 1.5 UI reskin
- [ ] Replace emoji icons with real image icons (coin, crate, lock, shield, camera, guard, slots). *Wired: paste uploaded image ids into `icons` in `Config/Ui.luau`; emojis show until then.*
- [x] Panel style: dark lacquered wood with gold trim, paper-lantern headers. Keep the current layout and sizes (they already work on phones).
- [x] Fonts: a bold display font for numbers and titles, a clean font for body text.
- [x] Coin counter: coins visibly "fly" from the register into the counter when you collect.
- [x] Crate cards: animated crate art that rattles slightly when affordable.

### 1.6 Audio foundation
- [ ] Fill every id in `Config/Sounds.luau` (Creator Store sounds you are allowed to use). *Every slot (including the new ones) is ready in `Config/Sounds.luau`; picking Creator Store sounds is a human job.*
- [x] Ambient bed: market chatter, sizzling food, distant music, wind chimes. Quiet. *Four quiet loops start on join; silent until their ids are set.*

**Phase 1 done when:** a new player's first screenshot looks like a finished game, and FPS on a phone with 8 players stays ≥ 50.

---

## Phase 2: Dramatic animations

Goal: every action in the core loop has a dramatic, readable animation. This phase lifts the MVP's "no animations" rule.

**How:** make animations in Roblox's Animation Editor (or Moon Animator), publish them, and put the ids in a new `Config/Animations.luau`. *Status: `Config/Animations.luau` and the `AnimationController` exist; every animation also has procedural keyframes that play until its published id is pasted in. Publishing the animations is still to do.* A new client `AnimationController` plays them on the local `Animator` when it sees the matching state (player attributes like `CarryingItemId`, `StealState` events, etc.). Animations are cosmetic only; the server never waits for one.

### 2.1 The grab (the most important animation in the game)
- [x] **Hold starts:** thief crouches, looks left and right nervously, then reaches towards the item.
- [x] **During the hold:** hands work at the item (picking a lock, lifting a glass case, untying a cord). The animation loops for the full hold time.
- [x] **Rarity escalation:**
  - Common (2 s): quick snatch.
  - Uncommon/Rare: careful lift, glances over the shoulder.
  - Epic (6 s): the item fights back: it shakes and sparks; the thief braces with both hands.
  - Legendary (8 s): full struggle. The item's light beam turns red, a vault-alarm hum builds, the screen edges vignette for the thief, and the owner (if online and in range) hears a rising alarm. At 100%, the beam shatters with a flash.
- [x] **Grab success:** the thief yanks the item up and over their head with a triumphant pose (0.4 s), then breaks into the carry run.
- [x] **Grab interrupted** (released early, owner tags, lock slams): thief flinches back.

### 2.2 Carrying
- [x] **Carry poses by item size:** small items held in one hand close to the chest; medium items hugged with both arms; large items (Gong, Carousel, Rabbit Statue) hoisted over the head, the thief leaning back under the weight.
- [x] **Carry run:** a hunched, sneaky, fast-shuffle run (not the default walk) that reads as "running away with loot" from across the map.
- [x] **Item wobble:** the carried item bounces and sways with each step.
- [x] **Sweat drops / panic marks** over the thief's head in the last 10 seconds.
- [x] **Loot trail:** a faint sparkle trail in the rarity colour behind the thief, so chasers can follow the path.

### 2.3 Delivery
- [x] **Slam-dunk:** when the thief reaches their drop pad, they leap and slam the item onto the pad (0.6 s). Coin burst, shockwave ring on the ground, the item flies onto a pedestal.
- [x] **Celebration pose** for 1 second (fist pump, or a random one from a small set), with confetti for Epic+.
- [x] Legendary delivery: a server-wide camera flash for everyone and a firework launched from the thief's stall.

### 2.4 The tag (catch)
- [x] **Tackle/dive:** the owner lunges at the thief (0.4 s dive), with motion lines.
- [x] **Thief caught:** the thief spins, the item pops out of their hands and arcs through the air back to its pedestal (visible to everyone), and the thief goes "poof" in a cloud of smoke before reappearing at the plaza looking dizzy (stars circling the head for 2 seconds).
- [x] **Slow-motion moment:** for the owner and thief only, the 0.5 s around the tackle plays with a client-side "slow-mo" feel: camera FOV pulls in, sound pitches down, a white flash. (The server doesn't slow down; this is purely camera and audio.)

### 2.5 Locking the stall
- [x] **Shutters slam down:** metal or bamboo shutters roll down over the entrance with a heavy clang (replaces the plain red barrier), chains rattle, a padlock snaps shut and glows.
- [x] Owner animation: slaps a big button on the register.
- [x] Intruders inside get physically "shoved" out (short knockback-style tumble animation, not damage).
- [x] When the lock ends: shutters roll back up, padlock drops off.

### 2.6 Guard pet (lion-dog)
- [x] **Idle:** sleeping, ear twitches, occasional yawn.
- [x] **Alert:** someone non-owner enters → it wakes, stands, growls, eyes glow.
- [x] **During a grab:** barks, jumps, tugs at the thief's leg (visual only, the slowdown is already handled by the guard multiplier).
- [x] **Level 2:** bigger, golden armour, chases the thief a few studs out of the stall barking, then returns.
- [x] **When its owner tags a thief:** happy bounce, tail wag.

### 2.7 Security camera
- [x] Rotates slowly side to side; snaps to track an intruder; red recording light blinks.

### 2.8 Register and income
- [x] Register drawer pops open with a "cha-ching" on each collect; coins visibly fly to the player.
- [x] Register rattles and overflows with coins spilling out when FULL.

### 2.9 Crate opening cinematic
- [x] **Camera move:** camera swoops to a close-up of the crate in a little 3D stage (a `ViewportFrame` or an off-screen scene), background dims.
- [x] **Shake builds** with rarity "teasers": the crate glows white, then flickers through colours, pausing longer on the final rarity.
- [x] **Near-miss drama:** sometimes the glow flickers to purple/gold before settling on blue (purely cosmetic, the result is already decided and never changes).
- [x] **Burst:** lid flies off, item rises in a beam of its rarity colour, spins, and the name stamps onto the screen.
- [x] **Legendary:** screen goes dark for half a second, a heartbeat sound, then a golden explosion, a fanfare, and the camera orbits the item. Everyone in the server sees a gold beam shoot up from the vendor booth.

### 2.10 Camera feel (client-only)
- [x] Small camera shake on: grab success, delivery slam, tackle, lock slam.
- [x] FOV kick when you start carrying (wider = speed feeling), returns when you deliver or are caught.
- [x] Optional "drama cam": while carrying, the camera sits slightly lower and further back for a chase-film feel.
- [x] Respect players who get motion sick: one config flag to tone down shake and FOV kicks. (A settings menu was cut from the MVP; add a single toggle when the settings menu is added.)

**Phase 2 done when:** a playtester watching over your shoulder can tell what is happening in every steal without reading any text.

---

## Phase 3: Chases and action (beyond just stealing)

Goal: the moment after the grab becomes the best part of the game, a real chase with choices on both sides.

### 3.1 Movement for both sides
- [x] **Sprint with stamina:** everyone has a stamina bar. Sprint is faster but drains it. Thieves carrying loot drain stamina faster (heavier items drain more).
- [x] **Dash:** a short burst forward (2 s cooldown). The thief uses it to break line of sight; the owner uses it to close the last few studs.
- [x] **Vault:** run at a low barrel or crate to vault over it with an animation (keeps momentum). The server checks the vault is near a tagged `Vaultable` part.
- [x] **Slide:** slide under hanging cloth banners and low signs, a shortcut only the agile take.
- [x] **Climb:** crate stacks tagged `Climbable` lead to the rooftop routes.
- [x] All of these go through the movement sanity check (`SecurityService`), with per-move allowances in a new `Config/Chase.luau`.

### 3.2 Hot pursuit (owner side)
- [x] When your item is stolen, you get **Hot Pursuit** for the carry time: +2 walk speed, a red speed trail, a direction arrow to the thief even through walls, and a "chase" music layer.
- [x] Pursuit gets stronger the longer the chase lasts (thieves can't just run circles forever).
- [x] **Friends of the victim** (anyone who isn't the thief) can join: tagging a thief who is carrying someone else's item earns a **bounty** (a % of the item's sell value) and returns the item to its owner. This turns every theft into a server-wide event.

### 3.3 Heat and bounties (thief side)
- [x] **Heat level** (0 to 5 flames over your head): rises each time you steal, falls slowly over time.
- [x] At **3 heat**, your name glows orange on the map and a bounty appears on you.
- [x] At **5 heat**, you are "Most Wanted": everyone sees your position on their screen edge, and catching you pays a big bounty. Delivering while Most Wanted gives a big bonus.
- [x] Heat turns stealing into a choice: keep the streak going for bigger rewards, or lie low.

### 3.4 Thief tools (bought with coins, single use, limited carry)
- [x] **Smoke bomb:** drops a cloud that hides you and breaks beams/highlights for 3 s.
- [x] **Firecracker distraction:** throw it into a stall; the guard pet chases it and the camera turns towards it for 5 s.
- [x] **Grappling hook:** pull yourself up to a rooftop route once per carry.
- [x] **Decoy sack:** drop a fake loot bag; for 4 s everyone's arrow points to the decoy instead of you.

### 3.5 Owner tools
- [x] **Paint bomb:** splat the thief; they leave bright footprints for 10 s.
- [x] **Net launcher:** a slow projectile that briefly slows a thief to a crawl if it hits.
- [x] **Alarm bell:** rings across the market and reveals every thief currently inside your stall.
- [x] **Decoy item:** place a fake item on a pedestal; stealing it explodes into glitter and stuns the thief for 2 s (and wastes their cooldown).

### 3.6 Combos, streaks and comebacks
- [x] **Steal streak:** 3 deliveries without being caught = "Master Thief" title above your head and a coin bonus. A catch breaks it.
- [x] **Defence streak:** catch 3 thieves in a row = "Night Watchman" title.
- [x] **Revenge:** after you're robbed, your next steal from the person who robbed you within 5 minutes gets a "Revenge!" banner, a shorter grab time and double announcement drama.
- [x] **Comeback bonus:** players with the lowest income in the server get slightly shorter grab times (keeps new players in the game).

### 3.7 Highlights
- [x] **Heist replay:** after an Epic+ delivery or catch, show a 3-second picture-in-picture "highlight" for the people involved (camera recorded from the server's event timeline, played back with ghost models). Ambitious; do last.

**Phase 3 done when:** in a 3-player test, at least half the steals turn into a chase that lasts more than 10 seconds, and players laugh or shout at least once per session.

---

## Phase 4: Market events (the server comes alive)

Goal: every few minutes, something happens that pulls everyone together.

- [x] **Event director:** a server service that starts one event every 6 to 10 minutes, announces it 15 seconds ahead with a gong and a banner, and never runs two at once.
- [x] **Blackout:** lanterns flicker and die for 45 s; only neon signs stay on. Cameras go offline. Steals are faster. Everyone hears the generator spluttering back to life at the end.
- [x] **Night Patrol:** a market guard NPC walks the lanes with a lantern beam. Anyone carrying loot caught in the beam gets their item returned and is sent to the plaza.
- [x] **Golden Crate drop:** a glowing crate parachutes into a random spot. Everyone races to it; the first to hold E for 5 s gets a free Epic+ roll. Others can tackle the person holding it.
- [x] **Lantern Festival:** 60 s of double income and fireworks overhead. Pure celebration and a breather.
- [x] **Smuggler's Run:** a merchant cart rolls down the lane loaded with items; anyone can grab one off it, but it has a guard pet.
- [x] **Event music** for each event, cross-fading with the base music.

**Phase 4 done when:** players stay in the server through at least two events without leaving.

---

## Phase 5: Audio and music that drive the drama

- [x] **Dynamic music in layers** (one track, several stems that fade in and out):
  - Calm: market ambience + soft melody.
  - Tension: a thief is inside your stall, or you are grabbing → percussion layer.
  - Chase: you are carrying or chasing → full drums and brass.
  - Final 10 seconds of a carry: a ticking clock layer and a heartbeat.
- [x] **Stingers:** short music hits on grab success, delivery, catch, Legendary pull.
- [x] **3D sounds:** alarms, barks and slams play from their world position so players can hear where the action is.
- [x] **Voice-style reactions** (non-verbal grunts, gasps, "hey!") on tag, grab and catch.

---

## Phase 6: Polish and onboarding

- [x] **First 5 minutes scripted for drama:** the tutorial ends with a staged NPC thief stealing your starter item, so the new player experiences a chase and a catch (with an easy, slow NPC) in their first minute.
- [x] **NPC thieves** in quiet servers: occasionally an NPC thief raids a player's stall, so solo players still get defending action.
- [x] **Kill-feed style ticker** in the corner: "Player2 stole a Rare Spirit Mask", "Player1 caught Player3".
- [x] **End-of-night summary** every 15 minutes: best thief, best defender, biggest steal, with a podium animation.
- [ ] **Performance pass** on phone and low-end PC with all effects on; add quality levels (high/medium/low) that cut particles, lights and shadows. *Quality levels are done (auto-stepping by FPS, debug buttons to force one); the pass itself needs a phone and a low-end PC.*

---

## Conflicts with the MVP cut list

These ideas go against items the original build prompt cut. That's fine for post-MVP, but decide each one on purpose:

| Idea | Cut-list item it reverses | Note |
| --- | --- | --- |
| All character animations (Phase 2) | "No animations" | The main ask of this plan. |
| Thief/owner tools: nets, paint, decoys (3.4, 3.5) | "No traps, combat, weapons" | Keep them non-damaging (slow, mark, stun briefly). No health, no knockouts. |
| Market events (Phase 4) | "No events, rotating anything" | Needed for the "something always happening" feeling. |
| Titles, streaks (3.6) | Close to "no quests/badges" | Titles are in-session only, nothing saved, so it stays light. |
| Settings toggle for camera shake (2.10) | "No settings menu" | One toggle, needed for motion-sensitive players. |
| NPC thieves and patrol (4, 6) | Not cut, but new NPC behaviour | Needs simple pathfinding (`PathfindingService`). |
| Custom meshes, music (Phase 1, 5) | "No custom meshes, animations, music" | Expected for the final game. |

---

## Suggested order of work

1. **Phase 2.1 to 2.4** (grab, carry, deliver, tag animations): the biggest jump in fun for the least work, on top of today's greybox.
2. **Phase 3.1 and 3.2** (sprint, dash, hot pursuit): makes chases happen.
3. **Phase 1** (art pass): now that the gameplay feels good, make it look good.
4. **Phase 5** (dynamic music): multiplies the drama of everything above.
5. **Phase 3.3 to 3.6** (heat, tools, streaks).
6. **Phase 4** (events).
7. **Phase 2.9 and 3.7** (crate cinematic, heist replays) and **Phase 6** polish.
