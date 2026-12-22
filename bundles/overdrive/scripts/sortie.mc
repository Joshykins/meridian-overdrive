import root::{catalog::*,theatre::*,Angle,Fx,host,Bank,HostResult,ModeInput,InboxEvent};
include hangar;
include rewards;
include operation;
include ridges;
include fleet;
include barrage;
include cover;
include arsenal;
include impacts;
include defense;
include casualties;
include fields;
include display;

struct Pos [copy,default,equal](i32, i32);
extend Pos {
    consume dist(p: Self) -> i32 {
        (self.0 - p.0).pow(2) + (self.1 - p.1).pow(2)
    }
    consume near(p: Self, r: i32) -> bool {
        self.dist(p) <= r * r
    }
    consume aim(p: Self) -> i32 {
        Angle::atan2(Fx::from_int(p.1 - self.1), Fx::from_int(p.0 - self.0)).0 as i32
    }
    consume go(a: i32, n: i32) -> Self {
        let t = Angle(a as u16);
        Self(
            self.0 + ((t.cos().0 * n as i64 + 32768) >> 16) as i32,
            self.1 + ((t.sin().0 * n as i64 + 32768) >> 16) as i32,
        )
    }
    consume inside() -> bool {
        (WEST..EAST).contains(@self.0) && (NORTH..SOUTH).contains(@self.1)
    }
    consume glyph(kind: i32, r: i32, tint: u32) -> Glyph {
        Glyph { x: self.0, y: self.1, kind, r, tint, ..Default::default() }
    }
}
fn dec(v: ~i32) {
    *v = (*v - 1).max(0);
}
fn roll(seed: ~u32, n: i32) -> i32 {
    *seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
    ((*seed as u64 * n as u64) >> 32) as i32
}
struct Pilot [default] {
    h: PilotLog,
    input: InboxEvent,
    seed: u32,
    course: i32,
    drift: i32,
    lost: i32,
    cooldown: i32,
    muzzle: Glyph,
    wake: i32,
    departure: Pos,
    arrival: Pos,
    drone_face: i32,
    dash_time: i32,
    direction: i32,
    firing: bool,
    sequence: i32,
    drone: i32,
    stock: i32,
    fast: i32,
    drive: i32,
    move_dir: i32,
    turn: i32,
    turn_cd: i32,
    safe: i32,
    slip: i32,
    parry: i32,
    rod: i32,
    restart: i32,
    circuit: i32,
    cadence: i32,
    chain: i32,
    combo: i32,
    landed: i32,
    strikes: i32,
    kills: i32,
    jumps: i32,
    bites: i32,
    hatch: i32,
    well: i32,
    fire: i32,
    tracer: i32,
    trace_id: usize,
    last: usize,
    repeat: i32,
    marked: i32,
    drone_guard: i32,
    cast_held: bool,
    cast_queued: bool,
    assigned: u64,
    salvo: u32,
    pending_hits: u32,
}
extend Pilot {
    query pos() -> Pos {
        Pos(self.h.x, self.h.y)
    }
    query speed() -> bool {
        self.fast > 0 || self.drive > 0
    }
    query red() -> bool {
        self.h.has(REDLINE) && self.fast >= 60
    }
    // Retract the orbit along its spoke at obstacles and the arena edge.
    query orb(t: i32, peaks: @[Pos], towers: @[(Pos, i32)]) -> Pos {
        let origin = self.pos();
        for reach in [47, 32, 17] {
            let q = origin.go(t * 500, reach);
            if q.inside() && !screened(peaks, q, q, 10) && towers.iter().all(|@(c, r)| !q.near(c, r + 10)) {
                return q;
            }
        }
        origin
    }
    query active() -> bool {
        self.h.offline == 0 && self.h.hp > 0 && self.h.rebuild == 0
    }
}
struct Sortie [default] {
    b: Brief,
    pilots: List<Pilot>,
    seed: u32,
    t: i32,
    remaining: i32,
    alert: bool,
    foes: List<Foe>,
    city: List<Glyph>,
    lots: [[(usize, usize); 10]; 5],
    peaks: List<Pos>,
    summits: List<(Pos, i32)>,
    towers: List<(Pos, i32)>,
    shots: List<Round>,
    bolts: List<Bolt>,
    zones: List<Zone>,
    swarm: List<Shard>,
    loot: List<Pos>,
    fx: List<Glyph>,
    difficulty: i32,
    pace: i32,
    preview: bool,
    budget: i32,
}
extend Sortie {
    update step() -> HostResult<()> {
        for p in ~self.pilots {
            p.input = Default::default();
        }
        while let Some(e) = host::inbox_next()? {
            if e.kind == 100 && (0..=65535).contains(@e.value) {
                if let Some(p) = self.pilots.get_mut(e.seat as usize) {
                    p.input = e;
                }
            }
        }
        self.advance();
        self.publish()
    }
    update advance() {
        // A result screen may still request frames. Retire the last
        // death signals even when the simulation clock has stopped.
        self.fx.clear();
        if matches(self.b.phase, DEFEAT | VICTORY) {
            return;
        }
        self.budget = 160;
        // A preview can stay open indefinitely without moving any clock.
        if self.b.phase == PREVIEW {
            if self.pilots[0].input.value & USE != 0 {
                self.b.phase = if self.b.mission == 8 { STORE } else { FLIGHT };
            }
            return;
        }
        self.t += 1;
        for p in ~self.pilots {
            p.h.impulse = 0;
            if p.input.value & CONFIRM != 0 {
                p.lost = 0;
                p.h.offline = 0;
            } else {
                p.lost += 1;
                if p.lost > 150 {
                    p.h.offline = 1;
                    p.h.selection = 0;
                }
            }
        }
        if self.b.depart > 0 {
            self.transit_step();
            return;
        }
        for i in 0..self.pilots.len() {
            if !self.pilots[i].active() {
                continue;
            }
            if !self.pilots[i].h.calibrating() {
                self.fly(i);
            }
            if matches(self.b.phase, STORE | RECOVERY) {
                dec(~self.pilots[i].h.installing);
                if self.pilots[i].h.menu != 0 {
                    self.choose(i);
                }
            }
        }
        self.casualties();
        if self.b.phase == FLIGHT {
            self.b.age += 1;
            self.defend();
            self.firearms();
            self.fields();
            self.incoming();
            self.cleanup();
            self.rescue();
            if !self.pilots.iter().any(Pilot::active) {
                if !self.pilots.iter().any(Pilot::settling) {
                    self.b.phase = DEFEAT;
                }
            } else if self.finished() {
                self.clear();
            }
        } else {
            // The space between missions is still flyable. Advance the same
            // weapon and field lifetimes without running enemy or clear logic.
            self.firearms();
            self.fields();
            if self.b.phase == RECOVERY {
                self.collect_reward();
            } else {
                self.gates();
            }
        }
    }
}
