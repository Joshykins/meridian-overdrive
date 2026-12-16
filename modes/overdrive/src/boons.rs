//! Sponsored caches draw from one unit. Open caches can replace one faction pick with a Duo. Every four consecutive ids belong to one
//! unit, matching the host's patron and control labels in the bundle.
use super::*;
#[cfg(test)]
mod tests;

#[derive(Clone, Copy, PartialEq, Eq)]
#[repr(u8)]
pub(super) enum Boon {
    ChainLightning = 1,
    ForkedLightning,
    StormStrikes,
    ArcDischarge,
    Bulkhead,
    Tribute,
    RepairPulse,
    Insulation,
    ShockFront,
    Parry,
    MirrorDome,
    RoyalGuard,
    FinalWord,
    HeavyImpact,
    Amplifier,
    Force,
    Schism,
    Overrule,
    Barrage,
    Starburst,
    Mandate,
    ClosePass,
    FastCycle,
    Capacitor,
    Slipstream,
    VaporTrail,
    Tailwind,
    Draft,
    Sanctuary,
    Flashpoint,
    Echo,
    Flare,
    GravityWell,
    Breakwater,
    Stillwater,
    Stasis,
}
use Boon::*;

impl Boon {
    pub(super) const fn tint(self) -> u32 {
        PATRON_COLORS[(self as usize - 1) / 4]
    }
}

// Keep a repeatable option in each faction even on very long studio runs.
const POOLS: [[(Boon, u32); 12]; 3] = [
    [
        (ChainLightning, 3),
        (ForkedLightning, 3),
        (StormStrikes, 3),
        (ArcDischarge, 3),
        (Bulkhead, u32::MAX),
        (Tribute, 1),
        (RepairPulse, 2),
        (Insulation, 3),
        (ShockFront, 1),
        (Parry, 2),
        (MirrorDome, 2),
        (RoyalGuard, 1),
    ],
    [
        (FinalWord, 1),
        (HeavyImpact, 3),
        (Amplifier, 3),
        (Force, u32::MAX),
        (Schism, 3),
        (Overrule, 4),
        (Barrage, 2),
        (Starburst, 2),
        (Mandate, 1),
        (ClosePass, 3),
        (FastCycle, 3),
        (Capacitor, 3),
    ],
    [
        (Slipstream, 3),
        (VaporTrail, 3),
        (Tailwind, 3),
        (Draft, 3),
        (Sanctuary, 1),
        (Flashpoint, 3),
        (Echo, 1),
        (Flare, u32::MAX),
        (GravityWell, 3),
        (Breakwater, 3),
        (Stillwater, 3),
        (Stasis, 3),
    ],
];

pub(super) const LIVE_WIRE: u8 = 1 << 3;
pub(super) const STILL_POINT: u8 = 1 << 4;
pub(super) const AFTERBURN: u8 = 1 << 5;

#[derive(Clone, Copy)]
pub(super) struct Gear {
    pub airframe: usize,
    pub weapon: usize,
    pub hull: u8,
    pub dash: u32,
    pub boost: u32,
    pub spark: u32,
    pub shell: u32,
    pub twin: bool,
    pub cycle_cut: u32,
    pub special_cut: u32,
    pub agility: u32,
    pub slow: u32,
    pub protection: u32,
    pub rescue_hull: u32,
    pub levels: [u32; 37],
    pub rarities: [u8; 37],
}

impl Default for Gear {
    fn default() -> Self {
        Self {
            airframe: 0,
            weapon: 0,
            hull: BASE_HULL,
            dash: 2 * HZ,
            boost: 0,
            spark: 0,
            shell: 0,
            twin: false,
            cycle_cut: 0,
            special_cut: 0,
            agility: 0,
            slow: 0,
            protection: 0,
            rescue_hull: 3,
            levels: [0; 37],
            rarities: [0; 37],
        }
    }
}

impl Gear {
    // Online pilots share upgrades, but each brings their own fighter and gun.
    pub fn for_pilot(&self, pilot: &Pilot) -> Self {
        match pilot.fighter {
            Some(i) => Self {
                airframe: i,
                weapon: i,
                ..*self
            },
            None => *self,
        }
    }

    pub fn level(&self, boon: Boon) -> u32 {
        self.levels[boon as usize]
    }

    pub fn value(&self, boon: Boon) -> u32 {
        boon_value(
            boon as u8,
            self.level(boon).min(255) as u8,
            self.rarities[boon as usize],
        )
    }

    fn eligible_pairs(&self) -> u8 {
        let owned = |unit: usize| {
            self.levels[1 + unit * 4..=4 + unit * 4]
                .iter()
                .any(|&rank| rank != 0)
        };
        BOON_PAIRS
            .iter()
            .enumerate()
            .fold(0, |flags, (i, &(a, b))| {
                flags | (u8::from(owned(a) && owned(b)) << i)
            })
    }

    pub fn capacity(&self) -> u8 {
        let base = match self.airframe {
            1 => self.hull.saturating_add(1),
            2 => self.hull.saturating_sub(1).max(1),
            _ => self.hull,
        };
        (u32::from(base) + self.value(Bulkhead)).min(255) as u8
    }

    pub fn recharge(&self) -> u32 {
        let frames = self.dash * if self.airframe == 0 { 80 } else { 100 } / 100;
        (0..self.level(Slipstream))
            .fold(frames, |n, _| n * (100 - self.value(Slipstream)) / 100)
            .max(1)
    }

    pub fn cycle_time(&self, ticks: u32) -> u32 {
        (ticks * (100 - self.cycle_cut.min(75)) * (100 - self.value(FastCycle)) / 10000).max(6)
    }

    pub fn special_reload(&self) -> u32 {
        [5 * HZ, 5 * HZ, 48][self.weapon]
            * (100 - self.special_cut.min(75))
            * (100 - self.value(Capacitor))
            / 10000
    }

    pub fn power(&self) -> u32 {
        self.scaled([15, 86, 72][self.weapon])
    }

    pub fn scaled(&self, base: u32) -> u32 {
        (base * (100 + self.boost + self.spark * 3) + 50) / 100
    }

    pub fn hundredths(&self) -> u32 {
        let pct = 100 + self.boost + self.spark * 3 + self.value(Force);
        [15, 86, 72][self.weapon] * pct
    }

    pub fn spread(&self) -> i32 {
        1 + i32::from(self.twin) + self.level(Schism) as i32
    }

    pub fn enemy_speed(&self, speed: u32) -> u32 {
        (speed * (100 - self.slow.min(75)) * (100 - self.value(GravityWell)) / 10000).max(1)
    }
}

// Regular caches offer 5/10/15% Epic across the three approach missions.
// Airfields guarantee Rare and add 20 points to the Epic chance. Guardians
// can award Heroic directly. An Epic repeat always promotes to Heroic.
fn rarity(roll: u32, wave: u32, guardian: bool, airfield: bool, held: u8) -> u8 {
    if held >= 2 {
        return 3;
    }
    let stage = wave.clamp(1, 3);
    let tier = if guardian {
        match roll {
            0..20 => 3,
            20..55 => 2,
            _ => 1,
        }
    } else if roll < stage * 5 + if airfield { 20 } else { 0 } {
        2
    } else if airfield || roll < 20 + stage * 15 {
        1
    } else {
        0
    };
    tier.max(held)
}

impl Run {
    pub(super) fn patron_pool(&self, unit: u8) -> Vec<u8> {
        POOLS
            .iter()
            .flatten()
            .skip(usize::from(unit - 1) * 4)
            .take(4)
            .filter(|&&(boon, cap)| self.gear.level(boon) < cap)
            .map(|&(boon, _)| boon as u8)
            .collect()
    }

    pub(super) fn draft(&mut self) {
        self.status.phase = CHOICE;
        self.progress.midwave = 1;
        let sponsored = (1..=9).contains(&self.route) && self.drops.collected <= 2;
        let mut patron = if sponsored {
            self.patron_pool(self.route)
        } else {
            Vec::new()
        };
        // If a prior pick capped one of three remaining gifts, fill the
        // last slot from a different faction so a card never appears twice.
        let mut pools = POOLS;
        if patron.len() == 2 && self.route >= 7 {
            pools.swap(0, 2);
        }
        for (slot, pool) in self.status.choices.iter_mut().zip(pools) {
            if !patron.is_empty() {
                *slot = patron.swap_remove(self.rng.below(patron.len() as u32) as usize);
                continue;
            }
            let mut available = [0; 12];
            let mut n = 0;
            for (boon, cap) in pool {
                if self.gear.level(boon) < cap {
                    available[n] = boon as u8;
                    n += 1;
                }
            }
            if n > 1 {
                if let Some(i) = available[..n].iter().position(|id| id == slot) {
                    n -= 1;
                    available[i] = available[n];
                }
            }
            *slot = available[self.rng.below(n as u32) as usize];
        }
        for (i, id) in self.status.choices.into_iter().enumerate() {
            self.log.offers[i] = rarity(
                self.rng.below(100),
                self.status.wave,
                self.status.boss != 0 && self.hp == 0,
                self.drops.next == Next::Guardian,
                self.gear.rarities[id as usize],
            );
        }
        self.mission.offers = self
            .status
            .choices
            .map(|id| (self.gear.levels[id as usize] + 1).min(255) as u8);

        // Roll once per mixed cache, regardless of how many pairs qualify.
        // Replace a single slot after normal grades so Duo IDs never index gear.
        let eligible = self.gear.eligible_pairs() & !self.mission.links;
        if !sponsored && eligible != 0 && self.rng.below(12) == 0 {
            let mut pairs = eligible;
            for _ in 0..self.rng.below(eligible.count_ones()) {
                pairs &= pairs - 1;
            }
            let slot = self.rng.below(3) as usize;
            self.status.choices[slot] = FIRST_DUO + pairs.trailing_zeros() as u8;
            self.log.offers[slot] = 0;
            self.mission.offers[slot] = 1;
        }
    }

    pub(super) fn choose(&mut self, index: usize) {
        if self.status.phase != CHOICE || index >= 3 {
            return;
        }
        if self.progress.midwave == ROUTING {
            return self.enter(index);
        }
        let id = self.status.choices[index];
        let old_capacity = self.gear.value(Bulkhead);
        if let Some(pair) = duo_index(id) {
            let bit = 1 << pair;
            if self.gear.eligible_pairs() & !self.mission.links & bit == 0 {
                return;
            }
            self.mission.links |= bit;
        } else if (1..FIRST_DUO).contains(&id) {
            self.gear.levels[id as usize] += 1;
            self.gear.rarities[id as usize] = self.log.offers[index];
            self.log.rarities[id as usize] = self.log.offers[index];
            let rank = &mut self.progress.ranks[usize::from((id - 1) / 12)];
            *rank = rank.saturating_add(1);
        } else {
            return;
        }
        for p in &mut self.pilots {
            let gear = self.gear.for_pilot(p);
            if id == Bulkhead as u8 && p.hp > 0 {
                p.hp =
                    p.hp.saturating_add((gear.value(Bulkhead) - old_capacity) as u8)
                        .min(gear.capacity());
            }
            p.dash = p.dash.min(gear.recharge());
            p.special = p.special.min(gear.special_reload());
            p.shield = p.shield.max(12);
        }
        self.progress.midwave = 0;
        self.status.phase = PLAY;
        self.resume_reward();
        // Sector transitions clear combat effects, so install the seal afterwards.
        for p in self.pilots.iter().filter(|p| p.hp > 0) {
            self.bursts.push((p.pos, 0, 34, CACHE, id));
        }
    }
}
