# Overdrive

An official [Meridian Conflict](https://meridianconflict.com/) Arcade game for one to four pilots sharing a keyboard. Weave through spirals, aim between volleys and graze shots for points. Pick an upgrade after each wave and take on the boss cores.

## Try a change

Open **Arcade → Installed → Overdrive** for a run. For a practice session, open **Test Range → Setup → Overdrive studio** or **Bundle → Overview → Overdrive studio**. Start with Sprint, switch the formation from Spiral to Petals and compare the gaps at the same shot speed. Practice leaves your Arcade record alone.

| Pilot | Move | Dash | Aim |
| --- | --- | --- | --- |
| 1 | W A S D | Space | Mouse, hold left Shift for precise movement |
| 2 | Arrows | Right Ctrl | Automatic |
| 3 | I J K L | O | Automatic |
| 4 | Numpad 8 4 5 6 | Numpad 0 | Automatic |

* [Mode options](bundles/overdrive/mode.ron) define the presets, defaults, labels and control ranges.
* [Game logic](modes/overdrive/src/lib.rs) moves the pilots, emits the patterns, resolves hits and submits the arena frame at 60 steps per second.
* [English strings](bundles/overdrive/strings/en.ron) hold the upgrade text and boss names.

The arena host and drawing commands require the Overdrive-capable version of Meridian. For an example using the RTS simulation, see [Survival](https://github.com/Joshykins/meridian-survival).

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
