extend Sortie {
    update graze(i: usize, source: usize, slow: bool) {
        let p = ~self.pilots[i];
        let h = p.h;
        self.fx.push(p.pos().glyph(24, 32, 0x93ffdd));
        if h.barrier > 0 && h.dome == 0 && p.restart == 0 && h.has(HOT_RESTART) {
            p.h.barrier = (h.barrier - h.stat(HOT_RESTART, 15, 3)).max(0);
            p.restart = 8;
        }
        if !h.has(CLOSE_PASS) {
            return;
        }
        p.h.dash = (h.dash - h.stat(CLOSE_PASS, 8, 2)).max(0);
        p.h.special = (h.special - h.stat(QUICK_DRAW, 900, 150)).max(0);
        if h.has(PACESETTER) {
            p.drive = 45;
        }
        if p.graze_time == 0 {
            p.graze = 0;
            p.graze_time = 60;
        }
        p.graze += 1;
        if p.graze % 3 == 0 && p.safe == 0 {
            if h.has(SAFE_LANE) {
                p.h.guard = 12;
                p.safe = 120;
            }
            if h.has(BREAKAWAY) && p.speed() {
                p.h.dash = 0;
                p.h.special = 0;
                p.safe = 120;
            }
        }
        if h.has(ROLLING_THUNDER) && p.rod == 0 && p.speed() {
            p.stock();
            p.rod = 15;
        }
        if h.has(HOT_PURSUIT) {
            self.foes[source].marks[i].tag = 120;
            self.foes[source].marks[i].hot = true;
        }
        if h.has(FAST_HANDS) {
            p.count(2);
            if p.cadence > 0 {
                p.cadence += 15;
            }
        }
        if h.has(SLIP_LANE) && slow && p.slip == 0 {
            p.h.dash = 0;
            p.slip = 45;
        }
        if h.has(SCAVENGER_RUN) {
            for v in ~self.loot {
                if v.near(p.pos(), 300) {
                    *v = p.pos();
                }
            }
        }
        if h.has(SHORT_FUSE) {
            if let Some(m) = self
                .foes
                .iter_mut()
                .map(|e| ~e.marks[i])
                .filter(|m| m.fuse > 0)
                .min_by_key(|m| m.fuse)
            {
                if m.fuse > 1 {
                    m.fuse = 1;
                    m.blast = m.blast * 3 / 2;
                }
            }
        }
    }
    update reflect(i: usize, s: @Round) {
        let p = ~self.pilots[i];
        let h = p.h;
        if p.circuit == 0 && h.barrier > 0 && h.dome == 0 && h.has(CLOSED_CIRCUIT) {
            p.h.barrier = (h.barrier - h.stat(CLOSED_CIRCUIT, 30, 3)).max(0);
            p.circuit = 15;
        }
        if h.has(PERFECT_PARRY) {
            p.parry = 60;
        }
        if h.has(FIRE_SCREEN) && p.fire == 0 {
            p.fire = 15;
            self.patch(i, s.pos, 60);
        }
        if h.has(THREAD_THE_NEEDLE) {
            self.graze(i, s.source, false);
        }
        self.fx.push(s.pos.glyph(24, 30, 0xffdc59));
        let a =
            if self.foes[s.source].hp > 0 { s.pos.aim(self.foes[s.source].pos) } else { s.a + 32768 };
        let base = (s.power * 10).max(20);
        let index = self.bolts.len();
        self.launch(i, RETURN, s.pos, a, 24, 60, 5 + s.power / 2, base, 0, false);
        if let Some(b) = self.bolts.get_mut(index) {
            b.power = base * (100 + h.stat(HARD_RETURN, 75, 25));
        }
    }
    update parry_volume(i: usize, q: Pos, r: i32) {
        for k in 0..self.shots.len() {
            if self.shots[k].speed > 0 && self.shots[k].pos.near(q, r + 6)
                && !screened(@self.peaks, q, self.shots[k].pos, 0)
            {
                let s = self.shots[k];
                self.shots[k].speed = 0;
                self.reflect(i, @s);
            }
        }
    }
    update hurt(i: usize, damage: i32, kind: i32) {
        let p = ~self.pilots[i];
        let h = p.h;
        if !p.active() || h.guard > 0 {
            return;
        }
        let pos = p.pos();
        if h.has(RESERVE_FIELD) && h.barrier == 0 && h.dome == 0 {
            p.h.barrier = h.stat(RESERVE_FIELD, 360, -30);
            p.h.guard = 9;
            if h.has(PHALANX) {
                p.h.dome = 60;
            }
            if h.has(SHATTER_RING) {
                self.splash(i, pos, 155, h.stat(SHATTER_RING, 10000, 2500), 99);
            }
            return;
        }
        let resist = match kind {
            4 | 5 => h.stat(INSULATION, 50, 5).max(h.stat(HEAT_SINK, 40, 5)),
            _ => h.stat(HULL_PLATING, 12, 3),
        };
        let mut loss = damage * (100 - resist) / 100;
        if self.b.room == 0 {
            loss = loss * 2 / 3;
        }
        if kind == 4 || kind == 2 {
            loss = loss * (100 - h.stat(BLAST_MAT, 30, 5)) / 100;
        }
        if p.stock > 0 || h.charge > 0 {
            loss = loss * (100 - h.stat(BRACE, 30, 5)) / 100;
        }
        if !p.speed() {
            loss = loss * (100 - h.stat(BALLAST, 20, 4)) / 100;
        }
        p.h.hp = (p.h.hp - loss).max(0);
        p.h.guard = 26;
        if p.h.hp == 0 && !p.used && h.rank[2] > 0 {
            p.used = true;
            p.h.hp = p.h.max * (25 + 5 * h.rank[2]) / 100;
            p.h.guard = 75;
        }
        if h.has(BACKLASH) {
            self.launch(i, RETALIATE, pos, 0, 0, 18, 140, h.stat(BACKLASH, 60, 20), 60, false);
        }
        if h.has(LIVE_HULL) {
            if let Some(j) = self.nearest(pos, 0, 375) {
                self.damage(i, j, h.stat(LIVE_HULL, 4500, 750), 0, false);
                self.lightning(i, j, 2, h.stat(LIVE_HULL, 4500, 750));
            }
        }
        for j in 0..self.foes.len() {
            if self.foes[j].pos.near(pos, 175) && !screened(@self.peaks, pos, self.foes[j].pos, 0) {
                if h.has(FLASH_FIRE) {
                    self.burn(i, j, 3);
                }
                if h.has(LAST_WORD) {
                    self.plant(i, j, 8000);
                }
            }
        }
    }
    update incoming() {
        let mut reflectors = [false; 4];
        for b in @self.bolts {
            if b.reflect {
                reflectors[b.i] = true;
            }
        }
        let dilation = self.pilots.iter().any(|p| p.active() && p.h.has(TIME_DILATION));
        'round: for mut s in take(~self.shots) {
            if s.speed == 0 {
                continue;
            }
            let mut drag = 0;
            for p in @self.pilots {
                if p.h.has(DRAG_FIELD) && p.pos().near(s.pos, 180 + p.h.stat(LONG_REACH, 108, 20)) {
                    drag = drag.max(if p.h.has(DEAD_WEIGHT) { 30 } else { 15 });
                }
            }
            for z in @self.zones {
                if z.kind == 1 && self.pilots[z.i].h.has(EVENT_RIM) && z.pos.near(s.pos, z.r) {
                    drag = drag.max(if self.pilots[z.i].h.has(DEAD_WEIGHT) { 30 } else { 15 });
                }
            }
            let old = s.pos;
            let numerator = s.speed * if dilation { 70 } else { 100 } * (100 - drag);
            let speed = (numerator + (self.t * 3571) % 10000) / 10000;
            s.pos = s.pos.go(s.a, speed.max(1));
            if !s.pos.inside() {
                continue;
            }
            if screened(@self.peaks, old, s.pos, 5 + s.power / 2) {
                self.fx.push(s.pos.glyph(24, 12, 0xffcf7e));
                continue;
            }
            if self.hit_cover(old, s.pos, 5 + s.power / 2) {
                continue;
            }
            for i in 0..self.pilots.len() {
                let p = ~self.pilots[i];
                if !p.active() {
                    continue;
                }
                let q = p.pos();
                let mut caught = p.h.dome > 0 && !old.near(q, 128) && s.pos.near(q, 128)
                    && !screened(@self.peaks, q, s.pos, 0);
                if p.h.has(CONVOY) {
                    if p.h.has(HIVE_QUEEN)
                        && p.drone_guard == 0
                        && s.pos.near(p.orb(self.t, @self.peaks), 20)
                    {
                        p.drone_guard = 60;
                        caught = true;
                    } else if let Some(v) =
                        self.swarm.iter_mut().find(|v| v.i == i && v.guard == 0 && s.pos.near(v.pos, 14))
                    {
                        v.guard = 60;
                        caught = true;
                    }
                }
                if caught
                    || (reflectors[i]
                        && self
                            .bolts
                            .iter()
                            .any(|b| b.i == i && b.reflect && s.pos.near(b.pos, b.r + 6)
                                && !screened(@self.peaks, b.pos, s.pos, 0)))
                {
                    self.reflect(i, @s);
                    continue 'round;
                }
            }
            for i in 0..self.pilots.len() {
                let p = @self.pilots[i];
                if !p.active() || p.h.guard > 0 {
                    continue;
                }
                if s.pos.near(p.pos(), 19) {
                    self.hurt(i, 750 + 95 * s.power, if s.power > 1 { 2 } else { 1 });
                    reflectors[i] |= self.pilots[i].h.has(BACKLASH);
                    continue 'round;
                }
                if old.near(p.pos(), 42)
                    && s.pos.dist(p.pos()) > old.dist(p.pos())
                    && s.grazed & (1 << i) == 0
                {
                    s.grazed |= 1 << i;
                    self.graze(i, s.source, drag > 0 || dilation);
                }
            }
            self.shots.push(s);
        }
        for i in 0..self.pilots.len() {
            if self.foes.iter().any(|e| e.hp > 0 && e.touches(self.pilots[i].pos(), 12)) {
                self.hurt(i, 1050, 3);
            }
        }
    }
}
