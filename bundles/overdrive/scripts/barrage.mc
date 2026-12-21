// A lance commits to the point it marked, even if the pilot subsequently
// dashes across it. Test the visible segment against each pilot, not just
// the target at the end. Solid terrain and destructible cover stop the shot.
extend Sortie {
    // Decide the weapon before the warning. Crossing a phase threshold
    // cannot turn an already announced salvo into a different attack.
    query next_lance(j: usize) -> bool {
        let e = @self.foes[j];
        let salvo = e.alarm + 1;
        match e.kind {
            LANCE | SHRIKE => true,
            FRIGATE => self.b.faction == 1 && salvo % 2 == 1,
            DESTROYER | WALKER => salvo % 2 == 0,
            BATTERY => match self.b.region {
                0 => self.b.stage >= 2 && j == 4,
                1 => j == 1 || j == 4,
                2 => j % 2 == 0 || self.b.stage == 3,
                3 => j == 2,
                _ => (salvo + j as i32) % 2 == 0,
            },
            _ => false,
        }
    }
    query lance_end(from: Pos, mut to: Pos) -> Pos {
        if let Some(j) = self.cover_index(from, to, 0) {
            // End the visible beam at the facade, even if this shot brings
            // it down. Pilots *before* the building are still in the path.
            let v = self.city[j];
            let face = [(Pos(v.x, v.y), v.r)];
            let mut near = from;
            let mut far = to;
            for _ in 0..12 {
                let q = Pos((near.0 + far.0) / 2, (near.1 + far.1) / 2);
                if screened(@face, from, q, 0) {
                    far = q;
                } else {
                    near = q;
                }
            }
            to = far;
        }
        to
    }
    update lance(from: Pos, to: Pos) {
        if screened(@self.peaks, from, to, 0) { return; }
        let to = self.lance_end(from, to);
        self.hit_cover(from, to, 0);
        let mut beam = from.glyph(62, to.0, 0xff415b);
        beam.aux = to.1;
        self.fx.push(beam);
        for k in 0..self.pilots.len() {
            if screened(@[(self.pilots[k].pos(), LANCE_RADIUS)], from, to, 0) {
                self.hurt(k, 1590, 5);
            }
        }
    }
    update barrage(j: usize, radar: bool) {
        let e = ~self.foes[j];
        let pos = e.pos;
        let kind = e.kind;
        let aim = e.aim;
        let a = e.face;
        let stage = if matches(kind, CAPITAL | BATTERY) {
            self.b.stage
        } else {
            1 + (2 - e.hp * 3 / e.max).clamp(0, 2)
        };
        e.alarm += 1;
        let salvo = e.alarm;
        let cd = match kind {
            CAPITAL => 78 - 11 * stage,
            BATTERY => 100 - 9 * stage,
            GIANT | ACE => 61,
            LANCE | SHRIKE => 94,
            GUNSHIP | CORVETTE | CRUISER => 123,
            WALKER | DESTROYER | FRIGATE => 84,
            _ => 115,
        };
        e.cd = ((cd - if radar { 12 } else { 0 }) * 100 / self.pace).max(24);
        let beam = e.charging;
        e.charging = false;
        let missiles = match kind {
            GUNSHIP | CORVETTE => 1,
            CRUISER => 2,
            FRIGATE if self.b.faction == 2 => 1,
            BATTERY if !beam && matches(self.b.region, 1 | 3 | 4) => 1,
            CAPITAL if stage >= 2 && self.b.region >= 1 => stage,
            _ => 0,
        };
        if beam {
            self.lance(pos, aim);
        }
        if missiles > 0 {
            // Guided rounds occupy the ordinary ordnance budget and never
            // consume permanent target slots or alter the mission counter.
            let active = self.shots.iter().filter(|s| s.power == MISSILE_POWER).count() as i32;
            for k in 0..missiles.min(8 + self.b.pressure - active) {
                if self.shots.len() >= 164 { break; }
                self.shots.push(Round {
                    pos,
                    a: a + (k * 2 + 1 - missiles) * 8700,
                    speed: 9,
                    power: MISSILE_POWER,
                    source: j,
                    grazed: 0,
                });
            }
        }
        let heavy = matches(kind, GIANT | CAPITAL);
        let base = match kind {
            _ if beam => 0,
            GUNSHIP | CORVETTE => 0,
            GIANT | CAPITAL => 12 + stage * 4,
            AA | BATTERY | ACE => 3,
            DESTROYER | WALKER => 7,
            FRIGATE => 4,
            CRUISER => 9,
            BOAT if salvo % 2 == 0 => 5,
            PATROL => [1, 3, 2][self.b.faction as usize],
            _ => 1,
        };
        // Stagger fractional shots from small salvos over five volleys.
        let count = base + (base * self.b.pressure + salvo % 5) / 5;
        for k in 0..count {
            if self.shots.len() >= 164 { break; }
            if heavy && (k + salvo) % 6 == 0 { continue; }
            let angle = match kind {
                CAPITAL => self.broadside(a, k, count, salvo),
                GIANT => k * 65536 / count + salvo * 1800,
                PATROL if self.b.faction == 1 => a + (k - count / 2) * 340,
                PATROL if self.b.faction == 2 => a + (2 * k + 1 - count) * 1320,
                ACE if salvo % 2 == 0 => a + k / 3 * 760,
                FRIGATE => a + (k % 2 * 2 - 1) * (560 + k / 4 * 1320),
                BOAT | CRUISER | DESTROYER | WALKER => a + (k - count / 2) * 1850,
                _ => a + (k - count / 2) * 2350,
            };
            let speed = match kind {
                CAPITAL | GIANT => 6 + stage,
                ACE if salvo % 2 == 0 => 15 - 4 * (k % 3),
                FRIGATE => 12 - 4 * (k / 2 % 2),
                PATROL => [14, 12 - 3 * (k % 3), 9][self.b.faction as usize],
                BOAT if count == 1 => 12,
                _ => 7,
            };
            let power = match kind {
                CAPITAL => 10,
                WALKER | CRUISER | DESTROYER | FRIGATE => 7,
                BOAT if count == 1 => 7,
                ACE if salvo % 2 == 0 => 3,
                PATROL if self.b.faction == 0 => 2,
                AA | BOAT | BATTERY => 4,
                _ => 1,
            };
            self.shots.push(Round { pos, a: angle, speed, power, source: j, grazed: 0 });
        }
        if (kind == AA || heavy || (radar && kind == PATROL))
            && !screened(@self.peaks, pos, aim, 0)
        {
            self.zone(4, 0, aim, if heavy { 112 } else { 68 }, if radar { 32 } else { 48 }, 0);
        }
        if kind == FREIGHT {
            self.zone(4, 0, pos, 88, 60, 0);
        }
        if kind == CAPITAL {
            self.lanes(salvo);
        }
        for i in 0..self.pilots.len() {
            self.discharge(i, j);
        }
    }
}
