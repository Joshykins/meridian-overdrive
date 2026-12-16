//! Overdrive. Fixed-point positions in sixteenths of a canvas point.
//! All movement, collisions, upgrades and scoring live inside the WASM guest.
#![warn(
    clippy::float_arithmetic,
    clippy::disallowed_types,
    clippy::disallowed_methods
)]
use mc_mode_sdk::{
    abi::{inbox, InboxEvent},
    export_mode, host,
    mc_core::{Angle, Fx, Rng},
    Bank, HostResult, Mode, ModeInput,
};

pub mod protocol;
use protocol::*;

mod boons;
mod bosses;
mod campaign;
mod career;
mod designer;
mod encounters;
mod legends;
mod marks;
mod pickups;
mod routes;
mod warp;
use pickups::{Drops, Next};
#[cfg(test)]
mod tests;
mod weapons;

use boons::{Boon::*, Gear};
use encounters::{Enemy, CONTACT};

// Leave room for the squad, flight leader, formations and up to 64 bursts
// in the bounded arena frame.
const MAX_HOSTILE: usize = 1360;
const MAX_FRIENDLY: usize = 320;
const UNIT: i32 = 16;
const OBLIVION: u8 = 5; // Model and localisation key.
const CLEAR_TICKS: u32 = 162;
const CYAN: u32 = ARC_BLUE;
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
    fighter: Option<usize>,
    pos: Point,
    facing: Angle,
    velocity: Point,
    dash: u32,
    // Primary uses hundredths of a tick for fractional fire rates.
    primary: u32,
    patch: u32,
    wake_cd: u32,
    special: u32,
    orbs: u8,
    echo: u8,
    thrust: u8,
    recoil: u8,
    shield: u32,
    guard: u32,
    volleys: u32,
    carry: u32,
    cycle: weapons::Cycle,
    released: i64,
    near_misses: u16,
    near_pos: Point,
    hp: u8,
    input: InboxEvent,
}

impl Pilot {
    fn satellite(&self, age: u32) -> Point {
        self.pos.offset(Point::vector(
            Angle(age.wrapping_mul(420) as u16),
            54 * UNIT,
        ))
    }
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
    power: u32,
    radius: u16,
    shot: Shot,
    // A piercing bolt can touch a large target over multiple steps.
    pierce: bool,
    finisher: bool,
    struck: u64,
    core_hit: bool,
    age: u16,
    kind: u8,
    bounces: u8,
    chain: bool,
    seat: u8,
}

impl Bolt {
    fn new(gear: &Gear, shot: Shot, pierce: bool) -> Self {
        Self {
            shot,
            pierce,
            finisher: false,
            power: gear.power(),
            radius: [3, 4, 6][gear.weapon],
            struck: 0,
            core_hit: false,
            age: 0,
            kind: BOLT,
            bounces: 0,
            chain: false,
            seat: 0,
        }
    }
}

fn nova(bolts: &mut Vec<Bolt>, gear: &Gear, pos: Point, count: i32, tint: u32) {
    for i in 0..count {
        if bolts.len() >= MAX_FRIENDLY {
            break;
        }
        bolts.push(Bolt::new(
            gear,
            Shot::new(pos, Angle((i * 65536 / count) as u16), 16 * UNIT, tint),
            true,
        ));
    }
}

type Burst = (Point, u32, u32, u8, u8);

struct Run {
    director: designer::Director,
    route: u8,
    warp: Option<warp::Warp>,
    stations: u8,
    gear: Gear,
    deck: FlightDeck,
    log: FlightLog,
    drops: Drops,
    pulses: Vec<weapons::Pulse>,
    stasis: u32,
    arcs: Vec<(Sprite, u8)>,
    rng: Rng,
    progress: Progress,
    mission: Mission,
    revives: [bool; 4],
    gap: u8,
    next_id: u8,
    enemies: Vec<Enemy>,
    status: Status,
    pilots: Vec<Pilot>,
    core_marks: marks::Marks,
    core: Point,
    path_angle: Angle,
    orbit: Angle,
    hp: u32,
    max_hp: u32,
    age: u32,
    traffic: u32,
    pattern: u32,
    density: u32,
    speed: u32,
    hostile: Vec<Shot>,
    friendly: Vec<Bolt>,
    bursts: Vec<Burst>,
    sprites: Vec<Sprite>,
    practice: bool,
}

impl Run {
    fn new(input: &ModeInput, best: u32, unlocked: bool, renown: u32) -> Self {
        // Force the shared integer sine table to initialise on the init budget.
        let _ = Angle::ZERO.sin();
        let mut run = Self {
            director: Default::default(),
            route: 0,
            warp: None,
            stations: 0,
            drops: Drops::default(),
            pulses: Vec::new(),
            stasis: 0,
            log: FlightLog {
                previous_best: best,
                ..Default::default()
            },
            deck: FlightDeck {
                balance: renown,
                ..Default::default()
            },
            arcs: Vec::new(),
            gear: Gear {
                dash: 2 * HZ,
                twin: unlocked,
                ..Default::default()
            },
            rng: Rng::new(0),
            progress: Progress {
                renown,
                ..Default::default()
            },
            mission: Mission::default(),
            revives: [false; 4],
            gap: 0,
            next_id: 0,
            enemies: Vec::new(),
            status: Status {
                best,
                unlocked: unlocked.into(),
                wave: 1,
                total: 4,
                ..Default::default()
            },
            pilots: (0..input.players.clamp(1, 4))
                .map(|i| Pilot {
                    fighter: input
                        .values
                        .0
                        .get(&format!("pilot.{i}"))
                        .filter(|n| (0..=2).contains(*n))
                        .map(|n| *n as usize),
                    ..Pilot::default()
                })
                .collect(),
            core_marks: marks::Marks::default(),
            core: Point::default(),
            path_angle: Angle::ZERO,
            orbit: Angle::ZERO,
            hp: 0,
            max_hp: 0,
            age: 0,
            traffic: 100,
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
            if run.practice || key == "airframe" {
                run.tune(key, *v);
            }
        }
        if !run.practice {
            run.gear.weapon = run.gear.airframe;
        }
        run.begin();
        run
    }

    fn tune(&mut self, key: &str, v: i64) {
        let v = v.max(0) as u32;
        match key {
            "boss" if self.practice => {
                let id = v.clamp(1, 5) as u8;
                self.status.wave = [0, 1, 2, 3, 2, 4][id as usize];
                self.begin();
                self.boss(id);
            }
            "base" if self.practice => {
                self.status.wave = v.clamp(1, 3);
                self.begin();
                self.stronghold();
            }
            "stage" if self.practice && self.max_hp > 0 => {
                let stage = v.clamp(1, u32::from(self.deck.stages));
                self.hp =
                    self.max_hp - ((stage - 1) * self.max_hp).div_ceil(u32::from(self.deck.stages));
            }
            "seed" => {
                self.rng = Rng::new(u64::from(v));
                if !self.practice && self.pilots.len() > 1 && self.log.ticks == 0 {
                    self.plot();
                }
            }
            "weapon" => {
                self.gear.weapon = v.min(2) as usize;
                for p in &mut self.pilots {
                    p.cycle = weapons::Cycle::default();
                    p.primary = 0;
                    p.orbs = 2;
                    p.special = if self.gear.weapon == 2 {
                        self.gear.special_reload()
                    } else {
                        0
                    };
                }
                self.pulses.clear();
                self.friendly.clear();
            }
            "traffic" => self.traffic = v.clamp(50, 150),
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
                    p.hp = self.gear.for_pilot(p).capacity();
                }
            }
            _ => {}
        }
    }

    // Each lane advances two combat tiers. Geometry and objectives still
    // follow the actual mission number.
    fn tier(&self) -> u32 {
        (self.status.wave.min(3) - 1) * 2
    }

    fn objective(&mut self, target: u8, goal: u8) {
        self.drops.milestones = 0;
        self.drops.collected = 0;
        self.route = 0;
        self.mission.target = target;
        self.mission.goal = goal;
        self.mission.done = 0;
    }

    fn end_combat(&mut self) {
        self.stasis = 0;
        self.pulses.clear();
        for p in &mut self.pilots {
            p.cycle = weapons::Cycle::default();
            p.recoil = 0;
            p.released = 0;
            p.echo = 0;
        }
        for e in &mut self.enemies {
            e.marks = marks::Marks::default();
        }
        self.hostile.clear();
        self.friendly.clear();
        self.arcs.clear();
    }

    fn clear_field(&mut self) {
        self.core_marks = marks::Marks::default();
        self.enemies.clear();
        self.end_combat();
        self.bursts.retain(|b| b.3 == BASE);
        self.age = 0;
        self.mission.holding = 0;
    }

    fn begin(&mut self) {
        self.drops = Drops::default();
        self.clear_field();
        self.mission.scroll = 0;
        self.status.remaining = 0;
        self.progress.midwave = 0;
        self.deck.intermission = 0;
        self.deck.repaired = 0;
        self.deck.sector = 0;
        self.hp = 0;
        self.status.phase = PLAY;
        if self.status.wave == 4 {
            self.boss(OBLIVION);
        } else {
            self.approach();
        }
        let n = self.pilots.len() as i32;
        for (i, p) in self.pilots.iter_mut().enumerate() {
            p.pos = Point::at(600 + 45 * (2 * i as i32 + 1 - n), 620);
            if self.status.wave == 1 || self.practice {
                p.hp = self.gear.for_pilot(p).capacity();
            }
            p.primary = 0;
            let gear = self.gear.for_pilot(p);
            if gear.weapon == 2 && self.status.wave > 1 && !self.practice {
                // Keep the orbs banked while the squad was approaching the gate.
                p.orbs = p.orbs.max(2);
            } else {
                p.orbs = 2;
                p.special = if gear.weapon == 2 {
                    gear.special_reload()
                } else {
                    0
                };
            }
            p.echo = 0;
            p.dash = 0;
            p.thrust = 0;
            p.recoil = 0;
            p.shield = 60;
            p.guard = 0;
        }
    }

    fn fly(&mut self) {
        let objective = self.mission.target;
        let tier = self.tier().min(3);
        self.arcs.retain_mut(|(_, life)| {
            *life -= 1;
            *life > 0
        });
        let radius = self.radius();
        let mut volley = weapons::Volley {
            friendly: &mut self.friendly,
            hostile: &mut self.hostile,
            bursts: &mut self.bursts,
            links: self.mission.links,
            pulses: &mut self.pulses,
            beams: Vec::new(),
            lightning: Vec::new(),
        };
        for (i, p) in self.pilots.iter_mut().enumerate() {
            let seat = i as u8;
            if p.hp == 0 {
                p.cycle = weapons::Cycle::default();
                p.released = 0;
                p.echo = 0;
                continue;
            }
            let gear = self.gear.for_pilot(p);
            let input = p.input.value;
            let axis = |key| i32::from(input & key != 0);
            let dir = Point(axis(RIGHT) - axis(LEFT), axis(DOWN) - axis(UP));
            let target = if input & AUTO != 0 && self.drops.next == Next::Fight {
                if self.status.boss != 0 {
                    self.core
                } else {
                    self.enemies
                        .iter()
                        .filter(|e| {
                            (0..HEIGHT * UNIT).contains(&e.pos.1)
                                && (objective != TURRET || e.kind != BASE)
                        })
                        .min_by_key(|e| (e.kind != objective, e.pos.distance2(p.pos)))
                        .map(|e| e.aim_point(p.pos, gear.weapon, tier))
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
            p.guard = p.guard.saturating_sub(1);
            p.patch = p.patch.saturating_sub(1);
            p.wake_cd = p.wake_cd.saturating_sub(1);
            p.special = p.special.saturating_sub(1);
            if gear.weapon == 2 && p.special == 0 && p.orbs < CARILLON_CAP {
                p.orbs += 1;
                if p.orbs < CARILLON_CAP {
                    p.special = gear.special_reload();
                }
            }
            if input & DASH != 0 && p.dash == 0 && p.recoil == 0 {
                volley.dash(p, &gear, seat);
                p.velocity = Point::vector(angle, 15 * UNIT);
                self.status.dashed = 1;
            }
            let dashing = p.thrust > 0;
            if p.recoil > 0 {
                p.recoil -= 1;
                p.pos = p.pos.offset(p.velocity);
            } else if dashing {
                p.thrust -= 1;
                if gear.airframe == 2 && (moving || p.thrust == 8) {
                    p.velocity = Point::vector(angle, 19 * UNIT);
                }
                p.pos = p.pos.offset(p.velocity);
            } else if moving
                && (self.drops.next != Next::Fight || !p.cycle.rooted(gear.weapon, input))
            {
                let speed = if input & FOCUS != 0 {
                    40
                } else {
                    [100, 68, 84][gear.airframe]
                        * (100 + gear.agility + gear.value(Tailwind)) as i32
                        / 100
                };
                let speed = self
                    .director
                    .design
                    .as_ref()
                    .map_or(speed, |d| speed * i32::from(d.controller.speed) / 100);
                p.pos = p.pos.offset(Point::vector(angle, speed));
            }
            p.pos.0 = p
                .pos
                .0
                .clamp(PILOT_INSET * UNIT, (WIDTH - PILOT_INSET) * UNIT);
            p.pos.1 = p
                .pos
                .1
                .clamp(PILOT_INSET * UNIT, (HEIGHT - PILOT_INSET) * UNIT);
            if dashing {
                volley.trail(p, &gear);
            }
            p.facing = p.pos.bearing(target);
            if self.drops.next == Next::Fight {
                volley.fire(p, &gear, seat);
            }
        }
        // Anchor the afterglow to the aircraft even between lightning pulses.
        for (arc, _) in &mut self.arcs {
            if arc.shield != 0 {
                let pos = self.pilots[arc.seat as usize].pos;
                arc.x = (pos.0 / UNIT) as i16;
                arc.y = (pos.1 / UNIT) as i16;
            }
        }
        let weapons::Volley {
            beams, lightning, ..
        } = volley;
        for b in beams {
            self.beam(b, radius);
        }
        if self.drops.next == Next::Fight {
            for strike in lightning {
                self.lightning(strike);
            }
        }
    }

    fn attack(&mut self) {
        self.projectiles();
        self.resolve_marks();
        let solo = !self.practice && self.pilots.len() == 1;
        self.enemies.retain(|e| {
            if e.hp > 0 {
                return true;
            }
            if e.kind == self.mission.target {
                self.mission.done = (self.mission.done + 1).min(self.mission.goal);
            }
            // Taking out a sensor clears its sector of hostile projectiles.
            if e.kind == STRUCTURE {
                self.hostile.retain(|b| !b.pos.near(e.pos, 370));
            }
            if self.bursts.len() < 60 {
                self.bursts.push((e.pos, GOLD, 30, e.kind, e.id));
            }
            self.status.score = self.status.score.saturating_add(
                e.radius as u32 * 6 * kill_multiplier(self.log.streak.saturating_add(1)),
            );
            self.progress.kills = self.progress.kills.saturating_add(1);
            self.log.streak = self.log.streak.saturating_add(1);
            self.log.best_streak = self.log.best_streak.max(self.log.streak);
            self.drops.last_kill = self.log.ticks;
            if solo && self.progress.kills % 3 == 1 {
                self.drops.spawn(RENOWN, e.pos, 1);
            }
            if self.log.legends & legends::WILDFIRE != 0 && self.progress.kills.is_multiple_of(10) {
                nova(&mut self.friendly, &self.gear, e.pos, 12, Sanctuary.tint());
            }
            let bonus = match self.progress.kills % 300 {
                150 => REPAIR,
                45 | 195 => WAKE_DROP,
                _ => 0,
            };
            if bonus != 0 {
                self.drops.spawn(
                    bonus,
                    Point(
                        e.pos.0.clamp(50 * UNIT, 1150 * UNIT),
                        e.pos.1.clamp(30 * UNIT, 330 * UNIT),
                    ),
                    1,
                );
            }
            false
        });
    }

    fn step(&mut self) {
        self.status.hit = 0;
        self.status.dashed = 0;
        self.bursts.retain_mut(|(_, _, t, _, _)| {
            *t -= 1;
            *t > 0
        });
        if self.warp.is_some() {
            self.transit();
            return;
        }
        self.drops.advance();
        self.age = self.age.wrapping_add(1).max(1);
        self.log.ticks = self.log.ticks.saturating_add(1);
        if self.log.ticks - self.drops.last_kill > 2 * HZ {
            self.log.streak = 0;
        }
        for p in &mut self.pilots {
            p.near_misses = 0;
        }
        if self.drops.next != Next::Fight {
            self.withdraw();
            self.fly();
            self.friendly.clear();
            if self.progress.midwave == EXITING {
                self.try_gate();
            } else {
                self.collect();
            }
            return;
        }
        // Give the wreck time to fall before leaving the district.
        if self.status.remaining > 0 && self.hp == 0 {
            self.collect();
            self.withdraw();
            self.aftermath();
            return;
        }
        self.formations();
        if self.status.boss != 0 {
            self.boss_pass();
            self.fire();
        }
        let before_attacks = self.hp;
        self.core_marks.before = self.hp;
        for e in &mut self.enemies {
            e.marks.before = e.hp;
        }
        self.fly();
        self.legend_fire();
        self.wake();
        self.pulses();
        self.attack();
        // Point-blank clusters can deal more than a phase in one tick.
        // Allow overkill across a break, but never erase an entire phase.
        if self.status.boss != 0 && self.deck.stage < self.deck.stages {
            let phase = self.max_hp / u32::from(self.deck.stages);
            self.hp = self.hp.max(before_attacks.saturating_sub(phase));
        }
        let before_grazes = self.status.grazes;
        let mut tribute = 0;
        let s = &mut self.status;
        let mut struck = |p: &mut Pilot, seat: usize, bursts: &mut Vec<Burst>| {
            if p.shield != 0 {
                return;
            }
            if !self.practice {
                p.hp -= 1;
            }
            self.log.streak = 0;
            p.shield = 75 + self.gear.value(Insulation) + self.gear.protection;
            s.hit = 1;
            bursts.push((p.pos, ROSE, 18, 0, seat as u8));
            if self.gear.level(Sanctuary) > 0 {
                nova(
                    &mut self.friendly,
                    &self.gear.for_pilot(p),
                    p.pos,
                    self.gear.value(Sanctuary) as i32,
                    Sanctuary.tint(),
                );
            }
        };
        // Only the red-ringed aircraft can ram. Resolve after player fire,
        // sharing the same shield window as bullets and dashes.
        for (seat, p) in self.pilots.iter_mut().enumerate() {
            if p.hp > 0
                && self
                    .enemies
                    .iter()
                    .any(|e| e.kind == PLANE && e.pos.1 >= 0 && e.pos.near(p.pos, CONTACT))
            {
                struck(p, seat, &mut self.bursts);
            }
        }
        let mut cleanse = Vec::new();
        let frozen = self.stasis != 0;
        self.stasis = self.stasis.saturating_sub(1);
        self.hostile.retain_mut(|b| {
            if !frozen && !b.advance() {
                return false;
            }
            for (seat, p) in self.pilots.iter_mut().enumerate() {
                if p.hp == 0 {
                    continue;
                }
                if self.gear.level(RoyalGuard) > 0
                    && p.guard == 0
                    && b.pos.near(p.satellite(self.age), 15)
                {
                    p.guard = self.gear.value(RoyalGuard);
                    self.bursts
                        .push((b.pos, RoyalGuard.tint(), 16, BLOCK_FX, 0));
                    return false;
                }
                if b.pos.near(p.pos, 9) {
                    struck(p, seat, &mut self.bursts);
                    return false;
                }
                if !b.grazed && p.shield == 0 && b.pos.near(p.pos, 23) {
                    b.grazed = true;
                    p.near_misses += 1;
                    p.near_pos = b.pos;
                    s.grazes = s.grazes.saturating_add(1);
                    let rank = self.gear.level(ClosePass);
                    p.dash = p.dash.saturating_sub(self.gear.value(ClosePass));
                    p.guard = p.guard.saturating_sub(self.gear.value(ClosePass));
                    s.score = s
                        .score
                        .saturating_add(25)
                        .saturating_add(rank.saturating_mul(100));
                    if self.mission.links & HALO != 0 && s.grazes.is_multiple_of(6) {
                        cleanse.push(p.pos);
                    }
                    if self.mission.links & boons::STILL_POINT != 0 {
                        p.special = p.special.saturating_sub(HZ);
                    }
                    if self.gear.level(Tribute) > 0
                        && s.grazes.is_multiple_of(self.gear.value(Tribute))
                    {
                        tribute += 1;
                    }
                }
            }
            true
        });
        for center in cleanse {
            self.hostile.retain(|b| !b.pos.near(center, 150));
            self.bursts.push((center, CYAN, 16, 0, 0));
        }
        if tribute != 0 {
            self.engineer_repair(tribute);
        }
        for (pilot, revive) in self.pilots.iter_mut().zip(&mut self.revives) {
            if pilot.hp == 0 && *revive {
                *revive = false;
                let gear = self.gear.for_pilot(pilot);
                pilot.hp = gear.rescue_hull.max(3).min(gear.capacity().into()) as u8;
                pilot.shield = 120;
                self.bursts.push((pilot.pos, CYAN, 16, 0, 0));
            }
        }
        if self.pilots.iter().all(|p| p.hp == 0) {
            self.status.phase = LOST;
            return;
        }
        if self.log.legends & legends::SIGHT != 0 && before_grazes / 10 != self.status.grazes / 10 {
            for p in &mut self.pilots {
                p.special = 0;
            }
        }
        if self.director.wave.is_some() {
            self.resolve_chapter();
            if self.status.phase == PLAY {
                self.collect();
            }
        } else {
            self.resolve();
            self.collect();
        }
    }

    fn frame(&mut self) {
        let radius = self.radius();
        let nodes = if self.hp > 0 { self.nodes() } else { 0 };
        self.sprites.clear();
        self.sprites.extend(self.warp_sprite());
        self.drops.sprites(&mut self.sprites, self.route);
        if self.progress.midwave == EXITING {
            self.draw_gates();
        }
        for wave in &self.pulses {
            wave.sprites(&mut self.sprites);
        }
        for (rank, level) in self.log.levels.iter_mut().zip(self.gear.levels) {
            *rank = level.min(255) as u8;
        }
        for i in 0..nodes {
            let pos = self.node(i);
            let mut node = pos.sprite(
                NODE,
                [CYAN, GOLD, VIOLET, ROSE][self.deck.stage as usize - 1],
                14,
                self.core.bearing(pos),
            );
            node.seat = i as u8;
            self.sprites.push(node);
        }
        let out = &mut self.sprites;
        out.extend(self.arcs.iter().map(|&(mut s, life)| {
            s.strength = (u16::from(life) * 100 / 6) as u8;
            s
        }));
        let s = &mut self.status;
        s.boss_hp = self.hp;
        s.boss_max = self.max_hp;
        if self.hp > 0 {
            let mut core = self.core.sprite(
                CORE,
                GOLD,
                radius as u16,
                Angle((self.age.wrapping_mul(130)) as u16),
            );
            core.seat = self.gap;
            core.strength = (self.hp * 100 / self.max_hp) as u8;
            out.push(core);
            out.extend(self.core_marks.sprite(self.core, radius));
        }
        for e in &self.enemies {
            let mut sprite = e.sprite(self.mission.target);
            if e.kind == BASE && self.mission.target == TURRET {
                sprite.shield |= 128;
            }
            out.push(sprite);
            out.extend(e.marks.sprite(e.pos, e.radius));
            if e.kind == PLANE && self.drops.next == Next::Fight && (s.boss == 0 || self.hp != 0) {
                out.push(e.pos.sprite(RING, ROSE, CONTACT as u16, Angle::ZERO));
            }
        }
        for b in &self.friendly {
            let mut sprite = b
                .shot
                .pos
                .sprite(b.kind, b.shot.tint, b.radius, b.shot.angle);
            sprite.seat = b.seat;
            sprite.shield = u8::from(b.finisher);
            out.push(sprite);
        }
        for &(pos, tint, time, kind, id) in self.bursts.iter().take(64) {
            let mut burst = pos.sprite(BURST, tint, (34 - time) as u16, Angle((time * 250) as u16));
            burst.shield = kind;
            burst.seat = id;
            out.push(burst);
        }
        for b in &self.hostile {
            out.push(b.pos.sprite(ORB, b.tint, 5, b.angle));
        }
        for (i, p) in self.pilots.iter().enumerate() {
            let gear = self.gear.for_pilot(p);
            let recharge = gear.recharge();
            self.log.capacity[i] = gear.capacity();
            self.log.wake_cooldown[i] = p.wake_cd;
            self.log.special[i] = p.special;
            s.hp[i] = p.hp;
            s.recharge[i] = (100 - (p.dash.min(recharge) * 100 / recharge)) as u8;
            if p.hp > 0 {
                let mut pilot = p.pos.sprite(PILOT, COLORS[i], 17, p.facing);
                pilot.seat = i as u8;
                // Strength below 100 identifies a new volley and its sound.
                if p.released == PRIMARY && (s.boss == 0 || self.hp != 0) {
                    pilot.strength = gear.weapon as u8;
                }
                pilot.shield = p.shield.min(255) as u8;
                out.push(pilot);
                let c = &p.cycle;
                if gear.weapon == 0 {
                    if let Some(age) = c.beam_tick() {
                        let mut ray = p.pos.sprite(AEB_FX, CYAN, AEB_RADIUS as u16, p.facing);
                        ray.seat = i as u8;
                        ray.strength = AEB_DURATION - age;
                        out.push(ray);
                    }
                }
                let mut load = p.pos.sprite(
                    LOADOUT_FX,
                    WEAPON_TINT[gear.weapon],
                    c.reload as u16,
                    p.facing,
                );
                load.seat = i as u8;
                load.strength = match gear.weapon {
                    0 => MAGAZINE - c.spent,
                    1 => c.combo,
                    _ => p.orbs,
                };
                if gear.weapon == 2 {
                    let period = gear.special_reload();
                    load.radius = (100 - 100 * p.special.min(period) / period) as u16;
                }
                out.push(load);
                if p.near_misses != 0 {
                    let points = 25 + 100 * gear.level(ClosePass);
                    let mut fx =
                        p.near_pos
                            .sprite(NEAR_MISS_FX, CYAN, p.near_misses, Angle(points as u16));
                    fx.seat = i as u8;
                    out.push(fx);
                }
                if s.boss == 0 || self.hp != 0 {
                    out.extend(c.sprite(p, i as u8, gear.weapon));
                    out.extend(c.rearm_sprite(p, i as u8, gear.weapon));
                }
                if self.gear.level(RoyalGuard) > 0 && p.guard == 0 {
                    let mut guard = p.satellite(self.age).sprite(
                        RING,
                        GOLD,
                        15,
                        Angle(self.age.wrapping_mul(420) as u16) + Angle(16384),
                    );
                    guard.seat = i as u8;
                    out.push(guard);
                }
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
        let mut run = Self::new(
            input,
            bank.get("best")?.clamp(0, i64::from(u32::MAX)) as u32,
            bank.flag("twin")?,
            bank.get("renown")?.clamp(0, i64::from(u32::MAX)) as u32,
        );
        if input.players <= 1 {
            run.load_career(&bank)?;
        }
        if input.map == "designer" {
            let d = mc_mode_sdk::mc_mode::design::Design::from_payload(&host::inbox_payload()?)
                .ok_or(mc_mode_sdk::HostError::BadArg)?;
            if input.players <= 1 && d.career {
                run.director.saved = bank.get("rewards")? as u32;
            }
            run.director.design = Some(Box::new(d));
            run.fit();
        }
        Ok(run)
    }
    fn tick(&mut self, _: u32) -> HostResult<()> {
        self.director.budget = 64;
        self.director.sounds = 0;
        let previous = (
            self.progress.renown,
            self.log.experience,
            self.log.artifacts,
        );
        let saved = self.director.saved;
        while let Some(e) = host::inbox_next()? {
            match e.kind {
                CONTROL => {
                    if let Some(p) = self.pilots.get_mut(e.seat as usize) {
                        p.input = e;
                    }
                }
                DESIGN_BUTTON => self.trigger(
                    mc_mode_sdk::mc_mode::design::When::Button,
                    Some(e.value as usize),
                ),
                inbox::CLICK if self.progress.midwave == BRANCH && self.status.phase == CHOICE => {
                    self.branch(e.value.wrapping_sub(1) as usize)
                }
                inbox::SIGNAL => self.tune(&host::inbox_name()?, e.value),
                inbox::CLICK if self.status.phase == REFIT => {
                    if self.refit(e.value) {
                        self.save_deck(&Bank::new("self", "career", 1))?;
                    }
                }
                inbox::CLICK => self.choose(e.value.wrapping_sub(1) as usize),
                _ => {}
            }
        }
        if self.status.phase != REFIT {
            self.start_design();
        }
        if self.status.phase == PLAY {
            self.design_step();
        }
        if self.status.phase != REFIT && !self.practice && self.pilots.len() == 1 {
            let bank = Bank::new("self", "career", 1);
            if (
                self.progress.renown,
                self.log.experience,
                self.log.artifacts,
            ) != previous
            {
                self.save_progress(&bank)?;
            }
            let s = &mut self.status;
            if s.phase != PLAY || (self.hp == 0 && s.remaining == CLEAR_TICKS) {
                s.best = s.best.max(s.score);
                bank.set("best", s.best.into())?;
                bank.set_flag("twin", s.unlocked != 0)?;
                bank.set_flag("clear", self.deck.cleared != 0)?;
                bank.save()?;
            }
        }
        if self.director.design.is_some() {
            host::mission_var_set("studio.chapter", self.director.chapter as i64)?;
            host::mission_var_set("studio.counter", self.director.counter.into())?;
            host::mission_var_set("studio.sounds", self.director.sounds as i64)?;
            if saved != self.director.saved && self.pilots.len() == 1 {
                let bank = Bank::new("self", "career", 1);
                bank.set("rewards", self.director.saved.into())?;
                bank.save()?;
            }
        }
        self.frame();
        host::view_record(FLIGHT_LOG, &self.log)?;
        host::view_record(FLIGHT, &self.deck)?;
        host::view_record(MISSION, &self.mission)?;
        host::view_record(PROGRESS, &self.progress)?;
        host::view_record(STATUS, &self.status)?;
        host::view_records(SPRITES, &self.sprites, MAX_SPRITES)
    }
}
export_mode!(Run);
