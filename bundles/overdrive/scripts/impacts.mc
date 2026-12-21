// Secondary damage never re-enters the direct hit dispatcher. This bounds
// chain effects and keeps Breach, ricochets and on-hit counters independent.
extend Sortie {
    query nearest(pos: Pos, mask: u64, reach: i32) -> Option<usize> {
        self.foes
            .iter()
            .enumerate()
            .filter(|(j, e)| {
                e.hp > 0 && mask & (1 << j) == 0 && pos.near(e.pos, reach)
                    && !screened(@self.peaks, pos, e.pos, 0)
            })
            .min_by_key(|(_, e)| pos.dist(e.pos))
            .map(|(j, _)| j)
    }
    update damage(i: usize, j: usize, raw: i32, chance: i32, expose: bool) -> bool {
        let p = ~self.pilots[i];
        let h = p.h;
        let e = ~self.foes[j];
        if e.hp <= 0 || self.budget <= 0 {
            return false;
        }
        self.budget -= 1;
        let m = ~e.marks[i];
        let near = p.pos().near(e.pos, 270);
        let mut bonus = 100 + h.rank[0] * 2;
        if near {
            bonus += h.stat(CLOSE_QUARTERS, 20, 4);
        }
        if !p.pos().near(e.pos, 480) {
            bonus += h.stat(LONG_SIGHT, 20, 4);
        }
        if e.hp == e.max {
            bonus += h.stat(FIRST_LOOK, 40, 6);
        }
        if ((p.pos().aim(e.pos) - h.face) as i16).unsigned_abs() > 16384 {
            bonus += h.stat(TAIL_GUN, 25, 5);
        }
        if p.red() {
            bonus += h.stat(REDLINE, 25, 4);
        }
        if p.drive > 0 {
            bonus += h.stat(SLIPSTREAM, 15, 3);
        }
        if p.turn != 0 {
            bonus += 100;
            p.turn = 0;
        }
        let chained = p.tracer > 0 && p.trace_id != j;
        let crit = chained
            || m.hot
            || roll(~p.seed, 100)
                < chance
                    + h.stat(FINE_POINT, 4, 1)
                    + if p.parry > 0 { 20 } else { 0 }
                    + if m.sight > 0 { 30 } else { 0 }
                    + if m.tag > 0 { h.stat(BLIND_SPOT, 15, 3) } else { 0 };
        m.hot = false;
        if chained {
            p.tracer = 0;
            p.h.special = (p.h.special - h.stat(COLD_READ, 300, 50)).max(0);
        } else if crit && h.has(TRACERS) {
            p.tracer = h.stat(TRACERS, 60, 6);
            p.trace_id = j;
        }
        let mut target = 100;
        if e.exposed > 0 {
            target += e.bonus;
        }
        if e.marks.iter().any(|m| m.tag > 0) {
            target += 15;
        }
        if e.marks.iter().any(|m| m.cut > 0) {
            target += 20;
        }
        let mult = if crit { 200 + h.stat(CLEAN_KILL, 50, 10) } else { 100 };
        let mut n =
            (raw as i64 * bonus as i64 * target as i64 * mult as i64 / 1000000).min(10000000) as i32;
        if self.shielded(j) {
            n /= if self.b.room == 0 { 2 } else { 4 };
        }
        let e = ~self.foes[j];
        e.hp -= n;
        // Multiple bolts and on-hit effects in the same tick must not skip
        // an entire flagship phase. Opening the next plate happens in defend.
        if e.kind == CAPITAL && (1..=2).contains(@self.b.stage) {
            e.hp = e.hp.max(e.max * (3 - self.b.stage) / 3);
        }
        e.owner = i;
        e.flash = if crit { 6 } else { 2 };
        if expose && h.has(BREACH) {
            e.bonus = e.bonus.max(h.stat(BREACH, 25, 3));
            e.exposed = 90;
        }
        crit
    }
    update splash(i: usize, q: Pos, r: i32, raw: i32, skip: usize) {
        for j in 0..self.foes.len() {
            if j != skip && self.foes[j].pos.near(q, r)
                && !screened(@self.peaks, q, self.foes[j].pos, 0)
            {
                self.damage(i, j, raw, 0, false);
            }
        }
        self.fx.push(q.glyph(24, r, 0xffa445));
    }
    update lightning(i: usize, first: usize, mut jumps: i32, raw: i32) {
        let h = self.pilots[i].h;
        jumps += i32::from(h.has(LONG_ARC));
        let mut j = first;
        let mut mask = 1u64 << first;
        let mut rod = false;
        let range = 300 + h.stat(LONG_ARC, 120, 30);
        for _ in 0..jumps {
            let q = self.foes[j].pos;
            if h.has(STATIC) {
                self.foes[j].marks[i].shock = 120;
            }
            if h.has(BLASTING_CAP) && self.foes[j].marks[i].fuse > 0 {
                self.foes[j].marks[i].fuse = 1;
            }
            let mut next = self.nearest(q, mask, range);
            if next.is_none() && h.has(POWER_GRID) {
                for shard in @self.swarm {
                    if shard.i == i && q.near(shard.pos, range)
                        && !screened(@self.peaks, q, shard.pos, 0)
                    {
                        next = self.nearest(shard.pos, mask, range);
                        if next.is_some() {
                            break;
                        }
                    }
                }
            }
            if next.is_none() && h.has(STORM_CELL) {
                next =
                    self.foes.iter().enumerate().position(|(k, e)| {
                        e.hp > 0 && mask & (1 << k) == 0 && self.shared_well(q, e.pos)
                    });
            }
            let mut amount = raw;
            if h.has(LIGHTNING_ROD) && !rod {
                if let Some(k) = self
                    .foes
                    .iter()
                    .enumerate()
                    .position(|(k, e)| k != j && e.hp > 0 && e.marks[i].tag > 0)
                {
                    next = Some(k);
                    amount *= 2;
                    rod = true;
                }
            }
            if next.is_none() && h.has(STORM_FRONT) {
                next = Some(first);
                if first == j {
                    amount /= 2;
                }
            }
            let Some(k) = next else {
                break;
            };
            if screened(@self.peaks, q, self.foes[k].pos, 0) {
                break;
            }
            mask |= 1 << k;
            j = k;
            self.link(q, self.foes[k].pos, PAINT[1]);
            self.damage(i, k, amount, 0, false);
            if h.has(STATIC) {
                self.foes[k].marks[i].shock = 120;
            }
            if h.has(BLASTING_CAP) && self.foes[k].marks[i].fuse > 0 {
                self.foes[k].marks[i].fuse = 1;
            }
            let p = ~self.pilots[i];
            p.jumps += 1;
            if h.has(INDUCTION) && p.jumps % 4 == 0 {
                p.stock();
            }
        }
    }
    update discharge(i: usize, j: usize) {
        if self.foes[j].marks[i].shock <= 0 {
            return;
        }
        self.foes[j].marks[i].shock = 0;
        let h = self.pilots[i].h;
        self.damage(i, j, h.stat(STATIC, 6000, 1000), 0, false);
        if h.has(OVERLOAD) {
            self.splash(i, self.foes[j].pos, 155, h.stat(OVERLOAD, 4000, 800), j);
        }
    }
    update burn(i: usize, j: usize, n: i32) {
        let h = self.pilots[i].h;
        let e = ~self.foes[j];
        let m = ~e.marks[i];
        m.burn = (m.burn + n).min(25);
        m.heat = 90 + h.stat(SLOW_BURN, 60, 12);
        if m.burn >= 5 && h.has(FLASHOVER) {
            m.burn = 0;
            let q = e.pos;
            self.patch(i, q, 120);
            self.splash(i, q, 130, 12000, 99);
        }
    }
    update plant(i: usize, j: usize, raw: i32) {
        let h = self.pilots[i].h;
        let m = ~self.foes[j].marks[i];
        if m.fuse == 0 {
            m.fuse = 30 + if h.has(LONG_FUSE) { 15 } else { 0 };
            m.packed = 0;
            m.blast = raw;
        }
    }
    update splinters(i: usize, q: Pos) {
        let h = self.pilots[i].h;
        for k in 0..4 {
            let count = self.bolts.len();
            self.launch(
                i,
                SPLINTER,
                q,
                k * 16384,
                17,
                18,
                7,
                15 * (100 + h.stat(SHOT_GROUP, 25, 5)) / 100,
                i32::from(h.has(JAGGED_EDGE)),
                h.has(SHOT_GROUP),
            );
            if let Some(b) = self.bolts.get_mut(count) {
                b.spare = k < 2 && h.has(SPARE_PARTS);
            }
        }
    }
    update hit(b: ~Bolt, j: usize) {
        let i = b.i;
        let p = ~self.pilots[i];
        let h = p.h;
        let q = self.foes[j].pos;
        let n = b.mask.count_ones() as i32;
        let prior = b.mask;
        b.mask |= 1 << j;
        let first_special = b.slot == SPECIAL && p.pending_hits & (1 << b.salvo) != 0;
        let attack = b.slot == ATTACK;
        let direct = b.slot < 4;
        let piercing = b.pierce > 0 || n > 0;
        let mut power = b.power;
        let mut crit = 0;
        if direct {
            let core = h.core(b.slot as usize);
            let mut scale = 100;
            if b.slot != DASH {
                scale += h.stat(ORDNANCE, 10, 2);
            }
            if let Some(c) = core {
                if c >= 15 {
                    scale += 10 * h.boost(c);
                }
                if c == MIRROR_SALVO {
                    scale += h.stat(c, 25, 10);
                }
                if c == DOME_PULSE {
                    scale += h.stat(c, 40, 15);
                }
                if c == MIRROR_WAKE {
                    power = 100 * h.stat(c, 20, 5);
                }
                if c == SEAM_CUT {
                    power = 3000 + n * (1500 + h.stat(DEEP_BORE, 1500, 250));
                }
                if c == ARC_STEP {
                    power = 3000;
                }
                if c == SPOTTER {
                    crit += 50;
                }
            }
            if attack {
                crit += h.stat(NEEDLE_EYE, 15, 3);
                p.strikes += 1;
            }
            if b.slot == SPECIAL {
                p.pending_hits &= !(1 << b.salvo);
                crit += h.stat(DEAD_AIM, 25, 4);
                scale += h.stat(MASS_DRIVER, 20, 4);
                if p.speed() {
                    scale += h.stat(FLYBY, 50, 10);
                }
            }
            if b.slot == DRONE {
                scale += h.stat(MANDIBLES, 25, 5);
                if self.foes[j].marks[i].tag > 0 {
                    scale += h.stat(PURSUIT, 40, 8);
                }
            }
            if b.charged || p.stock > 0 {
                if !b.charged {
                    p.stock -= 1;
                    b.charged = piercing && h.has(RAIL_STRIKE);
                }
                scale += h.stat(GROUND_ROD, 60, 10);
            }
            p.landed += 1;
            p.count(1);
            if h.has(HOT_RESTART) && h.barrier > 0 && h.dome == 0 && p.restart == 0 {
                p.h.barrier = (h.barrier - h.stat(HOT_RESTART, 15, 3)).max(0);
                p.restart = 15;
            }
            if p.landed % 5 == 0 && h.has(BORE_SIGHT) {
                b.pierce += 1;
                b.full = true;
            }
            if h.has(LOCK_ON) {
                if p.last == j && p.repeat > 0 {
                    self.foes[j].marks[i].tag = h.stat(LOCK_ON, 120, 15);
                }
                p.last = j;
                p.repeat = 30;
            }
            if h.has(DEAD_CENTER) && self.foes[j].marks[i].tag > 0 {
                p.marked += 1;
                if p.marked % 3 == 0 {
                    crit = 100;
                }
            }
            power = power * scale / 100;
        }
        let marked = self.foes[j].exposed > 0;
        let was_crit =
            self.damage(i, j, power, if b.critical { 100 } else { crit }, b.reflect || b.slot == RETURN);
        if b.slot == RETURN {
            if h.has(LIVE_WIRE) {
                self.lightning(i, j, 2, power * 40 / 100);
            }
            if h.has(RETURN_TO_SENDER) {
                self.zone(6, i, q, 92, 24, power);
            }
        }
        if !direct {
            return;
        }
        if crit == 100 && h.has(DEAD_CENTER) {
            self.splash(i, q, 125, power / 2, j);
        }
        if n == 0 && was_crit && h.has(SIGHT_PICTURE) {
            b.critical = true;
        }
        if marked && attack && h.has(CROSSFIRE) {
            if let Some(k) = self.nearest(q, 1 << j, 420) {
                self.link(q, self.foes[k].pos, PAINT[0]);
                self.damage(i, k, power * h.stat(CROSSFIRE, 50, 10) / 100, 0, false);
            }
        }
        let m = ~self.foes[j].marks[i];
        if m.fuse > 0 && h.has(PACKED_SHELL) && m.packed < 5 {
            m.packed += 1;
            m.blast += h.stat(PACKED_SHELL, 1200, 200);
            if m.packed == 5 && h.has(EARLY_CALL) {
                m.fuse = 1;
                m.blast *= 2;
            }
        }
        if b.carry > 0 {
            self.burn(i, j, b.carry);
        }
        let p = ~self.pilots[i];
        if attack && h.has(AIRBURST) && p.strikes % 4 == 0 {
            self.splinters(i, q);
        }
        if first_special && h.has(FIREBREAK) {
            self.patch(i, q, h.stat(FIREBREAK, 120, 15));
        }
        if b.slot == SPECIAL && h.craft == 1 {
            let at = self.pilots[i].pos();
            let next = q.go(at.aim(q), 65);
            if matches(self.foes[j].kind, ENGINEER | PATROL | ACE | GIANT | FREIGHT | SHRIKE | GUNSHIP | WALKER)
                && next.inside()
                && !screened(@self.peaks, q, next, self.foes[j].r)
                && !screened(@self.towers, q, next, self.foes[j].r)
            {
                self.foes[j].pos = next;
            }
        }
        match h.core(b.slot as usize).unwrap_or(999) {
            ARC_SHOT => self.lightning(i, j, 1, h.stat(ARC_SHOT, 1800, 400)),
            FORKED_BOLT => self.lightning(i, j, 2, h.stat(FORKED_BOLT, 3500, 600)),
            ARC_STEP | STORM_EYE => self.lightning(i, j, 1, 3000),
            HOT_LEAD => self.burn(i, j, 1),
            FIREBOMB => self.burn(i, j, 3),
            SCORCH_RUN | FIREFLY => self.burn(i, j, 2),
            FUSE_SHOT | TRIPWIRE | FUSILIER => self.plant(i, j, 8000),
            HEAVY_FUSE => self.plant(i, j, 12000),
            SIGHTLINE => self.foes[j].marks[i].sight = 60,
            LANCE_TIP if n == 0 && !b.full => b.power = b.power * h.stat(LANCE_TIP, 75, 5) / 100,
            CUT_THROUGH if n == 0 && !b.full => b.power = b.power * h.stat(CUT_THROUGH, 60, 6) / 100,
            HEAVY_SHOT if self.pilots[i].well == 0 => {
                self.pilots[i].well = 24;
                self.well(i, q, 100, 30);
            }
            COLLAPSE if first_special => self.well(i, q, 185, 90),
            BITE_MARK if self.pilots[i].strikes % 3 == 0 => self.shard(i, q, j, 180),
            BROOD if first_special => {
                for _ in 0..3 {
                    self.shard(i, q, j, 180);
                }
            }
            SCATTER if n == 0 => {
                for _ in 0..2 {
                    self.shard(i, q, j, 120);
                }
            }
            _ => {}
        }
        // Resolve the hit first. A new Fuse can burst, and a bonus crit
        // or Ground Rod charge applies to the next hit.
        if h.has(CLOSE_PASS) && self.pilots[i].landed % 3 == 0 {
            self.close_pass(i, j);
        }
        if !piercing && !b.full {
            return;
        }
        if h.has(HEAT_TRANSFER) {
            b.carry = self.foes[j].marks[i].burn;
        }
        if n == 1 && h.has(FLECHETTES) {
            self.splinters(i, q);
        }
        if n > 0 && h.has(CUT_LINE) {
            for k in 0..self.foes.len() {
                if b.mask & (1 << k) != 0 {
                    let m = ~self.foes[k].marks[i];
                    m.cut = h.stat(CUT_LINE, 90, 15);
                    m.group = b.pass;
                }
            }
        }
        if h.has(SEVER) && self.foes[j].marks[i].cut > 0 {
            let group = self.foes[j].marks[i].group;
            for k in 0..self.foes.len() {
                if j != k && self.foes[k].marks[i].group == group && self.foes[k].marks[i].cut > 0 {
                    self.damage(i, k, power * h.stat(SEVER, 25, 5) / 100, 0, false);
                }
            }
        }
        if prior == 0 && h.has(SHIELD_LANCE) && h.barrier == 0 && h.dome == 0 {
            self.launch(i, REPEAT, q, b.a + 32768, 28, 25, 12, power * 60 / 10000, 60, false);
        }
        if self.pilots[i].cadence > 0 {
            if h.has(AFTERCUT) && self.zones.len() < 64 {
                self.zone(8, i, q, 0, 12, b.a);
                self.zones.last_mut().unwrap().damage = power / 2;
            }
            if h.has(LIGHT_LOOM) {
                for d in [-16384, 16384] {
                    self.launch(i, REPEAT, q, b.a + d, 30, 15, 11, power * 75 / 10000, 60, false);
                }
            }
        }
    }
}
