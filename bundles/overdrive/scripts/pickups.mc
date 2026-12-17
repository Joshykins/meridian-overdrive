// A draft starts on contact. The last cache in an encounter gates the
// transition, even if an earlier checkpoint is still drifting through it.
import parent::*;

const MAX_DROPS: usize = 32;

enum Next [copy, debug, equal] {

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

struct Drops [default] {
    items: List<Drop>,
    cache: Option<Point>,
    cache_age: u8,
    pending: u8,
    next: Next,
    milestones: u8,
    collected: u8,
    last_kill: u32,
}

extend Drops {
    update advance() {
        self.cache_age = self.cache_age.saturating_add(1);
        for d in ~self.items {
            d.age = d.age.saturating_add(1);
        }
    }

    update spawn(kind: u8, pos: Point, value: u32) {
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

    query sprites(out: ~List<Sprite>, route: u8) {
        if let Some(p) = self.cache {
            var cache = p.sprite(CACHE, GOLD, 26, Angle::ZERO);
            if (self.collected < 2 && (1..=9).contains(@route))
                || (self.collected == 2 && route >= HULL_YARD)
            {
                cache.shield = route;
            }
            cache.strength = self.cache_age;
            out.push(cache);
        }
        for d in @self.items {
            let (tint, r) = match d.kind {
                RENOWN => (CYAN, 7),
                REPAIR => (0x74ffac, 20),
                _ => (WAKE_COLOR, 20),
            };
            var sprite = d.pos.sprite(d.kind, tint, r, Angle::ZERO);
            sprite.strength = d.age;
            out.push(sprite);
        }
    }
}

extend Run {
    update cache(next: Next) {
        if next != Next::Fight {
            self.drops.next = next;
            self.end_combat();
        }
        self.drops.pending += 1;
        self.present_cache();
    }

    update present_cache() {
        if self.drops.cache.is_none() && self.drops.pending != 0 {
            self.drops.pending -= 1;
            let lane = [600, 375, 825, 480, 720][(self.log.picks + self.log.missed) as usize % 5];
            self.drops.cache_age = 0;
            self.drops.cache = Some(Point::at(lane, 40));
        }
    }

    update resume_reward() {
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

    update depart() {
        match take(~self.drops.next) {
            Next::Fight => {}
            Next::Route => self.resume_route(),
            Next::Guardian => self.boss(self.status.wave as u8),
        }
    }

    update collect() {
        let extra = self.pickup_bonus();
        let repair = 1 + self.repair_bonus();
        var earned = 0;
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
        let Some(pos) = ~self.drops.cache else {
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

    update wake() {
        for (p, charges) in self.pilots.iter_mut().zip(~self.log.wakes) {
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

defaults Next { Next::Fight }
