# Overdrive

A forward-scrolling roguelite for solo play or private online co-op with up to four pilots in [Meridian Conflict](https://meridianconflict.com/). Open **Arcade → Official Games → Overdrive**.

[Explore the boon catalog and compare ranks](docs/OVERDRIVE_BOONS.md). The [interactive sponsor lab](docs/overdrive.html) runs locally in a browser.

Select a Skyline marker to preview a mission. Every run starts at the Reef.
Choose a fighter with the mouse or **1**, **2**, **3**. **Start Match**
opens the solo flight deck, where you can buy permanent upgrades and equip
one artifact. **Launch** opens the first route choice.

| Fighter | Light attack · LMB | Special · Q | Dash · Space |
| --- | --- | --- | --- |
| Shrike · fastest | Hold to plant and fire a 16-pulse beam. The last pulse pierces. Release to move, or move during the automatic reload. | Convergence charges for 0.5s and fires a steerable AEB beam from the nose for 0.7s. | Slip recharges 20% faster. |
| Reprisal · +1 hull | Tap or hold for a mobile antimatter chain. Follow the opening blast with a split shot, then a piercing lunge. | Casimir reverses thrust and expands a shockwave from your starting position. | Ram protects for 0.4 seconds. |
| Pilum · −1 hull | Hold to fire red ricochets. Every fourth disc hits harder and gains two bounces. | Carillon starts with two seekers. Bank one more every 0.8s up to eight. Press Q to launch all stored orbs at once. | Drift travels farther and can turn. |

Move with **WASD** and aim with the mouse. Move the pointer outside the
solo play area for auto-aim. Hold **left Shift** for fine movement and a
tighter spread. Dodge with the white dot at your center. A shot that passes
close to the dot while you’re vulnerable counts as a near miss. Avoid the
red contact rings around fighters.

Shrike starts with 8 hull, Reprisal with 9 and Pilum with 7. Airframe
upgrades cost renown, starting at 35 for +1 hull. Bulkhead and Hull yards
raise maximum hull during the run. At one third hull or two points left,
a red border, chevrons and a critical warning pulse until you repair.

**Q** takes priority and can queue during light recoil. The upper arc
shows attack charge or recovery. The lower arc shows dash recharge.
Finisher boons trigger on Shrike’s last pulse, Reprisal’s third strike or
Pilum’s fourth disc. Space and E remain separate from both attacks.

Each ten consecutive kills adds one to the kill multiplier, up to ×5.
Taking a hit or going two seconds without a kill breaks the streak.

Near misses flash where the shot passed and award 25 points plus 100 per
rank of Close pass. Rapid near misses share a single score popup.

Hold **Tab** to inspect boons, combinations, upgrades and run statistics.
Hover over a boon or combination to read its effect. Solo play pauses while
you inspect. **Esc** pauses or resumes the flight. **End run** returns to
the hangar. After a defeat or victory, the flight report shows your score,
best streak, missed caches, renown and artifact progress. Choose **Try again**
or **Change fighter**. Adjust music volume in Meridian’s audio settings.

Choose **Online Co-op** to create a private room or join with a room code.
Each pilot signs in on their own device and picks a fighter. Guests can select
**Not ready** to change fighters. The host starts when everyone is ready and
chooses the opening route and boons. Any living pilot can enter an exit for the squad. Online flights use automatic aim, keep running
while you inspect with **Tab** and leave solo careers unchanged.

## Missions and pickups

| Mission | Biome | Options per sector | Guardians |
| --- | --- | --- | --- |
| 1. Breakthrough | Reef · ARC | 180 fighters, 36 convoy units, 26 sensors | Tempest |
| 2. Interdiction | Mesa · Regency | 46 convoy units, 200 fighters, 34 sensors | Eclipse after sector two, then Crownfall |
| 3. Blackout | Glacier · Edict | 44 sensors, 65 convoy units, 250 fighters | Whiteout |
| 4. Event Horizon | Caldera | Fixed arena | Oblivion |

Destroy sensors to clear nearby fire. Missed targets return in later
formations. After the third sector, destroy the shield towers, then the
hangars. Damage carries over. District checkpoints restore a quarter of
maximum hull, rounded up. Downed squadmates rejoin with that amount.
Airfields and Eclipse give no automatic repair.

Reef keeps the original enemy health and shot counts. Mesa adds 15% health
and 20% volley density to its previous tuning. Glacier adds 25% and 35%,
and Caldera adds 35% and 45%. Pressure and studio settings stack with
these changes.

Tempest fires spirals, Eclipse attacks from the flanks, Crownfall fires pairs
of broadside fans and Whiteout fills lanes from above. Each has three phases.
Oblivion combines their patterns across four phases.

- **Boon cache** — Fly through it before it scrolls away. Click one of three
  cards or press **1**, **2** or **3**. Missing a cache forfeits that pick
  and the run continues.
- **Green repair** — Recover one hull, up to your maximum.
- **Amber Wake** — Store up to two charges per pilot. Press **E** to spend
  one. A shockwave clears fire and damages targets as it expands. Wait five
  seconds before using another.
- **Cyan salvage** — In solo play, renown flies from wrecks to your fighter.
  The first kill and roughly every third kill thereafter drop one renown.
  Each airfield adds 10 and each guardian adds 25.

## Building a run

Each of nine sectors drops a cache at one third, two thirds and completion.
Three airfields and four guardians add seven more for **34 chances before
Oblivion**. Each supply route replaces one pick. Each pick adds an effect
or increases a rank for the rest of the run.

Choose an opening route at launch. After the last cache is resolved, fly
inside the ring for your next route and tap **F**. Airfields and guardians
have a single gate. The field is safe while you choose. Surviving fighters
fly past and surface units stay in the scene until you leave.
Pressing **F** commits the whole squad to that gate. The warp lasts 0.6s.
Combat waits until the ships are in formation, with at least 0.5s of protection
on arrival. The opening flight starts with the arrival animation.

The gate shows the objective and each sponsor's specialty. Choosing a
sponsor gives you two drafts from that unit followed by a mixed draft. A capped boon leaves the pool.
If only two gifts remain, another faction fills the third slot.

The supply route offers two mixed drafts. Its final cache grants +1 maximum
and current hull in sector one, a Wake in sector two or 2 hull in sector
three. All rewards require pickup. Airfields and guardians offer mixed drafts.

Each sponsor has its own color. Its crest shows the faction. A rising
three-note cue and a flare mark a new boon cache. Repairs and Wakes have
distinct signals. Salvage makes a softer sound at most twice a second.

The nine sponsors each have four boons. Stack effects on light attacks,
finishers, specials and dashes, or take a passive benefit.

A gold **NEW** badge marks a first pick. A green **RANK UP** shows the
current and next values, including any improvement in rarity. The first
Verdict, Witness or Brazier card adds Sentence, Weakness or Corrosion
respectively. These effects can all apply to the same target.

**Rarity** determines effect strength. Cards can be Common, Rare, Epic or
Heroic. Airfield and guardian offers start at Rare. A repeat raises the rank
and keeps the higher rarity. Picking an Epic again promotes it to Heroic.

**Duos** can appear after you take a boon from each partner. For example,
Shock front and Chain lightning make Live wire eligible. Each eligible mixed
draft has a 1 in 12 chance to offer one Duo. Choose its card to activate it.
Passing leaves it eligible. A chosen Duo costs one pick and never repeats.

A **Legendary** still activates automatically when you own three different
boons from one unit. Extra ranks and Duos do not count toward mastery.

| Duo | Units | Effect |
| --- | --- | --- |
| Stormfront | Arbalest + Censor | Dash fires at least 26 piercing bolts |
| Halo | Engineer + Outrider | Every sixth near miss clears fire within 150 |
| Aegis | Testudo + Verdict | While protected, LMB pierces and deals +50% damage |
| Live wire | Arbalest + Testudo | Dash reflects within 110. All reflections deal double damage |
| Still point | Witness + Glaive | Each near miss recharges Q by 1s |
| Afterburn | Outrider + Brazier | Each dash recharges Q by 1.5s |

## Solo progression

The bank keeps your best score, lifetime renown, purchases, artifact
experience and unlocks even after a loss. Spending renown reduces your
available balance. Existing careers retain purchases, artifact ranks and
twin fire. Eight permanent upgrade paths have **50 ranks** between them.

| Upgrade | Ranks | Benefit per rank |
| --- | --- | --- |
| Airframe | 8 | +1 maximum hull |
| Afterburner | 6 | Reduce base dash cooldown by 10 ticks, about 0.17s |
| Amplifier | 10 | +5% damage |
| Recovery | 4 | Revive once per run with 3 hull at rank I, then +1 hull per rank |
| Autoloader | 6 | −5% light recovery time |
| Reactor | 6 | −5% special cooldown |
| Tractor beam | 6 | +12 pickup radius |
| Repair kit | 4 | +1 hull per repair drop |

Only the equipped artifact gains experience. Each sector, airfield and
guardian cleared counts once, for **17 clears per complete run**. Ranks II,
III, IV and V require **12, 36, 72 and 120** cumulative clears respectively.
Collecting renown or taking a boon does not advance an artifact.

| Artifact | Unlock | Benefit per rank |
| --- | --- | --- |
| Stormglass | Available immediately | +3% damage |
| Tide shell | Available immediately | +2 ticks of dash protection |
| Drift vane | Clear a sector | +4% flight speed outside focus |
| Stasis lens | Complete an encounter with 25 near misses in the run | −3% enemy shot speed |
| Aegis core | Defeat Tempest | +0.2s protection after a hit |
| Flight ledger | Complete an encounter with two active Duos | +8 renown per encounter cleared |
| Eclipse coil | Defeat Eclipse | −6% special cooldown |
| Iron talon | Defeat Oblivion | −5% light recovery time |

The first Caldera clear also unlocks twin fire and **Pressure**. Before
later runs, combine optional modifiers for shot speed, shot density and
fighter traffic. All three start off on every run.

## Try a change

Open **Test Range → Setup → Change map** and choose **Skyline**. Choose **Playtest**. Try the same formation with the arc beam, cannon and disc, pause to inspect the field or jump to any base or boss. Playtest never opens your career save.

* [Mode options](bundles/overdrive/mode.ron) define the practice controls and defaults.
* [Game logic](bundles/overdrive/scripts/main.mc) moves pilots, resolves hits and submits the arena frame at 60 steps per second.
* [Encounters](bundles/overdrive/scripts/encounters.mc) arrange attack streams and fortified bases. [Campaign](bundles/overdrive/scripts/campaign.mc) sets sector goals and cache milestones.
* The [pickup system](bundles/overdrive/scripts/pickups.mc) handles collection and Wake charges. The [boon draft](bundles/overdrive/scripts/boons.mc) determines offers and rarity. The [Legendary effects](bundles/overdrive/scripts/legends.mc) reward unit mastery.
* [Career](bundles/overdrive/scripts/career.mc) sets purchase costs, artifact unlocks and ongoing progression.
* [Flight scene](bundles/overdrive/scripts/scene.ron) selects installed models, ground scale and flight altitude. When using the developer override below, edit the scene, run `./build.sh` and click **Reload game** during a playtest.
* [English strings](bundles/overdrive/strings/en.ron) hold the equipment, boon and boss names.

The [gameplay script](bundles/overdrive/scripts/main.mc) sends [records](bundles/overdrive/scripts/protocol.mc) to the [presentation module](bundles/overdrive/scripts/canvas.mc). That module owns the hangar, controls, co-op screens, cards, HUD, camera, effects and music cues. The map includes both WebAssembly modules, [sound effects](bundles/overdrive/sounds), [music](bundles/overdrive/music) and terrain. Models come from the shared catalog. See [audio notes](docs/AUDIO.md) and [Survival](https://github.com/Joshykins/meridian-survival) for an example using the strategy simulation.

Download the [complete Arcade package](playable/overdrive.mcbndl) for a Meridian client with Game API v1 and canvas `view.v1` support. It includes [skyline](maps/skyline.mcmap), the compiled game script and the script sources and assets. The [terrain generator](maps/source) is included for reference.

To remix the game, open **skyline** in the map editor. In **Bundle → Overview**, enter the downloaded package path and choose **Open**. The editor copies its game onto the active terrain and gives it a separate ID. Choose a new folder to save your work. Use the designer to add rules or HUD elements, then playtest before publishing. These steps need no compiler.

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

Adjust visual parameters such as `overdrive.contrast`, `overdrive.hit_shake` and `overdrive.orb_size` in [the package values](bundles/overdrive/strings/en.ron). Restart the preview to pick up changes.

To edit the complete game, open the checked package from `target/` in **Test Range → Bundle → Overview**. To install the local distribution with its maps, [listing](listing.ron) and media, run `./.meridian/scripts/official-bundles.sh "$PWD/target/official/overdrive"`. To select the output directory for one launch, use the developer override.

```sh
MERIDIAN_OFFICIAL_BUNDLES="$PWD/target/official" ./.meridian/play.sh
```

When launching Windows from WSL, first run `export WSLENV="MERIDIAN_OFFICIAL_BUNDLES/p${WSLENV:+:$WSLENV}"` so Windows receives the converted path. The override selects the entire official bundle directory. Launch without it to return to the shipped versions.
