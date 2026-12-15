//! Overdrive. Fixed-point positions in sixteenths of a canvas point.
//! All movement, collisions, upgrades and scoring live inside the WASM guest.
#![warn(
    clippy::float_arithmetic,
    clippy::disallowed_types,
    clippy::disallowed_methods
)]
use mc_mode_sdk::{
    abi::{arena::*, inbox, InboxEvent},
    export_mode, host,
    mc_core::{Angle, Fx, Rng},
    Bank, HostResult, Mode, ModeInput,
};

mod boons;
mod encounters;
#[cfg(test)]
mod tests;

use boons::{Boon::*, Gear};
use encounters::Enemy;

// Leave room for the squad, flight leader, formations and up to 64 bursts
// in the bounded arena frame.
const MAX_HOSTILE: usize = 1600;
const MAX_FRIENDLY: usize = 320;
const UNIT: i32 = 16;
const CYAN: u32 = 0x54f6ff;
const ROSE: u32 = 0xff446b;
const GOLD: u32 = 0xffb045;
const VIOLET: u32 = 0xc983ff;
const COLORS: [u32; 4] = [CYAN, 0x92ff80, 0x719aff, 0xfff395];

#[derive(Clone, Copy, Default)]
struct Point(i32, i32);
impl Point {
    fn at(x: i32, y: i32) -> Self {
        Self(x * UNIT, y * UNIT)
    }
    fn offset(self, d: Self) -> Self {
        Self(self.0 + d.0, self.1 + d.1)
    }
    fn vector(a: Angle, speed: i32) -> Self {
        Self(
            ((a.cos().0 * speed as i64) >> 16) as i32,
            ((a.sin().0 * speed as i64) >> 16) as i32,
        )
    }
    fn bearing(self, to: Self) -> Angle {
        Angle::atan2(Fx(i64::from(to.1 - self.1)), Fx(i64::from(to.0 - self.0)))
    }
    fn distance2(self, p: Self) -> i32 {
        (self.0 - p.0).pow(2) + (self.1 - p.1).pow(2)
    }
    fn near(self, p: Self, radius: i32) -> bool {
        self.distance2(p) <= (radius * UNIT).pow(2)
    }
    fn sprite(self, kind: u8, tint: u32, radius: u16, angle: Angle) -> Sprite {
        Sprite {
            kind,
            tint,
            radius,
            angle: angle.0,
            x: (self.0 / UNIT) as i16,
            y: (self.1 / UNIT) as i16,
            strength: 100,
            ..Default::default()
        }
    }
}

#[derive(Default)]
struct Pilot {
    pos: Point,
    facing: Angle,
    velocity: Point,
    dash: u32,
    thrust: u8,
    shield: u32,
    hp: u8,
    input: InboxEvent,
}

struct Shot {
    pos: Point,
    delta: Point,
    angle: Angle,
    tint: u32,
    grazed: bool,
}
impl Shot {
    fn new(pos: Point, angle: Angle, speed: i32, tint: u32) -> Self {
        Self {
            pos,
            delta: Point::vector(angle, speed),
            angle,
            tint,
            grazed: false,
        }
    }
    fn advance(&mut self) -> bool {
        self.pos = self.pos.offset(self.delta);
        (0..WIDTH * UNIT).contains(&self.pos.0) && (0..HEIGHT * UNIT).contains(&self.pos.1)
    }
}

struct Bolt {
    shot: Shot,
    // A piercing bolt can touch a large target over multiple steps.
    // Stable 6-bit encounter ids are never recycled within a bolt lifetime.
    struck: u64,
    core_hit: bool,
}

struct Run {
    gear: Gear,
    rng: Rng,
    progress: Progress,
    route: usize,
    midpoint_taken: bool,
    next_id: u8,
    enemies: Vec<Enemy>,
    status: Status,
    pilots: Vec<Pilot>,
    core: Point,
    hp: u32,
    max_hp: u32,
    age: u32,
    respawn: u32,
    limit: u32,
    pattern: u32,
    density: u32,
    speed: u32,
    hostile: Vec<Shot>,
    friendly: Vec<Bolt>,
    bursts: Vec<(Point, u32, u32, u8, u8)>,
    sprites: Vec<Sprite>,
    practice: bool,
}

impl Run {
    fn new(input: &ModeInput, best: u32, unlocked: bool, renown: u32) -> Self {
        // Force the shared integer sine table to initialise on the init budget.
        let _ = Angle::ZERO.sin();
        let mut run = Self {
            gear: Gear {
                hull: 8,
                dash: 2 * HZ,
                mastery: renown,
                twin: unlocked,
                ..Default::default()
            },
            rng: Rng::new(0),
            progress: Progress {
                renown,
                ..Default::default()
            },
            route: 0,
            midpoint_taken: false,
            next_id: 0,
            enemies: Vec::new(),
            status: Status {
                best,
                unlocked: unlocked.into(),
                wave: 1,
                total: 15,
                ..Default::default()
            },
            pilots: (0..input.players.clamp(1, 4))
                .map(|_| Pilot::default())
                .collect(),
            core: Point::default(),
            hp: 0,
            max_hp: 0,
            age: 0,
            respawn: 0,
            limit: 25 * HZ,
            pattern: 0,
            density: 100,
            speed: 100,
            hostile: Vec::new(),
            friendly: Vec::new(),
            bursts: Vec::new(),
            sprites: Vec::new(),
            practice: input.map == "practice",
        };
        for (key, v) in &input.values.0 {
            run.tune(key, *v);
        }
        run.begin();
        run
    }

    fn tune(&mut self, key: &str, v: i64) {
        let v = v.max(0) as u32;
        match key {
            "boss" if self.practice => {
                let boss = v.clamp(1, 3);
                self.status.wave = if self.status.total == 3 { 3 } else { boss * 5 };
                self.begin();
                // Sprint has just one boss wave. Let the studio audition
                // any of the three airframes at that difficulty.
                self.status.boss = boss as u8;
            }
            "seed" => self.rng = Rng::new(u64::from(v)),
            "route" => self.route = v.min(5) as usize,
            "weapon" => {
                self.gear.weapon = v.min(2) as usize;
                self.friendly.clear();
            }
            "waves" => self.status.total = v.min(15),
            "seconds" => self.limit = v.clamp(10, 90) * HZ,
            "pattern" => self.pattern = v.min(3),
            "density" => self.density = v.clamp(50, 250),
            "speed" => self.speed = v.clamp(50, 175),
            "dash" => {
                self.gear.dash = v.clamp(1, 5) * HZ;
                // A live edit must never re-activate an old dash.
                for p in &mut self.pilots {
                    p.dash = 0;
                    p.thrust = 0;
                }
            }
            "hull" | "airframe" => {
                if key == "airframe" {
                    self.gear.airframe = v.min(2) as usize;
                } else {
                    self.gear.hull = v.clamp(1, 12) as u8;
                }
                for p in &mut self.pilots {
                    p.hp = self.gear.capacity();
                }
            }
            _ => {}
        }
    }

    fn begin(&mut self) {
        let s = &mut self.status;
        s.phase = PLAY;
        let boss = s.wave.is_multiple_of(5) || s.wave == s.total;
        s.boss = if boss {
            ((s.wave.saturating_sub(1) / 5) % 3 + 1) as u8
        } else {
            0
        };
        self.midpoint_taken = false;
        self.progress.midwave = 0;
        self.enemies.clear();
        self.age = 0;
        self.respawn = 0;
        self.hostile.clear();
        self.friendly.clear();
        self.bursts.clear();
        let n = self.pilots.len() as i32;
        for (i, p) in self.pilots.iter_mut().enumerate() {
            p.pos = Point::at(600 + 45 * (2 * i as i32 + 1 - n), 620);
            p.hp = if s.wave == 1 {
                self.gear.capacity()
            } else {
                p.hp.saturating_add(1).max(2).min(self.gear.capacity())
            };
            p.dash = 0;
            p.thrust = 0;
            p.shield = 60;
        }
        self.spawn();
    }

    fn spawn(&mut self) {
        let wave = self.status.wave.min(30);
        self.max_hp = if self.status.boss == 0 {
            18 + wave * 4
        } else {
            180 + wave * 80
        } * self.pilots.len() as u32;
        self.hp = self.max_hp;
        self.core = Point::at(600, 190);
    }

    fn fly(&mut self) {
        for p in &mut self.pilots {
            if p.hp == 0 {
                continue;
            }
            let input = p.input.value;
            let axis = |key| i32::from(input & key != 0);
            let dir = Point(axis(RIGHT) - axis(LEFT), axis(DOWN) - axis(UP));
            let target = if input & AUTO != 0 {
                if self.status.boss != 0 {
                    self.core
                } else {
                    self.enemies
                        .iter()
                        .filter(|e| e.pos.1 >= 0)
                        .map(|e| e.pos)
                        .chain((self.respawn == 0).then_some(self.core))
                        .min_by_key(|pos| pos.distance2(p.pos))
                        .unwrap_or(Point(p.pos.0, 0))
                }
            } else {
                Point::at(p.input.x as i32, p.input.y as i32)
            };
            p.facing = p.pos.bearing(target);
            let moving = dir.0 != 0 || dir.1 != 0;
            let angle = if moving {
                Point::default().bearing(dir)
            } else {
                p.facing
            };
            p.dash = p.dash.saturating_sub(1);
            p.shield = p.shield.saturating_sub(1);
            if input & DASH != 0 && p.dash == 0 {
                p.dash = self.gear.recharge();
                p.thrust = 9;
                p.shield = p.shield.max(18 + 12 * self.gear.level(VaporTrail));
                if self.gear.level(ShockFront) != 0 {
                    self.hostile.retain(|b| !b.pos.near(p.pos, 220));
                }
                p.velocity = Point::vector(angle, 15 * UNIT);
                self.status.dashed = 1;
                self.bursts.push((p.pos, CYAN, 16, 0, 0));
            }
            if p.thrust > 0 {
                p.thrust -= 1;
                p.pos = p.pos.offset(p.velocity);
            } else if moving {
                p.pos = p.pos.offset(Point::vector(
                    angle,
                    if input & FOCUS != 0 {
                        40
                    } else {
                        [100, 68, 84][self.gear.airframe]
                    },
                ));
            }
            p.pos.0 = p.pos.0.clamp(18 * UNIT, (WIDTH - 18) * UNIT);
            p.pos.1 = p.pos.1.clamp(18 * UNIT, (HEIGHT - 18) * UNIT);
            if self.gear.volley(self.age) {
                let count = self.gear.spread();
                let spacing = if self.gear.weapon == 1 { 920 } else { 340 };
                let speed = [18, 16, 24][self.gear.weapon] * UNIT;
                for i in 0..count {
                    if self.friendly.len() >= MAX_FRIENDLY {
                        break;
                    }
                    let a = p.facing + Angle(((2 * i + 1 - count) * spacing) as u16);
                    self.friendly.push(Bolt {
                        shot: Shot::new(p.pos, a, speed, CYAN),
                        struck: 0,
                        core_hit: false,
                    });
                }
            }
        }
    }

    fn fire(&mut self) {
        let s = &self.status;
        let wave = s.wave.min(30);
        let phase = if s.boss == 0 {
            0
        } else {
            (self.max_hp - self.hp) * 3 / self.max_hp
        };
        let count =
            (14 + wave / 2 + phase * 3 + if s.boss > 0 { 6 } else { 0 }) * self.density / 100;
        let period = (29 - wave.min(14) / 2 - phase * 4).max(10);
        if self.age < 40 || !self.age.is_multiple_of(period) {
            return;
        }
        let salvo = self.age / period;
        let pattern = if self.pattern > 0 {
            self.pattern
        } else {
            let first = if s.boss == 0 {
                s.wave
            } else {
                u32::from(s.boss)
            };
            1 + (first - 1 + phase + self.age / 480) % 3
        };
        let speed = self
            .gear
            .enemy_speed((39 + wave + phase * 5) * self.speed / 100) as i32;
        let target = self
            .pilots
            .iter()
            .cycle()
            .skip(salvo as usize % self.pilots.len())
            .find(|p| p.hp > 0)
            .unwrap();
        let aim = self.core.bearing(target.pos);
        for i in 0..count {
            if self.hostile.len() >= MAX_HOSTILE {
                break;
            }
            let a = Angle((i * 65536 / count) as u16);
            let (angle, rate, color) = match pattern {
                1 => (a + Angle((salvo.wrapping_mul(1147)) as u16), speed, ROSE),
                2 => (
                    aim + Angle(((i * 30000 / (count - 1)) as i32 - 15000) as u16),
                    speed + 8,
                    GOLD,
                ),
                _ => (
                    a + Angle((salvo.wrapping_mul(500)) as u16),
                    speed + (Angle(a.0.wrapping_mul(5)).cos().0 * speed as i64 / 196608) as i32,
                    VIOLET,
                ),
            };
            self.hostile.push(Shot::new(self.core, angle, rate, color));
        }
        // Each boss keeps its own counter-pattern through all three phases.
        if s.boss != 0 && self.hostile.len() <= MAX_HOSTILE - 6 {
            let offsets: &[i32] = match s.boss {
                1 => &[-1400, 0, 1400],
                2 if salvo.is_multiple_of(2) => &[-4900, -3500, -2100, -700],
                2 => &[700, 2100, 3500, 4900],
                _ => &[-6000, -4000, -2000, 2000, 4000, 6000],
            };
            for &offset in offsets {
                self.hostile.push(Shot::new(
                    self.core,
                    aim + Angle(offset as u16),
                    speed + 24,
                    GOLD,
                ));
            }
        }
    }

    fn attack(&mut self) {
        let power = self.gear.power();
        let pierce = self.gear.weapon == 2;
        let execute = self.gear.level(FinalWord) != 0;
        let radius = if self.status.boss == 0 { 32 } else { 60 };
        self.friendly.retain_mut(|b| {
            if !b.shot.advance() {
                return false;
            }
            let pos = b.shot.pos;
            let mut hit = |hp: &mut u32, max_hp| {
                let damage = if execute && *hp * 2 < max_hp {
                    power * 2
                } else {
                    power
                };
                *hp = hp.saturating_sub(damage);
                self.status.score = self.status.score.saturating_add(10);
                if self.bursts.len() < 32 {
                    self.bursts.push((pos, CYAN, 8, 0, 0));
                }
            };
            if !b.core_hit && self.hp > 0 && pos.near(self.core, radius) {
                hit(&mut self.hp, self.max_hp);
                b.core_hit = true;
                if !pierce {
                    return false;
                }
            }
            for e in &mut self.enemies {
                let mask = 1_u64 << e.id;
                if e.hp == 0 || b.struck & mask != 0 || !pos.near(e.pos, e.radius) {
                    continue;
                }
                hit(&mut e.hp, e.max_hp);
                b.struck |= mask;
                if !pierce {
                    return false;
                }
            }
            true
        });
        self.enemies.retain(|e| {
            if e.hp > 0 {
                return true;
            }
            // Taking out a sensor clears its sector of hostile projectiles.
            if e.kind == STRUCTURE {
                self.hostile.retain(|b| !b.pos.near(e.pos, 370));
            }
            if self.bursts.len() < 60 {
                self.bursts.push((e.pos, GOLD, 30, e.kind, e.id));
            }
            self.status.score = self.status.score.saturating_add(e.radius as u32 * 6);
            self.progress.kills = self.progress.kills.saturating_add(1);
            if !self.practice {
                self.progress.renown = self.progress.renown.saturating_add(1);
            }
            false
        });
    }

    fn step(&mut self) {
        self.age = self.age.wrapping_add(1);
        self.status.hit = 0;
        self.status.dashed = 0;
        self.bursts.retain_mut(|(_, _, t, _, _)| {
            *t -= 1;
            *t > 0
        });
        if self.respawn > 0 {
            self.respawn -= 1;
            if self.respawn == 0 {
                self.spawn();
            }
        }
        let t = Angle((self.age.wrapping_mul(85)) as u16);
        self.core = Point::at(600, 200).offset(Point(
            ((t.sin().0 * 350 * UNIT as i64) >> 16) as i32,
            (((t + t).cos().0 * 87 * UNIT as i64) >> 16) as i32,
        ));
        self.formations();
        self.fly();
        if self.respawn == 0 {
            self.fire();
        }
        self.attack();
        let mut tribute = 0;
        let s = &mut self.status;
        self.hostile.retain_mut(|b| {
            if !b.advance() {
                return false;
            }
            for p in &mut self.pilots {
                if p.hp == 0 {
                    continue;
                }
                if b.pos.near(p.pos, 9) {
                    if p.shield == 0 {
                        if !self.practice {
                            p.hp -= 1;
                        }
                        p.shield = 72 + self.gear.level(Sanctuary) * 30;
                        s.hit = 1;
                        self.bursts.push((p.pos, ROSE, 18, 0, 0));
                    }
                    return false;
                }
                if !b.grazed && p.shield == 0 && b.pos.near(p.pos, 23) {
                    b.grazed = true;
                    s.grazes = s.grazes.saturating_add(1);
                    let rank = self.gear.level(ClosePass);
                    p.dash = p.dash.saturating_sub(rank.saturating_mul(12));
                    s.score = s
                        .score
                        .saturating_add(25)
                        .saturating_add(rank.saturating_mul(100));
                    if self.gear.level(Tribute) > 0 && s.grazes.is_multiple_of(15) {
                        tribute += 1;
                    }
                }
            }
            true
        });
        if tribute != 0 {
            for p in &mut self.pilots {
                p.hp = p.hp.saturating_add(tribute).min(self.gear.capacity());
            }
        }
        if self.pilots.iter().all(|p| p.hp == 0) {
            s.phase = LOST;
            return;
        }
        if self.hp == 0 && self.respawn == 0 {
            s.score = s.score.saturating_add(if s.boss > 0 { 5000 } else { 500 });
            self.bursts.push((self.core, GOLD, 30, 0, 0));
            self.respawn = 54;
            self.progress.kills = self.progress.kills.saturating_add(1);
            if !self.practice {
                self.progress.renown =
                    self.progress
                        .renown
                        .saturating_add(if s.boss > 0 { 25 } else { 1 });
            }
        }
        s.remaining = self.limit.saturating_sub(self.age);
        if (s.boss > 0 && self.hp == 0) || (s.boss == 0 && s.remaining == 0) {
            if s.boss > 0 {
                s.unlocked = 1;
            }
            if !self.practice {
                self.progress.renown = self.progress.renown.saturating_add(10);
            }
            if s.wave == s.total {
                s.phase = WON;
            } else {
                self.draft(false);
            }
        } else if !self.midpoint_taken
            && (if s.boss > 0 {
                self.hp <= self.max_hp / 2
            } else {
                self.age >= self.limit / 2
            })
        {
            self.midpoint_taken = true;
            self.draft(true);
        }
    }

    fn frame(&mut self) {
        let out = &mut self.sprites;
        out.clear();
        let s = &mut self.status;
        s.boss_hp = self.hp;
        s.boss_max = self.max_hp;
        if self.respawn == 0 {
            let mut core = self.core.sprite(
                CORE,
                if s.boss == 0 { ROSE } else { GOLD },
                if s.boss == 0 { 32 } else { 60 },
                Angle((self.age.wrapping_mul(130)) as u16),
            );
            core.strength = (self.hp * 100 / self.max_hp) as u8;
            out.push(core);
        }
        out.extend(self.enemies.iter().map(Enemy::sprite));
        let radius = [3, 3, 6][self.gear.weapon];
        for b in &self.friendly {
            out.push(b.shot.pos.sprite(BOLT, b.shot.tint, radius, b.shot.angle));
        }
        for &(pos, tint, time, kind, id) in &self.bursts {
            let mut burst = pos.sprite(BURST, tint, (34 - time) as u16, Angle((time * 250) as u16));
            burst.shield = kind;
            burst.seat = id;
            out.push(burst);
        }
        for b in &self.hostile {
            out.push(b.pos.sprite(ORB, b.tint, 5, b.angle));
        }
        let recharge = self.gear.recharge();
        for (i, p) in self.pilots.iter().enumerate() {
            s.hp[i] = p.hp;
            s.recharge[i] = (100 - (p.dash.min(recharge) * 100 / recharge)) as u8;
            if p.hp > 0 {
                let mut pilot = p.pos.sprite(PILOT, COLORS[i], 17, p.facing);
                pilot.seat = i as u8;
                pilot.shield = p.shield as u8;
                out.push(pilot);
            }
        }
    }
}

impl Mode for Run {
    fn init(input: &ModeInput) -> HostResult<Self> {
        host::view_set(SCENE, include_bytes!("scene.ron"))?;
        if input.map == "practice" {
            return Ok(Self::new(input, 0, false, 0));
        }
        let bank = Bank::new("self", "career", 1);
        Ok(Self::new(
            input,
            bank.get("best")?.clamp(0, i64::from(u32::MAX)) as u32,
            bank.flag("twin")?,
            bank.get("renown")?.clamp(0, i64::from(u32::MAX)) as u32,
        ))
    }
    fn tick(&mut self, _: u32) -> HostResult<()> {
        while let Some(e) = host::inbox_next()? {
            match e.kind {
                CONTROL => {
                    if let Some(p) = self.pilots.get_mut(e.seat as usize) {
                        p.input = e;
                    }
                }
                inbox::SIGNAL => self.tune(&host::inbox_name()?, e.value),
                inbox::CLICK => self.choose(e.value.wrapping_sub(1) as usize),
                _ => {}
            }
        }
        if self.status.phase == PLAY {
            let previous = self.progress.renown;
            self.step();
            let s = &mut self.status;
            if !self.practice {
                let bank = Bank::new("self", "career", 1);
                if self.progress.renown != previous {
                    bank.set("renown", self.progress.renown.into())?;
                }
                if s.phase != PLAY {
                    s.best = s.best.max(s.score);
                    bank.set("best", s.best.into())?;
                    bank.set_flag("twin", s.unlocked != 0)?;
                    bank.save()?;
                }
            }
        }
        self.frame();
        host::arena_progress(&self.progress)?;
        host::arena_frame(&self.status, &self.sprites)
    }
}
export_mode!(Run);
