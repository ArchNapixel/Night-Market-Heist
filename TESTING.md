# Studio test plan

Run these in order. Each section matches a milestone in the build prompt. Before each session, run `rojo serve` and connect the Studio plugin.

**Multi-player tests**: Test tab → Clients and Servers → choose 2 or 3 players → Start. Each client opens its own window. Test players get negative user ids (-1, -2, ...), which is fine.

**Debug panel**: the red **DEBUG** button at the top-left (Studio only).

**Watch Output** throughout. Expected noise: `[Analytics] ...` lines (analytics only print in Studio). Anything red is a bug: note it.

---

## M0. Tooling

1. `lune run tests/run` → `17 passed, 0 failed`.
2. `selene src` → 0 errors, 0 warnings. `stylua --check src tests` → no output.
3. `rojo build -o build/NightMarketHeist.rbxlx` → builds.
4. Studio: connect Rojo, press Play. Output shows `Server ready` and `Client ready`, with no red errors.

## M1. Data and coins

1. Play (solo). Top bar shows **250** coins. The new-player shield badge shows **Shield 10:00** counting down.
2. DEBUG → **+10K coins**. The counter counts up to 10,250. Leaderboard (Tab) shows Coins 10250, Steals 0.
3. Stop and Play again. Coins are still 10,250 (API services on; with them off, data resets each session by design).
4. **Session lock**: publish the place, open it in two separate Studio windows, and Play solo in both with the same account. The first window kicks you with "Your data couldn't load. Please rejoin." Only one session ever holds the profile.
5. **Clamping**: bad saved data is clamped on load (negative coins → 0, unknown items dropped, display slots outside your unlocked count moved to the backpack), with a warning in Output. Easiest check: temporarily set `startCoins = -50` in Economy.luau, DEBUG → Reset my data, rejoin → coins show 0 and Output warns `coins clamped`. Set it back afterwards.
6. **Load failure**: covered by the same kick path as step 4.

## M2. Map and stalls

1. Clients and Servers with **3 players**. Each player spawns inside a **different** stall, on a warm-coloured floor, with their display name on the sign. Stalls 1 to 4 are on the west side of the walkway, 5 to 8 on the east.
2. The other 5 stalls are grey "Wandering Merchant" stalls with 3 items each.
3. Reset a character (Esc → Reset). It respawns in its own stall.
4. Close one client window. Its stall turns grey, then becomes a Wandering Merchant stall 5 s later.
5. Walls are too tall to jump over. Invisible walls stop you leaving the map.

## M3. Items and crates

1. Walk to the **CRATES** lantern at the north edge of the plaza → **Open Crate Shop** prompt, or click **Crates** in the left rail.
2. Paper Crate → **Buy & Open**. Coins drop by 100, the crate shakes, then reveals an item. Choose **Keep in backpack**.
3. **Odds ▾** expands the odds in rarity colours (Paper: 75% / 20% / 4.5% / 0.5% / 0%).
4. With fewer than 100 coins (DEBUG → Reset my data, rejoin, buy 2 crates), the button is grey and shows "Need X more coins". Clicking it shows the "Not enough coins" toast.
5. **Item cap**: DEBUG → +1M coins, then **Give random Common** until My Stall → Backpack shows 40/40. Buying a crate now shows "Backpack full, sell something first".
6. **Every model renders**: use DEBUG "Give random ..." for each rarity and place items to see their models. Every item has a name billboard in its rarity colour and `+X/s`. Rare+ glow, Epic+ bob and sparkle.

## M4. Display, income, register

1. My Stall → Display. Slots 1 to 4 are open and 5 to 10 show 🔒 with prices.
2. Backpack → **Place** on an item. It appears on a pedestal and the top bar `+X/s` goes up.
3. Display → **Store** moves it back. Income goes down.
4. The register at the back of your stall fills each second (billboard and bar). When full, it shows **FULL**, the bar turns red, the register pulses red, and a "Register full! Collect your coins" toast appears once.
5. Walk to the register → **Collect**. Coins go up with a coin burst. Other players don't see your Collect prompt.
6. **Sell**: a Common sells at once. A Rare+ asks "Sell X for N coins?" with Sell / Keep. The value is floor(income × 15); a Spirit Mask sells for 300.
7. Sell down to your last item: it refuses with "You can't sell your last item."
8. Rejoin: items, display and coins are all the same.

## M5. Offline income

1. Place items so `+X/s` is a known number, say 1.0 (starter lantern only).
2. DEBUG → **Fake lastOnline 2h ago**. The popup reads "While you were away (2h 0m) your stall earned **1.8K** coins." (25% × 7200 s × 1.0/s = 1800.) Coins go up by that amount.
3. The 8-hour cap is tested in `tests/Economy.spec.luau` (`lune run tests/run`).

## M6. Upgrades and lock

1. DEBUG → +1M coins. Open **Upgrades**. Each row shows its level, the next level's effect, its price, and **Upgrade** (or **Max level**). Every purchase takes the exact listed price.
2. **Display slots**: buy one. Slot 5 unlocks on the pedestal and in My Stall.
3. **Lock**: press the round **Lock** button (or `L`). The barrier turns solid red, and the button shows a red ring and countdown. After it ends, it shows a grey cooldown ring with seconds. Ready again after the cooldown. DEBUG → **Skip lock cooldown** resets it.
4. **Lock vs noclip** (2 players): player B stands inside A's stall. A locks, and B is teleported outside the entrance. On B's client, run in the command bar:
   `for _,p in game.Players.LocalPlayer.Character:GetDescendants() do if p:IsA("BasePart") then p.CanCollide=false end end`
   Walk B into A's locked stall. B gets thrown back outside every 0.25 s and can never complete a grab (no steal prompts show, and the server refuses).
5. **Camera L1**: A buys Camera. B walks into A's stall. A gets a "📷 B entered your stall" toast (and the intruder sound if set). B walks out and back in within 20 s: no second alert. After 20 s: alert again.
6. **Camera L2**: A also sees B highlighted in yellow with a beam to them for 15 s.
7. **Guard pet**: A buys Guard Pet. A lion-dog appears beside the entrance. B's steal prompts in A's stall take 1.5× as long (a Common takes 3 s), and the pet bounces during B's grab. Level 2: 2× (a Common takes 4 s), and B carries A's items at speed 10.

## M7. Stealing (2 to 3 players)

Setup: A and B both DEBUG → **Clear shield**, and both own at least 3 items on display.

| Case | Do | Expect |
| --- | --- | --- |
| Own item | A looks at A's own items | No steal prompt |
| Shield | A doesn't clear their shield; B approaches | No prompt (blue 🛡 bubble over A's sign); server refuses if forced |
| Locked | A locks | No prompt; refused |
| Last item | A sells down to 1 item | No prompt on it |
| Double grab | B carries A's item; C tries the same pedestal | It's a red "Stolen!" ghost with no prompt |
| Early release | B starts holding, lets go early | Nothing happens |
| Forged early trigger | On B's client: `fireproximityprompt` isn't available in Studio. Instead, temporarily set an item's `HoldDuration` to 0 on B's client through the Explorer and trigger | Output shows `[Suspicious] EarlyGrab`, no steal |
| Grab | B holds the full time | Item floats above B; B slows to 12 and can't jump; B is red-highlighted for everyone; B sees the red carry banner with 1:00 countdown, a yellow beam to B's drop pad, and an edge arrow when the pad is off-screen. A sees the flashing "X was stolen by B! Tag them!" banner with distance, and a red beam to B |
| Deliver | B walks onto the glowing pad inside B's own stall | Item moves to B's first empty slot (or backpack), leaves A; toasts "You stole X!" / "Your X was stolen"; B's Steals +1 on the leaderboard; Epic/Legendary also gets a server-wide banner |
| Robbed protection | B (after 30 s cooldown) tries A's stall again within 120 s | No prompt; refused "This stall was robbed recently" |
| Tag | B carries; A gets within 10 studs → **Tag thief** prompt (only A sees it) | Item returns to A's pedestal; B gets a red flash "Caught! Back to the plaza" and is teleported to the plaza; A gets "You caught B!"; B can't steal for 20 s |
| Timeout | B carries and waits 60 s | Item returns; B gets a 10 s cooldown |
| Thief reset | B resets while carrying | Item returns |
| Thief leaves | B closes their window while carrying | Item returns to A |
| Victim leaves | A closes their window while B carries | Carry cancelled; B is back to normal |
| Teleport cheat | On the **server** command bar while B carries: `game.Players.<B>.Character:PivotTo(CFrame.new(0,5,0))` | Steal cancelled, `[Suspicious] CarrySpeed` in Output |
| Thief at cap | Fill B to 40 items (DEBUG) | No steal prompts for B; refused |
| Guard | See M6 step 7 | |

## M8. NPC stalls

1. Play **solo**: 7 grey Wandering Merchant stalls, each with 3 items.
2. Steal from one and deliver to your pad. The item is yours (source "npc"). No tag prompt ever appears for NPC items.
3. Try a second NPC grab within 60 s: no prompts on NPC stalls ("Merchants are watching you").
4. The emptied NPC slot refills about 180 s later.
5. Clients and Servers: when a second player joins, they take over the lowest-numbered NPC stall instantly.

## M9. Full UI

Use the Studio **device emulator** (Test → Device): a small phone (e.g. iPhone SE, landscape), a tablet (iPad) and 1080p. On each:

1. Top bar is centred, clear of Roblox's top-left buttons, with the shield badge to its right.
2. Left rail: icon + label on desktop, icon only on the phone. Red dots appear when a crate is affordable, an empty slot could be filled, or an upgrade is affordable.
3. Lock button: right-middle on desktop. On the phone it sits above the jump button with a gap, and never under the thumbstick or jump button.
4. Every panel opens and closes (X, Escape, gamepad B). Only one is open at a time. On the phone, panels are 92% wide, crate cards stack vertically and grids are a single column. Nothing runs off-screen.
5. Crate opening: tap anywhere to skip. Epic and Legendary get bigger bursts, and Legendary adds a white flash and a column of light. **Place on stall**, **Keep in backpack** and **Open another** all work.
6. Toasts stack top-right (top-centre on the phone), at most 3, 3 s each.
7. Tutorial (DEBUG → Reset my data, rejoin): arrow to Crates → "Place it on your stall" → beam to the register → lock tip with **Got it**. **Skip** ends it. After rejoining, it doesn't come back.
8. Buttons have a press-scale effect, and hover highlights on desktop.

## M10. Sound, VFX, analytics

1. With every sound id at 0: no errors anywhere.
2. Optional: paste a Creator Store sound id into `Sounds.luau` (for example `uiClick`) and hear it on every button.
3. Output prints `[Analytics] economy source/sink ...` for collect (income), offline, sell, steal, crate and upgrade, and `[Analytics] tutorial step N` for the funnel.

## M11. Hardening and playtest

1. Run every section above once more in one 3-player, 15-minute session. Output should stay free of warnings, apart from the expected `[Analytics]` lines and `[Suspicious]` lines you triggered on purpose.
2. **Performance**: each of the 3 clients presses DEBUG → **Fill all 10 slots**. Open View → Stats / the Performance panel. Client FPS should stay above 55 and server heartbeat at about 60. Memory should stay flat over 15 minutes.
3. Spam-click **Buy & Open** as fast as possible. Each charge matches exactly one item, and coins never go negative.

---

## Definition of done

A new player can join, open a crate within 30 seconds, place it, collect coins, buy an upgrade, steal from an NPC or player stall, get caught or deliver, leave, and come back to their saved stall with offline earnings. This must work on both PC and phone, with no errors in Output.
