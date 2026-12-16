//! The opening route uses a card. Later choices use the confirming pilot's
//! position and a button tap from the same lockstep command as movement.
use super::*;

impl Run {
    // Keep the cleared district under the ship until a pilot commits.
    // The station and objective rolls belong to the upcoming sector.
    fn destination(&self) -> (u32, u8, u8) {
        if self.drops.next == Next::Guardian {
            return (self.status.wave, 3, self.status.wave as u8);
        }
        if self.deck.intermission != 0 {
            let wave = self.status.wave + 1;
            return (wave, 0, if wave == 4 { OBLIVION } else { 0 });
        }
        let sector = self.deck.sector + u8::from(self.status.boss != campaign::INTERCEPTOR);
        let boss = if self.status.wave == 2 && sector == 2 && self.status.boss == 0 {
            campaign::INTERCEPTOR
        } else {
            0
        };
        (self.status.wave, sector, boss)
    }

    pub(super) fn open_gates(&mut self) {
        let (_, sector, boss) = self.destination();
        if sector < 3 && boss == 0 {
            self.roll_routes(sector);
        } else {
            self.status.choices = [0; 3];
            self.mission.offers = [if boss == 0 { TURRET } else { CORE }; 3];
        }
        self.progress.midwave = EXITING;
        self.status.phase = PLAY;
    }

    fn gates(&self) -> impl Iterator<Item = (usize, Point)> {
        let single = matches!(self.mission.offers[0], CORE | TURRET);
        (0..if single { 1 } else { 3 }).map(move |i| {
            (
                i,
                Point::at(if single { 600 } else { 220 + i as i32 * 380 }, 265),
            )
        })
    }

    pub(super) fn draw_gates(&mut self) {
        let (wave, _, boss) = self.destination();
        for (i, pos) in self.gates() {
            let mut gate = pos.sprite(GATE, GOLD, GATE_RADIUS as u16, Angle(wave as u16));
            gate.shield = self.status.choices[i];
            gate.strength = self.mission.offers[i];
            gate.seat = boss;
            self.sprites.push(gate);
        }
    }

    pub(super) fn try_gate(&mut self) {
        // Stable seat order resolves simultaneous co-op confirmations.
        let Some((index, gate)) = self
            .pilots
            .iter()
            .filter(|p| p.hp != 0 && p.input.value & ENTER_GATE != 0)
            .find_map(|p| {
                self.gates().find(|(_, gate)| {
                    Point::at(p.pos.0 / UNIT, p.pos.1 / UNIT).near(*gate, GATE_RADIUS)
                })
            })
        else {
            return;
        };
        self.warp_to(index, gate, false);
    }

    pub(super) fn plot(&mut self) {
        if self.practice || self.status.wave > 3 {
            return;
        }
        self.roll_routes(self.deck.sector);
        self.progress.midwave = ROUTING;
        self.status.phase = CHOICE;
    }

    fn roll_routes(&mut self, sector: u8) {
        let mut patrons: Vec<_> = (1..=9)
            .filter(|&unit| self.patron_pool(unit).len() >= 3)
            .collect();
        // Two sponsored paths. A station trades its last draft for supplies.
        let mut choices = [0; 3];
        for slot in &mut choices[..2] {
            if patrons.is_empty() {
                break;
            }
            *slot = patrons.swap_remove(self.rng.below(patrons.len() as u32) as usize);
        }
        choices[2] = [HULL_YARD, WAKE_DEPOT, REPAIR_BAY][sector as usize];
        let first = self.rng.below(3) as usize;
        self.mission.offers = std::array::from_fn(|i| [PLANE, SHIP, STRUCTURE][(i + first) % 3]);
        self.status.choices = choices;
        self.log.offers = [0; 4];
        for (i, &unit) in choices[..2].iter().enumerate() {
            if unit != 0 {
                self.log.offers[i] = self
                    .patron_pool(unit)
                    .iter()
                    .fold(0, |mask, id| mask | (1 << ((id - 1) % 4)));
            }
        }
    }

    pub(super) fn enter(&mut self, index: usize) {
        if self.progress.midwave == ROUTING {
            self.warp_to(index, Point::at(600, 315), true);
        }
        let reward = self.status.choices[index];
        let target = self.mission.offers[index];
        let goal = self.director.design.as_deref().map_or_else(
            || sector_goal(self.status.wave, target),
            |d| {
                let index = match target {
                    PLANE => 0,
                    SHIP => 1,
                    _ => 2,
                };
                d.goals[index][self.status.wave.clamp(1, 3) as usize - 1]
            },
        );
        self.objective(target, goal);
        self.route = reward;
        self.progress.midwave = 0;
        self.status.phase = PLAY;
        self.status.choices = [0; 3];
    }

    pub(super) fn sector_reward(&mut self) {
        self.drops.collected += 1;
        if self.drops.collected == 3 && self.route >= HULL_YARD {
            self.stations += 1;
            match self.route {
                HULL_YARD => {
                    self.gear.hull += 1;
                    self.repair(1);
                }
                WAKE_DEPOT => {
                    for (p, n) in self.pilots.iter().zip(&mut self.log.wakes) {
                        if p.hp > 0 {
                            *n = (*n + 1).min(2);
                        }
                    }
                }
                _ => {
                    self.repair(2);
                }
            }
            let (kind, tint) = match self.route {
                WAKE_DEPOT => (WAKE_DROP, WAKE_COLOR),
                HULL_YARD => (CACHE, GOLD),
                _ => (REPAIR, 0x74ffac),
            };
            self.resume_reward();
            for p in self.pilots.iter().filter(|p| p.hp > 0) {
                self.bursts.push((p.pos, tint, 18, kind, 0));
            }
        } else {
            self.draft();
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn finish_warp(r: &mut Run) {
        for _ in 0..WARP_END {
            if r.warp.is_none() {
                return;
            }
            r.step();
        }
        assert!(r.warp.is_none());
    }

    fn launch(seed: i64) -> Run {
        let mut r = Run::new(&ModeInput::default(), 0, false, 0);
        r.tune("seed", seed);
        r.status.phase = REFIT;
        r.refit(LAUNCH);
        r
    }

    #[test]
    fn preview_matches_fight_and_giver_even_when_slot_and_faction_differ() {
        for seed in 0..80 {
            let mut r = launch(seed);
            assert_eq!((r.status.phase, r.progress.midwave), (CHOICE, ROUTING));
            assert_ne!(r.status.choices[0], r.status.choices[1]);
            let mut targets = r.mission.offers;
            targets.sort_unstable();
            assert_eq!(targets, [STRUCTURE, SHIP, PLANE]);
            let slot = seed as usize % 2;
            let unit = r.status.choices[slot];
            assert_eq!(r.log.offers[slot], 0b1111);
            let target = r.mission.offers[slot];
            r.choose(slot);
            finish_warp(&mut r);
            assert_eq!(r.status.phase, PLAY);
            assert_eq!(r.log.picks, 0);
            assert_eq!(
                (r.mission.target, r.mission.goal),
                (target, sector_goal(1, target))
            );
            for i in 0..2 {
                r.sector_reward();
                let mut ids = r.status.choices;
                ids.sort_unstable();
                assert!(ids.windows(2).all(|w| w[0] < w[1]));
                assert!(ids.iter().all(|&id| (id - 1) / 4 == unit - 1));
                r.choose(i);
            }
            assert_eq!(r.progress.ranks[usize::from((unit - 1) / 3)], 2);
            r.sector_reward();
            assert_eq!(r.status.choices.map(|id| (id - 1) / 12), [0, 1, 2]);
        }
    }

    #[test]
    fn supplies_replace_only_the_final_cache_and_can_be_missed() {
        for sector in 0..3 {
            for collect in [true, false] {
                let mut r = launch(90);
                r.deck.sector = sector;
                r.plot();
                r.choose(2);
                finish_warp(&mut r);
                r.pilots[0].hp = 1;
                r.mission.done = r.mission.goal;
                r.resolve();
                for _ in 0..2 {
                    r.pilots[0].pos = r.drops.cache.unwrap();
                    r.collect();
                    assert_eq!(r.status.phase, CHOICE);
                    r.choose(1);
                }
                if collect {
                    r.pilots[0].pos = r.drops.cache.unwrap();
                } else {
                    r.pilots[0].pos = Point::at(10, 10);
                    r.drops.cache = Some(Point::at(700, HEIGHT + 30));
                }
                r.collect();
                assert_eq!(r.log.picks, 2);
                assert_eq!(r.log.missed, u8::from(!collect));
                assert_eq!(
                    r.gear.capacity(),
                    BASE_HULL + u8::from(collect && sector == 0)
                );
                assert_eq!(r.log.wakes[0], u8::from(collect && sector == 1));
                assert_eq!(
                    r.pilots[0].hp,
                    if collect {
                        [2, 1, 3][sector as usize]
                    } else {
                        1
                    }
                );
                assert_eq!(r.progress.midwave, EXITING);
                assert_eq!(r.deck.sector, sector);
                r.pilots[0].pos = Point::at(600, 265);
                r.pilots[0].input.value = ENTER_GATE;
                r.step();
                finish_warp(&mut r);
                assert_eq!(r.deck.sector, sector + 1);
            }
        }
    }

    #[test]
    fn moving_to_the_next_district_does_not_refill_the_ship() {
        let mut r = launch(27);
        r.choose(0);
        finish_warp(&mut r);
        r.boss(1);
        r.pilots[0].hp = 1;
        r.hp = 0;
        r.resolve();
        for _ in 0..CLEAR_TICKS {
            r.step();
        }
        assert_eq!(r.deck.repaired, 2);
        r.pilots[0].pos = r.drops.cache.unwrap();
        r.collect();
        r.choose(1);
        assert_eq!((r.status.wave, r.progress.midwave), (1, EXITING));
        r.pilots[0].pos = Point::at(600, 265);
        r.pilots[0].input.value = ENTER_GATE;
        r.step();
        finish_warp(&mut r);
        assert_eq!((r.status.wave, r.progress.midwave), (2, 0));
        assert_eq!(r.pilots[0].hp, 3);
    }
}
