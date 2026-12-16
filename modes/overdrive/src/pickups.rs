//! A draft starts on contact. The last cache in an encounter gates the
//! transition, even if an earlier checkpoint is still drifting through it.
use super::*;

pub(super) const MAX_DROPS: usize = 32;

#[derive(Default, PartialEq, Eq, Clone, Copy, Debug)]
pub(super) enum Next {
    #[default]
    Fight,
    Route,
    Guardian,
}

struct Drop {
    kind: u8,
    age: u8,
    pos: Point,
    value: u32,
}

#[derive(Default)]
pub(super) struct Drops {
    items: Vec<Drop>,
    pub cache: Option<Point>,
    cache_age: u8,
    pending: u8,
    pub next: Next,
    pub milestones: u8,
    pub collected: u8,
    pub last_kill: u32,
}

impl Drops {
    pub fn advance(&mut self) {
        self.cache_age = self.cache_age.saturating_add(1);
        for d in &mut self.items {
            d.age = d.age.saturating_add(1);
        }
    }

    pub fn spawn(&mut self, kind: u8, pos: Point, value: u32) {
        // Coalesce salvage in a busy frame. Never displace a boon cache.
        if self.items.len() >= MAX_DROPS {
            if kind == RENOWN {
                if let Some(d) = self.items.iter_mut().find(|d| d.kind == RENOWN) {
                    d.value = d.value.saturating_add(value);
                }
            }
            return;
        }
        self.items.push(Drop {
            kind,
            pos,
            value,
            age: 0,
        });
    }

    pub fn sprites(&self, out: &mut Vec<Sprite>, route: u8) {
        if let Some(p) = self.cache {
            let mut cache = p.sprite(CACHE, GOLD, 26, Angle::ZERO);
            if (self.collected < 2 && (1..=9).contains(&route))
                || (self.collected == 2 && route >= HULL_YARD)
            {
                cache.shield = route;
            }
            cache.strength = self.cache_age;
            out.push(cache);
        }
        for d in &self.items {
            let (tint, r) = match d.kind {
                RENOWN => (CYAN, 7),
                REPAIR => (0x74ffac, 20),
                _ => (WAKE_COLOR, 20),
            };
            let mut sprite = d.pos.sprite(d.kind, tint, r, Angle::ZERO);
            sprite.strength = d.age;
            out.push(sprite);
        }
    }
}

impl Run {
    pub(super) fn cache(&mut self, next: Next) {
        if next != Next::Fight {
            self.drops.next = next;
            self.end_combat();
        }
        self.drops.pending += 1;
        self.present_cache();
    }

    fn present_cache(&mut self) {
        if self.drops.cache.is_none() && self.drops.pending != 0 {
            self.drops.pending -= 1;
            let lane = [600, 375, 825, 480, 720][(self.log.picks + self.log.missed) as usize % 5];
            self.drops.cache_age = 0;
            self.drops.cache = Some(Point::at(lane, 40));
        }
    }

    pub(super) fn resume_reward(&mut self) {
        self.mastery();
        self.log.picks = self
            .progress
            .ranks
            .iter()
            .copied()
            .sum::<u8>()
            .saturating_add(self.mission.links.count_ones() as u8);
        self.present_cache();
        if self.drops.cache.is_some() {
            return;
        }
        if !self.practice && self.drops.next != Next::Fight {
            self.open_gates();
            return;
        }
        self.depart();
    }

    pub(super) fn depart(&mut self) {
        match std::mem::take(&mut self.drops.next) {
            Next::Fight => {}
            Next::Route => self.resume_route(),
            Next::Guardian => self.boss(self.status.wave as u8),
        }
    }

    pub(super) fn collect(&mut self) {
        let extra = self.pickup_bonus();
        let repair = 1 + self.repair_bonus();
        let mut earned = 0;
        self.drops.items.retain_mut(|d| {
            if d.kind == RENOWN {
                let target = self.pilots[0].pos;
                if d.pos.near(target, 22 + extra) {
                    earned += d.value;
                    return false;
                }
                d.pos = d
                    .pos
                    .offset(Point::vector(d.pos.bearing(target), 21 * UNIT));
                return true;
            }
            d.pos.1 += 3 * UNIT;
            for (i, p) in self.pilots.iter_mut().enumerate() {
                if p.hp == 0 || !p.pos.near(d.pos, 46 + extra) {
                    continue;
                }
                match d.kind {
                    REPAIR if p.hp < self.gear.for_pilot(p).capacity() => {
                        p.hp =
                            p.hp.saturating_add(repair)
                                .min(self.gear.for_pilot(p).capacity());
                    }
                    WAKE_DROP if self.log.wakes[i] < 2 => self.log.wakes[i] += 1,
                    _ => continue,
                }
                self.bursts.push((
                    p.pos,
                    if d.kind == REPAIR {
                        0x74ffac
                    } else {
                        WAKE_COLOR
                    },
                    18,
                    d.kind,
                    0,
                ));
                return false;
            }
            d.pos.1 < (HEIGHT + 20) * UNIT
        });
        if earned > 0 {
            self.reward(earned);
            if self.bursts.len() < 32 {
                self.bursts.push((self.pilots[0].pos, CYAN, 12, RENOWN, 0));
            }
        }
        let Some(pos) = &mut self.drops.cache else {
            return;
        };
        pos.1 += 5 * UNIT / 2;
        if self
            .pilots
            .iter()
            .any(|p| p.hp > 0 && p.pos.near(*pos, 60 + extra))
        {
            let contact = *pos;
            let sponsor = if self.drops.collected < 2 && self.route <= 9 {
                self.route
            } else {
                0
            };
            self.drops.cache = None;
            self.sector_reward();
            if self.status.phase == CHOICE {
                self.bursts
                    .insert(0, (contact, 0, 34, CACHE_OPEN_FX, sponsor));
            }
        } else if pos.1 > (HEIGHT + 26) * UNIT {
            self.drops.cache = None;
            self.log.missed += 1;
            self.drops.collected += 1;
            self.resume_reward();
        }
    }

    pub(super) fn wake(&mut self) {
        for (p, charges) in self.pilots.iter_mut().zip(&mut self.log.wakes) {
            if p.hp == 0 || p.input.value & WAKE == 0 || *charges == 0 || p.wake_cd != 0 {
                continue;
            }
            *charges -= 1;
            p.wake_cd = WAKE_COOLDOWN;
            self.bursts.push((p.pos, WAKE_COLOR, 30, WAKE_FX, 0));
            self.pulses
                .push(weapons::Pulse::new(p.pos, 1200, WAKE_COLOR));
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn drop_ages_are_independent_saturate_and_restart_for_queued_caches() {
        let mut r = Run::new(&ModeInput::default(), 0, false, 0);
        r.route = 5;
        r.cache(Next::Fight);
        r.cache(Next::Fight);
        r.drops.spawn(WAKE_DROP, Point::at(500, 90), 1);
        r.drops.advance();
        r.drops.spawn(REPAIR, Point::at(800, 160), 1);
        r.drops.spawn(RENOWN, Point::at(200, 90), 1);
        let mut out = vec![];
        r.drops.sprites(&mut out, r.route);
        assert_eq!(out[0].shield, 5);
        assert_eq!(
            out.iter()
                .map(|s| (s.kind, s.radius, s.strength))
                .collect::<Vec<_>>(),
            [
                (CACHE, 26, 1),
                (WAKE_DROP, 20, 1),
                (REPAIR, 20, 0),
                (RENOWN, 7, 0)
            ]
        );
        for _ in 0..300 {
            r.drops.advance();
        }
        out.clear();
        r.drops.sprites(&mut out, r.route);
        assert!(out.iter().all(|s| s.strength == 255));
        r.drops.cache = None;
        r.resume_reward();
        out.clear();
        r.drops.sprites(&mut out, r.route);
        assert_eq!((out[0].kind, out[0].strength), (CACHE, 0));
    }
}
