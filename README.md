# Overdrive 2.0

Fly solo or in a private squad of up to four pilots in [Meridian Conflict](https://meridianconflict.com/). Use a client with Canvas profile, live terrain and resumable room support. Open **Arcade → Official Games → Overdrive** or load the [playable package](playable/overdrive.mcbndl) in the editor.

## First flight

Select a fighter in the hangar. Try any of the three in **Practice**. Choose **Unlock free** on your favourite, then **Launch**. The other two cost 60 Salvage each. All three have the same speed, hull and dash.

| Fighter | Attack · LMB | Special · Q |
| --- | --- | --- |
| Shrike | Tap for a piercing rail shot. Hold to charge and release in the gold window. | Fire a wide fan of nine flechettes. |
| Reprisal | Alternate short-range Casimir repeaters. The heavier fifth round pierces. | Knock nearby aircraft away with a radial blast. |
| Pilum | Send a fixed-width plasma crescent through each foe once. | Launch eight autonomous seekers. |

Fly with **WASD** and aim with the mouse. Tap **Space** to dash along your movement direction, or toward the cursor at rest. The dash briefly protects you. Watch the cooldowns along the bottom. Attack and Special take turns. Hold **Tab** to inspect your loadout and hover over a sponsor card for its rules. **Esc** opens the flight menu. Solo pauses while you inspect or use the menu. Online combat continues.

Amber obstacles block flight and shots. Blue low cover stops shots. Follow cyan power lines to disable shields. Destroy factories and hangars to interrupt reinforcements. Watch for engineers repairing targets, flak circles and the broad red lanes of capital weapons. Attack the guns on a flagship to reduce its fire.

## Routes and rewards

Fly through 30 destinations across Reef, Mesa, Glacier and Caldera. The regional bosses are at 8, 15, 23 and 30. After a clear, fly to a gate and press **E**. Read both the mission and its reward. You earn that reward on completing the next objective. The last three approaches choose where you start the finale and each offers Salvage.

[Nine sponsors](docs/SPONSORS.md) offer 135 cards and 36 shared Duos. Pick one of the three offers. Gold in the flight log means installed, blue means eligible and grey means locked. A prerequisite puts the card into the offer pool. Attack, Special, Dash and automatic Drone each have one core slot. Read the swap and its effect on future offers before replacing a core. Passives, supports, Legendaries and Duos have no slots.

Calibration Kits raise one of up to three installed, scalable cards to level 2 or 3. Promotions advance Common → Rare → Epic → Heroic while keeping the level. Weapon mods change the selected aircraft for this run. Spend Credits at a dock. Each pilot has separate stock and can reopen the counter with **E**. Unspent Credits expire.

In **Online co-op**, create a private room or join with its code. Each pilot selects their own unlocked fighter before joining. Everyone has a separate camera, build, rewards and shop. Shared pickups pay once per active pilot. Hold **E** close to a downed pilot for two seconds to revive them. A combat clear brings downed pilots back at one third hull. A wipe ends the run. Finish all menu choices, then confirm at the **same gate**. Five seconds without commands removes a pilot from the vote. A reconnect can replay a short command gap while the client remains open.

## Permanent upgrades

Ordinary combat pays 5 Salvage, regional bosses pay 25 and a Salvage gate pays another 25. Seven ordinary clears and a boss buy a fighter. Purchases apply to all aircraft. Defeat preserves previous checkpoints. Practice and editor play never write campaign earnings.

| Upgrade | Benefit | Salvage for successive ranks |
| --- | --- | --- |
| Amplifier | +2% damage per rank, up to +20% | 5 / 10 / 20 / 35 / 60 / 100 / 165 / 270 / 440 / 720 |
| Airframe | +2% base hull per rank, up to +20% | 5 / 10 / 20 / 35 / 60 / 100 / 165 / 270 / 440 / 720 |
| Recovery | Revive once per run before going down at 30 / 35 / 40 / 45 / 50% hull | 35 / 75 / 160 / 340 / 720 |
| Field Repair | Restore 0.5% of max hull per rank on a combat clear, up to 3% | 10 / 25 / 60 / 140 / 320 / 720 |
| Reserve Fund | +10 starting Credits per rank, up to 50 | 5 / 15 / 45 / 135 / 405 |
| Second Look | Reroll one more offer from the same sponsor per run, up to two | 25 / 500 |

The first live hangar load keeps the old career fields. Unspent renown converts one for one. The recorded spend is refunded once. For older saves with no spend ledger, the historical refit value sets a minimum balance. Free threshold ranks never add a second refund on top of lifetime earnings. Each artifact contributes its recorded progress up to 500. Prior progress unlocks the whole fleet. The migration marker, balance and unlocks are checkpointed together. The older campaign and sponsor lab documents cover the earlier rules.

## Edit and test

Open **Test Range → Bundle → Overview** on Skyline, then open the complete package. Save a remix to a fresh project folder. In **Advanced → Playtest → Studio** set the seed, fighter, mission, destination index (zero based), enemy hull and attack pace. Cycle the controls in the preview or reroll. **E** flies exactly that layout. Use **Esc → Edit encounter** to return. **F5** restarts the configured test and **F6** returns to setup.

The editable [scripts](bundles/overdrive/scripts) own both guests. The [catalog](bundles/overdrive/scripts/catalog.mc) lists every effect, sponsor and prerequisite. Each gate requires one installed card from each populated group. The shared [protocol](bundles/overdrive/scripts/theatre.mc) contains prices, rank limits and tuning. [Rewards](bundles/overdrive/scripts/rewards.mc) sets card weights and route odds. [Operations](bundles/overdrive/scripts/operation.mc) defines encounter budgets, placement tags, production limits, terrain, timers and patterns. Use [the cockpit](bundles/overdrive/scripts/canvas/cockpit.mc) for input, the camera and session flow. The historical Rust guests and old boon guide are reference material.

### Try a visual campaign

[Cloudbreak](playable/cloudbreak.mcbndl) uses the same gameplay and view modules. Its [visual document](bundles/cloudbreak/overrides/mode.ron) supplies a patrol, a choice of guardians, custom HUD buttons and a permanent reward. Open this package in the editor to change the campaign. The [project](bundles/cloudbreak) depends on Overdrive. Its two overrides add the campaign and change three localized strings. `./build.sh` builds both games. Use `./scripts/build-cloudbreak.sh` to build just Cloudbreak.

## Build from source

Edit the [game scripts](bundles/overdrive/scripts/main.mc), mode data and assets in the project folder. The builder uses the Meridian script API (see `docs/SCRIPT_API.md` in the engine checkout) and a shared compiler kit. The historical Rust game and terrain sources remain available for reference. The release build uses the baked map and does not compile the historical sources.

A compatible Meridian checkout supplies the tools and base data. With prepared tools, set `MERIDIAN_TOOLS` to the binaries directory, `MERIDIAN_DATA` to the base data folder and `MERIDIAN_SCRIPT_SDK` to the directory containing `libmc_script_kit.rlib`. Set `MERIDIAN_OUTPUT` to change the output directory.

From the repository root on Linux, macOS or WSL, use Bash and Rustup with the toolchain pinned in [rust-toolchain.toml](rust-toolchain.toml). Replace the path below with the absolute path to your developer checkout.

```sh
ln -s /path/to/meridian .meridian
rustup target add wasm32-unknown-unknown
./build.sh
```

The ignored local link supplies the SDK and game data. If you already have compatible native packaging tools, set `MERIDIAN_TOOLS` to the absolute directory containing `mc-bundle-build` and `mc-mapcheck` to reuse them. The build compiles both WebAssembly modules, packs the module and validates it against the base data. It writes the full map to `target/overdrive.mcbndl` and the module to `target/official/overdrive/bundle.mcbndl` and leaves the installed game unchanged.

Run `tests/check.sh` after building. It compiles the [scenario checks](tests/scenarios.mc) into a disposable package and runs two independent copies for 900 ticks at one and four seats. It compares records every tick, performs profile operations on only one peer, checks the catalog, rank costs, effects, shops, pickup and clear idempotence, revives and gate agreement, and accelerates objective completion through all 30 destinations. The shipped bundles exclude the test entry points. The route check does not measure run time or difficulty.

For a visual replay, set `MERIDIAN_DEV=1`, `MERIDIAN_OFFICIAL_BUNDLES="$PWD/target/official"` and `MERIDIAN_ARCADE_STAGE=overdrive/flight` on the client, then pass `--ui arcade --size 1440x900 --screenshot flight.png`. Stages `reef`, `mesa`, `boss` and `studio` show alternative scenes. Set `MERIDIAN_UI_FRAMES` to an empty directory to capture 30 frames at 10 fps.

To edit the complete game, open the checked package from `target/` in **Test Range → Bundle → Overview**. To install the local distribution with its maps, [listing](listing.ron) and media, run `./.meridian/scripts/official-bundles.sh "$PWD/target/official/overdrive"`. To select the output directory for one launch, use the developer override.

```sh
MERIDIAN_OFFICIAL_BUNDLES="$PWD/target/official" ./.meridian/play.sh
```

When launching Windows from WSL, first run `export WSLENV="MERIDIAN_OFFICIAL_BUNDLES/p${WSLENV:+:$WSLENV}"` so Windows receives the converted path. The override selects the entire official bundle directory. Launch without it to return to the shipped versions.
