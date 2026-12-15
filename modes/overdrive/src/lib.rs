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
    mc_core::{Angle, Fx},
    Bank, HostResult, Mode, ModeInput,
};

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
    fn near(self, p: Self, radius: i32) -> bool {
        (self.0 - p.0).pow(2) + (self.1 - p.1).pow(2) <= (radius * UNIT).pow(2)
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

struct Run {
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
    recharge: u32,
    capacity: u8,
    interval: u32,
    power: u32,
    spread: i32,
    hostile: Vec<Shot>,
    friendly: Vec<Shot>,
    bursts: Vec<(Point, u32, u32)>,
    sprites: Vec<Sprite>,
    practice: bool,
}

impl Run {
    fn new(input: &ModeInput, best: u32, unlocked: bool) -> Self {
        // Force the shared integer sine table to initialise on the init budget.
        let _ = Angle::ZERO.sin();
        let mut run = Self {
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
            limit: 60 * HZ,
            pattern: 0,
            density: 100,
            speed: 100,
            recharge: 2 * HZ,
            capacity: 6,
            interval: 9,
            power: 2,
            spread: 1 + i32::from(unlocked),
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
            "waves" => self.status.total = v.min(15),
            "seconds" => self.limit = v.clamp(10, 90) * HZ,
            "pattern" => self.pattern = v.min(3),
            "density" => self.density = v.clamp(50, 250),
            "speed" => self.speed = v.clamp(50, 175),
            "dash" => {
                self.recharge = v.clamp(1, 5) * HZ;
                // A live edit must never re-activate an old dash.
                for p in &mut self.pilots {
                    p.dash = 0;
                }
            }
            "hull" => {
                self.capacity = v.clamp(1, 12) as u8;
                for p in &mut self.pilots {
                    p.hp = self.capacity;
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
        self.age = 0;
        self.respawn = 0;
        self.hostile.clear();
        self.friendly.clear();
        self.bursts.clear();
        let n = self.pilots.len() as i32;
        for (i, p) in self.pilots.iter_mut().enumerate() {
            p.pos = Point::at(600 + 45 * (2 * i as i32 + 1 - n), 620);
            p.hp = if s.wave == 1 {
                self.capacity
            } else {
                p.hp.saturating_add(1).max(2).min(self.capacity)
            };
            p.dash = 0;
            p.shield = 60;
        }
        self.spawn();
    }

    fn spawn(&mut self) {
        let wave = self.status.wave.min(30);
        self.max_hp = if self.status.boss == 0 {
            18 + wave * 4
        } else {
            160 + wave * 58
        } * self.pilots.len() as u32;
        self.hp = self.max_hp;
        self.core = Point::at(600, 190);
    }

    fn choose(&mut self, index: usize) {
        if self.status.phase != CHOICE || index >= 3 {
            return;
        }
        match self.status.choices[index] {
            1 => self.interval = (self.interval - 1).max(3),
            2 => {
                self.capacity = (self.capacity + 1).min(24);
                for p in &mut self.pilots {
                    p.hp = p.hp.saturating_add(3).min(self.capacity);
                }
            }
            3 => self.spread = (self.spread + 1).min(5),
            4 => self.power = self.power.saturating_add(1),
            6 => self.status.score = self.status.score.saturating_add(2500),
            _ => self.recharge = (self.recharge * 4 / 5).max(24),
        }
        self.status.wave = self.status.wave.saturating_add(1);
        self.begin();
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
                self.core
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
                p.dash = self.recharge;
                p.shield = p.shield.max(18);
                p.velocity = Point::vector(angle, 15 * UNIT);
                self.status.dashed = 1;
                self.bursts.push((p.pos, CYAN, 16));
            }
            if p.dash + 9 > self.recharge {
                p.pos = p.pos.offset(p.velocity);
            } else if moving {
                p.pos = p.pos.offset(Point::vector(
                    angle,
                    if input & FOCUS != 0 { 40 } else { 84 },
                ));
            }
            p.pos.0 = p.pos.0.clamp(18 * UNIT, (WIDTH - 18) * UNIT);
            p.pos.1 = p.pos.1.clamp(18 * UNIT, (HEIGHT - 18) * UNIT);
            if self.age.is_multiple_of(self.interval)
                && self.respawn == 0
                && self.friendly.len() < 320
            {
                for i in 0..self.spread {
                    let a = p.facing + Angle(((2 * i + 1 - self.spread) * 380) as u16);
                    self.friendly.push(Shot::new(p.pos, a, 16 * UNIT, CYAN));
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
        let speed = ((39 + wave + phase * 5) * self.speed / 100) as i32;
        let target = self
            .pilots
            .iter()
            .cycle()
            .skip(salvo as usize % self.pilots.len())
            .find(|p| p.hp > 0)
            .unwrap();
        let aim = self.core.bearing(target.pos);
        for i in 0..count {
            if self.hostile.len() >= 1600 {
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
        if s.boss != 0 && self.hostile.len() <= 1594 {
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

    fn step(&mut self) {
        self.age = self.age.wrapping_add(1);
        self.status.hit = 0;
        self.status.dashed = 0;
        self.bursts.retain_mut(|(_, _, t)| {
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
        self.fly();
        if self.respawn == 0 {
            self.fire();
            let radius = if self.status.boss == 0 { 32 } else { 60 };
            self.friendly.retain_mut(|b| {
                if !b.advance() {
                    return false;
                }
                if b.pos.near(self.core, radius) {
                    self.hp = self.hp.saturating_sub(self.power);
                    self.status.score = self.status.score.saturating_add(10);
                    if self.bursts.len() < 32 {
                        self.bursts.push((b.pos, CYAN, 8));
                    }
                    return false;
                }
                true
            });
        }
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
                        p.shield = 72;
                        s.hit = 1;
                        self.bursts.push((p.pos, ROSE, 18));
                    }
                    return false;
                }
                if !b.grazed && p.shield == 0 && b.pos.near(p.pos, 23) {
                    b.grazed = true;
                    s.grazes = s.grazes.saturating_add(1);
                    s.score = s.score.saturating_add(25);
                }
            }
            true
        });
        if self.pilots.iter().all(|p| p.hp == 0) {
            s.phase = LOST;
            return;
        }
        if self.hp == 0 && self.respawn == 0 {
            s.score = s.score.saturating_add(if s.boss > 0 { 5000 } else { 500 });
            self.bursts.push((self.core, GOLD, 30));
            self.respawn = 54;
            self.friendly.clear();
        }
        s.remaining = self.limit.saturating_sub(self.age);
        if (s.boss > 0 && self.hp == 0) || (s.boss == 0 && s.remaining == 0) {
            if s.boss > 0 {
                s.unlocked = 1;
            }
            s.phase = if s.wave == s.total { WON } else { CHOICE };
            let mut choices = [1, 2, 3];
            if self.interval <= 3 || s.wave.is_multiple_of(2) {
                choices[0] = 4;
            }
            if self.spread >= 5 || s.wave.is_multiple_of(3) {
                choices[2] = 5;
            }
            if self.recharge <= 24 && choices[2] == 5 {
                choices[2] = if choices[0] == 1 {
                    4
                } else if self.spread < 5 {
                    3
                } else {
                    6
                };
            }
            s.choices = choices;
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
        for b in &self.friendly {
            out.push(b.pos.sprite(BOLT, b.tint, 3, b.angle));
        }
        for &(pos, tint, time) in &self.bursts {
            out.push(pos.sprite(BURST, tint, (34 - time) as u16, Angle((time * 250) as u16)));
        }
        for b in &self.hostile {
            out.push(b.pos.sprite(ORB, b.tint, 5, b.angle));
        }
        for (i, p) in self.pilots.iter().enumerate() {
            s.hp[i] = p.hp;
            s.recharge[i] = (100 - (p.dash.min(self.recharge) * 100 / self.recharge)) as u8;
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
        let bank = Bank::new("self", "career", 1);
        Ok(Self::new(
            input,
            bank.get("best")? as u32,
            bank.flag("twin")?,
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
            self.step();
            let s = &mut self.status;
            if !self.practice && s.phase != PLAY {
                let bank = Bank::new("self", "career", 1);
                s.best = s.best.max(s.score);
                bank.set("best", s.best.into())?;
                bank.set_flag("twin", s.unlocked != 0)?;
                bank.save()?;
            }
        }
        self.frame();
        host::arena_frame(&self.status, &self.sprites)
    }
}
export_mode!(Run);

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sprint_upgrades_and_boss_clear() {
        let mut run = Run::new(
            &ModeInput {
                map: "practice".into(),
                ..Default::default()
            },
            0,
            false,
        );
        run.tune("waves", 3);
        run.tune("seconds", 10);
        run.pilots[0].input.value = AUTO;
        for choice in [0, 2] {
            for _ in 0..600 {
                run.step();
            }
            assert_eq!(run.status.phase, CHOICE);
            run.choose(choice);
        }
        assert_eq!(run.interval, 8);
        assert_eq!(run.spread, 2);
        assert_eq!(run.status.boss, 1);
        for _ in 0..3600 {
            run.step();
            if run.status.phase != PLAY {
                break;
            }
        }
        assert_eq!(run.status.phase, WON);
        assert_eq!(run.status.unlocked, 1);
        assert!(run.status.score >= 5000);
    }

    #[test]
    fn graze_once_then_hit_and_dash_protects() {
        let mut r = Run::new(&ModeInput::default(), 0, false);
        let p = r.pilots[0].pos;
        r.pilots[0].shield = 0;
        r.hostile
            .push(Shot::new(p.offset(Point::at(15, 0)), Angle::ZERO, 0, ROSE));
        r.step();
        r.step();
        assert_eq!(r.status.grazes, 1);
        r.hostile[0].pos = p;
        r.step();
        assert_eq!(r.pilots[0].hp, 5);
        r.pilots[0].shield = 0;
        r.pilots[0].input.value = RIGHT | DASH;
        r.hostile
            .push(Shot::new(p.offset(Point::at(15, 0)), Angle::ZERO, 0, ROSE));
        r.step();
        assert_eq!(r.pilots[0].hp, 5);
        assert!(r.pilots[0].pos.0 > p.0);
        r.pilots[0].input.value = 0;
        for _ in 0..20 {
            r.step();
        }
        r.pilots[0].hp = 1;
        r.hostile
            .push(Shot::new(r.pilots[0].pos, Angle::ZERO, 0, ROSE));
        r.step();
        assert_eq!(r.status.phase, LOST);
    }

    #[test]
    fn stress_four_pilots_and_endless() {
        let mut run = Run::new(
            &ModeInput {
                players: 4,
                map: "practice".into(),
                ..Default::default()
            },
            123,
            true,
        );
        run.tune("density", 250);
        run.tune("speed", 50);
        run.tune("waves", 0);
        run.status.wave = 35;
        run.begin();
        run.hp = run.max_hp / 4;
        for _ in 0..1500 {
            run.step();
            run.frame();
            assert!(run.sprites.len() <= MAX_SPRITES);
            assert_eq!(run.status.phase, PLAY);
        }
        assert!(run.hostile.len() >= 300);
        assert_eq!(run.spread, 2);
    }
}
