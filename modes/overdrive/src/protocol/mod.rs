//! The arena backend uses the existing inbox and view_set imports. Its channels
//! are private to this backend, separate from the RTS world's view array.
//! Coordinates are in a 1200 x 800 canvas. Angles are binary turns, +Y down.
use bytemuck::{Pod, Zeroable};

pub const HZ: u32 = 60;
/// Playfield points of northward travel per Mission::scroll tick. Ground
/// targets move this far down the field, keeping their map coordinate fixed.
pub const GROUND_STEP: i32 = 2;
pub const WIDTH: i32 = 1200;
pub const HEIGHT: i32 = 800;
pub const MAX_SPRITES: usize = 2048;
pub const STATUS: i32 = 100;
pub const SPRITES: i32 = 101;
/// UTF-8 RON sent once at startup. The host selects installed unit models only.
pub const SCENE: i32 = 102;

/// One inbox event per seat per step. x/y are the pointer, value holds
/// button bits. A CLICK event carries a one-based choice in value.
pub const CONTROL: u32 = 100;
pub const LEFT: i64 = 1;
pub const RIGHT: i64 = 2;
pub const UP: i64 = 4;
pub const DOWN: i64 = 8;
pub const DASH: i64 = 16;
pub const FOCUS: i64 = 32;
pub const AUTO: i64 = 64;

pub const PLAY: u8 = 0;
pub const CHOICE: u8 = 1;
pub const WON: u8 = 2;
pub const LOST: u8 = 3;

/// Phase, group progress, countdown, local players and optional boss.
/// Choices and boss index the mode's own string keys.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Pod, Zeroable)]
pub struct Status {
    pub score: u32,
    pub best: u32,
    pub wave: u32,
    pub total: u32,
    pub remaining: u32,
    pub grazes: u32,
    pub boss_hp: u32,
    pub boss_max: u32,
    pub hp: [u8; 4],
    pub recharge: [u8; 4],
    pub phase: u8,
    pub choices: [u8; 3],
    pub boss: u8,
    pub unlocked: u8,
    pub hit: u8,
    pub dashed: u8,
}

pub const PILOT: u8 = 1;
pub const CORE: u8 = 2;
pub const ORB: u8 = 3;
/// A projectile. Shield marks a finishing round on the way to impact.
pub const BOLT: u8 = 4;
pub const BURST: u8 = 5;
pub const RING: u8 = 6;

/// One sprite. Tint is 0xRRGGBB. Strength is a percentage.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Pod, Zeroable)]
pub struct Sprite {
    pub tint: u32,
    pub x: i16,
    pub y: i16,
    pub angle: u16,
    pub radius: u16,
    pub kind: u8,
    pub strength: u8,
    pub seat: u8,
    pub shield: u8,
}

/// Optional career and current-run statistics. Kept separate so the original
/// status channel can still be used by earlier arena bundles.
pub const PROGRESS: i32 = 103;

#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Pod, Zeroable)]
pub struct Progress {
    pub renown: u32,
    pub kills: u32,
    /// Boons taken this run in Aster, Edict, Regency order.
    pub ranks: [u8; 3],
    /// A choice that resumes the current wave instead of advancing.
    pub midwave: u8,
}

/// Encounter sprites use seat for a stable slot (0..64), shield for faction
/// (Aster, Edict, Regency), and strength for the remaining health percentage.
pub const BASE: u8 = 7;
pub const STRUCTURE: u8 = 8;
pub const TURRET: u8 = 9;
pub const SHIP: u8 = 10;
pub const PLANE: u8 = 11;

/// Objective and camera state for scrolling missions. The original status
/// record still carries the one-based group number and boss health.
pub const MISSION: i32 = 104;

#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Pod, Zeroable)]
pub struct Mission {
    /// Accumulated forward travel in ticks at the authored course speed.
    pub scroll: u32,
    /// Sprite kind to destroy. CORE uses the boss health bar instead.
    pub target: u8,
    pub done: u8,
    pub goal: u8,
    /// Set once a fortified position has moved into view.
    pub holding: u8,
    /// Next rank of each offered boon, and active faction pair bonuses.
    pub offers: [u8; 3],
    pub links: u8,
}

/// Squad bonuses activated by selecting a Duo card.
pub const STORM: u8 = 1; // Aster + Edict
pub const HALO: u8 = 2; // Aster + Regency
pub const AEGIS: u8 = 4; // Aster + Edict

/// Optional Overdrive flight deck. Costs and earned ranks come from the guest.
pub const FLIGHT: i32 = 105;
pub const REFIT: u8 = 4;
pub const LAUNCH: i64 = 10;
pub const ARTIFACT: i64 = 5;
pub const PRESSURE: i64 = 7;
/// Beam length in radius, remaining light in strength. Shield selects
/// chained (0), pilot (1) or finishing (2) strokes.
pub const ARC: u8 = 12;
pub const DISC: u8 = 13;
pub const NODE: u8 = 14;

#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Pod, Zeroable)]
pub struct FlightDeck {
    pub balance: u32,
    pub costs: [u32; 4],
    pub experience: [u32; 2],
    pub ranks: [u8; 4],
    pub artifact: u8,
    pub pressure: u8,
    pub cleared: u8,
    pub stage: u8,
    pub stages: u8,
    pub sector: u8,
    pub intermission: u8,
    pub repaired: u8,
}

pub fn artifact_rank(xp: u32) -> u32 {
    attunement(xp)
}

mod career;
pub use career::*;
mod rarity;
pub use rarity::*;

pub const PRIMARY: i64 = 128;
// Bit 256 is reserved for legacy guests.
pub const SPECIAL: i64 = 512;
pub const WAKE: i64 = 1024;
/// CACHE, REPAIR, WAKE_DROP and RENOWN carry age in ticks in strength
/// (saturating at 255). CACHE.shield is the route reward, or zero if mixed.
/// A BURST with shield CACHE carries the chosen boon ID in seat (0 for hull).
pub const CACHE: u8 = 15;
pub const REPAIR: u8 = 16;
pub const WAKE_DROP: u8 = 17;
pub const RENOWN: u8 = 18;
pub const WAKE_FX: u8 = 19;
pub const BLOCK_FX: u8 = 20;
pub const BOUNCE_FX: u8 = 21;
/// One sprite per active pilot. Radius is the control index (0 LMB,
/// 2 Q), shield is 1 during windup and 0 during recovery. Strength gives
/// completion of that phase as a percentage.
pub const ATTACK_FX: u8 = 22;
/// The last close pass for a seat this step. Radius is the number of new
/// near misses, angle is the score per shot including Close pass.
pub const NEAR_MISS_FX: u8 = 23;

/// Each bit in Mission.links corresponds to two zero-based unit indices.
pub const BOON_PAIRS: [(usize, usize); 6] = [(0, 4), (1, 6), (2, 3), (0, 2), (5, 8), (6, 7)];

/// In a boon draft, choices 1..=36 index the rank tables. Higher IDs
/// identify one-off Duos, recorded only in Mission.links.
pub const FIRST_DUO: u8 = 37;
pub fn duo_index(id: u8) -> Option<usize> {
    let pair = usize::from(id.checked_sub(FIRST_DUO)?);
    (pair < BOON_PAIRS.len()).then_some(pair)
}

/// Optional channel for the current loadout, cooldowns and post-flight report.
/// The existing status and flight deck stay the same size for older guests.
pub const FLIGHT_LOG: i32 = 106;
#[repr(C)]
#[derive(Clone, Copy, Debug, PartialEq, Eq, Pod, Zeroable)]
pub struct FlightLog {
    pub costs: [u32; 8],
    pub experience: [u32; 8],
    pub ranks: [u8; 8],
    /// Remaining ticks, reusing the former secondary cooldown channel.
    pub wake_cooldown: [u32; 4],
    pub special: [u32; 4],
    pub wakes: [u8; 4],
    pub capacity: [u8; 4],
    pub earned: u32,
    pub streak: u32,
    pub best_streak: u32,
    pub ticks: u32,
    pub previous_best: u32,
    pub start_xp: u32,
    /// Boon ids are one-based. Four consecutive cards belong to one unit.
    pub levels: [u8; 64],
    pub rarities: [u8; 64],
    /// Draft rarity per slot, or a four-bit mask of available gifts while routing.
    pub offers: [u8; 4],
    pub legends: u32,
    pub artifacts: u8,
    pub picks: u8,
    pub missed: u8,
    pub new_artifacts: u8,
}
impl Default for FlightLog {
    fn default() -> Self {
        Self::zeroed()
    }
}

/// Each unit rewards three distinct picks. Repeated ranks never count twice.
pub const LEGENDS: [(&str, &str); 9] = [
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
pub const ROUTING: u8 = 2;
pub const HULL_YARD: u8 = 10;
pub const WAKE_DEPOT: u8 = 11;
pub const REPAIR_BAY: u8 = 12;

pub fn sector_goal(wave: u32, target: u8) -> u8 {
    let i = wave.clamp(1, 3) as usize - 1;
    match target {
        PLANE => [180, 200, 250][i],
        SHIP => [36, 46, 65][i],
        _ => [26, 34, 44][i],
    }
}

pub fn kill_multiplier(streak: u32) -> u32 {
    1 + (streak / 10).min(4)
}

pub const MAGAZINE: u8 = 16;
pub const CARILLON_CAP: u8 = 8;
/// Pilum stores orbs on two swept wings. Forward and lateral offsets
/// in canvas points are shared by the launcher and the charge display.
pub fn carillon_slot(i: u8) -> (i32, i32) {
    let row = i32::from(i / 2);
    (
        12 - row * 11,
        (if i.is_multiple_of(2) { -1 } else { 1 }) * (24 + row * 4),
    )
}
pub const SEEKER: u8 = 37;
pub const WAKE_COOLDOWN: u32 = 5 * HZ;
pub const LOADOUT_FX: u8 = 24;
pub const SURGE_FX: u8 = 25;
pub const LOB_FX: u8 = 26;
pub const LANDING_FX: u8 = 27;
pub const RECALL_FX: u8 = 28;
/// Finisher recovery. Radius is ticks left, strength is percent rearmed.
/// The last frame has zero ticks left even when held fire starts a new volley.
pub const REARM_FX: u8 = 29;
pub const HEAVY_HIT_FX: u8 = 30;
pub const CAST_FX: u8 = 31;
/// Reserved for earlier guests with a Pilum rush marker.
pub const RUSH_TARGET_FX: u8 = 32;
pub const PILOT_INSET: i32 = 18;
/// For an antimatter SURGE_FX, shield marks the return and strength tracks
/// progress along that leg of the wave, starting at zero on the turnaround.
pub const CASIMIR_RETURN_TICKS: u32 = 24;
pub const ANTIMATTER: u32 = 0x489aff;
pub const ARC_BLUE: u32 = 0x54f6ff;
pub const PILUM_RED: u32 = 0xff2347;
pub const WEAPON_TINT: [u32; 3] = [ARC_BLUE, ANTIMATTER, PILUM_RED];
pub const WAKE_COLOR: u32 = 0xffbd46;

/// A tap, consumed on a single simulation tick, including in co-op.
pub const ENTER_GATE: i64 = 2048;
/// PLAY with this midwave value allows flight but suspends combat.
/// Gate sprites use shield for reward, strength for objective, angle for
/// destination wave, and seat for guardian ID (zero for sector routes).
pub const EXITING: u8 = 3;
/// A choice between named missions in the creator document.
pub const BRANCH: u8 = 4;
pub const DESIGN_BUTTON: u32 = 101;
pub const GATE: u8 = 33;
pub const GATE_RADIUS: i32 = 68;
pub const AEB_FX: u8 = 34;
pub const AEB_CHARGE: u8 = 30;
pub const AEB_DURATION: u8 = 42;
pub const AEB_RADIUS: i32 = 38;
/// Mark timers (ticks) in strength, shield and angle for Verdict, Witness
/// and Brazier, respectively. Seat counts corrosion stacks.
pub const MARK_FX: u8 = 35;
pub const SENTENCE_TICKS: u8 = 45;
pub const WEAK_TICKS: u8 = 120;
pub const CORROSION_TICKS: u8 = 120;
pub const CACHE_OPEN_FX: u8 = 36;
pub const BASE_HULL: u8 = 8;

/// The center of the flight tunnel. Strength is the elapsed lockstep tick.
/// The terrain switches at WARP_OUT, behind the opaque part of the tunnel.
pub const WARP_FX: u8 = 38;
pub const WARP_OUT: u8 = 16;
pub const WARP_END: u8 = WARP_OUT + 20;

/// Keep the tint of boon projectiles, impacts, caches and drafts in sync.
/// Arbalest, Engineer, Testudo / Verdict, Censor, Witness / Outrider, Brazier, Glaive.
pub const PATRON_COLORS: [u32; 9] = [
    0x56eaff, 0x80f399, 0x809fff, 0xff6579, 0xf88aff, 0xffdc61, 0x44f4c7, 0xff944d, 0xbb94ff,
];
pub const CORROSION_COLOR: u32 = 0xbaff57;
