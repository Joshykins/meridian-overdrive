//! The host's offer and logbook must show the same values the guest applies.
//! Boon ids are one-based. Rarity is independent of the number of picks.
extern crate alloc;
use alloc::{format, string::String};

pub const BOON_RARITIES: [&str; 4] = ["Common", "Rare", "Epic", "Heroic"];
pub const BOON_COLORS: [u32; 4] = [0xdce9f1, 0x63c6ff, 0xd791ff, 0xff827e];

/// Totals for the current rank, except Slipstream's compounding percentage.
/// Durations and cooldown changes use 60 Hz ticks.
pub fn boon_value(id: u8, rank: u8, rarity: u8) -> u32 {
    if rank == 0 {
        return 0;
    }
    let n = u32::from(rank);
    let t = u32::from(rarity.min(3));
    match id {
        1 | 4 | 5 => n + t,
        7 => (48 - 6 * t - (n - 1).min(1) * 8) * super::HZ,
        2 => 2 * n + t,
        3 => 3 * n + t,
        6 => 65 - 8 * t,
        8 => (8 + 2 * t) * n,
        9 => 88 + 15 * t,
        10 => 60 + 14 * t + 18 * (n - 1),
        11 => 130 + 22 * t + 40 * (n - 1),
        12 => 90 - 12 * t,
        13 => 25 + 10 * t,
        14 => (25 + 8 * t) * n,
        15 => (30 + 10 * t) * n,
        16 => (8 + 3 * t) * n,
        17 => 10 + 8 * t,
        18 => (5 + 2 * t) * n,
        19 => 2 * (n + t),
        20 => (10 + 2 * t) * n,
        21 => 2 + t,
        22 => (12 + 3 * t) * n,
        23 | 24 | 27 | 33 => (10 + 2 * t) * n,
        25 => 20 + 4 * t,
        26 => (4 + t) * n,
        28 => (15 + 3 * t) * n,
        29 => 18 + 4 * t,
        30 => (6 + 2 * t) * n,
        31 => 16 + 4 * t,
        32 => 8 + 2 * n + 4 * t,
        34 => (55 + 10 * t) * n,
        35 => (90 + 15 * t) * n,
        36 => (3 + t) * n,
        _ => 0,
    }
}

fn seconds(ticks: u32) -> String {
    let hundredths = ticks * 100 / super::HZ;
    format!("{}.{:02}s", hundredths / 100, hundredths % 100)
}

pub fn boon_detail(id: u8, rank: u8, rarity: u8) -> String {
    let v = boon_value(id, rank, rarity);
    let n = u32::from(rank);
    match id {
        1 if v == 1 => "The central shot chains to 1 more target for 12 damage.".into(),
        1 => format!("The central shot chains to {v} more targets for 12 damage each."),
        2 => format!("Fork lightning to {v} nearby targets for 35 damage each."),
        3 => format!("Call down lightning on {v} targets for 80 damage each."),
        4 if v == 1 => "Zap 1 nearby foe for 45 damage at dash launch.".into(),
        4 => format!("Zap up to {v} nearby foes for 45 damage each at dash launch."),
        5 => format!("+{v} maximum hull. Fill the added hull."),
        6 => format!("Every {v} near misses repair 1 hull for each living pilot."),
        7 => format!("Q restores 1 missing hull. Recharges in {}.", seconds(v)),
        8 => format!("Gain {} more invulnerability after a hit.", seconds(v)),
        9 => format!("Reflect shots within {v} at launch and within 42 along the dash."),
        10 | 11 => format!("Reflect incoming shots within {v} range."),
        12 => format!("An orbiting drone blocks a shot every {}.", seconds(v)),
        13 => format!("Deal {v}% more damage to foes below half hull."),
        14 => format!("Light finishers deal {v}% more base damage."),
        15 => format!("Special hits deal {v}% more base damage."),
        16 => format!("Light attacks gain {v}% base damage."),
        17 if n == 1 => format!("+1 side shot at {v}% power. Shift narrows spread."),
        17 => format!("+{n} side shots at {v}% power. Shift narrows spread."),
        18 => format!("Increase light attack speed by {v}%."),
        19 => format!("Add {v} side shots to light finishers."),
        20 => format!("Fire a ring of {v} extra piercing bolts."),
        21 => format!("Every fourth volley pierces and gains {v} side shots."),
        22 => format!(
            "Near misses grant {} score and {} dash and drone charge.",
            n * 100,
            seconds(v)
        ),
        23 => format!("Shorten reload or finisher recovery by {v}%."),
        24 => format!("Reduce special cooldown by {v}%."),
        25 if n == 1 => format!("Reduce dash cooldown by {v}%."),
        25 => format!("Cut dash cooldown by {v}% per rank, compounded ×{n}."),
        26 => format!(
            "Fire 3 bursts of {} bolts. Gain {} dash protection.",
            4 + n * 2,
            seconds(v)
        ),
        27 => format!("Fly {v}% faster outside focus mode."),
        28 => format!("Light finishers recharge dash by {}.", seconds(v)),
        29 => format!("Taking damage releases {v} piercing bolts."),
        30 => format!("Fire a blast ring of {v} piercing bolts."),
        31 => format!("Fire a second ring of {v} piercing bolts after 0.25s."),
        32 => format!("Launch a nova of {v} piercing bolts."),
        33 => format!("Slow new enemy shots by {v}%."),
        34 => format!("Erase shots within {v} range at dash launch."),
        35 => format!("Erase shots within {v} range."),
        36 => format!("Gain {} of invulnerability.", seconds(v)),
        _ => String::new(),
    }
}
