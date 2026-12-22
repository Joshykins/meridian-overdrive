// Shared protocol. Simulation positions are whole arena points at 30 Hz.
// Health and damage use hundredths. Grades occupy the high nibble of each card.
import root::catalog::*;
const RATE: i32 = 30;
const LANCE_LOCK: i32 = 67;
const LANCE_TICKS: i32 = 22;
const LANCE_RADIUS: i32 = 22;
// A surveyed 160-point lot fits ten native 1×1 wall tiles.
const WALL_TILE: i32 = 16;
fn wall_mask(joins: i32, index: i32, count: i32) -> i32 {
    let right = if index + 1 < count { 1 } else { joins & 1 };
    let left = if index > 0 { 16 } else { joins & 16 };
    right | left
}
include skyline;
const PILOT_CLEARANCE: i32 = 14;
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
const REGIONS: [literal; 5] = ["Reef", "Mesa", "Glacier", "Strait", "Caldera"];
const BOSS_ROOMS: [i32; 5] = [5, 11, 17, 23, 29];
const FLAME: [u32; 3] = [0x559fff, 0x49ffb2, 0xff3874];
const DEPARTURE: i32 = 9;
// A lost ship breaks up, falls and burns before the run can end. These are
// the ticks to the ground for each fighter, then the time on the ground and
// the time a rebuild takes. The sounds in sounds.ron are cut to match.
const LANDING: [i32; 3] = [66, 60, 72];
const EMBERS: i32 = 42;
const RECOVERY_WAIT: i32 = 14;
const REBUILD: i32 = 48;
const MAX_PRESSURE: i32 = 5;
// Capital silhouettes are normalized to a common length. Offsets follow
// the rifle houses and flank pivots on each faction's own ship.
const HALF_LENGTH: i32 = 456;
const BEAM: [i32; 5] = [112, 124, 130, 84, 84];
const GUN_PORTS: [[[i32; 2]; 4]; 5] = [
    [[-252, -10], [98, -111], [98, 98], [300, -10]],
    [[-378, -14], [30, -134], [30, 126], [320, -4]],
    [[-133, -128], [-133, 120], [152, -101], [152, 93]],
    [[-253, 0], [-89, -2], [152, 0], [279, 0]],
    [[-300, -86], [-300, 78], [10, -54], [10, 44]],
];
const BOSSES: [literal; 5] = ["Dominion", "Resolute", "Eclipse", "Leviathan", "Crownfall"];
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
    pressure: i32,
    stage: i32,
    depart: i32,
    destination: i32,
    // One bit per real approach, two bits per choice, three lanes per stop.
    branches: [u8; 30],
    trail: [u8; 30],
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
    // Q has one active phase at a time. Recovery uses hundredths of a tick.
    windup: i32,
    volley: i32,
    special: i32,
    charge: i32,
    vent: i32,
    // Fire event on the launch tick only. 100 = full, 125 = timed rail.
    impulse: i32,
    guard: i32,
    barrier: i32,
    dome: i32,
    revive: i32,
    // Ticks since the ship was lost, ticks left of a rebuild, and whether
    // the Recovery upgrade can still answer this loss.
    fall: i32,
    rebuild: i32,
    spare: i32,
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
    inspecting: i32,
    rank: [i32; 6],
    cards: [[u8; 15]; 12],
}
extend PilotLog {
    query landing() -> i32 {
        LANDING[self.craft as usize]
    }
    query down() -> bool {
        self.fall > 0 || self.rebuild > 0
    }
    query special_windup() -> i32 {
        [8, 11, 6][self.craft as usize]
    }
    query volley_ticks() -> i32 {
        // Pilum fires one pair every two ticks, starting on release.
        if self.craft != 2 { 0 } else if self.fitted(2) { 10 } else { 6 }
    }
    query recovery() -> i32 {
        [12, 15, 14][self.craft as usize] * 100
    }
    query special_ready() -> bool {
        self.windup == 0 && self.volley == 0 && self.special == 0
    }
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
    query calibrating() -> bool {
        self.menu == 11 && self.installing == 0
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
    query market_block(j: usize) -> literal {
        if self.shop & (2 << j) != 0 { "Sold" }
        else if j == 0 && self.hp >= self.max { "Hull full" }
        else if self.credits < PRICES[j] { "Insufficient Credits" }
        else { "" }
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

extend Brief {
    query flagship() -> bool {
        BOSS_ROOMS.contains(@(self.room + 1))
    }
    query gate(j: usize) -> bool {
        self.room < 29 && j < 3 && self.branches[(self.room + 1) as usize] & (1 << j) != 0
    }
    query gate_radius() -> i32 {
        if self.flagship() { 140 } else { GATE_RANGE }
    }
}

// Skyline surveys in map metres. X = level ground, o = secondary lot.
// The two ports face opposite banks. Market destinations use a paved strip.
const AIRFIELD: [literal; 5] =
    [".XXXXXXXX.", ".XXXXXXXX.", ".XXXXXXXX.", ".XXXXXXXX.", ".XXXXXXXX."];
const OCEAN: usize = 10;
const GROVE: i32 = 77;
const COAST: [[literal; 5]; 13] = [
    AIRFIELD,
    ["XXXX.....X", "XXX......X", "XX......oX", "XX.....oXX", "Xo.....XXX"],
    [".XoXXoXXXo", ".XXXXXXXXo", ".oXXoXXXXo", ".XXXoXXXXo", ".XoXXoXXXo"],
    [".oooooooo.", ".XXXXoXXX.", ".XXXXXXXXo", ".XXXoXXoXo", ".XXXoXXoXo"],
    [".XXXXo.XXo", ".XXXX..XXo", ".XXX..XXX.", ".XX...XXX.", ".XX...XXX."],
    ["oXo.XXXXX.", "oX...XXXX.", ".XX..XXXX.", ".XX..XXXX.", ".XXX..XXX."],
    ["XXXo.....X", "XXXX......", "XXXX......", "XXXX......", "XXXX......"],
    ["X.....oXXX", "X......XXX", "XX.....oXX", "XXo.....XX", "XXX......X"],
    [".XXXXXXXX.", ".XXXXXXXXo", "XXXXXXXXXX", "XXXXXXXXX.", ".XXXXXXXX."],
    ["..XXXXXX..", ".XXXXXXXX.", ".XXXXXXXX.", ".XXXXXXXX.", ".oXXXXXX.."],
    [".........."; 5],
    AIRFIELD,
    AIRFIELD,
];
extend Brief {
    query coast() -> usize {
        if self.mission == 3 || (self.mission == 9 && self.region == 3) {
            return OCEAN;
        }
        if self.mission == 8 {
            return [0, 11, 12, 0, 8][self.region as usize];
        }
        (self.region * 2 + self.room % 2) as usize
    }
}
