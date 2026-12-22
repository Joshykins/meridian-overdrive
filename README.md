# Overdrive 2.0

Fly solo or in a private squad of up to four pilots in [Meridian Conflict](https://meridianconflict.com/). Use a Meridian build with Canvas scene edits (`Request::Edits`), local profiles, live terrain and resumable rooms. Builds predating scene edits can open the hangar but cannot render combat. Update the client before launching a flight. Open **Arcade → Official Games → Overdrive** or load the [playable package](playable/overdrive.mcbndl) in the editor.

## First flight

Select a fighter in the hangar. Try any of the three in **Practice**. Choose **Unlock free** on your favourite, then **Launch**. The other two cost 60 Salvage each. All three have the same speed, hull and dash.

| Fighter | Attack · LMB | Special · Q |
| --- | --- | --- |
| Shrike | Tap for a piercing rail shot. Hold to charge and release in the gold window. | Fire a wide fan of nine flechettes. |
| Reprisal | Alternate short-range Casimir repeaters. The heavier fifth round pierces. | Knock nearby aircraft away with a radial blast. |
| Pilum | Send a fixed-width plasma crescent through each foe once. | Launch eight autonomous seekers in four pairs. |

Fly with **WASD** and aim with the mouse. Tap **Space** to dash along your movement direction, or toward the cursor at rest. The dash briefly protects you. Tap **Q** to interrupt an attack or charge and wind up a special. Keep aiming as you fly or dash. Hold **Q** to repeat, or tap in the last four ticks of recovery to queue another special. Your primary can fire again as soon as recovery ends. Watch the Shrike’s muzzle. The rail flickers gold for six ticks at full power, then falls out of the ideal window. Each fighter has its own engine and weapon colors. Sponsor cores tint the weapons they modify.

At 30 ticks per second, Shrike winds up for 8 ticks and recovers for 12. Reprisal takes 11 and 15. Pilum winds up for 6, fires a pair every 2 ticks, then recovers for 14 after the last pair. Recovery bonuses only shorten the final phase.

Enemy lances paint a red path and a target ring. Move clear as the ring fills. The target stays put even if the gun moves. During flagship fights, leave the red strips before the lights on their edges meet at the middle. The entire strip fires at once.

Set **Pressure** in the hangar from 0 to 5. Each step increases enemy hull by 20%, attack pace by 12% and incoming damage by 10% of the baseline. Higher levels also add attackers and denser volleys. The host sets Pressure for the squad. **Esc** opens the flight menu and settings. On clients with the Canvas profiler, **F1** shows performance tools. Solo pauses while you inspect your build or use the menu. Online combat continues.

The red perimeter marks the limit of each 2,400 × 1,920 arena. A white line marks the flight limit on both flanks. The dark ground beyond it is off limits. Fly along the line to slide around the slope. The diagonal stripes on the mountain side stop moving when you set **Interface motion** to **Reduced**. Mountains and tall towers stop aircraft and fire in both directions. Low and mid-rise buildings provide cover you can fly over. Buildings collapse after two to six hits, opening a path through the wreckage.

Follow cyan power lines to disable shields. Destroy factories and hangars to interrupt reinforcements. Shoot down homing missiles and keep clear of a generator’s field. Breaking the generator sends a damaging pulse outward. Lure enemies into the wake and dash through it to escape.

## Routes and rewards

Each of the five regions has six destinations. Hold **Tab** and select **Stats & route** (**1**) to see your flown path, unused branches, distance to the flagship, ship stats and current benefits. The gold node is your position. Diamonds mark flagships. Future stops hide their encounters until you reach a choice.

| Region | Flagship | Room |
| --- | --- | ---: |
| Reef | Dominion | 6 |
| Mesa | Resolute | 12 |
| Glacier | Eclipse | 18 |
| Strait | Leviathan | 24 |
| Caldera | Crownfall | 30 |

Finish the marked objectives to advance. Breaching the power grid, destroying targets or damaging an elite can bring in support. Survival is timed. Naval assaults pit you against a moving fleet in open water. Look for woodland intercepts, walled bases and Caldera reactor fortresses. Each flagship has three phases with different firing patterns. Break its guns to thin the salvos before you push it into the next phase.

After a clear, fly to a reward and press **E** to collect it. Credits and Salvage appear on the center pad. Hold **C** to compare offers. Press **R** for a reroll when available. Transit Gates are visible throughout the fight and open once everyone present has claimed their reward. Fly to a gate and press **E** to confirm. Its color and symbol identify the reward for the next objective. Only one large gate leads to a flagship. The final victory pays out immediately.

[Nine sponsors](docs/SPONSORS.md) offer 135 cards and 36 shared Duos. Pick one of the three offers. Hold **Tab** and choose **Boon collection** (**2**). On the sponsor grid, gold diamonds mark installed cards, coloured rings mark eligible cards and grey padlocks mark locked cards. Select a sponsor or an occupied slot, then hover over a card to see its effect and unlock path. A prerequisite puts the card into the offer pool. Attack, Special, Dash and automatic Drone each have one core slot. Each installed core stays for the run. Other cores for its slot leave the offer pool, and upgrades preserve your build. Passives, supports, Legendaries and Duos have no slots.

Calibration Kits open a cockpit panel. Click a card or press **1**, **2** or **3** to raise an installed, scalable card to level 2 or 3. Promotions advance Common → Rare → Epic → Heroic while keeping the level. Weapon mods change the selected aircraft for this run. At the **Market**, approach a stand on the runway. Press **E** to inspect, then **E** again to buy. Fly away to cancel. Repair is disabled at full hull. Each pilot has separate stock. Finish any purchased choice before leaving via a Transit Gate. Unspent Credits expire.

In **Online co-op**, create a private room or join with its code. Each pilot selects their own unlocked fighter before joining. Everyone has a separate camera, build, rewards and shop. Shared pickups pay once per active pilot. A destroyed ship takes about two seconds to fall. Once it has crashed, hold **E** close to the wreck for two seconds to rebuild it at one third hull. A combat clear also rebuilds downed pilots at one third hull. A wipe ends the run when the last wreck has burned. Collect all rewards, then confirm at the **same gate**. Five seconds without commands removes a pilot from the vote. A reconnect can replay a short command gap while the client remains open.

## Permanent upgrades

Ordinary combat pays 5 Salvage, regional bosses pay 25 and a Salvage gate pays another 25. A fighter costs the proceeds of seven ordinary clears and a boss. Purchases apply to all aircraft. Defeat preserves previous checkpoints. Practice and editor play never write campaign earnings.

| Upgrade | Benefit | Salvage for successive ranks |
| --- | --- | --- |
| Amplifier | +2% damage per rank, up to +20% | 5 / 10 / 20 / 35 / 60 / 100 / 165 / 270 / 440 / 720 |
| Airframe | +2% base hull per rank, up to +20% | 5 / 10 / 20 / 35 / 60 / 100 / 165 / 270 / 440 / 720 |
| Recovery | Once per run, rebuild your ship from its wreck at 30 / 35 / 40 / 45 / 50% hull | 35 / 75 / 160 / 340 / 720 |
| Field Repair | Restore 0.5% of max hull per rank on a combat clear, up to 3% | 10 / 25 / 60 / 140 / 320 / 720 |
| Reserve Fund | +10 starting Credits per rank, up to 50 | 5 / 15 / 45 / 135 / 405 |
| Second Look | Reroll one more offer from the same sponsor per run, up to two | 25 / 500 |

The first live hangar load keeps the old career fields. Unspent renown converts one for one. The recorded spend is refunded once. For older saves with no spend ledger, the historical refit value sets a minimum balance. Free threshold ranks never add a second refund on top of lifetime earnings. Each artifact contributes its recorded progress up to 500. Prior progress unlocks the whole fleet. The migration marker, balance and unlocks are checkpointed together. The older campaign and sponsor lab documents cover the earlier rules.

## Edit and test

Open **Test Range → Bundle → Overview** on Skyline, then open the complete package. Save a remix to a fresh project folder. In **Advanced → Playtest → Studio** set the seed, fighter, mission, destination index (zero based), enemy hull and attack pace. Cycle the controls in the preview or reroll. **E** flies exactly that layout. Use **Esc → Edit encounter** to return. **F5** restarts the configured test and **F6** returns to setup.

The [mode document](bundles/overdrive/mode.ron) sets separate launch and return screens in the top-level `loading` field. Choose Flight, Orbit or Minimal for each direction, then customize the label, title, subtitle, accent and background. See the engine’s `docs/SCRIPT_API.md` for text and color limits.

The editable [scripts](bundles/overdrive/scripts) own both guests. The [catalog](bundles/overdrive/scripts/catalog.mc) lists every effect, sponsor and prerequisite. Each gate requires one installed card from each populated group. The shared [protocol](bundles/overdrive/scripts/theatre.mc) contains prices, rank limits and tuning. [Rewards](bundles/overdrive/scripts/rewards.mc) sets card weights and route odds. [Operations](bundles/overdrive/scripts/operation.mc) defines encounter budgets, placement tags, production limits, terrain, timers and patterns. Use [the cockpit](bundles/overdrive/scripts/canvas/cockpit.mc) for input, the camera and session flow. The historical Rust guests and old boon guide are reference material.

The Skyline locations are surveyed in the shared protocol. Each row of `COAST` describes ten lots, left to right, with the entry and exit lanes kept clear. Use `X` for level foundations, `o` for secondary sites and `.` to reserve water, slopes or woodland. The region selects a faction. The seed places linked military sites and cover. [Districts](bundles/overdrive/scripts/district.mc) set the civilian architecture and street furniture. Ground edits persist until the room changes.

The [Skyline survey](maps/source/ridges.rs) samples both banks from the height map every 40 arena points. A source build with `./build.sh` updates the [shared contour](bundles/overdrive/scripts/relief.mc) from the map and [camera locations](bundles/overdrive/scripts/skyline.mc). A build with precompiled `MERIDIAN_TOOLS` uses that checked-in contour. Regenerate it with a source build after moving an arena or changing the map heights.

The [ridge generator](bundles/overdrive/scripts/ridges.mc) adds seeded spurs along steep banks. [Airspace](bundles/overdrive/scripts/airspace.mc) places the same summits in the terrain. The [white line and shading](bundles/overdrive/scripts/perimeter.mc) follow the aircraft clearance, 14 points beyond the rock. The banks can run right into corners or end at open water. Reinforcements enter between the banks. The naval arena stays clear.

The baked Skyline map uses the editor’s **Streets** and **Biome** layers. The waterfront avenue, freight line and causeways are editable roads. The renderer lays paths, squares and gardens from the surviving town models. To repaint those two map layers from the same [district plans](maps/source/districts.rs), run the following from the game root with a compatible checkout. The generated map preserves heights, props and gameplay markers.

```sh
mkdir -p target
cargo build --manifest-path .meridian/Cargo.toml --locked --profile gate -p mc-map
rustc --edition 2021 maps/source/districts.rs -L dependency=.meridian/target/gate/deps --extern mc_map=.meridian/target/gate/libmc_map.rlib -o target/districts
target/districts maps/skyline.mcmap target/skyline.mcmap
```

If you move a sector, resurvey the highest terrain sample across the full arena and adjust the matching `clearance` in [airspace](bundles/overdrive/scripts/airspace.mc). The same offset lifts aircraft, projectiles and airborne explosions along the camera ray. The ground stays at its surveyed elevation.

[Operations](bundles/overdrive/scripts/operation.mc) separates hull heading from relative turret yaw in `Foe.pose`. [Fleet](bundles/overdrive/scripts/fleet.mc) steers warships and advances flagship phases. [Barrage](bundles/overdrive/scripts/barrage.mc) selects the ordnance. Native gun mounts follow a shared aim within their individual travel limits. Watch the barrels turn as a ship crosses the water.

Each flagship spans 912 arena points. Tune its collision width and weapon pivots with `BEAM` and `GUN_PORTS` in the shared protocol. Match the deck heights in [airspace](bundles/overdrive/scripts/airspace.mc) when moving a gun. Each segmented ring shows the health of one weapon, with a bearing mark that turns red as it prepares to fire. An ordinary shot aimed through the hull at a live deck gun hits the gun first. Destroyed weapons stop firing and leave scorch marks.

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

Use `./build.sh --refresh-playable` when preparing a change for `dev`. Commit the three checked packages with the source. The two playable maps open in the editor. `playable/overdrive-module.mcbndl` supplies the map-independent Arcade module for the client’s developer launcher. It matches the distribution produced by the same build.

Run `tests/check.sh` after building. It compiles the [scenario checks](tests/scenarios.mc) into a disposable package and runs two independent copies for 900 ticks at one and four seats. It compares records every tick, performs profile operations on only one peer, checks the catalog, rank costs, effects, shops, pickup and clear idempotence, ship losses, rebuilds and gate agreement, and accelerates objective completion through all 30 destinations. The shipped bundles exclude the test entry points. For maximum Pressure run `tests/check.sh --pressure`. It tests Siege, Intercept, Naval assault, Survive, Strike and Flagship for 150 ticks each at one and four seats, replenishing hull to keep the simulation active. These checks measure determinism and the simulation fuel budget. Use live runs to judge balance and pacing.

For a visual replay, set `MERIDIAN_DEV=1`, `MERIDIAN_OFFICIAL_BUNDLES="$PWD/target/official"` and `MERIDIAN_ARCADE_STAGE=overdrive/flight` on the client, then pass `--ui arcade --size 1440x900 --screenshot flight.png`. Stages `reef`, `mesa`, `boss` and `studio` show alternative scenes. Set `MERIDIAN_UI_FRAMES` to an empty directory to capture 30 frames at 10 fps.

### Record a playtest

After building, run `tests/record.sh` from this checkout. It adds [a scripted pilot](tests/reel.mc) to a disposable build. The handoff fixture seeds boons, changes hull and shortens the first fight. The panels fixture shows a sample loadout and route without changing the simulation. The playable builds stay untouched. Use these stages with the companion engine. The inputs assume default tuning and seed 111, except Testudo and the perimeter tour (108), handoff (71031), beams (71032), losses (71033) and rebuilds (71034). The boss and fighter clips start directly in their respective rooms.

| Stage | Steps | Expected sequence |
| --- | ---: | --- |
| handoff | 530 | Charge and fire, take damage, dash, collect a boon, enter a Transit Gate and buy a repair in the Market |
| panels | 162 | Inspect sponsor units, upgrades, pause settings, Market, hangar and both flight log tabs |
| testudo | 505 | Fly the opening assault on the Testudo route |
| perimeter | 220 | Fly along the southern and western no-entry zones |
| siege | 555 | Shrike attacks both banks on a Verdict route |
| carillon | 205 | Pilum launches seekers during a Mesa intercept |
| casimir | 190 | Reprisal uses the repeaters and close blast in Glacier |
| beams | 132 | Dodge a locked deck lance and three north–south strikes in Resolute’s final phase |
| loss-arc, loss-edict, loss-regency | 210 | The ship is destroyed at step 40, falls, crashes and burns before the result panel |
| revive-arc, revive-edict, revive-regency | 230 | The same loss with Recovery owned. The wreck is rebuilt and flies on |
| duel | 780 | Track Dominion and its moving batteries |
| resolute | 912 | Check Resolute’s bow gun and swept engine housings in Mesa |
| eclipse | 1062 | Dodge Eclipse’s Glacier salvos |
| naval | 180 | Inspect the open-water fleet in Strait |
| leviathan | 1062 | Inspect Leviathan’s broadside in Strait |
| crownfall | 1230 | Fly through Crownfall’s Caldera barrage |

For the five full flagship fights, the practice pilot uses an unmodified Shrike. It dashes when a hostile round comes within a set distance. Use `MERIDIAN_UI_STRIDE=6` and `ffmpeg -framerate 5` for a quick review of each fight. Every simulation step still runs.

From WSL with the game repository as the working directory, run the following with a fresh frame directory for each take. Change `stage` and `steps` together. The headless client outputs silent PNG frames.

```bash
stage=handoff
steps=530
frames=$(mktemp -d "$PWD/target/$stage.XXXXXX")
export MERIDIAN_DEV=1 MERIDIAN_UI_QUICK=1 MERIDIAN_UI_STRIDE=1
export MERIDIAN_OFFICIAL_BUNDLES="$(wslpath -w "$PWD/target/reel/official")"
export MERIDIAN_ARCADE_STAGE="overdrive/$stage" MERIDIAN_UI_TICKS="$steps"
export MERIDIAN_UI_FRAMES="$(wslpath -w "$frames")"
(cd -P .meridian && scripts/shot.sh --timeout 1200 -o "$stage" run --ui arcade --size 1440x900 --frames 8)
ffmpeg -framerate 30 -i "$frames/%04d.png" -c:v libx264 -pix_fmt yuv420p -movflags +faststart "$frames/$stage.mp4"
```

### Play locally

To edit the complete game, open the checked package from `target/` in **Test Range → Bundle → Overview**. To install the local distribution with its maps, [listing](listing.ron) and media, run `./.meridian/scripts/official-bundles.sh "$PWD/target/official/overdrive"`. To select the output directory for one launch, use the developer override.

```sh
MERIDIAN_OFFICIAL_BUNDLES="$PWD/target/official" ./.meridian/play.sh
```

When launching Windows from WSL, first run `export WSLENV="MERIDIAN_OFFICIAL_BUNDLES/p${WSLENV:+:$WSLENV}"` so Windows receives the converted path. The override selects the entire official bundle directory. Launch without it to use the developer launcher’s normal Overdrive update check.
