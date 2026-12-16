//! Flying columns over a scrolling route. At the stronghold, stop the
//! terrain and the emplacements together until the last hangar falls.
use super::*;

#[derive(Clone, Copy)]
enum Formation {
    Airfield,
    Battery,
    Convoy,
    Delta,
    Pincer,
    Flotilla,
}
use Formation::*;

const COLUMN: [Formation; 6] = [Delta, Battery, Pincer, Convoy, Airfield, Flotilla];

pub(super) const CONTACT: i32 = 17;
const MAX_ENEMIES: usize = 52;
// Each aircraft can carry an additional collision ring, each pilot a guard.
const _: () = assert!(
    MAX_HOSTILE + MAX_FRIENDLY + MAX_ENEMIES * 3 + 64 + 4 * 10 + 12 + 48 + pickups::MAX_DROPS
        < MAX_SPRITES
);

pub(super) struct Enemy {
    pub marks: marks::Marks,
    pub id: u8,
    pub kind: u8,
    pub pos: Point,
    pub hp: u32,
    pub max_hp: u32,
    pub radius: i32,
    faction: u8,
    angle: Angle,
    age: u32,
    drift: i32,
}

impl Enemy {
    pub fn aim_point(&self, from: Point, weapon: usize, tier: u32) -> Point {
        if weapon != 1 || self.kind != PLANE {
            return self.pos;
        }
        let frames = self.pos.distance2(from).isqrt() / (34 * UNIT);
        let dx =
            self.drift + ((Angle(self.age.wrapping_mul(460) as u16).cos().0 * 29) >> 16) as i32;
        self.pos
            .offset(Point(dx * frames, (5 + tier as i32) * UNIT * frames))
    }

    pub fn sprite(&self, target: u8) -> Sprite {
        let tint = if self.kind == target { GOLD } else { ROSE };
        let mut s = self
            .pos
            .sprite(self.kind, tint, self.radius as u16, self.angle);
        s.seat = self.id;
        s.shield = self.faction;
        s.strength = (self.hp * 100 / self.max_hp) as u8;
        s
    }

    fn advance(
        &mut self,
        pilots: &[Pilot],
        shots: &mut Vec<Shot>,
        tier: u32,
        density: u32,
        speed: u32,
        holding: bool,
    ) {
        self.age += 1;
        let dy = match self.kind {
            PLANE => (5 + tier as i32) * UNIT,
            SHIP => 2 * UNIT + 6,
            _ if holding => 0,
            _ => GROUND_STEP * UNIT,
        };
        if self.kind == PLANE {
            let bank = Angle(self.age.wrapping_mul(460) as u16);
            let dx = self.drift + ((bank.cos().0 * 29) >> 16) as i32;
            self.pos.0 += dx;
            self.angle = Point::default().bearing(Point(dx, dy));
        }
        self.pos.1 += dy;
        let target = pilots
            .iter()
            .filter(|p| p.hp > 0)
            .min_by_key(|p| self.pos.distance2(p.pos))
            .unwrap()
            .pos;
        let aim = self.pos.bearing(target);
        if self.kind == TURRET {
            self.angle = aim;
        }
        let (period, count, tint) = match self.kind {
            PLANE => (98, 3 + tier / 3, ROSE),
            SHIP => (105, 4 + tier, VIOLET),
            TURRET => (78, 3 + tier, GOLD),
            BASE => (110, 12 + 4 * tier, ROSE),
            _ => return,
        };
        if !(40 * UNIT..615 * UNIT).contains(&self.pos.1)
            || !(self.age + u32::from(self.id) * 11).is_multiple_of(period - 9 * tier)
            || pilots.iter().any(|p| p.hp > 0 && self.pos.near(p.pos, 115))
        {
            return;
        }
        let count = ((count * density + 50) / 100).max(1);
        for i in 0..count {
            if shots.len() >= MAX_HOSTILE {
                break;
            }
            let offset = if self.kind == BASE {
                (i * 65536 / count) as i32
            } else {
                ((2 * i + 1) as i32 - count as i32) * 850
            };
            shots.push(Shot::new(
                self.pos,
                aim + Angle(offset as u16),
                self.marks.speed(speed) as i32,
                tint,
            ));
        }
    }
}

impl Run {
    pub(super) fn durability(&self) -> u32 {
        [100, 115, 125, 135][self.status.wave as usize - 1]
    }

    pub(super) fn shot_density(&self) -> u32 {
        self.density * [100, 120, 135, 145][self.status.wave as usize - 1] / 100
    }

    fn district_faction(&self) -> u8 {
        // Reef, Mesa, Glacier, Caldera.
        [0, 2, 1, 1][self.status.wave as usize - 1]
    }

    fn spawn(&mut self, kind: u8, x: i32, y: i32, drift: i32, faction: u8) {
        if self.enemies.len() >= MAX_ENEMIES {
            return;
        }
        let tier = self.tier();
        let (radius, hp) = match kind {
            BASE => (90, 1600 + tier * 320),
            TURRET => (32, 120 + tier * 35),
            SHIP => (50, 62 + tier * 5),
            STRUCTURE => (32, 40 + tier * 9),
            _ => (24, 10 + tier * 3),
        };
        let hp = hp * (1 + self.pilots.len() as u32) * self.durability() / 200;
        // Do not recycle a live unit's renderer slot, including stationary
        // defenders. A newly occupied slot has never been hit by a live bolt.
        while self.enemies.iter().any(|e| e.id == self.next_id) {
            self.next_id = (self.next_id + 1) % 64;
        }
        let id = self.next_id;
        self.next_id = (id + 1) % 64;
        for b in &mut self.friendly {
            b.struck &= !(1_u64 << id);
        }
        self.enemies.push(Enemy {
            marks: marks::Marks::default(),
            id,
            kind,
            pos: Point::at(x, y),
            hp,
            max_hp: hp,
            radius,
            faction,
            angle: Angle(16384),
            age: 0,
            drift,
        });
    }

    pub(super) fn formation(&mut self, group: u32) {
        // Replenish missed objective groups every other pass.
        let formation = match (self.mission.target, group % 2) {
            (SHIP, 1) => Flotilla,
            (STRUCTURE, 1) => Battery,
            _ => COLUMN[group as usize % COLUMN.len()],
        };
        // Retain objective reinforcements even for a hand-picked column.
        let formation = if group % 2 == 0 {
            self.director
                .wave
                .as_ref()
                .and_then(|w| (w.formation as usize).checked_sub(1))
                .map_or(formation, |i| COLUMN[i])
        } else {
            formation
        };
        self.spawn_column(formation);
    }
    pub(super) fn scripted_formation(&mut self, group: u32) {
        if let Some(&formation) = group.checked_sub(1).and_then(|i| COLUMN.get(i as usize)) {
            self.spawn_column(formation);
        } else {
            self.formation(self.age / 120);
        }
    }
    fn spawn_column(&mut self, formation: Formation) {
        let faction = self.district_faction();
        let side = if self.rng.below(2) == 0 { 1 } else { -1 };
        let lane = 180 + self.rng.below(110) as i32;
        // Keep the entire silhouette above the viewport, including wide hangars.
        let top = if matches!(formation, Airfield) {
            -206
        } else {
            -92
        };
        let mut add = |kind, dx, dy, drift| {
            self.spawn(kind, 600 + side * dx, top + dy, side * drift, faction)
        };
        match formation {
            Airfield => {
                add(BASE, lane, 0, 0);
                add(STRUCTURE, lane + 145, 16, 0);
                add(TURRET, lane - 145, 10, 0);
            }
            Battery => {
                add(TURRET, lane + 115, 0, 0);
                add(STRUCTURE, lane, -70, 0);
                add(STRUCTURE, -lane, -70, 0);
                add(TURRET, -lane - 115, 0, 0);
            }
            Convoy => {
                add(SHIP, lane, 0, 0);
                add(PLANE, lane - 135, -60, -16);
                add(PLANE, lane + 135, -60, 10);
            }
            Delta => {
                add(PLANE, lane, 0, -22);
                add(PLANE, lane - 110, -70, -22);
                add(PLANE, lane + 110, -70, -22);
            }
            Pincer => {
                for sign in [-1, 1] {
                    add(PLANE, sign * 450, 0, -sign * 55);
                    add(PLANE, sign * 320, -75, -sign * 55);
                }
            }
            Flotilla => {
                add(SHIP, lane, -85, 0);
                add(SHIP, -lane, -85, 0);
                add(SHIP, 0, 0, 0);
            }
        }
    }

    // Pairs follow the same curves at a fixed interval. Each flight changes
    // the lanes and the crossing angle, leaving breaks between columns.
    fn stream(&mut self, t: u32) {
        let tier = self.tier();
        let spacing = ((15 - tier * 3).max(8) * 100 / self.traffic).max(1);
        let length = 6 + tier;
        let period = spacing * length + if self.status.boss > 0 { 135 } else { 36 };
        let beat = t % period;
        if beat >= length * spacing || !beat.is_multiple_of(spacing) {
            return;
        }
        let pass = t / period + 6;
        let i = (beat / spacing) as i32;
        let (lane, drift) = match pass % 4 {
            0 => (464, -82),
            1 => (105 + i * 34, 22),
            2 => (375 - i * 26, -37),
            _ => (220, 0),
        };
        for side in [-1, 1] {
            self.spawn(
                PLANE,
                600 + side * lane,
                -26,
                side * drift,
                self.district_faction(),
            );
        }
    }

    pub(super) fn stronghold(&mut self) {
        self.clear_field();
        // Enter the district hardstand on every approach, even after a missed pass.
        self.mission.scroll = 675;
        let tier = self.status.wave as i32 - 1;
        self.objective(TURRET, (tier + 2) as u8);
        for i in 0..=tier {
            self.spawn(
                BASE,
                600 + (2 * i - tier) * 182,
                -180,
                0,
                self.district_faction(),
            );
        }
        for i in 0..=tier + 1 {
            self.spawn(
                TURRET,
                600 + (2 * i - tier - 1) * 145,
                -42,
                0,
                self.district_faction(),
            );
        }
        for x in [91, 1109] {
            self.spawn(STRUCTURE, x, -130, 0, self.district_faction());
        }
    }

    // During salvage the remaining squadron stays in the world, disarmed.
    // Surface installations follow the terrain until the pilot takes a gate.
    pub(super) fn withdraw(&mut self) {
        if self.mission.holding == 0 {
            self.mission.scroll = self.mission.scroll.wrapping_add(1);
        }
        let ground = if self.mission.holding == 0 {
            GROUND_STEP * UNIT
        } else {
            0
        };
        self.enemies.retain_mut(|e| {
            match e.kind {
                PLANE => e.pos = e.pos.offset(Point::vector(e.angle, 9 * UNIT)),
                SHIP => e.pos.1 += 3 * UNIT,
                _ => e.pos.1 += ground,
            }
            e.pos.1 < (HEIGHT + e.radius) * UNIT
                && (-100 * UNIT..(WIDTH + 100) * UNIT).contains(&e.pos.0)
        });
    }

    pub(super) fn formations(&mut self) {
        let t = self.age - 1;
        let tier = self.tier();
        if matches!(self.mission.target, PLANE | SHIP | STRUCTURE) {
            let period = self
                .director
                .wave
                .as_ref()
                .map_or(145 - tier.min(3) * 25, |w| u32::from(w.interval));
            if t.is_multiple_of(period) {
                self.formation(t / period);
            }
        }
        // Let a first-time pilot see the opening group before the crossfire.
        if self.status.wave > 1 || t >= 150 || self.status.boss != 0 {
            self.stream(t);
        }
        let hold =
            self.status.boss != 0 || matches!(self.mission.target, TURRET | BASE) && t >= 175;
        self.mission.holding = u8::from(hold);
        if !hold {
            self.mission.scroll = self.mission.scroll.wrapping_add(1);
        }
        let speed = self.gear.enemy_speed((44 + tier * 9) * self.speed / 100);
        let density = self.shot_density();
        self.enemies.retain_mut(|e| {
            e.advance(
                &self.pilots,
                &mut self.hostile,
                tier.min(3),
                density,
                speed,
                hold,
            );
            e.pos.1 < (HEIGHT + e.radius) * UNIT && (0..WIDTH * UNIT).contains(&e.pos.0)
        });
    }
}
