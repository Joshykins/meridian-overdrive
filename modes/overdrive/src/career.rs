//! Lifetime renown and its debit stay separate. A carried artifact learns from
//! completed encounters, independently of how much renown the pilot collects.
use super::*;

#[cfg(test)]
mod tests;

const KEYS: [&str; 8] = [
    "hull", "drive", "power", "rescue", "loader", "reactor", "tractor", "patch",
];
const RELICS: [&str; 8] = [
    "spark", "shell", "vane", "lens", "aegis", "ledger", "coil", "talon",
];
const STARTERS: u8 = 0b11;
const MAX_XP: u32 = ATTUNEMENT[4];

fn price(i: usize, rank: u8, base: u32) -> u32 {
    if rank >= REFIT_CAPS[i] {
        return 0;
    }
    let n = u32::from(rank);
    base * (n + 1) + 50 * n * n.saturating_sub(1)
}

// Keep existing ranks and partial progress, even though rank lengths now vary.
fn legacy_clears(xp: u32) -> u32 {
    let i = (xp / 500) as usize;
    if i >= ATTUNEMENT.len() - 1 {
        return MAX_XP;
    }
    ATTUNEMENT[i] + (ATTUNEMENT[i + 1] - ATTUNEMENT[i]) * (xp % 500) / 500
}

impl Run {
    pub(super) fn load_career(&mut self, bank: &Bank) -> HostResult<()> {
        let read = |k| bank.get(k).map(|x| x.clamp(0, i64::from(u32::MAX)) as u32);
        let earned = self.progress.renown;
        self.deck.balance = earned.saturating_sub(read("spent")?);
        self.deck.cleared = bank.flag("clear")?.into();
        // Zero is exclusive to pre-encounter saves. Commit the marker in the
        // same checkpoint as the converted counts, before any run is started.
        let artifacts = read("artifacts")?;
        self.log.artifacts = artifacts.min(255) as u8 | STARTERS;
        if self.deck.cleared != 0 {
            // A previous Caldera clear also proves a sector and the earlier
            // guardians were beaten. Graze and pair challenges still require proof.
            self.log.artifacts |= (1 << 2) | (1 << 4) | (1 << 6) | (1 << 7);
        }
        for (i, key) in RELICS.into_iter().enumerate() {
            let xp = read(key)?;
            self.log.experience[i] = if artifacts == 0 && i < 2 {
                legacy_clears(xp)
            } else {
                xp.min(MAX_XP)
            };
        }
        let equipped = read("artifact")?;
        self.deck.artifact = if equipped < 8 && self.log.artifacts & (1 << equipped) != 0 {
            equipped as u8
        } else {
            0
        };
        let refit = bank.flag("refit")?;
        if refit {
            for (i, key) in KEYS.into_iter().enumerate() {
                self.log.ranks[i] = read(key)?.min(u32::from(REFIT_CAPS[i])) as u8;
            }
        } else {
            // Grandfather threshold bonuses only for pre-purchase careers.
            self.log.ranks[..4].copy_from_slice(&[25, 75, 150, 400].map(|n| u8::from(earned >= n)));
        }
        self.status.phase = REFIT;
        self.fit();
        if !refit || artifacts == 0 {
            self.save_deck(bank)?;
        }
        Ok(())
    }

    pub(super) fn save_deck(&self, bank: &Bank) -> HostResult<()> {
        for (key, rank) in KEYS.into_iter().zip(self.log.ranks) {
            bank.set(key, rank.into())?;
        }
        bank.set(
            "spent",
            self.progress
                .renown
                .saturating_sub(self.deck.balance)
                .into(),
        )?;
        bank.set("artifact", self.deck.artifact.into())?;
        bank.set_flag("refit", true)?;
        self.save_progress(bank)
    }

    pub(super) fn save_progress(&self, bank: &Bank) -> HostResult<()> {
        bank.set("renown", self.progress.renown.into())?;
        for (key, xp) in RELICS.into_iter().zip(self.log.experience) {
            bank.set(key, xp.into())?;
        }
        bank.set("artifacts", self.log.artifacts.into())?;
        bank.save()
    }

    pub(super) fn fit(&mut self) {
        for (i, rank) in self.log.ranks.into_iter().enumerate() {
            let cost = self
                .director
                .design
                .as_deref()
                .map_or([35, 80, 120, 500, 115, 135, 65, 170][i], |d| {
                    u32::from(d.costs[i])
                });
            self.log.costs[i] = price(i, rank, cost);
        }
        self.deck.costs.copy_from_slice(&self.log.costs[..4]);
        self.deck.ranks.copy_from_slice(&self.log.ranks[..4]);
        let [hull, drive, power, rescue] = self.deck.ranks;
        self.gear.hull = BASE_HULL + hull;
        self.gear.dash = 120 - u32::from(drive) * 10;
        self.gear.boost = u32::from(power) * 5;
        self.gear.rescue_hull = 2 + u32::from(rescue);
        self.revives = [rescue != 0; 4];
        self.attune();
        for p in &mut self.pilots {
            p.hp = self.gear.for_pilot(p).capacity();
        }
    }

    fn attune(&mut self) {
        self.deck
            .experience
            .copy_from_slice(&self.log.experience[..2]);
        let i = usize::from(self.deck.artifact);
        let rank = attunement(self.log.experience[i]);
        let active = |slot| if i == slot { rank } else { 0 };
        self.gear.spark = active(0);
        self.gear.shell = active(1);
        self.gear.agility = 4 * active(2);
        self.gear.slow = 3 * active(3);
        self.gear.protection = 12 * active(4);
        self.gear.special_cut = 5 * u32::from(self.log.ranks[5]) + 6 * active(6);
        self.gear.cycle_cut = 5 * u32::from(self.log.ranks[4]) + 5 * active(7);
    }

    pub(super) fn pickup_bonus(&self) -> i32 {
        12 * i32::from(self.log.ranks[6])
    }

    pub(super) fn repair_bonus(&self) -> u8 {
        self.log.ranks[7]
    }

    pub(super) fn refit(&mut self, action: i64) -> bool {
        if self.status.phase != REFIT || self.practice || self.pilots.len() != 1 {
            return false;
        }
        if let Some(i) = REFIT_ACTIONS.iter().position(|&id| id == action) {
            let cost = self.log.costs[i];
            if cost == 0 || self.deck.balance < cost {
                return false;
            }
            self.deck.balance -= cost;
            self.log.ranks[i] += 1;
        } else if let Some(i) = ARTIFACT_ACTIONS.iter().position(|&id| id == action) {
            if (self.log.artifacts | STARTERS) & (1 << i) == 0 {
                return false;
            }
            self.deck.artifact = i as u8;
        } else if (PRESSURE..LAUNCH).contains(&action) && self.deck.cleared != 0 {
            self.deck.pressure ^= 1 << (action - PRESSURE);
        } else if action == LAUNCH {
            let flags = self.deck.pressure;
            if flags & 1 != 0 {
                self.speed = 120;
            }
            if flags & 2 != 0 {
                self.density = 135;
            }
            if flags & 4 != 0 {
                self.traffic = 140;
            }
            self.log.start_xp = self.log.experience[usize::from(self.deck.artifact)];
            self.begin();
            self.plot();
            return false;
        } else {
            return false;
        }
        self.fit();
        true
    }

    pub(super) fn reward(&mut self, amount: u32) {
        if self.practice || self.pilots.len() != 1 {
            return;
        }
        let before = self.progress.renown;
        self.progress.renown = before.saturating_add(amount);
        let gained = self.progress.renown - before;
        self.deck.balance = self.deck.balance.saturating_add(gained);
        self.log.earned = self.log.earned.saturating_add(gained);
    }

    pub(super) fn encounter_cleared(&mut self) {
        if self.practice || self.pilots.len() != 1 {
            return;
        }
        let previous = self.log.artifacts | STARTERS;
        self.log.artifacts = previous | (1 << 2);
        for (i, achieved) in [
            (3, self.status.grazes >= 25),
            (4, self.status.boss == 1),
            (5, self.mission.links.count_ones() >= 2),
            (6, self.status.boss == campaign::INTERCEPTOR),
            (7, self.status.boss == OBLIVION),
        ] {
            if achieved {
                self.log.artifacts |= 1 << i;
            }
        }
        self.log.new_artifacts |= self.log.artifacts & !previous;
        let i = usize::from(self.deck.artifact);
        if i == 5 {
            self.reward(8 * attunement(self.log.experience[i]));
        }
        self.log.experience[i] = (self.log.experience[i] + 1).min(MAX_XP);
        self.attune();
    }
}
