extend Sortie {
    update link(q: Pos, to: Pos, color: u32) {
        let mut v = q.glyph(23, to.0, color);
        v.aux = to.1;
        self.fx.push(v);
    }
    query publish() -> HostResult<()> {
        let logs = self.pilots.iter().map(|p| p.h).collect::<List<_>>();
        let mut out = self.city.clone();
        for @(q, r) in @self.peaks {
            out.push(q.glyph(15, r, 0xffce76));
        }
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
            }
            for m in @e.marks {
                v.aux |= i32::from(m.tag > 0) << 11
                    | i32::from(m.burn > 0) << 12
                    | i32::from(m.fuse > 0) << 13
                    | i32::from(m.shock > 0) << 14
                    | i32::from(m.cut > 0) << 15;
            }
            out.push(v);
            if let Some(k) = e.power.filter(|_| self.shielded(j)) {
                let mut cable = e.pos.glyph(31, self.foes[k].pos.0, 0x70edff);
                cable.aux = self.foes[k].pos.1;
                out.push(cable);
            }
            if e.cd < 18 && e.kind >= 4 && e.kind != 5 && e.kind != 13 {
                let mut line = e.pos.glyph(23, e.aim.0, 0xff635f);
                line.aux = e.aim.1;
                out.push(line);
            }
        }
        for (i, p) in self.pilots.iter().enumerate() {
            if p.h.offline != 0 {
                continue;
            }
            let mut v = p.pos().glyph(17, 18, 0x70edff);
            v.id = i as i32;
            v.angle = p.h.face;
            out.push(v);
            if let Some(c) = p.h.core(3) {
                let mut drone = p.orb(self.t, @self.peaks).glyph(18, 10, PAINT[c / 15]);
                drone.id = i as i32;
                drone.angle = p.h.face;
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
            v.aux = i32::from(b.reflect) | i32::from(b.slot == RETURN) << 1;
            out.push(v);
        }
        for s in @self.shots {
            let mut v = s.pos.glyph(19, 5 + s.power / 2, 0xff604a);
            v.angle = s.a;
            out.push(v);
        }
        for s in @self.swarm {
            out.push(s.pos.glyph(18, 5, PAINT[8]));
        }
        for q in @self.loot {
            out.push(q.glyph(25, 10, 0x87ff80));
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
            out.push(v);
        }
        out.extend(self.fx.iter().take(96).copied());
        host::view_record(MAP, @self.b)?;
        host::view_records(LOG, @logs, 4)?;
        host::view_records(DRAW, @out, 800)
    }
}
