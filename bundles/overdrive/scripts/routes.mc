// The opening route uses a card. Later choices use the confirming pilot's
// position and a button tap from the same lockstep command as movement.
import parent::*;

extend Run {
    // Keep the cleared district under the ship until a pilot commits.
    // The station and objective rolls belong to the upcoming sector.
    query destination() -> (u32, u8, u8) {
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

    update open_gates() {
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

    query gates() -> callback Iterator<Item = (usize, Point)> {
        let single = matches(self.mission.offers[0], CORE | TURRET);
        (0..if single { 1 } else { 3 }).map(move |i| {
            (
                i,
                Point::at(if single { 600 } else { 220 + i as i32 * 380 }, 265),
            )
        })
    }

    update draw_gates() {
        let (wave, _, boss) = self.destination();
        for (i, pos) in self.gates() {
            var gate = pos.sprite(GATE, GOLD, GATE_RADIUS as u16, Angle(wave as u16));
            gate.shield = self.status.choices[i];
            gate.strength = self.mission.offers[i];
            gate.seat = boss;
            self.sprites.push(gate);
        }
    }

    update try_gate() {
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

    update plot() {
        if self.practice || self.status.wave > 3 {
            return;
        }
        self.roll_routes(self.deck.sector);
        self.progress.midwave = ROUTING;
        self.status.phase = CHOICE;
    }

    update roll_routes(sector: u8) {
        var patrons: List<_> = (1..=9)
            .filter(|@unit| self.patron_pool(unit).len() >= 3)
            .collect();
        // Two sponsored paths. A station trades its last draft for supplies.
        var choices = [0; 3];
        for slot in ~choices[..2] {
            if patrons.is_empty() {
                break;
            }
            *slot = patrons.swap_remove(self.rng.below(patrons.len() as u32) as usize);
        }
        choices[2] = [HULL_YARD, WAKE_DEPOT, REPAIR_BAY][sector as usize];
        let first = self.rng.below(3) as usize;
        self.mission.offers = array_by(|i| [PLANE, SHIP, STRUCTURE][(i + first) % 3]);
        self.status.choices = choices;
        self.log.offers = [0; 4];
        for (i, @unit) in choices[..2].iter().enumerate() {
            if unit != 0 {
                self.log.offers[i] = self
                    .patron_pool(unit)
                    .iter()
                    .fold(0, |mask, id| mask | (1 << ((id - 1) % 4)));
            }
        }
    }

    update enter(index: usize) {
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

    update sector_reward() {
        self.drops.collected += 1;
        if self.drops.collected == 3 && self.route >= HULL_YARD {
            self.stations += 1;
            match self.route {
                HULL_YARD => {
                    self.gear.hull += 1;
                    self.repair(1);
                }
                WAKE_DEPOT => {
                    for (p, n) in self.pilots.iter().zip(~self.log.wakes) {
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
