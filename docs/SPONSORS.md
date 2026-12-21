# Overdrive 2.0 sponsor guide

All values start at Common, level 1. Meet each condition separated by **+**.
An eligible card can appear in a later offer. Each Duo belongs to both sponsors.
Each core fills its slot for the run. Later offers skip filled slots. Other cards stack independently.

Generated from the [playable catalog](../bundles/overdrive/scripts/catalog.mc) with `python3 scripts/sponsors.py --write`.

## Combat rules

- **Direct hits** come from Attack, Special, a damaging Dash or a Drone weapon. A piercing shot counts once per target. Reflections, Fuse blasts, Shard bites and damage over time do not count toward direct hits.
- **Movement bonuses** work during normal flight and dashes. Overtake, Slipstream, Bank Turn and Scavenger Run can keep them active after you stop.
- **Close Pass** triggers on every third direct hit, even against a single foe. Thread the Needle also triggers it on each reflection without changing the hit count.
- **Ground Rod** builds a charge every 0.6s, even while flying. You can store one charge, or two with Capacitor. A charge automatically boosts your next direct hit.
- **Burn** stacks deal damage together for 3s. Each new stack refreshes the duration. A foe can carry up to 25 stacks per pilot.
- **Fuses** burst around their target after 1s. Each pilot can have one active Fuse per foe.
- **Shards** hunt and bite foes. You can have six at once before upgrading Full Nest.

## Testudo

| Card | Track | Effect | Requires |
|---|---|---|---|
| **Mirror Salvo** | Attack | Your Attack reflects shots it touches and deals 25% more damage. | Open |
| **Dome Pulse** | Special | Your Special reflects shots it touches and deals 40% more damage. | Open |
| **Mirror Wake** | Dash | While dashing, reflect shots you touch and deal 20 damage to foes you cross. | Open |
| **Escort** | Drone | Every 2.5s, your drone reflects nearby shots and deals 20 damage around it. | Open |
| **Backlash** | Passive | Taking hull damage deals 60 damage nearby and reflects shots for 0.6s. | Open |
| **Hull Plating** | Passive | Take 12% less damage from enemy attacks. | Open |
| **Insulation** | Passive | Take 50% less damage from mines, traps and environmental hazards. | Open |
| **Reserve Field** | Passive | Your Barrier blocks one hit, then recharges in 12s. | Open |
| **Hard Return** | Support | Reflected shots deal 75% more damage. | any Testudo core or Backlash |
| **Breach** | Support | Hits from reflecting weapons leave foes Exposed for 3s. Exposed foes take 25% more damage. | any Testudo core or Backlash |
| **Shatter Ring** | Support | When your Barrier breaks, deal 100 damage to nearby foes. | Reserve Field |
| **Hot Restart** | Support | Direct hits cut Barrier recharge by 0.5s. Cooldown 0.5s. | Reserve Field |
| **Crossfire** | Support | Attack hits on Exposed foes bounce once to a second target for 50% damage. | Breach |
| **Closed Circuit** | Support | Reflections cut Barrier recharge by 1s. Cooldown 0.5s. | Reserve Field + (any Testudo core or Backlash) |
| **Phalanx** | Legendary | When your Barrier breaks, a dome follows you for 2s, reflecting shots for everyone inside. | (Breach or Hard Return) + (Shatter Ring or Hot Restart) |

## Arbalest

| Card | Track | Effect | Requires |
|---|---|---|---|
| **Arc Shot** | Attack | Attack hits arc to a second foe for 18 lightning damage. | Open |
| **Forked Bolt** | Special | Special hits arc to two more foes for 35 lightning damage each. | Open |
| **Arc Step** | Dash | Dash through a foe to shock it and the nearest other foe for 30 each. | Open |
| **Storm Eye** | Drone | Every 2s, your drone fires a 30-damage bolt that jumps once. | Open |
| **Live Hull** | Passive | Taking hull damage sends 45 lightning damage through up to three foes. | Open |
| **Long Sight** | Passive | Deal 20% more damage to distant foes. | Open |
| **Deep Cell** | Passive | Special recovers 12% faster. | Open |
| **Ground Rod** | Passive | Gain a charge every 0.6s. Your next direct hit spends it to deal 60% more damage. | Open |
| **Long Arc** | Support | Lightning jumps one extra time and reaches 40% farther. | any Arbalest core or Live Hull |
| **Static** | Support | Lightning applies Static for 4s. The foe’s next attack shocks it for 60 damage and clears Static. | any Arbalest core or Live Hull |
| **Brace** | Support | Take 30% less damage while charging your rail or holding a Ground Rod charge. | Ground Rod |
| **Capacitor** | Support | Store up to two Ground Rod charges. Spend one per direct hit. | Ground Rod |
| **Overload** | Support | When Static triggers, it also shocks nearby enemies for 40 damage. | Static |
| **Induction** | Support | Every fourth lightning jump gives you a Ground Rod charge. | Ground Rod + (any Arbalest core or Live Hull) |
| **Storm Front** | Legendary | Lightning can jump back to the first target. Unused jumps strike a lone foe for half damage. | (Static or Long Arc) + (Brace or Capacitor) |

## Hellkite

| Card | Track | Effect | Requires |
|---|---|---|---|
| **Hot Lead** | Attack | Attack hits add one Burn stack. Each stack deals 7 damage every 0.53s for 3s. | Open |
| **Firebomb** | Special | Special hits apply three Burn stacks. Each deals 7 damage every 0.53s for 3s. | Open |
| **Scorch Run** | Dash | Dash through foes to apply two Burn stacks. Each deals 7 damage every 0.53s for 3s. | Open |
| **Firefly** | Drone | Every 1.5s, your Drone adds two Burn stacks to the least burned foe. Each deals 7 damage every 0.53s for 3s. | Open |
| **Flash Fire** | Passive | Taking hull damage gives nearby foes three Burn stacks. Each deals 7 damage every 0.53s for 3s. | Open |
| **Tail Gun** | Passive | Deal 25% more damage to enemies behind you. | Open |
| **Heat Sink** | Passive | Take 40% less damage from lingering hazards. | Open |
| **Firebreak** | Passive | Your first Special hit leaves a fire patch for 4s. It deals 20 damage per second. | Open |
| **Slow Burn** | Support | Burn lasts 5s instead of 3s. Adding a stack refreshes all stacks. | any Hellkite core or Flash Fire |
| **Kindling** | Support | Every second, a burning foe gives a nearby enemy one Burn stack. | any Hellkite core or Flash Fire |
| **Wide Drop** | Support | Fire patches cover 60% more area. | Firebreak |
| **Smolder** | Support | Fire patches last 3s longer. | Firebreak |
| **Wildfire** | Support | When a burning foe dies, pass its Burn stacks to the closest enemy. | Kindling |
| **Firestorm** | Support | Each second in a fire patch adds two stacks of Burn. | Firebreak + (any Hellkite core or Flash Fire) |
| **Flashover** | Legendary | At five Burn stacks, a foe erupts for 120 area damage. Spend the stacks and leave a 4s fire patch. | (Kindling or Slow Burn) + (Wide Drop or Smolder) |

## Verdict

| Card | Track | Effect | Requires |
|---|---|---|---|
| **Fuse Shot** | Attack | Attack hits plant a Fuse that explodes after 1s for 80 area damage. | Open |
| **Heavy Fuse** | Special | Special hits plant a Fuse that explodes after 1s for 120 area damage. | Open |
| **Tripwire** | Dash | Dash through foes to plant a Fuse on each. It explodes after 1s for 80 area damage. | Open |
| **Fusilier** | Drone | Every 1.5s, your Drone plants a Fuse on the nearest foe without one. It bursts after 1s for 80 area damage. | Open |
| **Last Word** | Passive | Taking hull damage plants Fuses on nearby foes. Each bursts after 1s for 80 area damage. | Open |
| **Ordnance** | Passive | Attack, Special and Drone deal 10% more damage. | Open |
| **Blast Mat** | Passive | Take 30% less damage from explosions. | Open |
| **Airburst** | Passive | Every fourth Attack impact throws four Casimir splinters for 15 damage each. | Open |
| **Long Fuse** | Support | Fuses take 0.5s longer and deal 60% more damage. | any Verdict core or Last Word |
| **Packed Shell** | Support | Extra direct hits add 12 damage to a live Fuse, up to five times. | any Verdict core or Last Word |
| **Jagged Edge** | Support | Splinters pierce one additional enemy. | Airburst |
| **Shot Group** | Support | Splinters curve toward nearby targets and deal 25% more damage. | Airburst |
| **Early Call** | Support | After five extra hits, the Fuse bursts immediately for double damage. | Packed Shell |
| **Scattershot** | Support | Each Fuse burst throws four splinters outward. | Airburst + (any Verdict core or Last Word) |
| **Chain Blast** | Legendary | Each Fuse burst also detonates nearby active Fuses. Each additional blast in the chain gains 30% damage, up to 150%. | (Packed Shell or Long Fuse) + (Jagged Edge or Shot Group) |

## Witness

| Card | Track | Effect | Requires |
|---|---|---|---|
| **Needle Eye** | Attack | Attack hits have a 15% chance to crit. | Open |
| **Dead Aim** | Special | Special hits have a 25% chance to crit. | Open |
| **Sightline** | Dash | Dashing through a foe gives your hits against it a 30% critical chance for 2s. | Open |
| **Spotter** | Drone | Every 2s, your drone fires a 35-damage needle with a 50% chance to crit. | Open |
| **Fine Point** | Passive | Any damage you deal has a 4% chance to crit. | Open |
| **First Look** | Passive | Deal 40% more damage to foes at full health. | Open |
| **Scanner** | Passive | Double your pickup range. | Open |
| **Lock On** | Passive | Land two consecutive direct hits on one foe within 1s to Mark it for 4s. Marked foes take 15% more damage. | Open |
| **Clean Kill** | Support | Critical hits deal 250% damage instead of 200%. | any Witness core or Fine Point |
| **Tracers** | Support | A crit guarantees your next hit on a different foe within 2s will crit. This bonus cannot trigger itself. | any Witness core or Fine Point |
| **Pursuit** | Support | Your Drone prioritizes the Marked foe and deals 40% more damage to it. | Lock On |
| **Handoff** | Support | When a Marked foe dies, transfer the Mark to its nearest ally. | Lock On |
| **Cold Read** | Support | Each crit from Tracers cuts 0.1s from Special recovery. | Tracers |
| **Blind Spot** | Support | Hits against Marked foes gain 15 percentage points of critical chance. | Lock On + (any Witness core or Fine Point) |
| **Dead Center** | Legendary | Every third direct hit on a Marked foe is a guaranteed crit that also hits nearby enemies for half damage. | (Tracers or Clean Kill) + (Pursuit or Handoff) |

## Censor

| Card | Track | Effect | Requires |
|---|---|---|---|
| **Lance Tip** | Attack | Attack pierces one additional foe for 75% damage. | Open |
| **Cut Through** | Special | Special pierces its targets, hitting foes directly behind them for 60% damage. | Open |
| **Seam Cut** | Dash | Pierce enemies along your dash for 30 damage each. Each successive foe takes 15 more. | Open |
| **Line Gun** | Drone | Every 2s, your drone lines up a beam that pierces a row for 40 damage each. | Open |
| **Bore Sight** | Passive | Every fifth direct hit pierces through to the next foe for full damage. | Open |
| **Quick Cycle** | Passive | Fire your Attack 12% faster. | Open |
| **Close Quarters** | Passive | Deal 20% more damage to nearby enemies. | Open |
| **Cadence** | Passive | Land four direct hits within 2s to gain 20% Attack speed for 3s. | Open |
| **Deep Bore** | Support | Hits that pierce a foe can pierce one more. Seam Cut instead gains 15 damage per foe crossed. | any Censor core or Bore Sight |
| **Cut Line** | Support | Hitting two foes in one piercing pass makes both take 20% more damage for 3s. | any Censor core or Bore Sight |
| **Fast Feed** | Support | While Cadence is active, Special recovers 35% faster. | Cadence |
| **Sustained** | Support | Each kill during Cadence extends it by 1s, up to 6s remaining. | Cadence |
| **Sever** | Support | Enemies weakened by Cut Line share 25% of direct damage with the other foes hit in that pass. | Cut Line |
| **Aftercut** | Support | During Cadence, a piercing hit repeats along its original line after 0.4s for half damage. | Cadence + (any Censor core or Bore Sight) |
| **Light Loom** | Legendary | During Cadence, your piercing hits also cut across the target at right angles for 75% damage. | (Cut Line or Deep Bore) + (Fast Feed or Sustained) |

## Flail

| Card | Track | Effect | Requires |
|---|---|---|---|
| **Heavy Shot** | Attack | Attack hits create a gravity well that pulls nearby foes in for 1s. Cooldown 0.8s. | Open |
| **Collapse** | Special | Your first Special hit creates a wide gravity well that pulls foes in for 3s. | Open |
| **Sink Step** | Dash | Dash to leave a gravity well at your starting point. It pulls foes in for 2s. | Open |
| **Anchor** | Drone | Your Drone carries a gravity well that pulls nearby foes toward it. | Open |
| **Dying Star** | Passive | Every fifth kill creates a gravity well at the wreck that pulls foes in for 3s. | Open |
| **Ballast** | Passive | Take 20% less damage while Dash recharges. | Open |
| **Mass Driver** | Passive | Special hits deal 20% more damage. | Open |
| **Drag Field** | Passive | Incoming projectiles slow by 15% near your fighter. | Open |
| **Heavy Core** | Support | Gravity wells pull twice as hard and cover 35% more area. | any Flail core or Dying Star |
| **Crush** | Support | Foes in a gravity well take 15 damage every 0.5s, even if they resist the pull. | any Flail core or Dying Star |
| **Long Reach** | Support | Drag Field reaches 60% farther. | Drag Field |
| **Dead Weight** | Support | Drag Field slows shots by 30% instead of 15%. | Drag Field |
| **Tidal Stress** | Support | Each consecutive Crush hit on a foe adds 5 damage, up to 30 extra. Leaving the well resets it. | Crush |
| **Event Rim** | Support | Every gravity well also slows enemy shots inside it by the strength of Drag Field. | Drag Field + (any Flail core or Dying Star) |
| **Singularity** | Legendary | Every 2s, each well deals 80 damage plus 10 per shot it consumes, up to six shots. Brief wells pulse once on opening. | (Crush or Heavy Core) + (Long Reach or Dead Weight) |

## Outrider

| Card | Track | Effect | Requires |
|---|---|---|---|
| **Run & Gun** | Attack | Your Attack fires 30% faster while moving. | Open |
| **Flyby** | Special | Your Special deals 50% more damage while moving. | Open |
| **Overtake** | Dash | Dash 25% farther and keep movement bonuses for 1s after the Dash. | Open |
| **Wingman** | Drone | Your Drone fires one 20-damage shot per second, or three per second while moving. | Open |
| **Slipstream** | Passive | After a kill, deal 15% more damage and keep movement bonuses for 2s. | Open |
| **Tailwind** | Passive | Fly 15% faster. | Open |
| **Light Frame** | Passive | Reduce Dash cooldown by 15%. | Open |
| **Close Pass** | Passive | Every third direct hit cuts Dash cooldown by 0.27s. | Open |
| **Redline** | Support | After 2s of movement, deal 25% more damage while moving. | any Outrider core or Slipstream |
| **Bank Turn** | Support | Turn sharply while moving to keep movement bonuses for 2s even if you stop. | any Outrider core or Slipstream |
| **Quick Draw** | Support | Close Pass also cuts Special recovery by 0.1s. | Close Pass |
| **Safe Lane** | Support | Close Pass blocks all damage for 0.4s. Cooldown 4s. | Close Pass |
| **Reversal** | Support | Your first hit after a Bank Turn deals double damage. Cooldown 2s. | Bank Turn |
| **Pacesetter** | Support | While moving, Close Pass cuts twice as much time from Dash cooldown. | Close Pass + (any Outrider core or Slipstream) |
| **Breakaway** | Legendary | Close Pass readies Dash and ends Special recovery. Cooldown 4s. | (Bank Turn or Redline) + (Quick Draw or Safe Lane) |

## The Host

| Card | Track | Effect | Requires |
|---|---|---|---|
| **Bite Mark** | Attack | Every third Attack hit attaches a Shard for 6s. It bites for 12 damage every 0.5s. | Open |
| **Brood** | Special | Your first Special hit releases three Shards for 6s. Each bites for 12 damage every 0.5s. | Open |
| **Scatter** | Dash | Dash through a foe to attach two Shards for 4s. Each bites for 12 damage every 0.5s. Once per Dash. | Open |
| **Hive Queen** | Drone | Your Drone launches a Shard every 1.5s. Each hunts for 8s and bites for 12 damage every 0.5s. | Open |
| **Hatchery** | Passive | Kills release a Shard for 5s. It bites for 12 damage every 0.5s. Cooldown 1s. | Open |
| **Mandibles** | Passive | Your Drone and Shards deal 25% more damage. | Open |
| **Forager** | Passive | Repair pickups restore 1 extra hull. | Open |
| **Scrap Heap** | Passive | Every fifth kill leaves salvage. Fly over it to repair 1 hull. | Open |
| **Full Nest** | Support | Raise the Shard cap from six to ten. | any The Host core or Hatchery |
| **Feeding** | Support | When a Shard’s target dies, it lives 2s longer and seeks a new foe. | any The Host core or Hatchery |
| **Magnet** | Support | Salvage flies to you and restores 0.5s of Dash charge. | Scrap Heap |
| **Refit** | Support | Collecting salvage reduces Special recovery by 0.2s. | Scrap Heap |
| **Divide** | Support | After a kill, one feeding Shard splits in two for its remaining life, up to the swarm cap. | Feeding |
| **Rebirth** | Support | Collect salvage to refresh all active Shards to at least 6s of life. | Scrap Heap + (any The Host core or Hatchery) |
| **Devour** | Legendary | At the swarm cap, Shards bite twice as fast. Every 20 bites create salvage, even against one boss. | (Feeding or Full Nest) + (Magnet or Refit) |

## Duos

| Card | Track | Effect | Requires |
|---|---|---|---|
| **Live Wire** | Testudo + Arbalest | Reflected hits arc lightning to two nearby foes for 40% damage each. | (Testudo core or Backlash) + (Arbalest core or Live Hull) |
| **Fire Screen** | Testudo + Hellkite | Reflections leave a fire patch for 2s, up to twice per second. | (Testudo core or Backlash) + (Hellkite core or Flash Fire) |
| **Return to Sender** | Testudo + Verdict | Reflected shots explode 0.8s after impact, scattering four Casimir splinters. | Hard Return + Airburst |
| **Perfect Parry** | Testudo + Witness | Reflecting a shot adds 20 percentage points to your critical chance for 2s. | (Testudo core or Backlash) + (Witness core or Fine Point) |
| **Shield Lance** | Testudo + Censor | With Barrier ready, your piercing hits also travel backward through the line for 60% damage. | Reserve Field + (Censor core or Bore Sight) |
| **Time Dilation** | Testudo + Flail | Enemy shots fly 30% slower everywhere. Drag Field can slow them further. Reflected shots keep their normal speed. | (Testudo core, Backlash or Reserve Field) + Drag Field |
| **Thread the Needle** | Testudo + Outrider | Each shot you reflect triggers Close Pass and its upgrades against the shooter. | (Testudo core or Backlash) + Close Pass |
| **Convoy** | Testudo + The Host | Hive Queen and each Shard can reflect one incoming shot every 2s. | Reserve Field + Hive Queen |
| **Heat Lightning** | Arbalest + Hellkite | Static triggers on the next Burn tick instead of waiting for an enemy attack. | Static + (Hellkite core or Flash Fire) |
| **Blasting Cap** | Arbalest + Verdict | Lightning instantly detonates live Fuses. An early burst still gets the full Long Fuse bonus. | (Arbalest core or Live Hull) + (Verdict core or Last Word) |
| **Lightning Rod** | Arbalest + Witness | Lightning can always jump back to the Marked target once for double damage. | (Arbalest core or Live Hull) + Lock On |
| **Rail Strike** | Arbalest + Censor | A charged piercing hit spends one charge to boost every target along its path. | Ground Rod + (Censor core or Bore Sight) |
| **Storm Cell** | Arbalest + Flail | Lightning can jump between any foes inside the same well, even beyond its normal range. | (Arbalest core or Live Hull) + (Flail core or Dying Star) |
| **Rolling Thunder** | Arbalest + Outrider | Close Pass gives you a Ground Rod charge. | Ground Rod + Close Pass |
| **Power Grid** | Arbalest + The Host | Lightning jumps through Shards to reach distant foes without spending a jump. | (Arbalest core or Live Hull) + (The Host core or Hatchery) |
| **Cook Off** | Hellkite + Verdict | A Fuse burns away up to five Burn stacks when it bursts, adding 25 damage per stack. | (Hellkite core or Flash Fire) + (Verdict core or Last Word) |
| **Signal Fire** | Hellkite + Witness | Every Burn tick on the Marked foe has a 40% chance to crit. | (Hellkite core or Flash Fire) + Lock On |
| **Heat Transfer** | Hellkite + Censor | Piercing through a burning foe copies its Burn stacks to the next foe hit. | (Hellkite core or Flash Fire) + (Censor core or Bore Sight) |
| **Fire Whirl** | Hellkite + Flail | Gravity wells draw nearby fire patches into their centers and double their damage. | Firebreak + (Flail core or Dying Star) |
| **Backdraft** | Hellkite + Outrider | While Redline is active, Burn ticks twice as fast. | (Hellkite core or Flash Fire) + Redline |
| **Ember Swarm** | Hellkite + The Host | Shards biting a burning foe carry two stacks of Burn to their next target. | (Hellkite core or Flash Fire) + (The Host core or Hatchery) |
| **Final Notice** | Verdict + Witness | Fuses on Marked foes always crit. A fatal burst plants a Fuse on the nearest survivor. | (Verdict core or Last Word) + Lock On |
| **Flechettes** | Verdict + Censor | A piercing hit that exits a second foe releases four splinters. Splinters cannot trigger this. | Airburst + (Censor core or Bore Sight) |
| **Implosion** | Verdict + Flail | A Fuse bursting inside a gravity well deals its full damage to every foe in that well. | (Verdict core or Last Word) + Crush |
| **Short Fuse** | Verdict + Outrider | Close Pass detonates your oldest live Fuse for 50% more damage. | (Verdict core or Last Word) + Close Pass |
| **Spare Parts** | Verdict + The Host | Splinters that miss turn into hunting Shards for 4s, up to two per volley. | Airburst + (The Host core or Hatchery) |
| **Sight Picture** | Witness + Censor | If the first hit of a piercing pass crits, so do all later hits in that pass. | (Witness core or Fine Point) + (Censor core or Bore Sight) |
| **Center Mass** | Witness + Flail | A Marked foe carries a gravity well that pulls other enemies toward it. | Lock On + (Flail core or Dying Star) |
| **Hot Pursuit** | Witness + Outrider | Close Pass Marks the target for 4s. Your next hit on it is a guaranteed crit. | Lock On + Close Pass |
| **Pack Hunt** | Witness + The Host | Shards focus the Marked foe. Every sixth bite on it deals triple damage. | Lock On + (The Host core or Hatchery) |
| **Bent Light** | Censor + Flail | Piercing hits bend toward the nearest well and pass through every enemy inside. | (Censor core or Bore Sight) + (Flail core or Dying Star) |
| **Fast Hands** | Censor + Outrider | Close Pass adds two hits toward Cadence and extends active Cadence by 0.5s, up to 6s left. | Cadence + Close Pass |
| **Drumbeat** | Censor + The Host | Shard bites build Cadence. While it is active, Shards bite 50% faster. | Cadence + (The Host core or Hatchery) |
| **Slip Lane** | Flail + Outrider | Close Pass readies Dash and doubles Drag Field’s reach for 1.5s. Cooldown 3s. | Drag Field + Close Pass |
| **Feeding Pit** | Flail + The Host | A Shard biting inside a gravity well hits every foe in that well. | (Flail core or Dying Star) + (The Host core or Hatchery) |
| **Scavenger Run** | Outrider + The Host | Close Pass pulls in nearby salvage. Each piece you collect keeps movement bonuses active for 2s. | Close Pass + Scrap Heap |
