//! Moving batteries orbit each guardian. Losing a layer changes the
//! formation, firing origin, motion and pattern immediately, without a timer.
use super::*;

impl Run {
    pub(super) fn boss(&mut self, id: u8) {
        self.clear_field();
        self.objective(CORE, 1);
        self.status.boss = id;
        self.status.remaining = 0;
        self.deck.stages = if id == OBLIVION { 4 } else { 3 };
        self.deck.stage = 1;
        self.max_hp = [0, 22000, 23000, 31000, 12500, 68000][id as usize]
            * self.pilots.len() as u32
            * self.durability()
            / 100;
        self.hp = self.max_hp;
        self.core = Point::at(600, -190);
        self.orbit = Angle::ZERO;
        self.path_angle = Angle::ZERO;
    }

    pub(super) fn radius(&self) -> i32 {
        [0, 68, 82, 92, 69, 148][self.status.boss as usize]
    }

    pub(super) fn nodes(&self) -> u32 {
        [0, 2, 4, 3, 2, 5][self.status.boss as usize] + u32::from(self.deck.stage.saturating_sub(1))
    }

    pub(super) fn node(&self, i: u32) -> Point {
        let stage = u32::from(self.deck.stage);
        let a = self.orbit + Angle((i * 65536 / self.nodes()) as u16);
        let r = self.radius() + 37 + 12 * stage as i32;
        let mut delta = Point::vector(a, r * UNIT);
        match self.status.boss {
            1 | 4 => delta.1 /= 2,
            2 => delta.0 = delta.0 * 3 / 2,
            3 => delta.1 = delta.1 * 3 / 2,
            _ => {}
        }
        self.core.offset(delta)
    }

    pub(super) fn boss_pass(&mut self) {
        let id = u32::from(self.status.boss);
        let stage = 1 + (self.max_hp - self.hp) * u32::from(self.deck.stages) / self.max_hp;
        if stage > u32::from(self.deck.stage) {
            self.deck.stage = stage as u8;
            // Only the final transition breaks the entire pattern. Earlier
            // breaks cut a safe pocket at the core but preserve distant lanes.
            if self.deck.stage == self.deck.stages {
                self.hostile.clear();
            } else {
                self.hostile.retain(|b| !b.pos.near(self.core, 185));
            }
            self.bursts.push((self.core, ROSE, 18, 0, 0));
        }
        self.orbit = self.orbit + Angle((58 + 26 * stage) as u16);
        self.path_angle = self.path_angle + Angle((50 + 11 * id + stage * 12) as u16);
        let t = self.path_angle;
        let sin = |a: Angle, span: i64| ((a.sin().0 * span) >> 16) as i32;
        let (x, y) = match id {
            1 => (sin(t, 365), 180 + sin(t + t, 76)),
            2 => (sin(t, 230), 265 + sin(t + Angle(16384), 128)),
            3 => (sin(t + t, 283), 272 + sin(t, 109)),
            4 => (sin(t, 350), 211 + sin(t + t + t, 102)),
            _ => (sin(t, 302), 258 + sin(t + t, 54 + 15 * i64::from(stage))),
        };
        let enter = self.age.min(90) as i32;
        self.core = Point::at(600 + x * enter / 90, -190 + (190 + y) * enter / 90);
        let period = 540 - 32 * id - 26 * stage;
        let beat = self.age % period;
        self.status.remaining = if self.age >= period && beat < 60 {
            60 - beat
        } else {
            0
        };
        self.gap = (2 + (self.age / period * 3 + id) % 9) as u8;
        if self.age < period || !(60..=84).contains(&beat) || !beat.is_multiple_of(8) {
            return;
        }
        let speed = self.core_marks.speed(
            self.gear
                .enemy_speed((45 + id * 4 + stage * 3) * self.speed / 100),
        ) as i32;
        for i in 0u32..13 {
            if i.abs_diff(u32::from(self.gap)) <= 1 {
                continue;
            }
            if self.hostile.len() < MAX_HOSTILE {
                self.hostile.push(Shot::new(
                    Point::at(60 + i as i32 * 90, 0),
                    Angle(16384),
                    speed,
                    VIOLET,
                ));
            }
            if (stage >= 3 || id == 5) && i.is_multiple_of(2) && self.hostile.len() < MAX_HOSTILE {
                let right = beat.is_multiple_of(16);
                self.hostile.push(Shot::new(
                    Point::at(if right { WIDTH } else { 0 }, 55 + i as i32 * 54),
                    Angle(if right { 32768 } else { 0 }),
                    speed,
                    GOLD,
                ));
            }
        }
    }

    pub(super) fn fire(&mut self) {
        let phase = u32::from(self.deck.stage) - 1;
        let id = u32::from(self.status.boss);
        let tier = self.tier();
        // Tempest maintains a revolving spiral. Crownfall pauses between
        // pairs of broadside fans. Whiteout seeds lanes from above. Eclipse
        // fires a three-beat ambush from the flanks. Oblivion mixes them.
        let pattern = self
            .director
            .wave
            .as_ref()
            .map_or(self.pattern, |w| w.patterns[phase as usize] as u32);
        let period = if pattern == 0 {
            match id {
                1 => 40 - phase * 5,
                2 => 28 - phase * 3,
                3 => 36 - phase * 4,
                4 => 17 - phase * 2,
                _ => 34 - phase * 4,
            }
        } else {
            46 - tier * 3 - phase * 4
        };
        if self.age < 105 || self.status.remaining > 0 || !self.age.is_multiple_of(period) {
            return;
        }
        let salvo = self.age / period;
        if pattern == 0 && ((id == 2 && salvo % 3 == 2) || (id == 4 && salvo % 7 >= 3)) {
            return;
        }
        let count = (14 + tier * 3 + phase * 4) * self.shot_density() / 100;
        let speed = self.core_marks.speed(
            self.gear
                .enemy_speed((38 + tier * 5 + phase * 5) * self.speed / 100),
        ) as i32;
        let target = self
            .pilots
            .iter()
            .cycle()
            .skip(salvo as usize % self.pilots.len())
            .find(|p| p.hp > 0)
            .unwrap()
            .pos;
        let pattern = if pattern > 0 {
            pattern
        } else {
            // Each row is a guardian's attack sequence.
            [
                [1, 3, 7, 0],
                [2, 4, 8, 0],
                [9, 3, 9, 0],
                [4, 10, 10, 0],
                [5, 3, 4, 6],
            ][id as usize - 1][phase as usize]
        };
        let spin = Angle(salvo.wrapping_mul(1067) as u16);
        for i in 0..count {
            if self.hostile.len() >= MAX_HOSTILE {
                break;
            }
            let a = Angle((i * 65536 / count) as u16);
            let from = if pattern == 9 {
                Point::at(
                    ((i * WIDTH as u32 / count + salvo * 23) % WIDTH as u32) as i32,
                    0,
                )
            } else if pattern == 10 {
                Point::at(
                    if salvo.is_multiple_of(2) {
                        20
                    } else {
                        WIDTH - 20
                    },
                    112 + ((salvo % 3) as i32 * 95),
                )
            } else if pattern == 8 {
                self.node(if i.is_multiple_of(2) {
                    0
                } else {
                    self.nodes() / 2
                })
            } else if pattern >= 4 || (phase > 0 && salvo.is_multiple_of(3)) {
                self.node((salvo + if pattern >= 4 { i } else { 0 }) % self.nodes())
            } else {
                self.core
            };
            let aim = from.bearing(target);
            let fan = (i * 28000 / (count - 1)) as i32 - 14000;
            let (angle, rate, color) = match pattern {
                1 => (a + spin, speed, ROSE),
                2 => (aim + Angle(fan as u16), speed + 6, GOLD),
                3 => (
                    a + spin,
                    speed + (Angle(a.0.wrapping_mul(5)).cos().0 * speed as i64 / 196608) as i32,
                    VIOLET,
                ),
                4 => (aim + Angle((fan / 2) as u16), speed + 10, ROSE),
                5 => (a + Angle(0u16.wrapping_sub(spin.0)), speed, VIOLET),
                7 => (
                    a + if i.is_multiple_of(2) {
                        spin
                    } else {
                        Angle(0u16.wrapping_sub(spin.0))
                    },
                    speed,
                    ROSE,
                ),
                8 => (aim + Angle((fan * 2 / 3) as u16), speed + 8, GOLD),
                9 => (
                    Angle(if salvo.is_multiple_of(2) {
                        14800
                    } else {
                        17968
                    }),
                    speed + (i % 3) as i32 * 5,
                    VIOLET,
                ),
                10 => (aim + Angle((fan / 3) as u16), speed + 15, ROSE),
                _ if i % 2 == 0 => (a + spin, speed + 9, GOLD),
                _ => (aim + Angle(fan as u16), speed, ROSE),
            };
            if !from.near(target, 95) {
                self.hostile.push(Shot::new(from, angle, rate, color));
            }
        }
    }
}
