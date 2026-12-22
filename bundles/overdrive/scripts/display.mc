extend Sortie {
    update link(q: Pos, to: Pos, color: u32) {
        let mut v = q.glyph(23, to.0, color);
        v.aux = to.1;
        self.fx.push(v);
    }
    query publish() -> HostResult<()> {
        let logs = self.pilots.iter().map(|p| p.h).collect::<List<_>>();
        let mut out = self.city.clone();
        // Zero radius carries the ordered contour. Positive radii are
        // the corresponding terrain brushes, never extra HUD obstacles.
        for @q in @self.peaks { out.push(q.glyph(15, 0, 0)); }
        for @(q, radius) in @self.summits { out.push(q.glyph(15, radius, 0)); }
        for (j, e) in self.foes.iter().enumerate() {
            if e.hp <= 0 {
                if e.kind == BATTERY {
                    out.push(e.pos.glyph(35, e.r, 0));
                }
                continue;
            }
            let mut v = e.pos.glyph(e.kind, e.r, if e.flash > 0 { 0xffda61 } else { 0xff6854 });
            let (hull, turret) = e.pose();
            v.angle = hull;
            v.turret = turret;
            v.id = j as i32;
            v.aux = (100 * e.hp / e.max).max(1)
                | i32::from(e.objective) << 8
                | i32::from(self.shielded(j)) << 9
                | i32::from(e.exposed > 0) << 10;
            if e.kind == BATTERY {
                v.aux |= e.cd.clamp(0, 255) << 16;
            } else if e.kind == WALL {
                v.aux |= self.wall_joins(j) << 16;
            }
            for m in @e.marks {
                v.aux |= i32::from(m.tag > 0) << 11
                    | i32::from(m.burn > 0) << 12
                    | i32::from(m.fuse > 0) << 13
                    | i32::from(m.shock > 0) << 14
                    | i32::from(m.cut > 0) << 15;
            }
            if e.flash > 0 {
                v.aux |= 1 << 24;
            }
            out.push(v);
            if e.kind == 14 {
                out.push(e.pos.glyph(60, FIELD_RADIUS, 0xff5577));
            }
            if let Some(k) = e.power.filter(|_| self.shielded(j)) {
                let mut cable = e.pos.glyph(31, self.foes[k].pos.0, 0x70edff);
                cable.aux = self.foes[k].pos.1;
                out.push(cable);
            }
            let volley = e.cd < 18 && e.kind >= 4 && !matches(e.kind, 5 | 13 | 14 | 50 | 56 | 59);
            if (e.charging || volley) && !screened(@self.peaks, e.pos, e.aim, 0) {
                let mut line = e.pos.glyph(if e.charging { LANCE_LOCK } else { 23 }, e.aim.0, 0xff635f);
                line.id = e.cd;
                line.aux = e.aim.1;
                out.push(line);
            }
        }
        for (i, p) in self.pilots.iter().enumerate() {
            if p.h.offline != 0 {
                continue;
            }
            let mut v = p.pos().glyph(17, 18, FLAME[p.h.craft as usize]);
            v.id = i as i32;
            v.angle = p.h.face;
            v.aux = p.dash_time;
            out.push(v);
            if p.muzzle.id > 0 {
                out.push(p.muzzle);
            }
            if p.wake > 0 {
                let mut wake = p.departure.glyph(45, p.arrival.0, p.h.core(2).map_or(FLAME[p.h.craft as usize], |c| PAINT[c / 15]));
                wake.aux = p.arrival.1;
                wake.angle = p.direction;
                wake.id = p.wake;
                out.push(wake);
            }
            if let Some(c) = p.h.core(3).filter(|_| p.active()) {
                let mut drone = p.orb(self.t, @self.peaks, @self.towers).glyph(18, 10, PAINT[c / 15]);
                drone.id = i as i32;
                drone.angle = p.drone_face;
                drone.aux = (c / 15) as i32;
                out.push(drone);
            }
        }
        for b in @self.bolts {
            let mut v = b.pos.glyph(
                if b.speed == 0 {
                    21
                } else if b.slot == ATTACK && self.pilots[b.i].h.craft == 2 {
                    22
                } else {
                    20
                },
                b.r,
                b.color,
            );
            v.angle = b.a;
            v.id = b.impulse;
            v.turret = b.slot * 3 + self.pilots[b.i].h.craft;
            v.aux = i32::from(b.reflect) | i32::from(b.slot == RETURN) << 1;
            out.push(v);
        }
        for s in @self.shots {
            let tint = match s.power {
                2 | 3 => 0xffaf38,
                4 => 0xff7040,
                7 | 10 => 0xff3686,
                _ => 0xff4438,
            };
            let mut v = if s.power == MISSILE_POWER {
                s.pos.glyph(56, 14, 0xff943b)
            } else {
                s.pos.glyph(19, 5 + s.power / 2, tint)
            };
            v.angle = s.a;
            out.push(v);
        }
        for (k, s) in self.swarm.iter().enumerate() {
            let mut v = s.pos.glyph(18, 5, if s.ember { PAINT[2] } else { PAINT[8] });
            v.id = k as i32;
            v.aux = s.i as i32;
            if let Some(e) = self.foes.get(s.j) {
                v.angle = s.pos.aim(e.pos);
            }
            out.push(v);
        }
        for z in @self.zones {
            if z.kind > 5 {
                continue;
            }
            let mut v = z.pos.glyph(
                25 + z.kind,
                z.r,
                match z.kind {
                    1 => PAINT[6],
                    2 => PAINT[2],
                    _ => 0xff5245,
                },
            );
            v.aux = z.time;
            v.id = z.age;
            out.push(v);
        }
        // Reserve room for obstacles and live ordnance. Loot can pile up
        // in a prolonged four-pilot fight and has no collision of its own.
        let room = 800usize.saturating_sub(out.len());
        for q in self.loot.iter().take(room.saturating_sub(16)) {
            out.push(q.glyph(25, 10, 0x87ff80));
        }
        // Losses establish persistent wrecks. Keep them ahead of transient
        // sparks in the draw budget even in a busy co-op volley.
        let death = |v: @Glyph| matches(v.kind, 33 | 48 | 49 | 61 | 62 | 64) || (v.kind == MASONRY && v.aux != 0);
        let remaining = 800usize.saturating_sub(out.len());
        out.extend(self.fx.iter().filter(|v| death(v)).take(remaining).copied());
        let remaining = 800usize.saturating_sub(out.len());
        out.extend(self.fx.iter().filter(|v| !death(v)).take(remaining.min(96)).copied());
        host::view_record(MAP, @self.b)?;
        host::view_records(LOG, @logs, 4)?;
        host::view_records(DRAW, @out, 800)
    }
}
