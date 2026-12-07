# Night Market Heist

An original Roblox game. Up to 8 players each get a stall in a night market. You buy mystery crates, put items on your stall to earn coins, collect from your register, upgrade your defences, and sneak into other stalls to steal items and carry them home before the owner tags you.

All code lives in this repo and syncs into Studio with Rojo. The map is built in code (greybox), and every tunable number is in [src/shared/Config/](src/shared/Config/).

## Install

1. Install [Rokit](https://github.com/rojo-rbx/rokit) (the toolchain manager).
2. In this folder run:

   ```sh
   rokit install
   ```

   This installs the pinned tools from [rokit.toml](rokit.toml): Rojo 7.7.1, Selene 0.33.0, StyLua 2.6.0 and Lune 0.11.2. If Rokit asks you to trust a tool, trust these four.
3. Install the Rojo plugin in Studio (run `rojo plugin install`, or get it from the Creator Store).
4. VS Code (optional): install the **Luau Language Server** extension (JohnnyMorganz), the **StyLua** extension and the **Selene** extension. [.vscode/settings.json](.vscode/settings.json) is already set up to use the Rojo sourcemap.

## Run it in Studio

1. Start the sync server:

   ```sh
   rojo serve
   ```
2. Open a new Baseplate in Studio and **delete the Baseplate part** and the default `SpawnLocation` (the game builds its own map and spawn).
3. In the Rojo plugin, click **Connect**.
4. Set the game settings below once, then press Play. You should see `Server ready` and `Client ready` in Output.

To build a place file without Studio: `rojo build -o build/NightMarketHeist.rbxlx`.

### Studio settings you must set by hand

| Setting | Where | Value |
| --- | --- | --- |
| Max players | Game Settings → Places (or File → Game Settings → Places) | **8** (one stall per player) |
| StreamingEnabled | Workspace properties | **Off** for the MVP (the map is small; this avoids nil-part bugs) |
| Enable Studio Access to API Services | Game Settings → Security | **On** to test real DataStores in Studio. If off, ProfileStore falls back to a mock store that resets every session. |
| Avatar type | Game Settings → Avatar | **R15** |

The game must be published (File → Publish to Roblox) before Studio can use real DataStores.

## Tests, lint, format, types

```sh
lune run tests/run          # pure-Luau unit tests: odds, economy, formatting, payback printout
selene src                  # lint (Roblox std)
stylua src tests            # format
stylua --check src tests    # format check (CI style)
rojo sourcemap -o sourcemap.json   # needed by Luau LSP / type checking
```

Strict type checking outside VS Code: download `globalTypes.d.luau` from the luau-lsp repo (`scripts/globalTypes.d.luau`), then run:

```sh
luau-lsp analyze --platform=roblox --definitions=globalTypes.d.luau --sourcemap=sourcemap.json --ignore="src/server/Packages/**" src
```

The vendored [ProfileStore](src/server/Packages/ProfileStore.luau) is excluded from lint, format and type checks and is left unmodified. Its header gives the exact commit and source URL.

## Project layout

```
src/shared/   -> ReplicatedStorage.Shared   config, types, remotes (Net), pure utils
src/server/   -> ServerScriptService.Server services (init -> start), ItemModels, Remotes wrapper
src/client/   -> StarterPlayerScripts.Client state mirror, UI components, controllers
tests/        -> Lune tests for the pure modules (no Roblox APIs)
```

- **Services** are plain modules with `init()` and `start()`. [init.server.luau](src/server/init.server.luau) calls every `init()` in order, then every `start()`. Lower layers never require higher ones; higher layers plug in through `hooks` tables and `DataService.onLoaded` / `onReleasing`. Leave callbacks run in reverse order, so stealing tears down before stalls.
- **Server decides everything.** Clients only send intent through the remotes in [Net.luau](src/shared/Net.luau). Every request goes through [Remotes.luau](src/server/Remotes.luau): exact argument count, a token-bucket rate limit and pcall. Stealing, collecting and tagging use ProximityPrompts handled on the server, never remotes.
- **Pure shared modules** (`Config/*`, `Types`, `Util/*`) use string requires (`require("../Types")`) so the same files load in both Roblox and Lune.

## How to tune the economy

Every number is in `src/shared/Config/`. Edit the file, save, and Rojo syncs it into Studio.

| Want to change | File | Keys |
| --- | --- | --- |
| Starting coins, shield length, item cap | [Economy.luau](src/shared/Config/Economy.luau) | `startCoins`, `startShieldSeconds`, `itemCap` |
| Register size, offline rate and cap | [Economy.luau](src/shared/Config/Economy.luau) | `registerCapSeconds`, `registerCapMin`, `offlineRate`, `offlineCapSeconds` |
| Sell price | [Economy.luau](src/shared/Config/Economy.luau) | `sellSeconds` (sell value = floor(income × this)) |
| NPC stalls | [Economy.luau](src/shared/Config/Economy.luau) | `npcSlots`, `npcRestockSeconds`, `npcLacquerChance` |
| Crate prices and odds | [Crates.luau](src/shared/Config/Crates.luau) | `price`, `odds` in basis points (7500 = 75%); each crate must sum to 10000 |
| Item income | [Items.luau](src/shared/Config/Items.luau) | `incomePerSecond` |
| Grab times, rarity colours | [Rarities.luau](src/shared/Config/Rarities.luau) | `grabTime`, `color` |
| Lock, camera, guard, slot prices | [Upgrades.luau](src/shared/Config/Upgrades.luau) | `levels[n].cost`, `duration`, `cooldown`, `grabMultiplier`, `carrySpeed` |
| Steal timers, cooldowns, ranges | [Steal.luau](src/shared/Config/Steal.luau) | `deliverySeconds`, `cooldownAfter*`, `robbedProtectSeconds`, `carrySpeed` |
| Map layout, wall height, lights | [Map.luau](src/shared/Config/Map.luau) | `wallHeight`, `stallWidth`, `lanternRange`, ... |
| Sounds | [Sounds.luau](src/shared/Config/Sounds.luau) | paste Creator Store asset ids; 0 = silent |
| UI colours, sizes, timings | [Ui.luau](src/shared/Config/Ui.luau) | |

After changing crates or items, run `lune run tests/run`. The odds test fails if a crate no longer sums to 100% or a rarity has odds but no items. The payback printout shows, for each crate, how long one item takes to pay back its crate and how many coins it takes to reach a first Legendary:

```
Paper Crate    payback  20.7s   first Legendary: never
Lacquer Crate  payback  80.6s   first Legendary: ~300K coins
Moon Crate     payback 433.5s   first Legendary: ~833.3K coins
```

Note: the Lacquer Crate's 0.5% Legendary chance makes it a cheaper path to a first Legendary than the Moon Crate. Lower Lacquer's Legendary odds if that is not what you want.

The server also checks crate odds when it starts and errors loudly if they're invalid.

## Design decisions made during the build

- **Display slots are saved with string keys** (`"1".."10"`), not numbers. DataStores and RemoteEvents can't hold numeric tables with gaps (slot 1 and slot 3 filled, slot 2 empty).
- **The starter item gets a unique uid** through migration `0 -> 1`, so a stolen starter lantern never collides with the thief's own. The same migration sets `lastOnline`, so new players get no offline income.
- **Grab warning state**: `StealState` has an extra `"grabbing"` state for the camera warning when a grab begins. `"started"` means the item has been taken.
- **Backpack reserve**: while you carry a stolen item, crate purchases keep one space free for it.
- **NPC eviction mid-carry**: if a player claims an NPC stall while someone carries one of its items, the carry continues and delivers normally.
- **NPC restock**: each empty NPC slot refills 180 s after it emptied. The per-thief NPC cooldown starts when the grab succeeds.
- **NPC victim id**: `CarryingFrom` / `otherUserId` is `0` for NPC stalls. `CarryingFromStall` holds the stall index.
- **Lights**: the 60-light budget covers the map (13 lights). Rare+ items add short-range (8 stud) lights on top.
- **Particles**: Epic+ items that already have their own particles use those as their single emitter. The others get sparkles.
- **Lock** can be activated from the HUD button, the `L` key, or an owner-only "Lock Stall" prompt on the register.
- **Escape** closes panels, but Roblox also opens its menu on Escape; that can't be blocked. Gamepad **B** closes panels cleanly.
- **Panels**: `ShopController` is the Upgrades panel. `StallController` is My Stall (Display/Backpack). `CrateController` is the crate shop and opening overlay.
- **Extra files not in the original tree**: [src/server/ItemModels.luau](src/server/ItemModels.luau) (placeholder model builder), [src/server/Remotes.luau](src/server/Remotes.luau) (remote validation wrapper) and [src/client/Controllers/DebugController.luau](src/client/Controllers/DebugController.luau) (Studio debug panel).
- **Debug panel**: adds a "Fill all 10 slots" button, needed for the performance check in the test plan.

## Things to verify in Studio

These depend on Roblox behaviour that can't be checked outside Studio:

1. **String requires** (`require("../Types")`) in shared modules. If `Server ready` prints, they work.
2. **`ProximityPrompt.PromptButtonHoldBegan` fires on the server.** The server-side grab hold check depends on it. If every steal is refused and Output shows `[Suspicious] EarlyGrab ... held -1.00s`, it doesn't. Report back and the check will be reworked.
3. **`AnalyticsService` method names** (`LogEconomyEvent`, `LogOnboardingFunnelStepEvent`, `LogCustomEvent`). In Studio they only print. In live games they're wrapped in pcall, so a wrong name only warns.
4. **Fonts**: `GothamBold` / `Gotham` through `Font.fromEnum`. If Roblox has retired them, change the names in [Ui.luau](src/shared/Config/Ui.luau).

See [TESTING.md](TESTING.md) for the full Studio test plan.
