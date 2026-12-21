// Stable save-independent card IDs. A gate is an AND of two OR groups.
// Empty groups are satisfied. Duos are stored once and offered by either sponsor.
const MIRROR_SALVO: usize = 0;
const DOME_PULSE: usize = 1;
const MIRROR_WAKE: usize = 2;
const ESCORT: usize = 3;
const BACKLASH: usize = 4;
const HULL_PLATING: usize = 5;
const INSULATION: usize = 6;
const RESERVE_FIELD: usize = 7;
const HARD_RETURN: usize = 8;
const BREACH: usize = 9;
const SHATTER_RING: usize = 10;
const HOT_RESTART: usize = 11;
const CROSSFIRE: usize = 12;
const CLOSED_CIRCUIT: usize = 13;
const PHALANX: usize = 14;
const ARC_SHOT: usize = 15;
const FORKED_BOLT: usize = 16;
const ARC_STEP: usize = 17;
const STORM_EYE: usize = 18;
const LIVE_HULL: usize = 19;
const LONG_SIGHT: usize = 20;
const DEEP_CELL: usize = 21;
const GROUND_ROD: usize = 22;
const LONG_ARC: usize = 23;
const STATIC: usize = 24;
const BRACE: usize = 25;
const CAPACITOR: usize = 26;
const OVERLOAD: usize = 27;
const INDUCTION: usize = 28;
const STORM_FRONT: usize = 29;
const HOT_LEAD: usize = 30;
const FIREBOMB: usize = 31;
const SCORCH_RUN: usize = 32;
const FIREFLY: usize = 33;
const FLASH_FIRE: usize = 34;
const TAIL_GUN: usize = 35;
const HEAT_SINK: usize = 36;
const FIREBREAK: usize = 37;
const SLOW_BURN: usize = 38;
const KINDLING: usize = 39;
const WIDE_DROP: usize = 40;
const SMOLDER: usize = 41;
const WILDFIRE: usize = 42;
const FIRESTORM: usize = 43;
const FLASHOVER: usize = 44;
const FUSE_SHOT: usize = 45;
const HEAVY_FUSE: usize = 46;
const TRIPWIRE: usize = 47;
const FUSILIER: usize = 48;
const LAST_WORD: usize = 49;
const ORDNANCE: usize = 50;
const BLAST_MAT: usize = 51;
const AIRBURST: usize = 52;
const LONG_FUSE: usize = 53;
const PACKED_SHELL: usize = 54;
const JAGGED_EDGE: usize = 55;
const SHOT_GROUP: usize = 56;
const EARLY_CALL: usize = 57;
const SCATTERSHOT: usize = 58;
const CHAIN_BLAST: usize = 59;
const NEEDLE_EYE: usize = 60;
const DEAD_AIM: usize = 61;
const SIGHTLINE: usize = 62;
const SPOTTER: usize = 63;
const FINE_POINT: usize = 64;
const FIRST_LOOK: usize = 65;
const SCANNER: usize = 66;
const LOCK_ON: usize = 67;
const CLEAN_KILL: usize = 68;
const TRACERS: usize = 69;
const PURSUIT: usize = 70;
const HANDOFF: usize = 71;
const COLD_READ: usize = 72;
const BLIND_SPOT: usize = 73;
const DEAD_CENTER: usize = 74;
const LANCE_TIP: usize = 75;
const CUT_THROUGH: usize = 76;
const SEAM_CUT: usize = 77;
const LINE_GUN: usize = 78;
const BORE_SIGHT: usize = 79;
const QUICK_CYCLE: usize = 80;
const CLOSE_QUARTERS: usize = 81;
const CADENCE: usize = 82;
const DEEP_BORE: usize = 83;
const CUT_LINE: usize = 84;
const FAST_FEED: usize = 85;
const SUSTAINED: usize = 86;
const SEVER: usize = 87;
const AFTERCUT: usize = 88;
const LIGHT_LOOM: usize = 89;
const HEAVY_SHOT: usize = 90;
const COLLAPSE: usize = 91;
const SINK_STEP: usize = 92;
const ANCHOR: usize = 93;
const DYING_STAR: usize = 94;
const BALLAST: usize = 95;
const MASS_DRIVER: usize = 96;
const DRAG_FIELD: usize = 97;
const HEAVY_CORE: usize = 98;
const CRUSH: usize = 99;
const LONG_REACH: usize = 100;
const DEAD_WEIGHT: usize = 101;
const TIDAL_STRESS: usize = 102;
const EVENT_RIM: usize = 103;
const SINGULARITY: usize = 104;
const RUN_AND_GUN: usize = 105;
const FLYBY: usize = 106;
const OVERTAKE: usize = 107;
const WINGMAN: usize = 108;
const SLIPSTREAM: usize = 109;
const TAILWIND: usize = 110;
const LIGHT_FRAME: usize = 111;
const CLOSE_PASS: usize = 112;
const REDLINE: usize = 113;
const BANK_TURN: usize = 114;
const QUICK_DRAW: usize = 115;
const SAFE_LANE: usize = 116;
const REVERSAL: usize = 117;
const PACESETTER: usize = 118;
const BREAKAWAY: usize = 119;
const BITE_MARK: usize = 120;
const BROOD: usize = 121;
const SCATTER: usize = 122;
const HIVE_QUEEN: usize = 123;
const HATCHERY: usize = 124;
const MANDIBLES: usize = 125;
const FORAGER: usize = 126;
const SCRAP_HEAP: usize = 127;
const FULL_NEST: usize = 128;
const FEEDING: usize = 129;
const MAGNET: usize = 130;
const REFIT: usize = 131;
const DIVIDE: usize = 132;
const REBIRTH: usize = 133;
const DEVOUR: usize = 134;
const LIVE_WIRE: usize = 135;
const FIRE_SCREEN: usize = 136;
const RETURN_TO_SENDER: usize = 137;
const PERFECT_PARRY: usize = 138;
const SHIELD_LANCE: usize = 139;
const TIME_DILATION: usize = 140;
const THREAD_THE_NEEDLE: usize = 141;
const CONVOY: usize = 142;
const HEAT_LIGHTNING: usize = 143;
const BLASTING_CAP: usize = 144;
const LIGHTNING_ROD: usize = 145;
const RAIL_STRIKE: usize = 146;
const STORM_CELL: usize = 147;
const ROLLING_THUNDER: usize = 148;
const POWER_GRID: usize = 149;
const COOK_OFF: usize = 150;
const SIGNAL_FIRE: usize = 151;
const HEAT_TRANSFER: usize = 152;
const FIRE_WHIRL: usize = 153;
const BACKDRAFT: usize = 154;
const EMBER_SWARM: usize = 155;
const FINAL_NOTICE: usize = 156;
const FLECHETTES: usize = 157;
const IMPLOSION: usize = 158;
const SHORT_FUSE: usize = 159;
const SPARE_PARTS: usize = 160;
const SIGHT_PICTURE: usize = 161;
const CENTER_MASS: usize = 162;
const HOT_PURSUIT: usize = 163;
const PACK_HUNT: usize = 164;
const BENT_LIGHT: usize = 165;
const FAST_HANDS: usize = 166;
const DRUMBEAT: usize = 167;
const SLIP_LANE: usize = 168;
const FEEDING_PIT: usize = 169;
const SCAVENGER_RUN: usize = 170;
const SPONSORS: [literal;9] = ["Testudo", "Arbalest", "Hellkite", "Verdict", "Witness", "Censor", "Flail", "Outrider", "The Host"];
struct Card { name: literal, text: literal, gate: literal, owners: [usize;2], groups: [[u8;6];2] }
const CARDS: [Card;171] = [
    Card { name: "Mirror Salvo", text: "Your Attack reflects shots it touches and deals 25% more damage.", gate: "", owners: [0, 0], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Dome Pulse", text: "Your Special reflects shots it touches and deals 40% more damage.", gate: "", owners: [0, 0], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Mirror Wake", text: "While dashing, reflect shots you touch and deal 20 damage to foes you cross.", gate: "", owners: [0, 0], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Escort", text: "Every 2.5s, your drone reflects nearby shots and deals 20 damage around it.", gate: "", owners: [0, 0], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Backlash", text: "Taking hull damage deals 60 damage nearby and reflects shots for 0.6s.", gate: "", owners: [0, 0], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Hull Plating", text: "Take 12% less damage from enemy attacks.", gate: "", owners: [0, 0], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Insulation", text: "Take 50% less damage from mines, traps and environmental hazards.", gate: "", owners: [0, 0], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Reserve Field", text: "Your Barrier blocks one hit, then recharges in 12s.", gate: "", owners: [0, 0], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Hard Return", text: "Reflected shots deal 75% more damage.", gate: "any Testudo core or Backlash", owners: [0, 0], groups: [[0, 1, 2, 3, 4, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Breach", text: "Hits from reflecting weapons leave foes Exposed for 3s. Exposed foes take 25% more damage.", gate: "any Testudo core or Backlash", owners: [0, 0], groups: [[0, 1, 2, 3, 4, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Shatter Ring", text: "When your Barrier breaks, deal 100 damage to nearby foes.", gate: "Reserve Field", owners: [0, 0], groups: [[7, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Hot Restart", text: "Direct hits cut Barrier recharge by 0.5s. Cooldown 0.5s.", gate: "Reserve Field", owners: [0, 0], groups: [[7, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Crossfire", text: "Attack hits on Exposed foes bounce once to a second target for 50% damage.", gate: "Breach", owners: [0, 0], groups: [[9, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Closed Circuit", text: "Reflections cut Barrier recharge by 1s. Cooldown 0.5s.", gate: "Reserve Field + (any Testudo core or Backlash)", owners: [0, 0], groups: [[7, 255, 255, 255, 255, 255], [0, 1, 2, 3, 4, 255]] },
    Card { name: "Phalanx", text: "When your Barrier breaks, a dome follows you for 2s, reflecting shots for everyone inside.", gate: "(Breach or Hard Return) + (Shatter Ring or Hot Restart)", owners: [0, 0], groups: [[9, 8, 255, 255, 255, 255], [10, 11, 255, 255, 255, 255]] },
    Card { name: "Arc Shot", text: "Attack hits arc to a second foe for 18 lightning damage.", gate: "", owners: [1, 1], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Forked Bolt", text: "Special hits arc to two more foes for 35 lightning damage each.", gate: "", owners: [1, 1], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Arc Step", text: "Dash through a foe to shock it and the nearest other foe for 30 each.", gate: "", owners: [1, 1], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Storm Eye", text: "Every 2s, your drone fires a 30-damage bolt that jumps once.", gate: "", owners: [1, 1], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Live Hull", text: "Taking hull damage sends 45 lightning damage through up to three foes.", gate: "", owners: [1, 1], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Long Sight", text: "Deal 20% more damage to distant foes.", gate: "", owners: [1, 1], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Deep Cell", text: "Special recovers 12% faster.", gate: "", owners: [1, 1], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Ground Rod", text: "Gain a charge every 0.6s. Your next direct hit spends it to deal 60% more damage.", gate: "", owners: [1, 1], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Long Arc", text: "Lightning jumps one extra time and reaches 40% farther.", gate: "any Arbalest core or Live Hull", owners: [1, 1], groups: [[15, 16, 17, 18, 19, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Static", text: "Lightning applies Static for 4s. The foe’s next attack shocks it for 60 damage and clears Static.", gate: "any Arbalest core or Live Hull", owners: [1, 1], groups: [[15, 16, 17, 18, 19, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Brace", text: "Take 30% less damage while charging your rail or holding a Ground Rod charge.", gate: "Ground Rod", owners: [1, 1], groups: [[22, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Capacitor", text: "Store up to two Ground Rod charges. Spend one per direct hit.", gate: "Ground Rod", owners: [1, 1], groups: [[22, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Overload", text: "When Static triggers, it also shocks nearby enemies for 40 damage.", gate: "Static", owners: [1, 1], groups: [[24, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Induction", text: "Every fourth lightning jump gives you a Ground Rod charge.", gate: "Ground Rod + (any Arbalest core or Live Hull)", owners: [1, 1], groups: [[22, 255, 255, 255, 255, 255], [15, 16, 17, 18, 19, 255]] },
    Card { name: "Storm Front", text: "Lightning can jump back to the first target. Unused jumps strike a lone foe for half damage.", gate: "(Static or Long Arc) + (Brace or Capacitor)", owners: [1, 1], groups: [[24, 23, 255, 255, 255, 255], [25, 26, 255, 255, 255, 255]] },
    Card { name: "Hot Lead", text: "Attack hits add one Burn stack. Each stack deals 7 damage every 0.53s for 3s.", gate: "", owners: [2, 2], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Firebomb", text: "Special hits apply three Burn stacks. Each deals 7 damage every 0.53s for 3s.", gate: "", owners: [2, 2], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Scorch Run", text: "Dash through foes to apply two Burn stacks. Each deals 7 damage every 0.53s for 3s.", gate: "", owners: [2, 2], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Firefly", text: "Every 1.5s, your Drone adds two Burn stacks to the least burned foe. Each deals 7 damage every 0.53s for 3s.", gate: "", owners: [2, 2], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Flash Fire", text: "Taking hull damage gives nearby foes three Burn stacks. Each deals 7 damage every 0.53s for 3s.", gate: "", owners: [2, 2], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Tail Gun", text: "Deal 25% more damage to enemies behind you.", gate: "", owners: [2, 2], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Heat Sink", text: "Take 40% less damage from lingering hazards.", gate: "", owners: [2, 2], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Firebreak", text: "Your first Special hit leaves a fire patch for 4s. It deals 20 damage per second.", gate: "", owners: [2, 2], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Slow Burn", text: "Burn lasts 5s instead of 3s. Adding a stack refreshes all stacks.", gate: "any Hellkite core or Flash Fire", owners: [2, 2], groups: [[30, 31, 32, 33, 34, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Kindling", text: "Every second, a burning foe gives a nearby enemy one Burn stack.", gate: "any Hellkite core or Flash Fire", owners: [2, 2], groups: [[30, 31, 32, 33, 34, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Wide Drop", text: "Fire patches cover 60% more area.", gate: "Firebreak", owners: [2, 2], groups: [[37, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Smolder", text: "Fire patches last 3s longer.", gate: "Firebreak", owners: [2, 2], groups: [[37, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Wildfire", text: "When a burning foe dies, pass its Burn stacks to the closest enemy.", gate: "Kindling", owners: [2, 2], groups: [[39, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Firestorm", text: "Each second in a fire patch adds two stacks of Burn.", gate: "Firebreak + (any Hellkite core or Flash Fire)", owners: [2, 2], groups: [[37, 255, 255, 255, 255, 255], [30, 31, 32, 33, 34, 255]] },
    Card { name: "Flashover", text: "At five Burn stacks, a foe erupts for 120 area damage. Spend the stacks and leave a 4s fire patch.", gate: "(Kindling or Slow Burn) + (Wide Drop or Smolder)", owners: [2, 2], groups: [[39, 38, 255, 255, 255, 255], [40, 41, 255, 255, 255, 255]] },
    Card { name: "Fuse Shot", text: "Attack hits plant a Fuse that explodes after 1s for 80 area damage.", gate: "", owners: [3, 3], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Heavy Fuse", text: "Special hits plant a Fuse that explodes after 1s for 120 area damage.", gate: "", owners: [3, 3], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Tripwire", text: "Dash through foes to plant a Fuse on each. It explodes after 1s for 80 area damage.", gate: "", owners: [3, 3], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Fusilier", text: "Every 1.5s, your Drone plants a Fuse on the nearest foe without one. It bursts after 1s for 80 area damage.", gate: "", owners: [3, 3], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Last Word", text: "Taking hull damage plants Fuses on nearby foes. Each bursts after 1s for 80 area damage.", gate: "", owners: [3, 3], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Ordnance", text: "Attack, Special and Drone deal 10% more damage.", gate: "", owners: [3, 3], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Blast Mat", text: "Take 30% less damage from explosions.", gate: "", owners: [3, 3], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Airburst", text: "Every fourth Attack impact throws four Casimir splinters for 15 damage each.", gate: "", owners: [3, 3], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Long Fuse", text: "Fuses take 0.5s longer and deal 60% more damage.", gate: "any Verdict core or Last Word", owners: [3, 3], groups: [[45, 46, 47, 48, 49, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Packed Shell", text: "Extra direct hits add 12 damage to a live Fuse, up to five times.", gate: "any Verdict core or Last Word", owners: [3, 3], groups: [[45, 46, 47, 48, 49, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Jagged Edge", text: "Splinters pierce one additional enemy.", gate: "Airburst", owners: [3, 3], groups: [[52, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Shot Group", text: "Splinters curve toward nearby targets and deal 25% more damage.", gate: "Airburst", owners: [3, 3], groups: [[52, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Early Call", text: "After five extra hits, the Fuse bursts immediately for double damage.", gate: "Packed Shell", owners: [3, 3], groups: [[54, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Scattershot", text: "Each Fuse burst throws four splinters outward.", gate: "Airburst + (any Verdict core or Last Word)", owners: [3, 3], groups: [[52, 255, 255, 255, 255, 255], [45, 46, 47, 48, 49, 255]] },
    Card { name: "Chain Blast", text: "Each Fuse burst also detonates nearby active Fuses. Each additional blast in the chain gains 30% damage, up to 150%.", gate: "(Packed Shell or Long Fuse) + (Jagged Edge or Shot Group)", owners: [3, 3], groups: [[54, 53, 255, 255, 255, 255], [55, 56, 255, 255, 255, 255]] },
    Card { name: "Needle Eye", text: "Attack hits have a 15% chance to crit.", gate: "", owners: [4, 4], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Dead Aim", text: "Special hits have a 25% chance to crit.", gate: "", owners: [4, 4], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Sightline", text: "Dashing through a foe gives your hits against it a 30% critical chance for 2s.", gate: "", owners: [4, 4], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Spotter", text: "Every 2s, your drone fires a 35-damage needle with a 50% chance to crit.", gate: "", owners: [4, 4], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Fine Point", text: "Any damage you deal has a 4% chance to crit.", gate: "", owners: [4, 4], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "First Look", text: "Deal 40% more damage to foes at full health.", gate: "", owners: [4, 4], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Scanner", text: "Double your pickup range.", gate: "", owners: [4, 4], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Lock On", text: "Land two consecutive direct hits on one foe within 1s to Mark it for 4s. Marked foes take 15% more damage.", gate: "", owners: [4, 4], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Clean Kill", text: "Critical hits deal 250% damage instead of 200%.", gate: "any Witness core or Fine Point", owners: [4, 4], groups: [[60, 61, 62, 63, 64, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Tracers", text: "A crit guarantees your next hit on a different foe within 2s will crit. This bonus cannot trigger itself.", gate: "any Witness core or Fine Point", owners: [4, 4], groups: [[60, 61, 62, 63, 64, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Pursuit", text: "Your Drone prioritizes the Marked foe and deals 40% more damage to it.", gate: "Lock On", owners: [4, 4], groups: [[67, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Handoff", text: "When a Marked foe dies, transfer the Mark to its nearest ally.", gate: "Lock On", owners: [4, 4], groups: [[67, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Cold Read", text: "Each crit from Tracers cuts 0.1s from Special recovery.", gate: "Tracers", owners: [4, 4], groups: [[69, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Blind Spot", text: "Hits against Marked foes gain 15 percentage points of critical chance.", gate: "Lock On + (any Witness core or Fine Point)", owners: [4, 4], groups: [[67, 255, 255, 255, 255, 255], [60, 61, 62, 63, 64, 255]] },
    Card { name: "Dead Center", text: "Every third direct hit on a Marked foe is a guaranteed crit that also hits nearby enemies for half damage.", gate: "(Tracers or Clean Kill) + (Pursuit or Handoff)", owners: [4, 4], groups: [[69, 68, 255, 255, 255, 255], [70, 71, 255, 255, 255, 255]] },
    Card { name: "Lance Tip", text: "Attack pierces one additional foe for 75% damage.", gate: "", owners: [5, 5], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Cut Through", text: "Special pierces its targets, hitting foes directly behind them for 60% damage.", gate: "", owners: [5, 5], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Seam Cut", text: "Pierce enemies along your dash for 30 damage each. Each successive foe takes 15 more.", gate: "", owners: [5, 5], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Line Gun", text: "Every 2s, your drone lines up a beam that pierces a row for 40 damage each.", gate: "", owners: [5, 5], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Bore Sight", text: "Every fifth direct hit pierces through to the next foe for full damage.", gate: "", owners: [5, 5], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Quick Cycle", text: "Fire your Attack 12% faster.", gate: "", owners: [5, 5], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Close Quarters", text: "Deal 20% more damage to nearby enemies.", gate: "", owners: [5, 5], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Cadence", text: "Land four direct hits within 2s to gain 20% Attack speed for 3s.", gate: "", owners: [5, 5], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Deep Bore", text: "Hits that pierce a foe can pierce one more. Seam Cut instead gains 15 damage per foe crossed.", gate: "any Censor core or Bore Sight", owners: [5, 5], groups: [[75, 76, 77, 78, 79, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Cut Line", text: "Hitting two foes in one piercing pass makes both take 20% more damage for 3s.", gate: "any Censor core or Bore Sight", owners: [5, 5], groups: [[75, 76, 77, 78, 79, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Fast Feed", text: "While Cadence is active, Special recovers 35% faster.", gate: "Cadence", owners: [5, 5], groups: [[82, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Sustained", text: "Each kill during Cadence extends it by 1s, up to 6s remaining.", gate: "Cadence", owners: [5, 5], groups: [[82, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Sever", text: "Enemies weakened by Cut Line share 25% of direct damage with the other foes hit in that pass.", gate: "Cut Line", owners: [5, 5], groups: [[84, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Aftercut", text: "During Cadence, a piercing hit repeats along its original line after 0.4s for half damage.", gate: "Cadence + (any Censor core or Bore Sight)", owners: [5, 5], groups: [[82, 255, 255, 255, 255, 255], [75, 76, 77, 78, 79, 255]] },
    Card { name: "Light Loom", text: "During Cadence, your piercing hits also cut across the target at right angles for 75% damage.", gate: "(Cut Line or Deep Bore) + (Fast Feed or Sustained)", owners: [5, 5], groups: [[84, 83, 255, 255, 255, 255], [85, 86, 255, 255, 255, 255]] },
    Card { name: "Heavy Shot", text: "Attack hits create a gravity well that pulls nearby foes in for 1s. Cooldown 0.8s.", gate: "", owners: [6, 6], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Collapse", text: "Your first Special hit creates a wide gravity well that pulls foes in for 3s.", gate: "", owners: [6, 6], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Sink Step", text: "Dash to leave a gravity well at your starting point. It pulls foes in for 2s.", gate: "", owners: [6, 6], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Anchor", text: "Your Drone carries a gravity well that pulls nearby foes toward it.", gate: "", owners: [6, 6], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Dying Star", text: "Every fifth kill creates a gravity well at the wreck that pulls foes in for 3s.", gate: "", owners: [6, 6], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Ballast", text: "Take 20% less damage while Dash recharges.", gate: "", owners: [6, 6], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Mass Driver", text: "Special hits deal 20% more damage.", gate: "", owners: [6, 6], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Drag Field", text: "Incoming projectiles slow by 15% near your fighter.", gate: "", owners: [6, 6], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Heavy Core", text: "Gravity wells pull twice as hard and cover 35% more area.", gate: "any Flail core or Dying Star", owners: [6, 6], groups: [[90, 91, 92, 93, 94, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Crush", text: "Foes in a gravity well take 15 damage every 0.5s, even if they resist the pull.", gate: "any Flail core or Dying Star", owners: [6, 6], groups: [[90, 91, 92, 93, 94, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Long Reach", text: "Drag Field reaches 60% farther.", gate: "Drag Field", owners: [6, 6], groups: [[97, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Dead Weight", text: "Drag Field slows shots by 30% instead of 15%.", gate: "Drag Field", owners: [6, 6], groups: [[97, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Tidal Stress", text: "Each consecutive Crush hit on a foe adds 5 damage, up to 30 extra. Leaving the well resets it.", gate: "Crush", owners: [6, 6], groups: [[99, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Event Rim", text: "Every gravity well also slows enemy shots inside it by the strength of Drag Field.", gate: "Drag Field + (any Flail core or Dying Star)", owners: [6, 6], groups: [[97, 255, 255, 255, 255, 255], [90, 91, 92, 93, 94, 255]] },
    Card { name: "Singularity", text: "Every 2s, each well deals 80 damage plus 10 per shot it consumes, up to six shots. Brief wells pulse once on opening.", gate: "(Crush or Heavy Core) + (Long Reach or Dead Weight)", owners: [6, 6], groups: [[99, 98, 255, 255, 255, 255], [100, 101, 255, 255, 255, 255]] },
    Card { name: "Run & Gun", text: "Your Attack fires 30% faster while moving.", gate: "", owners: [7, 7], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Flyby", text: "Your Special deals 50% more damage while moving.", gate: "", owners: [7, 7], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Overtake", text: "Dash 25% farther and keep movement bonuses for 1s after the Dash.", gate: "", owners: [7, 7], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Wingman", text: "Your Drone fires one 20-damage shot per second, or three per second while moving.", gate: "", owners: [7, 7], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Slipstream", text: "After a kill, deal 15% more damage and keep movement bonuses for 2s.", gate: "", owners: [7, 7], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Tailwind", text: "Fly 15% faster.", gate: "", owners: [7, 7], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Light Frame", text: "Reduce Dash cooldown by 15%.", gate: "", owners: [7, 7], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Close Pass", text: "Every third direct hit cuts Dash cooldown by 0.27s.", gate: "", owners: [7, 7], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Redline", text: "After 2s of movement, deal 25% more damage while moving.", gate: "any Outrider core or Slipstream", owners: [7, 7], groups: [[105, 106, 107, 108, 109, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Bank Turn", text: "Turn sharply while moving to keep movement bonuses for 2s even if you stop.", gate: "any Outrider core or Slipstream", owners: [7, 7], groups: [[105, 106, 107, 108, 109, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Quick Draw", text: "Close Pass also cuts Special recovery by 0.1s.", gate: "Close Pass", owners: [7, 7], groups: [[112, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Safe Lane", text: "Close Pass blocks all damage for 0.4s. Cooldown 4s.", gate: "Close Pass", owners: [7, 7], groups: [[112, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Reversal", text: "Your first hit after a Bank Turn deals double damage. Cooldown 2s.", gate: "Bank Turn", owners: [7, 7], groups: [[114, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Pacesetter", text: "While moving, Close Pass cuts twice as much time from Dash cooldown.", gate: "Close Pass + (any Outrider core or Slipstream)", owners: [7, 7], groups: [[112, 255, 255, 255, 255, 255], [105, 106, 107, 108, 109, 255]] },
    Card { name: "Breakaway", text: "Close Pass readies Dash and ends Special recovery. Cooldown 4s.", gate: "(Bank Turn or Redline) + (Quick Draw or Safe Lane)", owners: [7, 7], groups: [[114, 113, 255, 255, 255, 255], [115, 116, 255, 255, 255, 255]] },
    Card { name: "Bite Mark", text: "Every third Attack hit attaches a Shard for 6s. It bites for 12 damage every 0.5s.", gate: "", owners: [8, 8], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Brood", text: "Your first Special hit releases three Shards for 6s. Each bites for 12 damage every 0.5s.", gate: "", owners: [8, 8], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Scatter", text: "Dash through a foe to attach two Shards for 4s. Each bites for 12 damage every 0.5s. Once per Dash.", gate: "", owners: [8, 8], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Hive Queen", text: "Your Drone launches a Shard every 1.5s. Each hunts for 8s and bites for 12 damage every 0.5s.", gate: "", owners: [8, 8], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Hatchery", text: "Kills release a Shard for 5s. It bites for 12 damage every 0.5s. Cooldown 1s.", gate: "", owners: [8, 8], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Mandibles", text: "Your Drone and Shards deal 25% more damage.", gate: "", owners: [8, 8], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Forager", text: "Repair pickups restore 1 extra hull.", gate: "", owners: [8, 8], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Scrap Heap", text: "Every fifth kill leaves salvage. Fly over it to repair 1 hull.", gate: "", owners: [8, 8], groups: [[255, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Full Nest", text: "Raise the Shard cap from six to ten.", gate: "any The Host core or Hatchery", owners: [8, 8], groups: [[120, 121, 122, 123, 124, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Feeding", text: "When a Shard’s target dies, it lives 2s longer and seeks a new foe.", gate: "any The Host core or Hatchery", owners: [8, 8], groups: [[120, 121, 122, 123, 124, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Magnet", text: "Salvage flies to you and restores 0.5s of Dash charge.", gate: "Scrap Heap", owners: [8, 8], groups: [[127, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Refit", text: "Collecting salvage reduces Special recovery by 0.2s.", gate: "Scrap Heap", owners: [8, 8], groups: [[127, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Divide", text: "After a kill, one feeding Shard splits in two for its remaining life, up to the swarm cap.", gate: "Feeding", owners: [8, 8], groups: [[129, 255, 255, 255, 255, 255], [255, 255, 255, 255, 255, 255]] },
    Card { name: "Rebirth", text: "Collect salvage to refresh all active Shards to at least 6s of life.", gate: "Scrap Heap + (any The Host core or Hatchery)", owners: [8, 8], groups: [[127, 255, 255, 255, 255, 255], [120, 121, 122, 123, 124, 255]] },
    Card { name: "Devour", text: "At the swarm cap, Shards bite twice as fast. Every 20 bites create salvage, even against one boss.", gate: "(Feeding or Full Nest) + (Magnet or Refit)", owners: [8, 8], groups: [[129, 128, 255, 255, 255, 255], [130, 131, 255, 255, 255, 255]] },
    Card { name: "Live Wire", text: "Reflected hits arc lightning to two nearby foes for 40% damage each.", gate: "(Testudo core or Backlash) + (Arbalest core or Live Hull)", owners: [0, 1], groups: [[0, 1, 2, 3, 4, 255], [15, 16, 17, 18, 19, 255]] },
    Card { name: "Fire Screen", text: "Reflections leave a fire patch for 2s, up to twice per second.", gate: "(Testudo core or Backlash) + (Hellkite core or Flash Fire)", owners: [0, 2], groups: [[0, 1, 2, 3, 4, 255], [30, 31, 32, 33, 34, 255]] },
    Card { name: "Return to Sender", text: "Reflected shots explode 0.8s after impact, scattering four Casimir splinters.", gate: "Hard Return + Airburst", owners: [0, 3], groups: [[8, 255, 255, 255, 255, 255], [52, 255, 255, 255, 255, 255]] },
    Card { name: "Perfect Parry", text: "Reflecting a shot adds 20 percentage points to your critical chance for 2s.", gate: "(Testudo core or Backlash) + (Witness core or Fine Point)", owners: [0, 4], groups: [[0, 1, 2, 3, 4, 255], [60, 61, 62, 63, 64, 255]] },
    Card { name: "Shield Lance", text: "With Barrier ready, your piercing hits also travel backward through the line for 60% damage.", gate: "Reserve Field + (Censor core or Bore Sight)", owners: [0, 5], groups: [[7, 255, 255, 255, 255, 255], [75, 76, 77, 78, 79, 255]] },
    Card { name: "Time Dilation", text: "Enemy shots fly 30% slower everywhere. Drag Field can slow them further. Reflected shots keep their normal speed.", gate: "(Testudo core, Backlash or Reserve Field) + Drag Field", owners: [0, 6], groups: [[0, 1, 2, 3, 4, 7], [97, 255, 255, 255, 255, 255]] },
    Card { name: "Thread the Needle", text: "Each shot you reflect triggers Close Pass and its upgrades against the shooter.", gate: "(Testudo core or Backlash) + Close Pass", owners: [0, 7], groups: [[0, 1, 2, 3, 4, 255], [112, 255, 255, 255, 255, 255]] },
    Card { name: "Convoy", text: "Hive Queen and each Shard can reflect one incoming shot every 2s.", gate: "Reserve Field + Hive Queen", owners: [0, 8], groups: [[7, 255, 255, 255, 255, 255], [123, 255, 255, 255, 255, 255]] },
    Card { name: "Heat Lightning", text: "Static triggers on the next Burn tick instead of waiting for an enemy attack.", gate: "Static + (Hellkite core or Flash Fire)", owners: [1, 2], groups: [[24, 255, 255, 255, 255, 255], [30, 31, 32, 33, 34, 255]] },
    Card { name: "Blasting Cap", text: "Lightning instantly detonates live Fuses. An early burst still gets the full Long Fuse bonus.", gate: "(Arbalest core or Live Hull) + (Verdict core or Last Word)", owners: [1, 3], groups: [[15, 16, 17, 18, 19, 255], [45, 46, 47, 48, 49, 255]] },
    Card { name: "Lightning Rod", text: "Lightning can always jump back to the Marked target once for double damage.", gate: "(Arbalest core or Live Hull) + Lock On", owners: [1, 4], groups: [[15, 16, 17, 18, 19, 255], [67, 255, 255, 255, 255, 255]] },
    Card { name: "Rail Strike", text: "A charged piercing hit spends one charge to boost every target along its path.", gate: "Ground Rod + (Censor core or Bore Sight)", owners: [1, 5], groups: [[22, 255, 255, 255, 255, 255], [75, 76, 77, 78, 79, 255]] },
    Card { name: "Storm Cell", text: "Lightning can jump between any foes inside the same well, even beyond its normal range.", gate: "(Arbalest core or Live Hull) + (Flail core or Dying Star)", owners: [1, 6], groups: [[15, 16, 17, 18, 19, 255], [90, 91, 92, 93, 94, 255]] },
    Card { name: "Rolling Thunder", text: "Close Pass gives you a Ground Rod charge.", gate: "Ground Rod + Close Pass", owners: [1, 7], groups: [[22, 255, 255, 255, 255, 255], [112, 255, 255, 255, 255, 255]] },
    Card { name: "Power Grid", text: "Lightning jumps through Shards to reach distant foes without spending a jump.", gate: "(Arbalest core or Live Hull) + (The Host core or Hatchery)", owners: [1, 8], groups: [[15, 16, 17, 18, 19, 255], [120, 121, 122, 123, 124, 255]] },
    Card { name: "Cook Off", text: "A Fuse burns away up to five Burn stacks when it bursts, adding 25 damage per stack.", gate: "(Hellkite core or Flash Fire) + (Verdict core or Last Word)", owners: [2, 3], groups: [[30, 31, 32, 33, 34, 255], [45, 46, 47, 48, 49, 255]] },
    Card { name: "Signal Fire", text: "Every Burn tick on the Marked foe has a 40% chance to crit.", gate: "(Hellkite core or Flash Fire) + Lock On", owners: [2, 4], groups: [[30, 31, 32, 33, 34, 255], [67, 255, 255, 255, 255, 255]] },
    Card { name: "Heat Transfer", text: "Piercing through a burning foe copies its Burn stacks to the next foe hit.", gate: "(Hellkite core or Flash Fire) + (Censor core or Bore Sight)", owners: [2, 5], groups: [[30, 31, 32, 33, 34, 255], [75, 76, 77, 78, 79, 255]] },
    Card { name: "Fire Whirl", text: "Gravity wells draw nearby fire patches into their centers and double their damage.", gate: "Firebreak + (Flail core or Dying Star)", owners: [2, 6], groups: [[37, 255, 255, 255, 255, 255], [90, 91, 92, 93, 94, 255]] },
    Card { name: "Backdraft", text: "While Redline is active, Burn ticks twice as fast.", gate: "(Hellkite core or Flash Fire) + Redline", owners: [2, 7], groups: [[30, 31, 32, 33, 34, 255], [113, 255, 255, 255, 255, 255]] },
    Card { name: "Ember Swarm", text: "Shards biting a burning foe carry two stacks of Burn to their next target.", gate: "(Hellkite core or Flash Fire) + (The Host core or Hatchery)", owners: [2, 8], groups: [[30, 31, 32, 33, 34, 255], [120, 121, 122, 123, 124, 255]] },
    Card { name: "Final Notice", text: "Fuses on Marked foes always crit. A fatal burst plants a Fuse on the nearest survivor.", gate: "(Verdict core or Last Word) + Lock On", owners: [3, 4], groups: [[45, 46, 47, 48, 49, 255], [67, 255, 255, 255, 255, 255]] },
    Card { name: "Flechettes", text: "A piercing hit that exits a second foe releases four splinters. Splinters cannot trigger this.", gate: "Airburst + (Censor core or Bore Sight)", owners: [3, 5], groups: [[52, 255, 255, 255, 255, 255], [75, 76, 77, 78, 79, 255]] },
    Card { name: "Implosion", text: "A Fuse bursting inside a gravity well deals its full damage to every foe in that well.", gate: "(Verdict core or Last Word) + Crush", owners: [3, 6], groups: [[45, 46, 47, 48, 49, 255], [99, 255, 255, 255, 255, 255]] },
    Card { name: "Short Fuse", text: "Close Pass detonates your oldest live Fuse for 50% more damage.", gate: "(Verdict core or Last Word) + Close Pass", owners: [3, 7], groups: [[45, 46, 47, 48, 49, 255], [112, 255, 255, 255, 255, 255]] },
    Card { name: "Spare Parts", text: "Splinters that miss turn into hunting Shards for 4s, up to two per volley.", gate: "Airburst + (The Host core or Hatchery)", owners: [3, 8], groups: [[52, 255, 255, 255, 255, 255], [120, 121, 122, 123, 124, 255]] },
    Card { name: "Sight Picture", text: "If the first hit of a piercing pass crits, so do all later hits in that pass.", gate: "(Witness core or Fine Point) + (Censor core or Bore Sight)", owners: [4, 5], groups: [[60, 61, 62, 63, 64, 255], [75, 76, 77, 78, 79, 255]] },
    Card { name: "Center Mass", text: "A Marked foe carries a gravity well that pulls other enemies toward it.", gate: "Lock On + (Flail core or Dying Star)", owners: [4, 6], groups: [[67, 255, 255, 255, 255, 255], [90, 91, 92, 93, 94, 255]] },
    Card { name: "Hot Pursuit", text: "Close Pass Marks the target for 4s. Your next hit on it is a guaranteed crit.", gate: "Lock On + Close Pass", owners: [4, 7], groups: [[67, 255, 255, 255, 255, 255], [112, 255, 255, 255, 255, 255]] },
    Card { name: "Pack Hunt", text: "Shards focus the Marked foe. Every sixth bite on it deals triple damage.", gate: "Lock On + (The Host core or Hatchery)", owners: [4, 8], groups: [[67, 255, 255, 255, 255, 255], [120, 121, 122, 123, 124, 255]] },
    Card { name: "Bent Light", text: "Piercing hits bend toward the nearest well and pass through every enemy inside.", gate: "(Censor core or Bore Sight) + (Flail core or Dying Star)", owners: [5, 6], groups: [[75, 76, 77, 78, 79, 255], [90, 91, 92, 93, 94, 255]] },
    Card { name: "Fast Hands", text: "Close Pass adds two hits toward Cadence and extends active Cadence by 0.5s, up to 6s left.", gate: "Cadence + Close Pass", owners: [5, 7], groups: [[82, 255, 255, 255, 255, 255], [112, 255, 255, 255, 255, 255]] },
    Card { name: "Drumbeat", text: "Shard bites build Cadence. While it is active, Shards bite 50% faster.", gate: "Cadence + (The Host core or Hatchery)", owners: [5, 8], groups: [[82, 255, 255, 255, 255, 255], [120, 121, 122, 123, 124, 255]] },
    Card { name: "Slip Lane", text: "Close Pass readies Dash and doubles Drag Field’s reach for 1.5s. Cooldown 3s.", gate: "Drag Field + Close Pass", owners: [6, 7], groups: [[97, 255, 255, 255, 255, 255], [112, 255, 255, 255, 255, 255]] },
    Card { name: "Feeding Pit", text: "A Shard biting inside a gravity well hits every foe in that well.", gate: "(Flail core or Dying Star) + (The Host core or Hatchery)", owners: [6, 8], groups: [[90, 91, 92, 93, 94, 255], [120, 121, 122, 123, 124, 255]] },
    Card { name: "Scavenger Run", text: "Close Pass pulls in nearby salvage. Each piece you collect keeps movement bonuses active for 2s.", gate: "Close Pass + Scrap Heap", owners: [7, 8], groups: [[112, 255, 255, 255, 255, 255], [127, 255, 255, 255, 255, 255]] },
];
