# Overdrive

A forward-scrolling roguelike for one to four pilots sharing a keyboard in [Meridian Conflict](https://meridianconflict.com/). Open **Arcade → Official Games → Overdrive** and choose a route, hull and weapon for the squadron. Try Sprint for two waves and a boss, Standard for all three bosses or Endless for a continuing run.

Each route has its own flight path, formations and theme. Twin Shoals opens with an escorted convoy. For a land assault, try Amber Veld. For a fleet action among icebergs, try Erebus Strait. Frostline, Cinder Cauldron and Maple Sound round out the six routes.

| Pilot | Move | Dash | Aim |
| --- | --- | --- | --- |
| 1 | W A S D | Space | Mouse, hold left Shift for precise movement |
| 2 | Arrows | Right Ctrl | Automatic |
| 3 | I J K L | O | Automatic |
| 4 | Numpad 8 4 5 6 | Numpad 0 | Automatic |

All pilots fire automatically. Protect your white center, graze shots for points and destroy sensors to clear nearby shots. At half time, at half boss health and between waves, click a boon or press **1**, **2** or **3**. Aster rewards movement and grazing, Edict changes your firepower and Regency helps you survive. Boons last until the run ends.

Each ordinary kill earns one renown. Bosses earn 25 and clearing a wave earns 10. On future runs, 25 renown adds one hull, 75 cuts dash recharge time by 10% and 150 adds one damage per bolt. Your first boss win also unlocks an extra starting bolt.

## Try a change

Open **Test Range → Setup → Overdrive studio** or **Bundle → Overview → Overdrive studio**. The studio flies over your current range terrain. Try the same formation with Pulse, Prism and Lance, pause to inspect the field or jump to a boss. Practice never opens your career save.

* [Mode options](bundles/overdrive/mode.ron) define the presets, defaults, labels and control ranges.
* [Game logic](modes/overdrive/src/lib.rs) moves pilots, resolves hits and submits the arena frame at 60 steps per second.
* [Encounters](modes/overdrive/src/encounters.rs) arrange attack waves and [boons](modes/overdrive/src/boons.rs) define the three offer pools and their effects.
* [Flight scene](modes/overdrive/src/scene.ron) selects installed models, camera settings and eight control points per route. Edit a route, run `./build.sh` and click **Reload game** in the studio.
* [English strings](bundles/overdrive/strings/en.ron) hold the equipment, boon and boss names.

Use an engine with the arena progress channel and the six Overdrive routes. Meridian supplies the maps, models, effects and music. For a game using the RTS simulation, see [Survival](https://github.com/Joshykins/meridian-survival).

## Build from source

This repository contains the game module. Building it requires access to a compatible **private Meridian developer checkout**, including the mode SDK, host tools and base data. The installed game alone cannot compile this example. The source is available here for study without that checkout.

From the repository root on Linux, macOS or WSL, use Bash and Rustup with the toolchain pinned in [rust-toolchain.toml](rust-toolchain.toml). Replace the path below with the absolute path to your developer checkout.

```sh
ln -s /path/to/meridian .meridian
rustup target add wasm32-unknown-unknown
./build.sh
cargo test --manifest-path modes/overdrive/Cargo.toml
```

The ignored local link supplies the SDK and game data. The build compiles the script, generates any required meshes, packs the module and validates it against the base data. It writes `target/official/overdrive/bundle.mcbndl` and leaves the installed game unchanged.

In a developer build, use **Test Range → Bundle → Overview** to open the [module folder](bundles/overdrive). On **Script**, enter the absolute path to [the crate](modes/overdrive) and click **Build** to test compilation. To play the checked bundle in a developer build, point the game at the output directory for one launch.

```sh
MERIDIAN_OFFICIAL_BUNDLES="$PWD/target/official" ./.meridian/play.sh
```

When launching Windows from WSL, first run `export WSLENV="MERIDIAN_OFFICIAL_BUNDLES/p${WSLENV:+:$WSLENV}"` so Windows receives the converted path. The override selects the entire official bundle directory. Launch without it to return to the shipped versions.
