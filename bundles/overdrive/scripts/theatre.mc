// Shared protocol. Simulation positions are whole arena points at 30 Hz.
// Health and damage use hundredths. Grades occupy the high nibble of each card.
import root::catalog::*;
const RATE: i32 = 30;
// Keep the surveyed lots in place. The outer belt is open flanking airspace.
const WEST: i32 = -400;
const EAST: i32 = 2000;
const NORTH: i32 = -400;
const SOUTH: i32 = 1520;
const HANGAR: i32 = 180;
const LOG: i32 = 181;
const MAP: i32 = 182;
const DRAW: i32 = 183;
const PAINT: [u32; 9] =
    [0x92faff, 0x699cff, 0xff8836, 0xff655d, 0xffca55, 0xd6f784, 0xc989ff, 0x6aff97, 0x41fbd4];
// Fixed effects stay out of both improvement pools.
fn tunable(c: usize) -> bool {
    c < 135
        && c % 15 != 14
        && !matches(
            c,
            CAPACITOR
                | INDUCTION
                | FLASH_FIRE
                | LAST_WORD
                | SINK_STEP
                | HATCHERY
                | DRAG_FIELD
                | KINDLING
                | WILDFIRE
                | FIRESTORM
                | AIRBURST
                | JAGGED_EDGE
                | EARLY_CALL
                | SCATTERSHOT
                | SCANNER
                | HANDOFF
                | BORE_SIGHT
                | SUSTAINED
                | AFTERCUT
                | DEAD_WEIGHT
                | TIDAL_STRESS
                | EVENT_RIM
                | SAFE_LANE
                | REVERSAL
                | PACESETTER
                | SCRAP_HEAP
                | DIVIDE
                | REBIRTH,
        )
}
const GRADES: [literal; 4] = ["Common", "Rare", "Epic", "Heroic"];
const NAMES: [literal; 3] = ["Shrike", "Reprisal", "Pilum"];
const FITS: [[literal; 3]; 3] = [
    ["Twin rails · parallel shot", "Accelerator · earlier perfect window", "Shrapnel · piercing fan"],
    ["Duplex · double fifth round", "Long barrels · extra reach", "Quake · second blast"],
    ["Binary · twin crescents", "Accelerator · longer pass", "Encore · four extra seekers"],
];
const UPGRADES: [literal; 6] =
    ["Amplifier", "Airframe", "Recovery", "Field Repair", "Reserve Fund", "Second Look"];
const PERKS: [literal; 6] = [
    "+2% damage",
    "+2% hull",
    "One revive · 30–50%",
    "+0.5% on clear",
    "+10 Credits",
    "+1 sponsor reroll",
];
const COSTS: [[i32; 10]; 6] = [
    [5, 10, 20, 35, 60, 100, 165, 270, 440, 720],
    [5, 10, 20, 35, 60, 100, 165, 270, 440, 720],
    [35, 75, 160, 340, 720, 0, 0, 0, 0, 0],
    [10, 25, 60, 140, 320, 720, 0, 0, 0, 0],
    [5, 15, 45, 135, 405, 0, 0, 0, 0, 0],
    [25, 500, 0, 0, 0, 0, 0, 0, 0, 0],
];
const FIGHTER_PRICE: i32 = 60;
const PRICES: [i32; 3] = [35, 75, 95];
const MISSIONS: [literal; 10] = [
    "Siege",
    "Intercept",
    "Convoy",
    "Naval assault",
    "Assassination",
    "Survive",
    "Strike",
    "Experimental",
    "Market",
    "Flagship",
];
const REGIONS: [literal; 4] = ["Reef", "Mesa", "Glacier", "Caldera"];
// Capital silhouettes are normalized to a common length. Offsets follow
// the rifle houses and flank pivots on each faction's own ship.
const HALF_LENGTH: i32 = 456;
const BEAM: [i32; 4] = [112, 124, 130, 84];
const GUN_PORTS: [[[i32; 2]; 4]; 4] = [
    [[-252, -10], [98, -111], [98, 98], [300, -10]],
    [[-378, -14], [30, -134], [30, 126], [320, -4]],
    [[-133, -128], [-133, 120], [152, -101], [152, 93]],
    [[-300, -86], [-300, 78], [10, -54], [10, 44]],
];
const BOSSES: [literal; 4] = ["Dominion", "Resolute", "Eclipse", "Crownfall"];
const REWARDS: [literal; 20] = [
    "Testudo",
    "Arbalest",
    "Hellkite",
    "Verdict",
    "Witness",
    "Censor",
    "Flail",
    "Outrider",
    "The Host",
    "Credits",
    "Calibration Kit",
    "Weapon mod",
    "Maximum hull",
    "Repair",
    "Salvage",
    "Anomaly",
    "Promotion",
    "Market",
    "Wild sponsor",
    "Elite cache",
];
const LIMITS: [i32; 6] = [10, 10, 5, 6, 5, 2];
record Career {
    salvage: i32,
    fleet: i32,
    ranks: [i32; 6],
}
extend Career {
    query price(item: usize) -> i32 {
        if item < 3 {
            return if self.fleet == 0 { 0 } else { FIGHTER_PRICE };
        }
        let i = item - 3;
        COSTS[i].get(self.ranks[i] as usize).copied().unwrap_or(0)
    }
    query unlocked(f: usize) -> bool {
        f < 3 && self.fleet & (1 << f) != 0
    }
    update buy(item: usize) -> bool {
        if item >= 9 || self.unlocked(item) {
            return false;
        }
        let cost = self.price(item);
        if cost > self.salvage || (item >= 3 && cost == 0) {
            return false;
        }
        if item < 3 {
            self.fleet |= 1 << item;
        } else {
            self.ranks[item - 3] += 1;
        }
        self.salvage -= cost;
        true
    }
    query pack() -> i64 {
        self.ranks.iter().enumerate().fold(0, |v, (i, r)| v | (i64::from(*r) << (4 * i)))
    }
    fn read(bits: i64) -> Option<[i32; 6]> {
        let r = array_by(|i| ((bits >> (4 * i)) & 15) as i32);
        (bits >= 0 && bits < 1 << 24 && (0..6).all(|i| r[i] <= LIMITS[i])).then_some(r)
    }
}
record Brief {
    room: i32,
    region: i32,
    phase: i32,
    age: i32,
    mission: i32,
    reward: i32,
    targets: i32,
    wave: i32,
    next_wave: i32,
    seconds: i32,
    seed: u32,
    faction: i32,
    bonus: i32,
    power: i32,
    gates: [i32; 3],
    routes: [i32; 3],
}
record PilotLog {
    x: i32,
    y: i32,
    face: i32,
    bank: i32,
    hp: i32,
    max: i32,
    craft: i32,
    dash: i32,
    special: i32,
    charge: i32,
    vent: i32,
    // Fire event on the launch tick only. 100 = full, 125 = timed rail.
    impulse: i32,
    guard: i32,
    barrier: i32,
    dome: i32,
    revive: i32,
    credits: i32,
    earned: i32,
    rerolls: i32,
    selection: i32,
    claimed: i32,
    installing: i32,
    offline: i32,
    menu: i32,
    offers: [i32; 3],
    mods: i32,
    shop: i32,
    rank: [i32; 6],
    cards: [[u8; 15]; 12],
}
extend PilotLog {
    query sweet_spot() -> i32 {
        if self.fitted(1) { 13 } else { 20 }
    }
    query rail_power() -> i32 {
        let start = self.sweet_spot();
        if (start..=start + 5).contains(@self.charge) {
            125
        } else {
            (100 * self.charge / start).min(100)
        }
    }
    query station() -> Option<usize> {
        (0..3).find(|@j| {
            (self.y - PAD_Y).pow(2) + (self.x - GATE_X[j]).pow(2) <= PICKUP_RADIUS.pow(2)
                && if self.menu == 0 { j == 1 } else { self.menu == 18 || self.offers[j] >= 0 }
        })
    }
    query shopping() -> bool {
        self.menu == 18
    }
    query level(c: usize) -> u8 {
        self.cards[c / 15][c % 15]
    }
    query has(c: usize) -> bool {
        self.level(c) > 0
    }
    query boost(c: usize) -> i32 {
        let n = self.level(c);
        i32::from((n & 15).saturating_sub(1) + (n >> 4))
    }
    query stat(c: usize, base: i32, delta: i32) -> i32 {
        if self.has(c) {
            base + delta * self.boost(c)
        } else {
            0
        }
    }
    query core(slot: usize) -> Option<usize> {
        (0..9).map(|s| s * 15 + slot).find(|@c| self.has(c))
    }
    query occupant(c: usize) -> Option<usize> {
        if c < 135 && c % 15 < 4 {
            self.core(c % 15)
        } else {
            None
        }
    }
    query eligible(c: usize) -> bool {
        !self.has(c)
            && self.occupant(c).is_none()
            && CARDS[c]
                .groups
                .iter()
                .all(|group| group[0] == 255 || group.iter().any(|@k| k != 255 && self.has(k as usize)))
    }
    update install(c: usize) {
        // Selecting another offer must never delete a core or reset an
        // existing upgrade. Only Calibration and Promotion mutate a rank.
        if self.occupant(c).is_none() && !self.has(c) {
            self.cards[c / 15][c % 15] = 1;
        }
    }
    query fitted(i: i32) -> bool {
        self.mods & (1 << i) != 0
    }
    update heal(amount: i32) {
        self.hp = (self.hp + amount).min(self.max);
    }
}
record Glyph {
    kind: i32,
    x: i32,
    y: i32,
    r: i32,
    angle: i32,
    turret: i32,
    tint: u32,
    aux: i32,
    id: i32,
}
const FLIGHT: i32 = 0;
const EXITS: i32 = 1;
const DEFEAT: i32 = 2;
const VICTORY: i32 = 3;
const STORE: i32 = 4;
const PREVIEW: i32 = 5;
const RECOVERY: i32 = 6;
const PAD_Y: i32 = 560;
const PICKUP_RADIUS: i32 = 108;
const INSTALL_TIME: i32 = 24;
const SHOOT: i64 = 16;
const CAST: i64 = 32;
const ROLL: i64 = 64;
const USE: i64 = 128;
const HELD: i64 = 256;
const CONFIRM: i64 = 512;
const GATE_X: [i32; 3] = [400, 800, 1200];
const GATE_RANGE:i32=94;
const GATE_Y: i32 = 100;

// The same surveyed shoreline is used by placement, the flight camera and Studio.
// The banks follow Skyline's tidal channel, upland inlet, cut, and ice fissures.
// X = level lot, o = small foundation, . = water, woodland or steep slope.
const COAST: [[literal; 5]; 8] = [
    [".XXX....X.", ".XXo....X.", ".XX....oX.", ".Xo...oXX.", ".Xo...oXX."],
    ["...oo.....", "..oooooo..", "..ooooo...", "..ooXXo...", "...oooo..."],
    [".XXXXXXXXo", ".XXXXXXXXo", ".XXXXXXXXo", ".XXXXXXXoo", ".oXXXXXX.o"],
    ["..XXooXoXo", "..XXXXXXoo", ".oXXXXXX..", ".XXXXXXX..", ".XXXXXXX.."],
    [".XXXX..XX.", ".XXXX.oXXo", ".oXX..XX..", "..X...XXo.", "..X...XXX."],
    [".X...XXXX.", ".....XXXX.", "..X..XXXX.", ".oX..XXXX.", "..X....XX."],
    [".XXXXXXXX.", ".XXXXXXXX.", ".XXXXXXXX.", ".XXXXXXXX.", ".XXXXXXXX."],
    [".XXXXXXXX.", ".XXXXXXXX.", ".XXXXXXXX.", ".XXXXXXXX.", ".XXXXXXXX."],
];
const COORDS: [[i32; 2]; 8] = [
    [800, 2360],
    [2080, 2592],
    [1600, 6704],
    [1600, 7240],
    [2400, 10512],
    [2400, 11176],
    [3200, 13488],
    [3200, 13488],
];
extend Brief {
    query coast() -> usize {
        if self.mission == 3 {
            return 0;
        }
        if self.mission == 9 && self.region == 0 {
            return 1;
        }
        (self.region * 2 + self.room % 2) as usize
    }
}
