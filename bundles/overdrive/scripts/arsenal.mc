// The same volume draws, damages and parries. A pass holds a stable foe mask
// for its whole life, even through overlapping targets or a change of course.
const ATTACK: i32 = 0;
const SPECIAL: i32 = 1;
const DASH: i32 = 2;
const DRONE: i32 = 3;
const RETURN: i32 = 4;
const SPLINTER: i32 = 5;
const REPEAT: i32 = 6;
const RETALIATE: i32 = 7;
struct Bolt [default] {
    i: usize,
    slot: i32,
    pos: Pos,
    a: i32,
    speed: i32,
    life: i32,
    r: i32,
    power: i32,
    pierce: i32,
    mask: u64,
    seek: bool,
    reflect: bool,
    critical: bool,
    charged: bool,
    carry: i32,
    pass: i32,
    color: u32,
    spare: bool,
    full: bool,
    impulse: i32,
    target: Option<usize>,
    salvo: u32,
}
extend Pilot {
    update reset_weapons() {
        self.h.charge = 0;
        self.h.impulse = 0;
        self.h.vent = 0;
        self.h.windup = 0;
        self.h.volley = 0;
        self.h.special = 0;
        self.cast_queued = false;
        self.cast_held = false;
        self.firing = false;
        self.muzzle.id = 0;
        self.wake = 0;
        self.dash_time = 0;
    }
    update timers() {
        self.h.impulse = 0;
        dec(~self.wake);
        dec(~self.muzzle.id);
        dec(~self.h.vent);
        for v in [
            ~self.h.guard,
            ~self.h.dash,
            ~self.cooldown,
            ~self.drone,
            ~self.drive,
            ~self.turn_cd,
            ~self.safe,
            ~self.slip,
            ~self.parry,
            ~self.restart,
            ~self.circuit,
            ~self.cadence,
            ~self.combo,
            ~self.hatch,
            ~self.well,
            ~self.fire,
            ~self.tracer,
            ~self.repeat,
            ~self.drone_guard,
        ] {
            dec(v);
        }
        if self.h.has(GROUND_ROD) {
            self.rod += 1;
            if self.rod == 18 {
                self.rod = 0;
                self.stock();
            }
        }
        if self.h.dome > 0 {
            dec(~self.h.dome);
        } else {
            dec(~self.h.barrier);
        }
        let rate = 100
            + self.h.stat(DEEP_CELL, 12, 4)
            + if self.cadence > 0 { self.h.stat(FAST_FEED, 35, 5) } else { 0 };
        self.h.special = (self.h.special - rate).max(0);
    }
    // A tap commits through release. A fresh press in the last four ticks
    // of recovery buffers one follow-up. Releasing a hold never queues one.
    update advance_special(down: bool) -> bool {
        let tap = down && !self.cast_held;
        self.cast_held = down;
        if self.h.windup > 0 {
            dec(~self.h.windup);
            if self.h.windup > 0 {
                return false;
            }
            self.h.volley = self.h.volley_ticks();
            self.h.vent = 15;
            self.assigned = 0;
            // Salvos can overlap. Give each its own first-hit boon, even
            // when a previous seeker lands late. All expire within 63 ticks.
            self.salvo = (self.salvo + 1) % 32;
            self.pending_hits |= 1 << self.salvo;
        } else if self.h.volley > 0 {
            dec(~self.h.volley);
            if self.h.volley % 2 != 0 {
                return false;
            }
        } else {
            if self.h.special == 0 && (down || self.cast_queued) {
                self.cast_queued = false;
                self.firing = false;
                self.h.charge = 0;
                self.h.windup = self.h.special_windup();
                self.h.vent = 0;
            } else if tap && self.h.special <= 400 {
                self.cast_queued = true;
            }
            return false;
        }
        if self.h.volley == 0 {
            self.h.special = self.h.recovery();
        }
        self.h.impulse = 100;
        true
    }
    update stock() {
        self.stock = (self.stock + 1).min(if self.h.has(CAPACITOR) { 2 } else { 1 });
    }
    update count(n: i32) {
        if !self.h.has(CADENCE) {
            return;
        }
        if self.combo == 0 {
            self.chain = 0;
            self.combo = 60;
        }
        self.chain += n;
        if self.chain >= 4 {
            self.chain -= 4;
            self.cadence = self.cadence.max(self.h.stat(CADENCE, 90, 12));
            // Fast Hands can start the next set with a spare hit.
            self.combo = if self.chain > 0 { 60 } else { 0 };
        }
    }
}
extend Sortie {
    update launch(
        i: usize,
        slot: i32,
        pos: Pos,
        a: i32,
        speed: i32,
        life: i32,
        r: i32,
        damage: i32,
        pierce: i32,
        seek: bool,
    ) {
        if self.bolts.len() >= 128 {
            return;
        }
        let h = @self.pilots[i].h;
        let core = if slot < 4 { h.core(slot as usize) } else { None };
        let reflect = core.is_some_and(|c| c < 4) || slot == RETALIATE;
        let color = if slot == RETURN { 0xffca50 } else { core.map_or(FLAME[h.craft as usize], |c| PAINT[c / 15]) };
        let extra = if slot == ATTACK && h.has(LANCE_TIP) {
            1
        } else if slot == SPECIAL && h.has(CUT_THROUGH) {
            60
        } else {
            0
        };
        self.bolts.push(Bolt {
            i,
            slot,
            pos,
            a,
            speed,
            life,
            r,
            power: damage * 100,
            salvo: self.pilots[i].salvo,
            impulse: if slot == ATTACK || slot == SPECIAL { h.impulse } else { 0 },
            pierce: pierce + extra + if (pierce + extra) > 0 && h.has(DEEP_BORE) { 1 } else { 0 },
            reflect,
            seek,
            color,
            pass: self.t * 128 + self.bolts.len() as i32,
            ..Default::default()
        });
    }
    update fly(i: usize) {
        let p = ~self.pilots[i];
        p.timers();
        let pos = p.pos();
        let bits = p.input.value;
        let aim = Pos(p.input.x.clamp(-2000, 3600) as i32, p.input.y.clamp(-2000, 3120) as i32);
        if aim != pos {
            p.h.face = pos.aim(aim);
        }
        let a = p.h.face;
        let x = i32::from(bits & 2 != 0) - i32::from(bits & 1 != 0);
        let y = i32::from(bits & 8 != 0) - i32::from(bits & 4 != 0);
        let moving = x != 0 || y != 0;
        let dir = if moving { Pos(0, 0).aim(Pos(x, y)) } else { a };
        if moving
            && p.fast > 0
            && ((dir - p.move_dir) as i16).unsigned_abs() > 13500
            && p.h.has(BANK_TURN)
        {
            p.drive = p.drive.max(p.h.stat(BANK_TURN, 60, 8));
            if p.turn_cd == 0 && p.h.has(REVERSAL) {
                p.turn = 1;
                p.turn_cd = 60;
            }
        }
        p.move_dir = dir;
        if bits & ROLL != 0 && p.h.dash == 0 {
            p.direction = dir;
            p.dash_time = 6;
            p.departure = pos;
            p.wake = 14;
            p.h.dash = 54 * (100 - p.h.stat(LIGHT_FRAME, 15, 3)) / 100;
            p.h.guard = p.h.guard.max(7);
            if p.h.has(OVERTAKE) {
                p.drive = p.drive.max(36 + 6 * p.h.boost(OVERTAKE));
            }
            if p.h.has(SINK_STEP) {
                self.well(i, pos, 116, 60);
            }
            if self.pilots[i].h.core(2).is_some_and(|c| c != OVERTAKE && c != SINK_STEP) {
                self.launch(i, DASH, pos, dir, 0, 6, 26, 20, 60, false);
            }
        }
        let p = ~self.pilots[i];
        let dash = p.dash_time > 0;
        dec(~p.dash_time);
        p.fast = if moving || dash || p.drive > 0 { p.fast + 1 } else { 0 };
        p.h.bank = if moving { ((dir - a) as i16 as i32 / 64).clamp(-350, 350) } else { 0 };
        let speed = if dash {
            32 * (100 + p.h.stat(OVERTAKE, 25, 5)) / 100
        } else if moving {
            10 + (p.h.stat(TAILWIND, 15, 3) + self.t % 10) / 10
        } else {
            0
        };
        let q = pos.go(if dash { p.direction } else { dir }, speed);
        let q = Pos(q.0.clamp(WEST + 20, EAST - 20), q.1.clamp(NORTH + 20, SOUTH - 20));
        let slide = self.glide(pos, q, PILOT_CLEARANCE, 20);
        self.pilots[i].h.x = slide.0;
        self.pilots[i].h.y = slide.1;
        let p = ~self.pilots[i];
        let h = p.h;
        let pos = p.pos();
        if dash {
            p.arrival = pos;
        }
        let special = p.advance_special(bits & CAST != 0);
        if special {
            match h.craft {
                0 => {
                    for k in -4..=4 {
                        self.launch(
                            i,
                            SPECIAL,
                            pos,
                            a + k * 1720,
                            26,
                            26,
                            11,
                            24,
                            if h.fitted(2) { 60 } else { 0 },
                            false,
                        );
                    }
                }
                1 => {
                    let radius = 196;
                    self.launch(i, SPECIAL, pos, a, 0, 2, radius, 155, 60, false);
                    if h.fitted(2) {
                        self.zone(7, i, pos, radius, 10, 0);
                    }
                }
                _ => {
                    // Fire symmetric pairs from the outside in, keeping
                    // the target split across the entire moving volley.
                    let count = h.volley_ticks() + 2;
                    let spread = (p.h.volley + 1) * 1390 * 8 / count;
                    let mut assigned = p.assigned;
                    for side in [-1, 1] {
                        let target = self.nearest(pos, assigned, 1000).or_else(|| {
                            assigned = 0;
                            self.nearest(pos, 0, 1000)
                        });
                        let next = self.bolts.len();
                        let bearing = a + side * spread;
                        self.launch(i, SPECIAL, pos, bearing, 16, 63, 10, 26, 0, true);
                        if let Some(b) = self.bolts.get_mut(next) {
                            b.target = target;
                            if let Some(j) = target {
                                assigned |= 1 << j;
                            }
                        }
                    }
                    self.pilots[i].assigned = assigned;
                }
            }
        } else if p.h.special_ready() && p.cooldown == 0 {
            let down = bits & SHOOT != 0;
            if down || p.firing {
                let rate = 100
                    + h.stat(QUICK_CYCLE, 12, 3)
                    + if p.cadence > 0 { 20 } else { 0 }
                    + if p.speed() { h.stat(RUN_AND_GUN, 30, 5) } else { 0 };
                match h.craft {
                    0 => {
                        let perfect = h.sweet_spot();
                        if down && h.charge < 36 {
                            p.h.charge += 1;
                            p.firing = true;
                        } else {
                            let power = h.rail_power();
                            p.h.impulse = power;
                            let dmg = if power == 125 {
                                235
                            } else {
                                45 + h.charge.min(perfect) * 5
                            };
                            p.firing = false;
                            p.h.charge = 0;
                            p.cooldown = (600 / rate).max(3);
                            let radius = 9 + power / 20;
                            self.launch(i, ATTACK, pos, a, 48, 23, radius, dmg, 60, false);
                            if h.fitted(0) {
                                self.launch(
                                    i,
                                    ATTACK,
                                    pos.go(a + 16384, 27),
                                    a,
                                    48,
                                    23,
                                    radius - 2,
                                    dmg / 2,
                                    60,
                                    false,
                                );
                            }
                        }
                    }
                    1 => {
                        p.sequence += 1;
                        p.cooldown = (400 / rate).max(2);
                        let heavy = p.sequence % 5 == 0;
                        p.h.impulse = if heavy { 100 } else { 35 };
                        let side = if p.sequence % 2 == 0 { 1 } else { -1 };
                        for k in 0..if heavy && h.fitted(0) { 2 } else { 1 } {
                            self.launch(
                                i,
                                ATTACK,
                                pos.go(a + side * 16384 + k * 32768, 13),
                                a,
                                24,
                                if h.fitted(1) { 18 } else { 12 },
                                if heavy { 13 } else { 8 },
                                if heavy { 78 } else { 28 },
                                if heavy { 60 } else { 0 },
                                false,
                            );
                        }
                    }
                    _ => {
                        p.cooldown = (900 / rate).max(5);
                        p.h.impulse = 75;
                        self.launch(
                            i,
                            ATTACK,
                            pos,
                            a,
                            22,
                            if h.fitted(1) { 32 } else { 23 },
                            27,
                            65,
                            60,
                            false,
                        );
                        if h.fitted(0) {
                            self.launch(i, ATTACK, pos.go(a + 16384, 42), a, 22, 23, 27, 38, 60, false);
                        }
                    }
                }
            }
        }
        let p = ~self.pilots[i];
        if p.h.impulse > 0 {
            let color = h.core(if special { 1 } else { 0 }).map_or(
                FLAME[h.craft as usize], |c| PAINT[c / 15],
            );
            p.muzzle = pos.glyph(46, p.h.impulse, color);
            p.muzzle.angle = a;
            p.muzzle.aux = h.craft + if special { 3 } else { 0 };
            p.muzzle.id = if special { 8 } else { 5 };
        }
        self.drone(i);
    }
    update drone(i: usize) {
        let p = @self.pilots[i];
        let Some(c) = p.h.core(3) else {
            return;
        };
        let q = p.orb(self.t, @self.peaks, @self.towers);
        if p.drone > 0 {
            return;
        }
        let Some(j) = self
            .foes
            .iter()
            .enumerate()
            .filter(|(_, e)| e.hp > 0 && !screened(@self.peaks, q, e.pos, 0))
            .min_by_key(|(_, e)| {
                let m = e.marks[i];
                (
                    if p.h.has(PURSUIT) && m.tag > 0 {
                        -1
                    } else if c == FIREFLY {
                        m.burn
                    } else if c == FUSILIER {
                        m.fuse
                    } else {
                        0
                    },
                    e.pos.dist(q),
                )
            })
            .map(|(j, _)| j)
        else {
            return;
        };
        if c == FUSILIER && self.foes[j].marks[i].fuse > 0 {
            return;
        }
        let a = q.aim(self.foes[j].pos);
        let cooldown = match c {
            ESCORT => 75,
            FIREFLY | FUSILIER | HIVE_QUEEN => 45,
            WINGMAN if p.speed() => 10,
            WINGMAN => 30,
            ANCHOR => 18,
            _ => 60,
        };
        self.pilots[i].drone = (cooldown - if c == ESCORT { 6 } else { 2 } * p.h.boost(c)).max(6);
        self.pilots[i].drone_face = a;
        let mut pulse = q.glyph(47, (c / 15) as i32, PAINT[c / 15]);
        pulse.id = i as i32;
        self.fx.push(pulse);
        let next = self.bolts.len();
        match c {
            ESCORT => self.launch(i, DRONE, q, a, 0, 3, 100, 20, 60, false),
            HIVE_QUEEN => self.shard(i, q, j, 240),
            ANCHOR => self.well(i, q, 104, 18),
            LINE_GUN => self.launch(i, DRONE, q, a, 44, 20, 15, 40, 60, false),
            _ => self.launch(
                i,
                DRONE,
                q,
                a,
                25,
                55,
                11,
                if c == SPOTTER {
                    35
                } else if c == STORM_EYE {
                    30
                } else {
                    20
                },
                0,
                true,
            ),
        }
        if let Some(b) = self.bolts.get_mut(next) {
            b.target = Some(j);
        }
    }
    update firearms() {
        let old = take(~self.bolts);
        let guided = self.shots.iter().enumerate().filter(|(_, s)| s.power == MISSILE_POWER)
            .map(|(i, _)| i).collect::<List<_>>();
        for mut b in old {
            let i = b.i;
            if b.slot == DASH {
                b.pos = self.pilots[i].pos();
            }
            // Keep the launch fan visible for five steps.
            if b.seek && (b.slot != SPECIAL || b.life <= 58) {
                let target = b.target.filter(|@j| self.foes[j].hp > 0 && b.mask & (1 << j) == 0);
                if let Some(j) = target.or_else(|| self.nearest(b.pos, b.mask, 2000)) {
                    let desired = b.pos.aim(self.foes[j].pos);
                    if b.slot == SPECIAL && b.life > 51 {
                        let turn = (desired - b.a) as i16 as i32;
                        b.a += turn.clamp(-3600, 3600);
                    } else {
                        b.a = desired;
                    }
                }
            }
            if b.pierce > 0 && self.pilots[i].h.has(BENT_LIGHT) {
                if let Some(z) = self
                    .zones
                    .iter()
                    .filter(|z| z.kind == 1 && z.pos.near(b.pos, 240))
                    .min_by_key(|z| z.pos.dist(b.pos))
                {
                    if !z.pos.near(b.pos, 45) {
                        b.a = b.pos.aim(z.pos);
                    }
                    b.pierce = 60;
                }
            }
            b.life -= 1;
            let steps = if b.speed > 22 { 3 } else { 1 };
            'step: for k in 0..steps {
                let next = b.pos.go(b.a, b.speed * (k + 1) / steps - b.speed * k / steps);
                if b.speed > 0 && screened(@self.peaks, b.pos, next, b.r) {
                    self.fx.push(next.glyph(24, 17, 0xffcf7e));
                    b.life = 0;
                    break;
                }
                if b.speed > 0 && self.hit_cover(b.pos, next, b.r) {
                    b.life = 0;
                    break;
                }
                // Swept interception also catches a rail round crossing a
                // missile between ticks. Reflecting volumes take precedence.
                if !b.reflect {
                    for @k in @guided {
                        let s = ~self.shots[k];
                        if s.speed > 0 && touches(b.pos, next, s.pos, b.r + 14)
                            && !screened(@self.peaks, next, s.pos, 0)
                        {
                            s.speed = 0;
                            self.fx.push(s.pos.glyph(49, 45, 0xff943b));
                            if b.pierce == 0 {
                                b.life = 0;
                                break 'step;
                            }
                            b.pierce -= 1;
                        }
                    }
                }
                b.pos = next;
                if !b.pos.inside() {
                    b.life = 0;
                    break;
                }
                if b.reflect {
                    self.parry_volume(b.i, b.pos, b.r);
                }
                for j in 0..self.foes.len() {
                    let e = @self.foes[j];
                    if e.hp <= 0 || b.mask & (1 << j) != 0 || !e.touches(b.pos, b.r)
                        || screened(@self.peaks, b.pos, e.pos, 0)
                    {
                        continue;
                    }
                    if e.kind == CAPITAL && b.pierce == 0 && b.speed > 0
                        && self.foes.iter().any(|g| {
                            g.kind == BATTERY && g.hp > 0 && g.in_line(b.pos, b.a, b.r)
                        })
                    {
                        continue;
                    }
                    let wall = e.kind == WALL && b.speed > 0;
                    self.hit(~b, j);
                    if b.pierce == 0 || wall {
                        b.life = 0;
                        break;
                    }
                    b.pierce -= 1;
                }
                if b.life == 0 {
                    break;
                }
            }
            if b.life > 0 && self.bolts.len() < 128 {
                self.bolts.push(b);
            } else if b.spare && b.mask == 0 {
                self.shard(i, b.pos, 99, 120);
            }
        }
    }
}
