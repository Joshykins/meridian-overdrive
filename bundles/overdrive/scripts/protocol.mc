// The arena backend uses the existing inbox and view_set imports. Its channels
// are private to this backend, separate from the RTS world's view array.
// Coordinates are in a 1200 x 800 canvas. Angles are binary turns, +Y down.

const HZ: u32 = 60;
// Playfield points of northward travel per Mission::scroll tick. Ground
// targets move this far down the field, keeping their map coordinate fixed.
const GROUND_STEP: i32 = 2;
const WIDTH: i32 = 1200;
const HEIGHT: i32 = 800;
const MAX_SPRITES: usize = 2048;
const STATUS: i32 = 100;
const SPRITES: i32 = 101;
// UTF-8 RON sent once at startup. The host selects installed unit models only.
const SCENE: i32 = 102;

// One inbox event per seat per step. x/y are the pointer, value holds
// button bits. A CLICK event carries a one-based choice in value.
const CONTROL: u32 = 100;
const LEFT: i64 = 1;
const RIGHT: i64 = 2;
const UP: i64 = 4;
const DOWN: i64 = 8;
const DASH: i64 = 16;
const FOCUS: i64 = 32;
const AUTO: i64 = 64;

const PLAY: u8 = 0;
const CHOICE: u8 = 1;
const WON: u8 = 2;
const LOST: u8 = 3;

// Phase, group progress, countdown, local players and optional boss.
// Choices and boss index the mode's own string keys.
record Status {
    score: u32,
    best: u32,
    wave: u32,
    total: u32,
    remaining: u32,
    grazes: u32,
    boss_hp: u32,
    boss_max: u32,
    hp: [u8; 4],
    recharge: [u8; 4],
    phase: u8,
    choices: [u8; 3],
    boss: u8,
    unlocked: u8,
    hit: u8,
    dashed: u8,
}

const PILOT: u8 = 1;
const CORE: u8 = 2;
const ORB: u8 = 3;
// A projectile. Shield marks a finishing round on the way to impact.
const BOLT: u8 = 4;
const BURST: u8 = 5;
const RING: u8 = 6;

// One sprite. Tint is 0xRRGGBB. Strength is a percentage.
record Sprite {
    tint: u32,
    x: i16,
    y: i16,
    angle: u16,
    radius: u16,
    kind: u8,
    strength: u8,
    seat: u8,
    shield: u8,
}

// Optional career and current-run statistics. Kept separate so the original
// status channel can still be used by earlier arena bundles.
const PROGRESS: i32 = 103;

record Progress {
    renown: u32,
    kills: u32,
    // Boons taken this run in Aster, Edict, Regency order.
    ranks: [u8; 3],
    // A choice that resumes the current wave instead of advancing.
    midwave: u8,
}

// Encounter sprites use seat for a stable slot (0..64), shield for faction
// (Aster, Edict, Regency), and strength for the remaining health percentage.
const BASE: u8 = 7;
const STRUCTURE: u8 = 8;
const TURRET: u8 = 9;
const SHIP: u8 = 10;
const PLANE: u8 = 11;

// Objective and camera state for scrolling missions. The original status
// record still carries the one-based group number and boss health.
const MISSION: i32 = 104;

record Mission {
    // Accumulated forward travel in ticks at the authored course speed.
    scroll: u32,
    // Sprite kind to destroy. CORE uses the boss health bar instead.
    target: u8,
    done: u8,
    goal: u8,
    // Set once a fortified position has moved into view.
    holding: u8,
    // Next rank of each offered boon, and active faction pair bonuses.
    offers: [u8; 3],
    links: u8,
}

// Squad bonuses activated by selecting a Duo card.
const STORM: u8 = 1; // Aster + Edict
const HALO: u8 = 2; // Aster + Regency
const AEGIS: u8 = 4; // Aster + Edict

// Optional Overdrive flight deck. Costs and earned ranks come from the guest.
const FLIGHT: i32 = 105;
const REFIT: u8 = 4;
const LAUNCH: i64 = 10;
const ARTIFACT: i64 = 5;
const PRESSURE: i64 = 7;
// Beam length in radius, remaining light in strength. Shield selects
// chained (0), pilot (1) or finishing (2) strokes.
const ARC: u8 = 12;
const DISC: u8 = 13;
const NODE: u8 = 14;

record FlightDeck {
    balance: u32,
    costs: [u32; 4],
    experience: [u32; 2],
    ranks: [u8; 4],
    artifact: u8,
    pressure: u8,
    cleared: u8,
    stage: u8,
    stages: u8,
    sector: u8,
    intermission: u8,
    repaired: u8,
}

fn artifact_rank(xp: u32) -> u32 {
    attunement(xp)
}

module career;
share career::*;
module rarity;
share rarity::*;

const PRIMARY: i64 = 128;
// Bit 256 is reserved for legacy guests.
const SPECIAL: i64 = 512;
const WAKE: i64 = 1024;
// CACHE, REPAIR, WAKE_DROP and RENOWN carry age in ticks in strength
// (saturating at 255). CACHE.shield is the route reward, or zero if mixed.
// A BURST with shield CACHE carries the chosen boon ID in seat (0 for hull).
const CACHE: u8 = 15;
const REPAIR: u8 = 16;
const WAKE_DROP: u8 = 17;
const RENOWN: u8 = 18;
const WAKE_FX: u8 = 19;
const BLOCK_FX: u8 = 20;
const BOUNCE_FX: u8 = 21;
// One sprite per active pilot. Radius is the control index (0 LMB,
// 2 Q), shield is 1 during windup and 0 during recovery. Strength gives
// completion of that phase as a percentage.
const ATTACK_FX: u8 = 22;
// The last close pass for a seat this step. Radius is the number of new
// near misses, angle is the score per shot including Close pass.
const NEAR_MISS_FX: u8 = 23;

// Each bit in Mission.links corresponds to two zero-based unit indices.
const BOON_PAIRS: [(usize, usize); 6] = [(0, 4), (1, 6), (2, 3), (0, 2), (5, 8), (6, 7)];

// In a boon draft, choices 1..=36 index the rank tables. Higher IDs
// identify one-off Duos, recorded only in Mission.links.
const FIRST_DUO: u8 = 37;
fn duo_index(id: u8) -> Option<usize> {
    let pair = usize::from(id.checked_sub(FIRST_DUO)?);
    (pair < BOON_PAIRS.len()).then_some(pair)
}

// Optional channel for the current loadout, cooldowns and post-flight report.
// The existing status and flight deck stay the same size for older guests.
const FLIGHT_LOG: i32 = 106;
record FlightLog {
    costs: [u32; 8],
    experience: [u32; 8],
    ranks: [u8; 8],
    // Remaining ticks, reusing the former secondary cooldown channel.
    wake_cooldown: [u32; 4],
    special: [u32; 4],
    wakes: [u8; 4],
    capacity: [u8; 4],
    earned: u32,
    streak: u32,
    best_streak: u32,
    ticks: u32,
    previous_best: u32,
    start_xp: u32,
    // Boon ids are one-based. Four consecutive cards belong to one unit.
    levels: [u8; 64],
    rarities: [u8; 64],
    // Draft rarity per slot, or a four-bit mask of available gifts while routing.
    offers: [u8; 4],
    legends: u32,
    artifacts: u8,
    picks: u8,
    missed: u8,
    new_artifacts: u8,
}

// Each unit rewards three distinct picks. Repeated ranks never count twice.
const LEGENDS: [(@str, @str); 9] = [
    (
        "Thunder choir",
        "Every 2s, lightning hits up to three nearby foes for 60 damage each.",
    ),
    (
        "Dry dock",
        "Clearing an airfield restores 1 hull to living pilots.",
    ),
    (
        "Mirror skin",
        "While dashing, reflect shots within 48 points.",
    ),
    (
        "Last judgment",
        "Finish visible enemies and guardians below 8% hull.",
    ),
    ("Crosswind", "Light finishers release 7 piercing bolts."),
    (
        "Foreknowledge",
        "Every tenth near miss instantly readies Q for the squad.",
    ),
    ("Relay", "Using Q resets dash and light recovery."),
    (
        "Wildfire",
        "Every tenth kill sends 12 piercing bolts out of the wreck.",
    ),
    (
        "Still sky",
        "Using Q suspends all hostile projectiles for 1 second.",
    ),
];

// CHOICE with Progress.midwave == ROUTING previews a sector. Status.choices
// holds one-based patron IDs or stations, Mission.offers the objectives.
const ROUTING: u8 = 2;
const HULL_YARD: u8 = 10;
const WAKE_DEPOT: u8 = 11;
const REPAIR_BAY: u8 = 12;

fn sector_goal(wave: u32, target: u8) -> u8 {
    let i = wave.clamp(1, 3) as usize - 1;
    match target {
        PLANE => [180, 200, 250][i],
        SHIP => [36, 46, 65][i],
        _ => [26, 34, 44][i],
    }
}

fn kill_multiplier(streak: u32) -> u32 {
    1 + (streak / 10).min(4)
}

const MAGAZINE: u8 = 16;
const CARILLON_CAP: u8 = 8;
// Pilum stores orbs on two swept wings. Forward and lateral offsets
// in canvas points are shared by the launcher and the charge display.
fn carillon_slot(i: u8) -> (i32, i32) {
    let row = i32::from(i / 2);
    (
        12 - row * 11,
        (if i.is_multiple_of(2) { -1 } else { 1 }) * (24 + row * 4),
    )
}
const SEEKER: u8 = 37;
const WAKE_COOLDOWN: u32 = 5 * HZ;
const LOADOUT_FX: u8 = 24;
const SURGE_FX: u8 = 25;
const LOB_FX: u8 = 26;
const LANDING_FX: u8 = 27;
const RECALL_FX: u8 = 28;
// Finisher recovery. Radius is ticks left, strength is percent rearmed.
// The last frame has zero ticks left even when held fire starts a new volley.
const REARM_FX: u8 = 29;
const HEAVY_HIT_FX: u8 = 30;
const CAST_FX: u8 = 31;
// Reserved for earlier guests with a Pilum rush marker.
const RUSH_TARGET_FX: u8 = 32;
const PILOT_INSET: i32 = 18;
// For an antimatter SURGE_FX, shield marks the return and strength tracks
// progress along that leg of the wave, starting at zero on the turnaround.
const CASIMIR_RETURN_TICKS: u32 = 24;
const ANTIMATTER: u32 = 0x489aff;
const ARC_BLUE: u32 = 0x54f6ff;
const PILUM_RED: u32 = 0xff2347;
const WEAPON_TINT: [u32; 3] = [ARC_BLUE, ANTIMATTER, PILUM_RED];
const WAKE_COLOR: u32 = 0xffbd46;

// A tap, consumed on a single simulation tick, including in co-op.
const ENTER_GATE: i64 = 2048;
// PLAY with this midwave value allows flight but suspends combat.
// Gate sprites use shield for reward, strength for objective, angle for
// destination wave, and seat for guardian ID (zero for sector routes).
const EXITING: u8 = 3;
// A choice between named missions in the creator document.
const BRANCH: u8 = 4;
const DESIGN_BUTTON: u32 = 101;
const GATE: u8 = 33;
const GATE_RADIUS: i32 = 68;
const AEB_FX: u8 = 34;
const AEB_CHARGE: u8 = 30;
const AEB_DURATION: u8 = 42;
const AEB_RADIUS: i32 = 38;
// Mark timers (ticks) in strength, shield and angle for Verdict, Witness
// and Brazier, respectively. Seat counts corrosion stacks.
const MARK_FX: u8 = 35;
const SENTENCE_TICKS: u8 = 45;
const WEAK_TICKS: u8 = 120;
const CORROSION_TICKS: u8 = 120;
const CACHE_OPEN_FX: u8 = 36;
const BASE_HULL: u8 = 8;

// The center of the flight tunnel. Strength is the elapsed lockstep tick.
// The terrain switches at WARP_OUT, behind the opaque part of the tunnel.
const WARP_FX: u8 = 38;
const WARP_OUT: u8 = 16;
const WARP_END: u8 = WARP_OUT + 20;

// Keep the tint of boon projectiles, impacts, caches and drafts in sync.
// Arbalest, Engineer, Testudo / Verdict, Censor, Witness / Outrider, Brazier, Glaive.
const PATRON_COLORS: [u32; 9] = [
    0x56eaff, 0x80f399, 0x809fff, 0xff6579, 0xf88aff, 0xffdc61, 0x44f4c7, 0xff944d, 0xbb94ff,
];
const CORROSION_COLOR: u32 = 0xbaff57;
