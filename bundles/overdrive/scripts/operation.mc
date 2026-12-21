// Tags are game content. The kit owns the collision-free lattice and links.
const PLANT: i32 = 0;
const WORKS: i32 = 1;
const HANGAR_PAD: i32 = 2;
const RADAR: i32 = 3;
const AA: i32 = 4;
const ENGINEER: i32 = 5;
const PATROL: i32 = 6;
const FREIGHT: i32 = 7;
const BOAT: i32 = 8;
const ACE: i32 = 9;
const GIANT: i32 = 10;
const CAPITAL: i32 = 11;
const BATTERY: i32 = 12;
const REACTOR: i32 = 13;
// Ground emplacements survive longer than a scouting pass. Deck guns
// remain tied to the flagship's original damage budget.
const HEALTH: [i32; 14] = [336, 560, 532, 280, 336, 125, 120, 325, 410, 1100, 2100, 5000, 650, 700];
const SURVIVAL: i32 = 65 * RATE;
const WAVE_DELAY: i32 = 2 * RATE;
struct Mark [copy,default] {
    burn: i32,
    heat: i32,
    fuse: i32,
    blast: i32,
    packed: i32,
    shock: i32,
    sight: i32,
    tag: i32,
    cut: i32,
    group: i32,
    stress: i32,
    hot: bool,
    red: i32,
}
struct Foe [default] {
    pos: Pos,
    home: Pos,
    kind: i32,
    hp: i32,
    max: i32,
    r: i32,
    face: i32,
    course: i32,
    hull: i32,
    cd: i32,
    alarm: i32,
    aim: Pos,
    objective: bool,
    power: Option<usize>,
    supply: i32,
    owner: usize,
    dead: bool,
    exposed: i32,
    bonus: i32,
    marks: [Mark; 4],
    dash: [i32; 4],
    flash: i32,
}
extend Foe {
    // World bearings in arena turns. Only the mount follows the firing
    // solution. Its yaw is relative to the fixed foundation or moving hull.
    query pose() -> (i32, i32) {
        match self.kind {
            AA | BATTERY | CAPITAL => (0, self.face),
            PLANT | WORKS | HANGAR_PAD | RADAR | REACTOR => (0, 0),
            FREIGHT | BOAT => (self.course, self.face - self.course),
            _ => (self.face, 0),
        }
    }
    // At the outline a direct shot can already touch the hull. Give a gun
    // along that ray priority so ordinary repeaters can target deck weapons.
    query in_line(p: Pos, a: i32, r: i32) -> bool {
        let d = Pos(0, 0).go(a, 1024);
        let x = self.pos.0 - p.0;
        let y = self.pos.1 - p.1;
        x * d.0 + y * d.1 >= 0 && (x * d.1 - y * d.0).abs() <= (self.r + r) * 1024
    }
    query touches(pos: Pos, radius: i32) -> bool {
        if self.kind != CAPITAL {
            return pos.near(self.pos, self.r + radius);
        }
        let x = pos.0 - self.pos.0;
        let y = (pos.1 - self.pos.1).abs();
        if self.hull == 1 {
            // Resolute's swept engine nacelles flank a recessed stern.
            if Pos(x, y).near(Pos(x.clamp(-438, -252), 176), 70 + radius) {
                return true;
            }
            return Pos(x, y).near(Pos(x.clamp(-330, 374), 0), 82 + radius);
        }
        if self.hull == 2 && x > 0 {
            // The Glacier bow tapers to a point.
            return x <= HALF_LENGTH + radius
                && y <= (self.r - x / 4).max(16) + radius;
        }
        let along = x.clamp(-HALF_LENGTH + self.r, HALF_LENGTH - self.r);
        Pos(x, y).near(Pos(along, 0), self.r + radius)
    }
}
// Test the full segment against each circular summit, including grazing hits.
// Stay in integer arena coordinates so every pilot gets the same cover.
// Square the perpendicular distance in i64 only after the cheap box reject.
fn screened(peaks: @[(Pos, i32)], from: Pos, to: Pos, margin: i32) -> bool {
    let dx = to.0 - from.0;
    let dy = to.1 - from.1;
    let len = dx * dx + dy * dy;
    peaks.iter().any(|@(c, r)| {
        let rr = r + margin;
        if c.0 < from.0.min(to.0) - rr || c.0 > from.0.max(to.0) + rr
            || c.1 < from.1.min(to.1) - rr || c.1 > from.1.max(to.1) + rr
        {
            return false;
        }
        let x = c.0 - from.0;
        let y = c.1 - from.1;
        let along = x * dx + y * dy;
        if along <= 0 {
            return c.near(from, rr);
        }
        if along >= len {
            return c.near(to, rr);
        }
        let cross = (x * dy - y * dx) as i64;
        cross * cross <= (rr * rr) as i64 * len as i64
    })
}
// Only military sites disappear on a clear. Keep permanent cover off
// the gate aprons and the three landing pads used between encounters.
fn approach(q: Pos) -> bool {
    GATE_X.iter().any(|@x| q.near(Pos(x, GATE_Y), 175) || q.near(Pos(x, PAD_Y), 160))
}
struct Round [copy] {
    pos: Pos,
    a: i32,
    speed: i32,
    power: i32,
    source: usize,
    grazed: u8,
}
extend Sortie {
    update spawn(kind: i32, pos: Pos, objective: bool, power: Option<usize>) {
        if self.foes.len() >= 60 {
            return;
        }
        let scale = if self.b.room == 0 { 75 } else { 100 + self.b.room * 4 }
            + 55 * (self.pilots.len() as i32 - 1);
        let max = HEALTH[kind as usize] * scale * self.difficulty / 100;
        let r = match kind {
            CAPITAL => BEAM[self.b.region as usize],
            BATTERY => 42,
            GIANT => 54,
            WORKS | HANGAR_PAD => 90,
            PLANT | REACTOR => 54,
            BOAT => 47,
            RADAR | AA => 34,
            _ => 22,
        };
        let cd = 35 + roll(~self.seed, 65);
        self.b.targets += i32::from(objective);
        self.foes.push(Foe {
            pos,
            home: pos,
            hull: self.b.region,
            kind,
            hp: max,
            max,
            r,
            objective,
            power,
            cd,
            supply: 3,
            ..Default::default()
        });
    }
    update enter(mission: i32, reward: i32) {
        self.b.region = BOSS_ROOMS.iter().position(|@n| self.b.room <= n).unwrap_or(3) as i32;
        self.b.mission = mission;
        self.b.reward = reward;
        self.b.faction = roll(~self.seed, 3);
        self.b.phase = FLIGHT;
        self.b.wave = i32::from(mission < 8 && mission != 5);
        self.b.next_wave = 0;
        self.b.age = 0;
        self.b.bonus = 0;
        self.b.seconds = 0;
        self.b.power = 0;
        self.b.targets = 0;
        self.foes.clear();
        self.city.clear();
        self.lots = Default::default();
        self.peaks.clear();
        self.shots.clear();
        self.bolts.clear();
        self.fx.clear();
        self.zones.clear();
        self.swarm.clear();
        self.loot.clear();
        for (i, p) in self.pilots.iter_mut().enumerate() {
            p.h.x = 710 + 60 * i as i32;
            p.h.y = 1030;
            p.h.face = 49152;
            p.h.selection = 0;
            p.h.installing = 0;
            p.h.claimed = 0;
            p.h.menu = 0;
            p.h.shop = 0;
            p.reset_weapons();
            p.h.revive = 0;
            p.h.guard = 40;
            p.h.dome = 0;
            p.tracer = 0;
            p.repeat = 0;
        }
        if mission == 9 || mission == 8 {
            self.districts(@[]);
        }
        if mission == 8 {
            self.b.phase = STORE;
            for p in ~self.pilots {
                p.offer(MARKET);
            }
            self.routes();
            return;
        }
        if mission == 9 {
            self.spawn(CAPITAL, Pos(800, 385), true, None);
            for [x, y] in GUN_PORTS[self.b.region as usize] {
                self.spawn(BATTERY, Pos(800 + x, 385 + y), false, None);
            }
            return;
        }
        let mut tags = match mission {
            0 => list[PLANT, WORKS, HANGAR_PAD, RADAR, AA, ENGINEER],
            1 | 5 => list[PATROL, PATROL, PATROL, ACE],
            2 => list[FREIGHT, FREIGHT, FREIGHT, AA, PATROL],
            3 => list[BOAT, BOAT, BOAT, RADAR],
            4 => list[ACE, ENGINEER, HANGAR_PAD],
            6 => list[PLANT, REACTOR, REACTOR, RADAR, AA, ENGINEER],
            _ => list[GIANT, AA, ENGINEER],
        };
        // Faction doctrine and objective independently decide the defenders.
        let budget = if self.b.room == 0 {
            6
        } else {
            7 + self.b.region + roll(~self.seed, 3) + if reward == 19 { 3 } else { 0 }
        };
        let mut cost = tags.iter().map(|@k| if k >= ACE { 3 } else { 1 }).sum::<i32>();
        while cost < budget {
            let doctrine = [[PATROL, AA, RADAR], [AA, AA, ENGINEER], [PATROL, PATROL, HANGAR_PAD]];
            tags.push(doctrine[self.b.faction as usize][roll(~self.seed, 3) as usize]);
            cost += 1;
        }
        let sites = tags
            .iter()
            .map(|@kind| encounter::Site {
                tag: kind as u16,
                cost: if kind >= ACE { 3 } else { 1 },
                objective: self.b.wave > 0,
                requires: (tags[0] == PLANT && matches(kind, WORKS | HANGAR_PAD | AA | REACTOR))
                    .then_some(0),
            })
            .collect::<List<_>>();
        let recipe = encounter::Recipe {
            columns: 10,
            rows: 7,
            pitch: 160,
            clearance: 34,
            budget: cost as u16,
            obstacles: (5 + roll(~self.seed, 4)) as u8,
        };
        let plan = recipe.generate(self.seed, @sites).unwrap();
        // Keep the recipe's dependencies and seed, then fit its plan to
        // surveyed lots. Place production on level ground, support near
        // the plant and anti-air batteries on the approaches.
        let mut occupied = List::new();
        let mut berths = 0;
        for site in plan.sites {
            let kind = site.tag as i32;
            let want = Pos(site.x, site.y);
            let q = if kind == BOAT {
                let p = [Pos(977, 280), Pos(813, 548), Pos(618, 827)][berths];
                berths += 1;
                p
            } else {
                let core = occupied.first().copied().unwrap_or(want);
                let near = match kind {
                    PLANT => Pos(if want.0 < 800 { 390 } else { 1210 }, 505),
                    WORKS | ENGINEER | REACTOR => core,
                    HANGAR_PAD if self.b.coast() == 0 => Pos(if core.0 < 800 { 1270 } else { 340 }, 645),
                    HANGAR_PAD => core,
                    AA => Pos(want.0, 820),
                    _ => want,
                };
                self.parcel(@occupied, near, want, kind)
                    .unwrap_or_else(|| self.parcel(@occupied, near, want, PATROL).unwrap())
            };
            occupied.push(q);
            self.spawn(kind, q, site.objective, site.requires.map(usize::from));
        }
        // Scouts enter from the expanded flanks. Keep them out of the
        // surveyed building lots and away from the launch formation.
        let wings = 2 + self.b.region + i32::from(self.pilots.len() > 1);
        for k in 0..wings {
            let side = if (k + self.b.faction) % 2 == 0 { 1 } else { -1 };
            let q = Pos(800 + side * 920, 720 - k / 2 * 360);
            self.spawn(PATROL, q, self.b.wave > 0, None);
        }
        for (x, y, _) in plan.terrain {
            let want = Pos(x, y);
            if let Some(q) = self.parcel(@occupied, want, want, -1) {
                self.peaks.push((q, 58));
                occupied.push(q);
            }
        }
        // Four larger outcrops on the new approaches. The north row
        // leaves room for reinforcement ingress and the full gate line.
        for (x, y) in [(240, -100), (1360, -100), (240, 1220), (1360, 1220)] {
            let q = Pos(x + roll(~self.seed, 241) - 120, y);
            self.peaks.push((q, 80 + roll(~self.seed, 29)));
        }
        self.districts(@occupied);
        self.remaining = SURVIVAL * 100 / self.pace;
        if self.foes.iter().any(|f| f.kind == RADAR) && roll(~self.seed, 2) == 0 {
            self.b.bonus = 1;
        }
    }
    query parcel(used: @[Pos], near: Pos, want: Pos, kind: i32) -> Option<Pos> {
        let coast = @COAST[self.b.coast()];
        let mut best = None;
        let mut low = 100000000;
        for n in 0..50 {
            let lot = coast[n / 10].as_bytes()[n % 10];
            let q = Pos(80 + 160 * (n % 10) as i32, 240 + 160 * (n / 10) as i32);
            let mobile = matches(kind, PATROL | ACE | GIANT);
            if (kind == -1 && approach(q)) || (!mobile && lot == 46) {
                continue;
            }
            let major = matches(kind, WORKS | HANGAR_PAD);
            let score = near.dist(q) * 3
                + want.dist(q)
                + if !mobile && lot != 88 {
                    if major {
                        3500000
                    } else {
                        155000
                    }
                } else {
                    0
                };
            if score >= low || used.iter().any(|p| p.near(q, 100)) {
                continue;
            }
            // Leave room for the full patrol arc of a boat on the water.
            if self.foes.iter().any(|e| {
                e.pos.near(
                    q,
                    if kind == -1 && e.kind == BOAT { 150 } else { e.r + if major { 100 } else { 58 } },
                )
            }) {
                continue;
            }
            best = Some(q);
            low = score;
        }
        best
    }
    update districts(used: @[Pos]) {
        // The ground is fixed for the entire encounter, including after a kill.
        for e in @self.foes {
            if matches(e.kind, 0..=4 | 13) {
                self.city.push(e.pos.glyph(34, e.r, 0));
            }
        }
        let coast = @COAST[self.b.coast()];
        let mut seed = self.seed;
        for n in 0..50 {
            let q = Pos(80 + 160 * (n % 10) as i32, 240 + 160 * (n / 10) as i32);
            let roll = roll(~seed, 100);
            if approach(q)
                || coast[n / 10].as_bytes()[n % 10] == 46
                || used.iter().any(|p| p.near(q, 91))
            {
                continue;
            }
            // Leave room around the silhouette and break up the outer rows.
            if self.b.mission == 9
                && (self.b.region == 3 || (275..1325).contains(@q.0) || roll < 60 || q.1 <= 400)
            {
                continue;
            }
            if self.foes.iter().any(|e| e.r >= 90 && e.pos.near(q, 165)) {
                continue;
            }
            if roll < 28 && n % 10 > 1 && n % 10 < 8 {
                continue;
            }
            self.block(q, n as i32, roll);
        }
    }
    query blocked(p: Pos, air: bool) -> bool {
        self.peaks.iter().any(|@(c, r)| p.near(c, r + if air { 14 } else { 0 }))
    }
    // Slide around a rock even if an engineer's destination is on the far side.
    query skirt(p: Pos, q: Pos, margin: i32) -> Pos {
        let open = |v: Pos| {
            (WEST + 55..EAST - 55).contains(@v.0)
                && (NORTH + 55..SOUTH - 55).contains(@v.1)
                && !screened(@self.peaks, p, v, margin)
        };
        if open(q) {
            return q;
        }
        let a = p.aim(q);
        for turn in [8192, -8192, 16384, -16384] {
            let step = p.go(a + turn, (p.0 - q.0).abs().max((p.1 - q.1).abs()));
            if open(step) {
                return step;
            }
        }
        p
    }
    query shielded(j: usize) -> bool {
        self.foes[j].power.is_some_and(|k| self.foes[k].hp > 0)
    }
    update defend() {
        let radar = self.foes.iter().any(|e| e.hp > 0 && e.kind == RADAR);
        self.b.power = self.foes.iter().filter(|e| e.hp > 0 && e.kind == PLANT).count() as i32;
        let age = self.b.age;
        for j in 0..self.foes.len() {
            if self.foes[j].hp <= 0 {
                continue;
            }
            let pos = self.foes[j].pos;
            let Some(target) =
                self.pilots.iter().filter(|p| p.active()).map(Pilot::pos).min_by_key(|q| pos.dist(*q))
            else {
                break;
            };
            let kind = self.foes[j].kind;
            if kind == ENGINEER {
                if let Some(k) =
                    self.foes.iter().position(|f| f.hp > 0 && f.hp < f.max && f.kind != ENGINEER)
                {
                    let dest = self.foes[k].pos;
                    if dest.near(pos, 65) {
                        let ally = ~self.foes[k];
                        ally.hp = (ally.hp + 20).min(ally.max);
                        self.link(pos, dest, 0x73ffb0);
                    } else {
                        let dir = pos.aim(dest);
                        self.foes[j].face = dir;
                        self.foes[j].pos = self.skirt(pos, pos.go(dir, 4), 14);
                    }
                }
                continue;
            }
            let e = ~self.foes[j];
            dec(~e.cd);
            dec(~e.flash);
            if kind == WORKS || kind == HANGAR_PAD {
                if e.cd == 0 && e.supply > 0 {
                    e.supply -= 1;
                    e.cd = RATE * 7;
                    let unit = if kind == WORKS { FREIGHT } else { PATROL };
                    // Leave six arrivals of up to six fighters in the
                    // survival pool. Ordinary waves recycle their own slots.
                    if self.b.wave > 0 || self.foes.len() < 24 {
                        self.spawn(unit, pos, self.b.wave > 0, None);
                    }
                }
                continue;
            }
            if matches(kind, PLANT | RADAR | REACTOR) {
                continue;
            }
            let stage = 1 + (2 - e.hp * 3 / e.max).clamp(0, 2);
            if e.cd > 18 {
                e.face = pos.aim(target);
                e.aim = target;
            }
            let a = e.face;
            let speed = match kind {
                PATROL => 5,
                ACE => 7,
                FREIGHT | BOAT => 2,
                GIANT => 1,
                _ => 0,
            };
            if speed != 0 {
                let dir = if kind == FREIGHT {
                    (age / 280 + j as i32) % 2 * 32768
                } else if pos.near(target, 235) {
                    a + 18500
                } else {
                    a
                };
                let q = if kind == BOAT {
                    // Anchor each patrol to a different reach of the channel.
                    let d = Angle((age * 115 + j as i32 * 21117) as u16);
                    // Follow the tangent without jitter from rounded positions.
                    e.course = Pos(0, 0).aim(Pos(d.cos().0 as i32 * 56, -d.sin().0 as i32 * 48));
                    Pos(
                        e.home.0 + (d.sin().0 * 56 / 65536) as i32,
                        e.home.1 + (d.cos().0 * 48 / 65536) as i32,
                    )
                } else {
                    if kind == FREIGHT {
                        e.course = dir;
                    }
                    pos.go(dir, speed)
                };
                self.foes[j].pos = self.skirt(pos, q, self.foes[j].r);
            }
            let e = ~self.foes[j];
            if e.cd > 0 {
                continue;
            }
            let aim = e.aim;
            e.alarm += 1;
            let salvo = e.alarm;
            e.cd = (match kind {
                CAPITAL => 75 - 9 * stage,
                BATTERY => 102,
                GIANT | ACE => 61,
                _ => 115,
            } - if radar { 12 } else { 0 })
                * 100
                / self.pace;
            let heavy = matches(kind, GIANT | CAPITAL);
            let count = if heavy {
                12 + stage * 4
            } else {
                match kind {
                    AA | BATTERY | ACE => 3,
                    BOAT if salvo % 2 == 0 => 5,
                    PATROL => [1, 3, 2][self.b.faction as usize],
                    _ => 1,
                }
            };
            for k in 0..count {
                if self.shots.len() >= 164 {
                    break;
                }
                let angle = if kind == CAPITAL {
                    match self.b.region {
                        0 => k * 65536 / count + salvo * 1800,
                        1 => a + (k - count / 2) * 1500 + if salvo % 2 == 0 { 16000 } else { 0 },
                        2 => k * 65536 / count + if salvo % 2 == 0 { 1300 } else { -1300 },
                        _ => k * 65536 / count + salvo * 2400 + stage * 1200,
                    }
                } else if heavy {
                    k * 65536 / count + salvo * 1800
                } else {
                    match kind {
                        // Interceptors: a fast lance, staggered burst or
                        // paired scissors. Aces alternate fan and burst.
                        PATROL if self.b.faction == 1 => a + (k - 1) * 340,
                        PATROL if self.b.faction == 2 => a + (2 * k - 1) * 1320,
                        ACE if salvo % 2 == 0 => a,
                        BOAT => a + (k - count / 2) * 1850,
                        _ => a + (k - count / 2) * 2350,
                    }
                };
                if heavy && (k + salvo) % 6 == 0 {
                    continue;
                }
                self.shots.push(Round {
                    pos,
                    a: angle,
                    speed: match kind {
                        CAPITAL | GIANT => 6 + stage,
                        ACE if salvo % 2 == 0 => 15 - 4 * k,
                        PATROL => [14, 12 - 3 * k, 9][self.b.faction as usize],
                        BOAT if count == 1 => 12,
                        _ => 7,
                    },
                    power: match kind {
                        CAPITAL => 10,
                        BOAT if count == 1 => 7,
                        ACE if salvo % 2 == 0 => 3,
                        PATROL if self.b.faction == 0 => 2,
                        AA | BOAT | BATTERY => 4,
                        _ => 1,
                    },
                    source: j,
                    grazed: 0,
                });
            }
            if (kind == AA || heavy || (radar && kind == PATROL))
                && !screened(@self.peaks, pos, aim, 0)
            {
                self.zone(4, 0, aim, if heavy { 112 } else { 68 }, if radar { 32 } else { 48 }, 0);
            }
            // Transports leave a timed depth charge for pursuers.
            if kind == FREIGHT {
                self.zone(4, 0, pos, 88, 60, 0);
            }
            if kind == CAPITAL && stage >= 2 {
                for k in 0..stage {
                    self.zone(
                        5,
                        0,
                        Pos(200 + ((salvo + k * 2 + self.b.region) % 6) * 225, 560),
                        54,
                        54,
                        0,
                    );
                }
            }
            for i in 0..self.pilots.len() {
                self.discharge(i, j);
            }
        }
    }
    update reinforce(objective: bool) {
        let final_wave = self.b.wave == 3;
        let count = if objective {
            3 + self.b.region + i32::from(final_wave) + i32::from(self.pilots.len() > 1)
        } else {
            5 + self.b.region / 2
        };
        // Twelve evenly spaced berths on each edge, visited in strides
        // of five. A pilot camping one approach always has a safe gap.
        let start = roll(~self.seed, 12);
        let mut spawned = 0;
        for k in 0..24 {
            let north = (k < 12) != final_wave;
            let x = WEST + ((start + 5 * k) % 12 * 2 + 1) * (EAST - WEST) / 24;
            let q = Pos(x, if north { NORTH + 85 } else { SOUTH - 85 });
            if self.pilots.iter().any(|p| p.active() && p.pos().near(q, 300)) {
                continue;
            }
            let ace = spawned == 0 && ((final_wave && self.b.room > 1)
                || (!objective && self.b.region >= 2));
            self.spawn(if ace { ACE } else { PATROL }, q, objective, None);
            spawned += 1;
            if spawned == count {
                break;
            }
        }
    }
    update finished() -> bool {
        self.b.targets = self.foes.iter().filter(|f| f.hp > 0 && f.objective).count() as i32;
        if self.b.mission == 5 {
            dec(~self.remaining);
            self.b.seconds = (self.remaining + 29) / 30;
            if self.remaining == 0 {
                return true;
            }
            if self.b.age > 0 && self.b.age % (10 * RATE * 100 / self.pace) == 0 {
                self.reinforce(false);
            }
            return false;
        }
        if self.b.targets > 0 {
            return false;
        }
        if self.b.wave == 0 || self.b.wave == 3 {
            return true;
        }
        if self.b.next_wave == 0 {
            // Every old target is dead. Retire all handles into this
            // formation together, including pierce masks and shot owners.
            self.foes.clear();
            self.shots.clear();
            self.bolts.clear();
            self.zones.retain(|z| z.kind < 4);
            for shard in ~self.swarm {
                shard.j = 99;
            }
            for p in ~self.pilots {
                p.tracer = 0;
                p.repeat = 0;
            }
            self.b.next_wave = WAVE_DELAY;
        } else {
            dec(~self.b.next_wave);
            if self.b.next_wave == 0 {
                self.b.wave += 1;
                self.reinforce(true);
            }
        }
        false
    }
    update rescue() {
        for i in 0..self.pilots.len() {
            if self.pilots[i].h.hp > 0 {
                continue;
            }
            let revive = self.pilots.iter().any(|p| {
                p.active() && p.input.value & HELD != 0 && p.pos().near(self.pilots[i].pos(), 90)
            });
            let h = ~self.pilots[i].h;
            h.revive = if revive { h.revive + 1 } else { 0 };
            if h.revive >= 60 {
                h.hp = h.max / 3;
                h.guard = 60;
                h.revive = 0;
            }
        }
    }
}
