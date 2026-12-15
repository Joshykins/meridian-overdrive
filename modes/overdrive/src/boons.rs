//! The three offers always follow the same faction order. Each faction has
//! one uncapped boon so an endless run never rolls a spent upgrade.
use super::*;

#[derive(Clone, Copy, PartialEq, Eq)]
#[repr(u8)]
pub(super) enum Boon {
    Slipstream = 1,
    ShockFront,
    ClosePass,
    VaporTrail,
    Schism,
    Overrule,
    Mandate,
    FinalWord,
    RoyalGuard,
    Sanctuary,
    GravityWell,
    Tribute,
}
use Boon::*;

const POOLS: [[(Boon, u32); 4]; 3] = [
    [
        (Slipstream, 3),
        (ShockFront, 1),
        (ClosePass, u32::MAX),
        (VaporTrail, 3),
    ],
    [
        (Schism, 3),
        (Overrule, 4),
        (Mandate, u32::MAX),
        (FinalWord, 1),
    ],
    [
        (RoyalGuard, u32::MAX),
        (Sanctuary, 3),
        (GravityWell, 3),
        (Tribute, 1),
    ],
];

#[derive(Default)]
pub(super) struct Gear {
    pub airframe: usize,
    pub weapon: usize,
    pub hull: u8,
    pub dash: u32,
    pub mastery: u32,
    pub twin: bool,
    pub(super) levels: [u32; 13],
}

impl Gear {
    pub fn level(&self, boon: Boon) -> u32 {
        self.levels[boon as usize]
    }

    pub fn capacity(&self) -> u8 {
        let base = match self.airframe {
            1 => self.hull + 3,
            2 => self.hull.saturating_sub(1).max(1),
            _ => self.hull,
        };
        (u32::from(base) + u32::from(self.mastery >= 25) + self.level(RoyalGuard).min(255)).min(255)
            as u8
    }

    pub fn recharge(&self) -> u32 {
        let frames = self.dash * if self.airframe == 0 { 80 } else { 100 } / 100;
        let frames = if self.mastery >= 75 {
            frames * 9 / 10
        } else {
            frames
        };
        (0..self.level(Slipstream)).fold(frames, |n, _| n * 4 / 5)
    }

    pub fn power(&self) -> u32 {
        [2, 2, 6][self.weapon]
            + u32::from(self.airframe == 2)
            + u32::from(self.mastery >= 150)
            + self.level(Mandate).min(100_000)
    }

    pub fn spread(&self) -> i32 {
        [1, 3, 1][self.weapon] + i32::from(self.twin) + self.level(Schism) as i32
    }

    /// Accumulate fifths of a tick to avoid rounding slow weapons or losing
    /// a tier of Overrule on the rapid-fire Pulse.
    pub fn volley(&self, age: u32) -> bool {
        let period = [6, 12, 16][self.weapon] * 5;
        let rate = 5 + self.level(Overrule);
        age.wrapping_mul(rate) % period < rate
    }

    pub fn enemy_speed(&self, speed: u32) -> u32 {
        speed * (10 - self.level(GravityWell)) / 10
    }
}

impl Run {
    pub(super) fn draft(&mut self, midwave: bool) {
        self.status.phase = CHOICE;
        self.progress.midwave = u8::from(midwave);
        for (slot, pool) in self.status.choices.iter_mut().zip(POOLS) {
            let mut available = [0; 4];
            let mut n = 0;
            for (boon, cap) in pool {
                if self.gear.level(boon) < cap {
                    available[n] = boon as u8;
                    n += 1;
                }
            }
            // Avoid offering the same card twice in a row when possible.
            if n > 1 {
                if let Some(i) = available[..n].iter().position(|id| id == slot) {
                    n -= 1;
                    available[i] = available[n];
                }
            }
            *slot = available[self.rng.below(n as u32) as usize];
        }
    }

    pub(super) fn choose(&mut self, index: usize) {
        if self.status.phase != CHOICE || index >= 3 {
            return;
        }
        let id = self.status.choices[index];
        self.gear.levels[id as usize] += 1;
        let rank = &mut self.progress.ranks[index];
        *rank = rank.saturating_add(1);
        for p in &mut self.pilots {
            if id == RoyalGuard as u8 {
                p.hp = p.hp.saturating_add(3).min(self.gear.capacity());
            }
            if id == Slipstream as u8 {
                p.dash = p.dash * 4 / 5;
            }
        }
        if self.progress.midwave != 0 {
            // Resume the exact field, projectiles and boss phase the player
            // saw at the draft. Give pilots a moment to reacquire control.
            self.progress.midwave = 0;
            self.status.phase = PLAY;
            for p in &mut self.pilots {
                p.shield = p.shield.max(36);
            }
        } else {
            self.status.wave = self.status.wave.saturating_add(1);
            self.begin();
        }
    }
}
