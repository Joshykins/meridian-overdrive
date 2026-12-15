//! Route formations. Ground targets share the scroll rate. Escorts and
//! raiders can break formation and cross lanes.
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

const ROUTES: [[Formation; 6]; 6] = [
    [Convoy, Delta, Airfield, Pincer, Flotilla, Battery],
    [Battery, Pincer, Battery, Airfield, Delta, Pincer],
    [Airfield, Battery, Delta, Airfield, Battery, Pincer],
    [Flotilla, Convoy, Pincer, Flotilla, Delta, Convoy],
    [Pincer, Airfield, Delta, Battery, Airfield, Delta],
    [Delta, Flotilla, Airfield, Convoy, Battery, Convoy],
];

// A surface target traverses the field in 400 ticks. Even at the shortest
// interval (120 ticks), five groups of four fit with ample room for effects.
const MAX_ENEMIES: usize = 20;

pub(super) struct Enemy {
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
    pub fn sprite(&self) -> Sprite {
        let mut s = self
            .pos
            .sprite(self.kind, ROSE, self.radius as u16, self.angle);
        s.seat = self.id;
        s.shield = self.faction;
        s.strength = (self.hp * 100 / self.max_hp) as u8;
        s
    }

    fn advance(&mut self, pilots: &[Pilot], shots: &mut Vec<Shot>, density: u32, speed: u32) {
        self.age += 1;
        let dy = match self.kind {
            PLANE => 4 * UNIT,
            SHIP => 2 * UNIT + 6,
            _ => 2 * UNIT,
        };
        if self.kind == PLANE {
            let bank = Angle((self.age * 350) as u16);
            let dx = self.drift + ((bank.cos().0 * 20) >> 16) as i32;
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
            PLANE => (80, 2, ROSE),
            SHIP => (95, 5, VIOLET),
            TURRET => (70, 3, GOLD),
            BASE => (125, 12, ROSE),
            _ => return,
        };
        // No off-field sniping or point-blank hits from surface emplacements.
        if !(40 * UNIT..650 * UNIT).contains(&self.pos.1)
            || !(self.age + u32::from(self.id) * 11).is_multiple_of(period)
            || self.pos.near(target, 100)
        {
            return;
        }
        let count = (count * density / 100).max(1);
        for i in 0..count {
            if shots.len() >= MAX_HOSTILE {
                break;
            }
            let offset = if self.kind == BASE {
                (i * 65536 / count) as i32
            } else {
                ((2 * i + 1) as i32 - count as i32) * 780
            };
            shots.push(Shot::new(
                self.pos,
                aim + Angle(offset as u16),
                speed as i32,
                tint,
            ));
        }
    }
}

impl Run {
    fn formation(&mut self, group: u32) {
        let wave = self.status.wave;
        let route = ROUTES[self.route];
        let formation = if self.status.boss != 0 {
            if self.route == 3 {
                Convoy
            } else {
                Delta
            }
        } else {
            route[((group + wave - 1) % route.len() as u32) as usize]
        };
        let faction = ((wave + group + self.route as u32) % 3) as u8;
        let side = if self.rng.below(2) == 0 { 1 } else { -1 };
        let lane = 180 + self.rng.below(110) as i32;
        let top = if group == 0 { 118 } else { -50 };
        let mut spawn = |kind, dx, dy, drift| {
            if self.enemies.len() == MAX_ENEMIES {
                return;
            }
            let (radius, hp) = match kind {
                BASE => (90, 32),
                TURRET => (32, 10),
                SHIP => (50, 17),
                STRUCTURE => (32, 6),
                _ => (24, 4),
            };
            let hp = (hp + wave.min(30) / 3) * (1 + self.pilots.len() as u32) / 2;
            self.enemies.push(Enemy {
                id: self.next_id,
                kind,
                pos: Point::at(600 + side * dx, top + dy),
                hp,
                max_hp: hp,
                radius,
                faction,
                angle: Angle(16384),
                age: 0,
                drift: side * drift,
            });
            self.next_id = (self.next_id + 1) % 64;
        };
        match formation {
            Airfield => {
                spawn(BASE, lane, 0, 0);
                spawn(STRUCTURE, lane + 145, 16, 0);
                spawn(TURRET, lane - 145, 10, 0);
                spawn(PLANE, -380, -70, 24);
            }
            Battery => {
                spawn(TURRET, lane + 100, 0, 0);
                spawn(STRUCTURE, lane, -70, 0);
                spawn(TURRET, lane - 100, 0, 0);
                spawn(TURRET, -lane, -65, 0);
            }
            Convoy => {
                spawn(SHIP, lane, 0, 0);
                spawn(PLANE, lane - 135, -60, -16);
                spawn(PLANE, lane + 135, -60, 10);
            }
            Delta => {
                spawn(PLANE, lane, 0, -22);
                spawn(PLANE, lane - 110, -70, -22);
                spawn(PLANE, lane + 110, -70, -22);
            }
            Pincer => {
                for side in [-1, 1] {
                    spawn(PLANE, side * 450, 0, -side * 55);
                    spawn(PLANE, side * 320, -75, -side * 55);
                }
            }
            Flotilla => {
                spawn(SHIP, lane, -85, 0);
                spawn(SHIP, -lane, -85, 0);
                spawn(SHIP, 0, 0, 0);
            }
        }
    }

    pub(super) fn formations(&mut self) {
        let period = if self.status.boss != 0 {
            390
        } else {
            180 - self.status.wave.min(30) * 2
        };
        let t = self.age.wrapping_sub(1);
        if t.is_multiple_of(period) {
            self.formation(t / period);
        }
        let speed = self
            .gear
            .enemy_speed((49 + self.status.wave.min(30)) * self.speed / 100);
        self.enemies.retain_mut(|e| {
            e.advance(&self.pilots, &mut self.hostile, self.density, speed);
            e.pos.1 < (HEIGHT + e.radius) * UNIT && (0..WIDTH * UNIT).contains(&e.pos.0)
        });
    }
}
