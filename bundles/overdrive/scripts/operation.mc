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
const GENERATOR: i32 = 14;
// 15..49 are scene events. The renderer uses these same unit tags.
const WALL: i32 = 50;
const LANCE: i32 = 51;
const CORVETTE: i32 = 52;
const DESTROYER: i32 = 53;
const SHRIKE: i32 = 54;
const GUNSHIP: i32 = 55;
const WALKER: i32 = 57;
const CRUISER: i32 = 58;
const CARRIER: i32 = 59;
const FRIGATE: i32 = 66;
const MISSILE_POWER: i32 = 9;
const FIELD_RADIUS: i32 = 184;
const SURVIVAL: i32 = 65 * RATE;
fn vitality(kind: i32) -> (i32, i32) {
    // Base hull and collision radius in arena points.
    match kind {
        PLANT => (336, 54),
        WORKS => (560, 90),
        HANGAR_PAD => (532, 90),
        RADAR => (280, 34),
        AA => (336, 34),
        ENGINEER => (125, 22),
        PATROL => (120, 22),
        FREIGHT => (325, 25),
        BOAT => (410, 47),
        ACE => (1200, 28),
        GIANT => (2450, 54),
        CAPITAL => (7400, 0),
        BATTERY => (650, 42),
        REACTOR => (700, 54),
        GENERATOR => (245, 34),
        WALL => (336, WALL_TILE * 3 / 2),
        LANCE => (340, 34),
        CORVETTE => (390, 46),
        DESTROYER => (760, 58),
        SHRIKE => (148, 21),
        GUNSHIP => (390, 36),
        WALKER => (1980, 53),
        CRUISER => (1100, 76),
        CARRIER => (1320, 82),
        FRIGATE => (795, 47),
        _ => (120, 22),
    }
}
fn naval(kind: i32) -> bool {
    matches(kind, BOAT | CORVETTE | DESTROYER | CRUISER | CARRIER)
}
fn goal(mission: i32, kind: i32) -> bool {
    match mission {
        0 => matches(kind, PLANT | WORKS | HANGAR_PAD),
        1 => matches(kind, PATROL | SHRIKE | GUNSHIP | ACE),
        2 => kind == FREIGHT,
        3 => matches(kind, DESTROYER | CRUISER | CARRIER),
        4 => kind == ACE,
        6 => kind == REACTOR,
        7 => matches(kind, GIANT | WALKER),
        _ => false,
    }
}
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
    charging: bool,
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
            AA | LANCE | BATTERY | CAPITAL => (0, self.face),
            PLANT | WORKS | HANGAR_PAD | RADAR | REACTOR | GENERATOR => (0, 0),
            WALL => (self.course, 0),
            FREIGHT | BOAT | CORVETTE | DESTROYER | CRUISER | CARRIER | WALKER | FRIGATE =>
                (self.course, self.face - self.course),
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
        if self.kind == WALL {
            let x = (pos.0 - self.pos.0).abs();
            let y = (pos.1 - self.pos.1).abs();
            let (along, across) = if self.course == 0 { (x, y) } else { (y, x) };
            return Pos((along - self.r).max(0), (across - WALL_TILE / 2).max(0))
                .near(Pos(0, 0), radius);
        }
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
    GATE_X.iter().any(|@x| {
        q.near(Pos(x, GATE_Y), if x == 800 { 216 } else { 180 })
            || q.near(Pos(x, PAD_Y), PICKUP_RADIUS + 74)
    })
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
    // Three independently breachable sections of 3, 4 and 3 tiles. Damage
    // belongs to a section so each breach is wide enough to shoot through.
    update wall(centre: Pos, course: i32) {
        if self.foes.len() + 3 > 60 { return; }
        let end = WALL_TILE * 7 / 2;
        for offset in [-end, 0, end] {
            self.spawn(WALL, centre.go(course, offset), false, None);
            let section = self.foes.last_mut().unwrap();
            section.course = course;
            if offset == 0 { section.r = WALL_TILE * 2; }
        }
    }
    // Recompute the two end joins from live neighbours, including the
    // next lot. Broken links revert to the wall model's closed end caps.
    query wall_joins(j: usize) -> i32 {
        let e = @self.foes[j];
        let mut links = 0;
        for other in @self.foes {
            if other.kind != WALL || other.hp <= 0 || other.course != e.course { continue; }
            let dx = other.pos.0 - e.pos.0;
            let dy = other.pos.1 - e.pos.1;
            let (along, across) = if e.course == 0 { (dx, dy) } else { (dy, dx) };
            if across == 0 && along.abs() == e.r + other.r {
                links |= if along > 0 { 1 } else { 16 };
            }
        }
        links
    }
    update spawn(kind: i32, pos: Pos, objective: bool, power: Option<usize>) {
        if self.foes.len() >= 60 {
            return;
        }
        let scale = if self.b.room == 0 { 75 } else { 100 + self.b.room * 4 }
            + 55 * (self.pilots.len() as i32 - 1);
        let (hp, radius) = vitality(kind);
        let max = hp * scale * self.difficulty / 100;
        let r = if kind == CAPITAL { BEAM[self.b.region as usize] } else { radius };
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
    // Two connected ridgelines grow in from the western and eastern cliffs.
    // The end spurs taper back to the boundary, leaving both ingress lanes
    // open. Neighbouring slopes overlap even on the narrowest survey.
    update ridges() {
        let coast = self.b.coast();
        if coast == OCEAN { return; }
        let mut seed = roll(~self.seed, 65536) as u32;
        let stretch = match coast {
            2..=5 => 100,
            8 | 9 => 140,
            _ => 123,
        };
        for (edge, inward) in [(WEST, 1), (EAST, -1)] {
            for k in 0..9 {
                // Six high points and twelve shoulders. At the largest
                // world scale their footprints fit 6*16² + 12*14² samples.
                let base = if matches(k, 2 | 4 | 6) {
                    136 + roll(~seed, 14)
                } else {
                    120 + roll(~seed, 10)
                };
                let radius = base * stretch / 100;
                let inset = if k == 0 || k == 8 {
                    0
                } else {
                    (radius * (41 + roll(~seed, 35)) / 100).min(304 - radius)
                };
                let y = 140 * k + roll(~seed, 15) - 7;
                self.peaks.push((Pos(edge + inward * inset, y), radius));
            }
        }
    }
    update enter(mission: i32, reward: i32) {
        self.b.region = BOSS_ROOMS.iter().position(|@n| self.b.room <= n).unwrap_or(4) as i32;
        self.b.mission = mission;
        self.b.reward = reward;
        self.b.faction = [0, 2, 1, 0, 1][self.b.region as usize];
        self.b.stage = i32::from(mission == 9);
        self.alert = false;
        self.b.phase = FLIGHT;
        self.b.age = 0;
        self.b.bonus = 0;
        self.b.seconds = 0;
        self.b.power = 0;
        self.b.targets = 0;
        self.foes.clear();
        self.city.clear();
        self.lots = Default::default();
        self.peaks.clear();
        self.towers.clear();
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
        self.routes();
        self.ridges();
        if mission == 9 || mission == 8 {
            self.districts(@[]);
        }
        if mission == 8 {
            self.b.phase = STORE;
            for p in ~self.pilots {
                p.offer(MARKET);
            }
            return;
        }
        if mission == 9 {
            self.spawn(CAPITAL, Pos(800, 385), true, None);
            for [x, y] in GUN_PORTS[self.b.region as usize] {
                self.spawn(BATTERY, Pos(800 + x, 385 + y), false, None);
            }
            if self.b.pressure > 0 {
                self.escort(self.b.pressure, false);
            }
            return;
        }
        if mission == 3 {
            self.fleet();
            return;
        }
        let tier = self.b.region;
        let main_gun = if tier > 0 { LANCE } else { AA };
        let mut tags = match mission {
            0 => list[PLANT, WORKS, HANGAR_PAD, RADAR, AA, ENGINEER],
            1 => list[PATROL, PATROL, SHRIKE, ACE],
            2 => list[FREIGHT, FREIGHT, FREIGHT, main_gun, PATROL],
            4 => list[ACE, ENGINEER, HANGAR_PAD, main_gun, FRIGATE],
            5 => list[PATROL, HANGAR_PAD, RADAR, PATROL],
            6 => list[PLANT, REACTOR, REACTOR, RADAR, AA, ENGINEER],
            _ => list[if tier % 2 == 1 { WALKER } else { GIANT }, main_gun, ENGINEER],
        };
        // Every region has its own garrison. Keep the first flight light.
        // The caldera's reactor yards carry a second battery and a walker.
        if self.b.room > 0 && mission != 1 {
            if matches(mission, 0 | 6) {
                tags.push(main_gun);
                if tier == 4 {
                    tags.push(WALKER);
                    tags.push(LANCE);
                }
            }
            if matches(mission, 0 | 6) || tier >= 1 {
                tags.push(GENERATOR);
            }
            let doctrine = [
                [PATROL, AA, SHRIKE],
                [FREIGHT, LANCE, GUNSHIP],
                [SHRIKE, GUNSHIP, LANCE],
                [GUNSHIP, SHRIKE, AA],
                [LANCE, SHRIKE, GUNSHIP],
            ];
            for _ in 0..1 + tier / 2 {
                let kind = doctrine[tier as usize][roll(~self.seed, 3) as usize];
                tags.push(kind);
            }
        }
        let sites = tags
            .iter()
            .map(|@kind| encounter::Site {
                tag: kind as u16,
                cost: 1,
                objective: goal(mission, kind),
                requires: (tags[0] == PLANT && matches(kind, WORKS | HANGAR_PAD | AA | LANCE | REACTOR))
                    .then_some(0),
            })
            .collect::<List<_>>();
        let recipe = encounter::Recipe {
            columns: 10,
            rows: 7,
            pitch: 160,
            clearance: 34,
            budget: tags.len() as u16,
            obstacles: 0,
        };
        let plan = recipe.generate(self.seed, @sites).unwrap();
        // Keep the recipe's dependencies and seed, then fit its plan to
        // surveyed lots. Place production on level ground, support near
        // the plant and anti-air batteries on the approaches.
        let mut occupied = List::new();
        for site in plan.sites {
            let kind = site.tag as i32;
            let want = Pos(site.x, site.y);
            let core = occupied.first().copied().unwrap_or(want);
            let near = match kind {
                PLANT => Pos(if want.0 < 800 { 390 } else { 1210 }, 505),
                WORKS | ENGINEER | REACTOR => core,
                HANGAR_PAD if self.b.coast() == 0 => Pos(if core.0 < 800 { 1270 } else { 340 }, 645),
                HANGAR_PAD => core,
                AA | LANCE => Pos(want.0, 820),
                GENERATOR => Pos(core.0, core.1 + 160),
                _ => want,
            };
            let q = self.parcel(@occupied, near, want, kind)
                .unwrap_or_else(|| self.parcel(@occupied, near, want, PATROL).unwrap());
            occupied.push(q);
            self.spawn(kind, q, site.objective, site.requires.map(usize::from));
        }
        if matches(mission, 0 | 6) {
            let base = occupied[0];
            for side in 0..if tier >= 2 { 3 } else { 1 } {
                let wish = Pos(base.0 + [0, -160, 160][side], base.1 + 160);
                if let Some(q) = self.parcel(@occupied, wish, wish, WALL) {
                    occupied.push(q);
                    let flank = (q.0 - base.0).abs() > (q.1 - base.1).abs();
                    self.wall(q, if flank { 16384 } else { 0 });
                }
            }
        }
        // Start in contact, with inbound wings outside the surveyed lots.
        // Higher pressure adds attackers without filling the base with props.
        let wings = 3 + tier + i32::from(self.pilots.len() > 1)
            + if reward == 19 { 3 } else { 0 }
            + (tags.len() as i32 + 3 + tier) * self.b.pressure / 5;
        self.escort(wings, true);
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
            let mobile = matches(kind, PATROL | ACE | GIANT | SHRIKE | GUNSHIP | FRIGATE);
            if !mobile && lot == 46 {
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
            // Keep land emplacements and their foundations off the
            // permanent gates, including the larger flagship aperture.
            let clearance = if major { 100 } else if kind == WALL { 81 } else { 58 };
            if !mobile && q.1 == 240 && (0..3).any(|j| {
                self.b.gate(j) && q.near(Pos(GATE_X[j], GATE_Y), self.b.gate_radius() + clearance)
            }) {
                continue;
            }
            // Distinct surveyed wall lots may meet edge to edge. The used
            // lot check above already prevents them occupying the same tile.
            if self.foes.iter().any(|e| {
                !(kind == WALL && e.kind == WALL) && e.pos.near(q, e.r + clearance)
            }) {
                continue;
            }
            best = Some(q);
            low = score;
        }
        best
    }
    update districts(used: @[Pos]) {
        let coast = self.b.coast();
        if coast == OCEAN {
            return;
        }
        // Keep these pads after a kill. A changing foundation list would
        // invalidate the whole map under a flying squad.
        for e in @self.foes {
            if matches(e.kind, PLANT | WORKS | HANGAR_PAD | RADAR | AA | REACTOR | LANCE | GENERATOR) {
                self.city.push(e.pos.glyph(34, e.r, 0));
            }
        }
        let mut seed = self.seed;
        let mut blocks = 0;
        let mut woods = 0;
        for n in 0..50 {
            let q = Pos(80 + 160 * (n % 10) as i32, 240 + 160 * (n / 10) as i32);
            let plan = roll(~seed, 100);
            let lot = COAST[coast][n / 10].as_bytes()[n % 10];
            if approach(q) || lot == 46 || used.iter().any(|p| p.near(q, 91))
                || self.foes.iter().any(|e| e.pos.near(q, 81 + e.r))
            {
                continue;
            }
            // Keep the moving hull and launch formation clear. Markets
            // line the runway rather than crossing it.
            if self.b.mission == 9 || (self.b.mission == 8 && (305..1295).contains(@q.0)) {
                continue;
            }
            let forest = matches(self.b.mission, 1 | 5);
            if self.b.region != 4 && lot == 88 && woods < 10
                && plan < if forest { 72 } else { 12 }
            {
                woods += 1;
                self.city.push(q.glyph(GROVE, 68, 0));
                continue;
            }
            // A tower needs a full lot, plus a through lane for the larger
            // walkers. Short buildings shelter ships without trapping them.
            let tower = lot == 88 && (blocks == 1 || (blocks > 1 && plan >= 74))
                && !self.peaks.iter().chain(@self.towers).any(|@(c, r)| q.near(c, r + 172));
            let style = if tower { 74 + plan % 26 } else { plan % 74 };
            self.block(q, n as i32, style);
            blocks += 1;
        }
    }
    query blocked(p: Pos, air: bool) -> bool {
        self.peaks.iter().any(|@(c, r)| p.near(c, r + if air { 14 } else { 0 }))
            || (air && self.towers.iter().any(|@(c, r)| p.near(c, r + 14)))
    }
    // Use the tangent on the side closest to the requested heading. Sweep
    // every candidate segment so a dash cannot tunnel through a narrow rim.
    query glide(p: Pos, q: Pos, margin: i32, edge: i32) -> Pos {
        if p == q { return p; }
        let obstacles = self.peaks.iter().chain(@self.towers).copied();
        let hit = obstacles.filter(|@v| screened(@[v], p, q, margin))
            .min_by_key(|@(c, _)| p.dist(c));
        let Some((c, _)) = hit else { return q; };
        let dx = q.0 - p.0;
        let dy = q.1 - p.1;
        let side = if (p.0 - c.0) * dy >= (p.1 - c.1) * dx { 1 } else { -1 };
        let normal = c.aim(p);
        let speed = p.dist(q).isqrt().max(1);
        for sign in [side, -side] {
            for bend in [16384, 14336, 11264, 8192, 4096] {
                let v = p.go(normal + sign * bend, speed);
                if (WEST + edge..=EAST - edge).contains(@v.0)
                    && (NORTH + edge..=SOUTH - edge).contains(@v.1)
                    && !screened(@self.peaks, p, v, margin)
                    && !screened(@self.towers, p, v, margin)
                {
                    return v;
                }
            }
        }
        p
    }
    query skirt(p: Pos, q: Pos, margin: i32) -> Pos {
        let next = Pos(q.0.clamp(WEST + 55, EAST - 55), q.1.clamp(NORTH + 55, SOUTH - 55));
        self.glide(p, next, margin, 55)
    }
    query shielded(j: usize) -> bool {
        self.foes[j].power.is_some_and(|k| self.foes[k].hp > 0)
    }
    update defend() {
        if self.b.mission == 9 && self.foes.first().is_some_and(|e| e.kind == CAPITAL && e.hp > 0) {
            self.flagship();
        }
        let radar = self.foes.iter().any(|e| e.hp > 0 && e.kind == RADAR);
        self.b.power = self.foes.iter().filter(|e| e.hp > 0 && e.kind == PLANT).count() as i32;
        let age = self.b.age;
        for j in 0..self.foes.len() {
            if self.foes[j].hp <= 0 {
                continue;
            }
            let kind = self.foes[j].kind;
            dec(~self.foes[j].flash);
            if matches(kind, PLANT | RADAR | REACTOR | WALL) {
                continue;
            }
            if naval(kind) {
                self.patrol_ship(j);
            }
            let pos = self.foes[j].pos;
            let Some(target) =
                self.pilots.iter().filter(|p| p.active()).map(Pilot::pos).min_by_key(|q| pos.dist(*q))
            else {
                break;
            };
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
            if kind == GENERATOR {
                for k in 0..self.pilots.len() {
                    let q = self.pilots[k].pos();
                    if pos.near(q, FIELD_RADIUS) && !screened(@self.peaks, pos, q, 0) {
                        self.hurt(k, 1150, 4);
                    }
                }
                continue;
            }
            let e = ~self.foes[j];
            dec(~e.cd);
            if matches(kind, WORKS | HANGAR_PAD | CARRIER) {
                if e.cd == 0 && e.supply > 0 {
                    e.supply -= 1;
                    e.cd = RATE * 7 * 100 / self.pace;
                    let unit = match kind {
                        WORKS if self.b.region >= 2 => WALKER,
                        WORKS => FREIGHT,
                        CARRIER => SHRIKE,
                        _ if self.b.region >= 1 => GUNSHIP,
                        _ => PATROL,
                    };
                    self.spawn(unit, pos, false, None);
                }
                continue;
            }
            if e.cd == LANCE_TICKS && self.next_lance(j) {
                let end = self.lance_end(pos, target);
                self.foes[j].charging = true;
                self.foes[j].aim = end;
            }
            let e = ~self.foes[j];
            if !e.charging && e.cd > 18 {
                e.aim = target;
            }
            // Keep the barrel on the locked world point while its mount
            // moves. A pilot can still dodge after the lock.
            if e.charging || e.cd > 18 || matches(kind, BATTERY | CAPITAL | DESTROYER | CRUISER) {
                e.face = pos.aim(e.aim);
            }
            let a = e.face;
            let speed = match kind {
                PATROL => 5,
                SHRIKE => 8,
                GUNSHIP => 3,
                FRIGATE => 4,
                ACE => 7,
                FREIGHT | WALKER => 2,
                GIANT => 1,
                _ => 0,
            };
            let locked = e.charging;
            if speed > 0 && !locked {
                let dir = if kind == FREIGHT {
                    (age / 280 + j as i32) % 2 * 32768
                } else if kind == FRIGATE && pos.near(target, 600) {
                    // Flank the pilot broadside-on while the battery tracks.
                    a + if j % 2 == 0 { 16384 } else { -16384 }
                } else if pos.near(target, if matches(kind, GUNSHIP | SHRIKE) { 460 } else { 235 }) {
                    a + if j % 2 == 0 { 18500 } else { -18500 }
                } else {
                    a
                };
                e.course = dir;
                self.foes[j].pos = self.skirt(pos, pos.go(dir, speed), self.foes[j].r);
            }
            if self.foes[j].cd == 0 {
                self.barrage(j, radar);
            }
        }
    }
    // Berths at regular intervals beyond the surveyed map. Leave a clear
    // approach near any pilot, even if the squad has split up.
    update escort(count: i32, opening: bool) {
        let start = roll(~self.seed, 12);
        let mut spawned = 0;
        for k in 0..24 {
            let x = WEST + ((start + 5 * (k / 2)) % 12 * 2 + 1) * (EAST - WEST) / 24;
            let q = Pos(x, if k % 2 == 0 { NORTH + 85 } else { SOUTH - 85 });
            if self.pilots.iter().any(|p| p.active() && p.pos().near(q, 300))
                || self.foes.iter().any(|e| e.hp > 0 && e.pos.near(q, e.r + 45))
            {
                continue;
            }
            let kind = match (spawned + self.b.room) % 4 {
                _ if spawned == 0 && !opening && self.b.mission != 5 => FRIGATE,
                0 if self.b.region >= 2 || self.b.mission == 9 => GUNSHIP,
                1 if self.b.room > 0 => SHRIKE,
                2 if self.b.region >= 3 && !opening => ACE,
                _ => PATROL,
            };
            self.spawn(kind, q, opening && self.b.mission == 1, None);
            spawned += 1;
            if spawned == count { break; }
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
                self.escort(5 + self.b.region / 2 + self.b.pressure, false);
            }
            return false;
        }
        if self.b.targets == 0 {
            return true;
        }
        // Breaching the grid or damaging a priority target calls support.
        // Pilots can rush the objective instead of waiting for separate waves.
        if !self.alert && self.b.mission != 9 {
            let breach = self.foes.iter().any(|e| match self.b.mission {
                0 | 6 => e.kind == PLANT && e.hp <= 0,
                4 | 7 => e.objective && e.hp * 2 <= e.max,
                _ => e.objective && e.hp <= 0,
            });
            if breach {
                self.alert = true;
                self.escort(2 + self.b.region + self.b.pressure, false);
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
