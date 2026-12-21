struct Zone [copy,default] {
    kind: i32,
    i: usize,
    pos: Pos,
    r: i32,
    time: i32,
    age: i32,
    value: i32,
    damage: i32,
    struck: u64,
    pilots: u8,
}
struct Shard [default] {
    i: usize,
    pos: Pos,
    j: usize,
    time: i32,
    bite: i32,
    guard: i32,
    ember: bool,
}
extend Sortie {
    update zone(kind: i32, i: usize, pos: Pos, r: i32, time: i32, value: i32) {
        if self.zones.len() < 64 {
            self.zones.push(Zone { kind, i, pos, r, time, value, ..Default::default() });
        }
    }
    update well(i: usize, pos: Pos, r: i32, time: i32) {
        let h = self.pilots[i].h;
        self.zone(1, i, pos, r * (100 + h.stat(HEAVY_CORE, 16, 3)) / 100, time, 0);
    }
    update patch(i: usize, pos: Pos, time: i32) {
        let h = self.pilots[i].h;
        self.zone(2, i, pos, 90 + h.stat(WIDE_DROP, 24, 4), time + h.stat(SMOLDER, 90, 15), 0);
    }
    query shared_well(a: Pos, b: Pos) -> bool {
        self.zones.iter().any(|z| {
            z.kind == 1 && z.pos.near(a, z.r) && z.pos.near(b, z.r)
                && !screened(@self.peaks, z.pos, a, 0) && !screened(@self.peaks, z.pos, b, 0)
        })
    }
    update shard(i: usize, pos: Pos, j: usize, time: i32) {
        if self.swarm.iter().filter(|s| s.i == i).count()
            < 6 + self.pilots[i].h.stat(FULL_NEST, 4, 1).min(6) as usize
        {
            self.swarm.push(Shard { i, pos, j, time, ..Default::default() });
        }
    }
    update insects() {
        let old = take(~self.swarm);
        let mut split = [0u64; 4];
        let counts: [usize; 4] = array_by(|i| old.iter().filter(|s| s.i == i).count());
        for (k, mut s) in old.into_iter().enumerate() {
            let i = s.i;
            let h = self.pilots[i].h;
            let cap = 6 + h.stat(FULL_NEST, 4, 1).min(6) as usize;
            dec(~s.time);
            dec(~s.bite);
            dec(~s.guard);
            if s.time == 0 {
                continue;
            }
            if h.has(PACK_HUNT) {
                if let Some(k) = self.foes.iter().position(|e| e.hp > 0 && e.marks[i].tag > 0) {
                    s.j = k;
                }
            }
            if self.foes.get(s.j).is_none_or(|e| e.hp <= 0) {
                if let Some(k) = self.nearest(s.pos, 0, 2100) {
                    if s.j != 99 && h.has(FEEDING) {
                        s.time += h.stat(FEEDING, 60, 12);
                        if h.has(DIVIDE) && counts[i] < cap && split[i] & (1 << s.j) == 0 {
                            split[i] |= 1 << s.j;
                            self.shard(i, s.pos, k, s.time);
                        }
                    }
                    s.j = k;
                    if s.ember {
                        self.burn(i, k, 2);
                        s.ember = false;
                    }
                }
            }
            if let Some(e) = self.foes.get(s.j).filter(|e| e.hp > 0) {
                let pos = e.pos;
                let j = s.j;
                // Stagger attached Shards around the hull. Keep their actual
                // interception and cutting-beam positions on the visible orbit.
                if s.pos.near(pos, 31) {
                    let perch = pos.go(self.t.wrapping_mul(750) + k as i32 * 25033, 26);
                    let next = if s.pos.near(perch, 9) { perch } else { s.pos.go(s.pos.aim(perch), 9) };
                    if next.inside() && !screened(@self.peaks, s.pos, next, 8)
                        && !disc_hit(@self.towers, s.pos, next, 8)
                    {
                        s.pos = next;
                    }
                }
                if !s.pos.near(pos, 31) || screened(@self.peaks, s.pos, pos, 0) {
                    s.pos = self.skirt(s.pos, s.pos.go(s.pos.aim(pos), 14), 8);
                } else if s.bite == 0 {
                    let p = ~self.pilots[i];
                    p.bites += 1;
                    if h.has(DRUMBEAT) {
                        p.count(1);
                    }
                    s.bite = if h.has(DRUMBEAT) && p.cadence > 0 { 10 } else { 15 };
                    if h.has(DEVOUR) && counts[i] >= cap {
                        s.bite /= 2;
                        if p.bites % 20 == 0 {
                            self.loot.push(pos);
                        }
                    }
                    if h.has(EMBER_SWARM) && e.marks[i].burn > 0 {
                        s.ember = true;
                    }
                    let dmg = (100 + h.stat(MANDIBLES, 25, 5))
                        * if h.has(PACK_HUNT) && e.marks[i].tag > 0 && p.bites % 6 == 0 {
                            36
                        } else {
                            12
                        };
                    self.link(s.pos, pos, if s.ember { PAINT[2] } else { PAINT[8] });
                    self.damage(i, j, dmg, 0, false);
                    if h.has(FEEDING_PIT) {
                        for k in 0..self.foes.len() {
                            if j != k && self.shared_well(pos, self.foes[k].pos) {
                                self.damage(i, k, dmg, 0, false);
                            }
                        }
                    }
                }
            }
            if self.swarm.iter().filter(|v| v.i == i).count() < cap {
                self.swarm.push(s);
            }
        }
    }
    update detonate(i: usize, j: usize, chain: i32) {
        let h = self.pilots[i].h;
        let e = ~self.foes[j];
        let pos = e.pos;
        let m = ~e.marks[i];
        m.fuse = 0;
        let mut dmg = m.blast * (100 + h.stat(LONG_FUSE, 60, 10) + 30 * chain.min(5)) / 100;
        if h.has(COOK_OFF) {
            let n = m.burn.min(5);
            dmg += 2500 * n;
            m.burn -= n;
        }
        let fatal = m.tag > 0 && h.has(FINAL_NOTICE);
        self.fx.push(pos.glyph(24, 120, PAINT[3]));
        for k in 0..self.foes.len() {
            let q = self.foes[k].pos;
            if (q.near(pos, 120) || (h.has(IMPLOSION) && self.shared_well(pos, q)))
                && !screened(@self.peaks, pos, q, 0)
            {
                self.damage(i, k, dmg, if fatal && j == k { 100 } else { 0 }, false);
                let other = ~self.foes[k].marks[i];
                if other.fuse > 0 && h.has(CHAIN_BLAST) {
                    other.fuse = 1;
                    other.red = chain + 1;
                }
            }
        }
        if h.has(SCATTERSHOT) {
            self.splinters(i, pos);
        }
        if fatal && self.foes[j].hp <= 0 {
            if let Some(k) = self.nearest(pos, 1 << j, 2100) {
                self.plant(i, k, 8000);
            }
        }
    }
    update fields() {
        for j in 0..self.foes.len() {
            if self.foes[j].hp <= 0 {
                continue;
            }
            dec(~self.foes[j].exposed);
            if self.foes[j].exposed == 0 {
                self.foes[j].bonus = 0;
            }
            for i in 0..self.pilots.len() {
                let h = self.pilots[i].h;
                let q = self.foes[j].pos;
                let m = ~self.foes[j].marks[i];
                dec(~m.tag);
                dec(~m.cut);
                dec(~m.shock);
                dec(~m.sight);
                dec(~m.heat);
                if m.heat == 0 {
                    m.burn = 0;
                }
                let state = *m;
                if m.fuse > 0 {
                    m.fuse -= 1;
                    if m.fuse == 0 {
                        m.red = 0;
                        self.detonate(i, j, state.red);
                    }
                }
                if state.tag > 0 && h.has(CENTER_MASS) && self.t % 12 == 0 {
                    self.well(i, q, 135, 12);
                }
                if state.burn > 0
                    && self.t % if h.has(BACKDRAFT) && self.pilots[i].red() { 8 } else { 16 } == 0
                {
                    self.damage(
                        i,
                        j,
                        700 * state.burn,
                        if state.tag > 0 && h.has(SIGNAL_FIRE) { 40 } else { 0 },
                        false,
                    );
                    if h.has(HEAT_LIGHTNING) {
                        self.discharge(i, j);
                    }
                }
                if state.burn > 0 && h.has(KINDLING) && self.t % 30 == 0 {
                    if let Some(k) = self.nearest(q, 1 << j, 200) {
                        self.burn(i, k, 1);
                    }
                }
            }
        }
        let wells = self.zones.iter().filter(|z| z.kind == 1).copied().collect::<List<_>>();
        for mut z in take(~self.zones) {
            let i = z.i;
            let h = self.pilots[i].h;
            z.time -= 1;
            z.age += 1;
            match z.kind {
                1 => {
                    if h.has(ANCHOR) && z.r <= 125 && z.age + z.time == 18 {
                        z.pos = self.pilots[i].orb(self.t, @self.peaks, @self.towers);
                    }
                    let pulse = h.has(SINGULARITY) && (z.age % 60 == 0 || (z.age == 1 && z.time < 59));
                    let mut bonus = 0;
                    if pulse {
                        self.shots.retain(|s| {
                            if bonus < 6 && s.pos.near(z.pos, z.r)
                                && !screened(@self.peaks, z.pos, s.pos, 0)
                            {
                                bonus += 1;
                                false
                            } else {
                                true
                            }
                        });
                        self.fx.push(z.pos.glyph(24, z.r, PAINT[6]));
                    }
                    for j in 0..self.foes.len() {
                        let e = @self.foes[j];
                        if e.hp <= 0 || !e.pos.near(z.pos, z.r)
                            || screened(@self.peaks, z.pos, e.pos, 0)
                        {
                            continue;
                        }
                        let q = e.pos;
                        let pull = q.go(q.aim(z.pos), if h.has(HEAVY_CORE) { 6 } else { 3 });
                        if matches(e.kind, ENGINEER | PATROL | FREIGHT | ACE | SHRIKE | GUNSHIP)
                            && !screened(@self.peaks, q, pull, e.r)
                            && !disc_hit(@self.towers, q, pull, e.r)
                        {
                            self.foes[j].pos = pull;
                        }
                        if h.has(CRUSH) && z.age % 15 == 0 {
                            let m = ~self.foes[j].marks[i];
                            let damage = h.stat(CRUSH, 1500, 300) + m.stress;
                            if h.has(TIDAL_STRESS) {
                                m.stress = (m.stress + 500).min(3000);
                            }
                            self.damage(i, j, damage, 0, false);
                        }
                        if pulse {
                            self.damage(i, j, 8000 + 1000 * bonus, 0, false);
                        }
                    }
                }
                2 => {
                    if h.has(FIRE_WHIRL) {
                        if let Some(w) = wells.iter().find(|w| w.pos.near(z.pos, w.r + 100)) {
                            z.pos = w.pos;
                            z.value = 1;
                        }
                    }
                    if z.age % 30 == 0 {
                        for j in 0..self.foes.len() {
                            if self.foes[j].pos.near(z.pos, z.r)
                                && !screened(@self.peaks, z.pos, self.foes[j].pos, 0)
                            {
                                self.damage(i, j, 2000 * (1 + z.value), 0, false);
                                if h.has(FIRESTORM) {
                                    self.burn(i, j, 2);
                                }
                            }
                        }
                    }
                }
                4 | 5 if z.time == 0 => {
                    for k in 0..self.pilots.len() {
                        let q = self.pilots[k].pos();
                        if (z.kind == 4 && q.near(z.pos, z.r) && !screened(@self.peaks, z.pos, q, 0))
                            || (z.kind == 5 && (q.0 - z.pos.0).abs() < z.r)
                        {
                            self.hurt(k, 1600, z.kind);
                        }
                    }
                    self.fx.push(z.pos.glyph(if z.kind == 5 { 48 } else { 49 }, z.r, 0xff5039));
                }
                9 => self.backwash(~z),
                6 if z.time == 0 => {
                    self.splash(i, z.pos, z.r, z.value, 99);
                    self.splinters(i, z.pos);
                }
                7 if z.time == 0 => self.launch(i, SPECIAL, z.pos, 0, 0, 2, z.r, 95, 60, false),
                8 if z.time == 0 => self.launch(
                    i,
                    REPEAT,
                    z.pos.go(z.value + 32768, 90),
                    z.value,
                    28,
                    20,
                    10,
                    z.damage / 100,
                    60,
                    false,
                ),
                _ => {}
            }
            if z.time > 0 && self.zones.len() < 64 {
                self.zones.push(z);
            }
        }
        for e in ~self.foes {
            if !wells.iter().any(|w| e.pos.near(w.pos, w.r)) {
                for m in ~e.marks {
                    m.stress = 0;
                }
            }
        }
        self.insects();
    }
    // An expanding shell gives both sides time to leave its path. Strike
    // each participant only once, even if they follow the moving edge.
    update backwash(z: ~Zone) {
        z.r = z.age * 14;
        self.fx.push(z.pos.glyph(61, z.r, 0xff5577));
        let reached = |p: Pos, r: i32| {
            p.near(z.pos, z.r + r)
                && (z.r <= r + 14 || !p.near(z.pos, z.r - r - 14))
        };
        for i in 0..self.pilots.len() {
            let q = self.pilots[i].pos();
            if z.pilots & (1 << i) == 0 && reached(q, 14) && !screened(@self.peaks, z.pos, q, 0) {
                z.pilots |= 1 << i;
                self.hurt(i, 1800, 4);
            }
        }
        for j in 0..self.foes.len() {
            let e = @self.foes[j];
            if z.struck & (1 << j) == 0 && e.hp > 0 && reached(e.pos, e.r)
                && !screened(@self.peaks, z.pos, e.pos, 0)
            {
                z.struck |= 1 << j;
                self.damage(z.i, j, z.value, 0, false);
            }
        }
    }
    update cleanup() {
        for j in 0..self.foes.len() {
            let e = ~self.foes[j];
            if e.hp > 0 || e.dead {
                continue;
            }
            e.dead = true;
            let pos = e.pos;
            let i = e.owner;
            let mark = e.marks;
            if e.kind == RADAR && self.b.bonus == 1 {
                self.b.bonus = 2;
            }
            let mut burst = pos.glyph(33, e.r, 0xff9653);
            burst.aux = e.kind;
            burst.angle = e.pose().0;
            burst.id = j as i32;
            self.fx.push(burst);
            if e.kind == GENERATOR {
                self.zone(9, i, pos, 0, 26, 42000 + self.b.room * 1400);
            }
            let p = ~self.pilots[i];
            let h = p.h;
            p.kills += 1;
            if h.has(SLIPSTREAM) {
                p.drive = p.drive.max(h.stat(SLIPSTREAM, 60, 8));
            }
            if p.cadence > 0 && h.has(SUSTAINED) {
                p.cadence = (p.cadence + 30).min(180);
            }
            let fifth = p.kills % 5 == 0;
            if fifth && h.has(SCRAP_HEAP) {
                self.loot.push(pos);
            }
            if p.hatch == 0 && h.has(HATCHERY) {
                p.hatch = 30;
                self.shard(i, pos, 99, 150);
            }
            if fifth && h.has(DYING_STAR) {
                self.well(i, pos, 130, h.stat(DYING_STAR, 90, 15));
            }
            if let Some(k) = self.nearest(pos, 1 << j, 2100) {
                for (n, m) in mark.iter().enumerate().take(self.pilots.len()) {
                    if self.pilots[n].h.has(WILDFIRE) && m.burn > 0 {
                        self.burn(n, k, m.burn);
                    }
                    if self.pilots[n].h.has(HANDOFF) && m.tag > 0 {
                        self.foes[k].marks[n].tag = 120;
                    }
                }
            }
        }
        for mut q in take(~self.loot) {
            if let Some(m) = self
                .pilots
                .iter()
                .filter(|v| v.active() && v.h.has(MAGNET))
                .min_by_key(|v| v.pos().dist(q))
            {
                q = q.go(q.aim(m.pos()), 16);
            }
            if !self
                .pilots
                .iter()
                .any(|v| v.active() && q.near(v.pos(), if v.h.has(SCANNER) { 96 } else { 48 }))
            {
                self.loot.push(q);
                continue;
            }
            for (i, p) in self.pilots.iter_mut().enumerate() {
                if !p.active() {
                    continue;
                }
                p.h.heal(100 + p.h.stat(FORAGER, 100, 20));
                p.h.dash = (p.h.dash - p.h.stat(MAGNET, 15, 3)).max(0);
                p.h.special = (p.h.special - p.h.stat(REFIT, 6000, 1000)).max(0);
                if p.h.has(SCAVENGER_RUN) {
                    p.drive = p.drive.max(60);
                }
                if p.h.has(REBIRTH) {
                    for s in ~self.swarm {
                        if s.i == i {
                            s.time = s.time.max(180);
                        }
                    }
                }
            }
        }
    }
}
