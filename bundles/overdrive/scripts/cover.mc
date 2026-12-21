// A civic mesh owns one swept collision disc. A tower also joins the
// navigation index until the hit that knocks it down. No bounty or objective.
const CIVILIAN: i32 = 32;
const RUBBLE: i32 = 43;
const MASONRY: i32 = 44;
extend Sortie {
    update block(q: Pos, lot: i32, plan: i32) {
        let start = self.city.len();
        let side = if q.0 < 800 { 40 } else { -40 };
        let buildings = if plan >= 74 {
            list[(if plan % 2 == 0 { 8 } else { 1 }, 0, 0, 58, 6)]
        } else if plan >= 52 {
            list[(2, 0, 0, 48, 4)]
        } else if plan % 3 == 0 {
            list[(3, 0, 0, 43, 3)]
        } else {
            list[(4, -side, -40, 32, 2), (4, -side, 40, 32, 2),
                 (5, side, -40, 22, 2), (6, side, 40, 24, 2)]
        };
        for (slot, (mesh, x, y, radius, hp)) in buildings.into_iter().enumerate() {
            let at = Pos(q.0 + x, q.1 + y);
            let mut v = at.glyph(CIVILIAN, radius, 0);
            v.id = lot * 4 + slot as i32;
            v.aux = mesh;
            v.angle = hp;
            v.turret = hp;
            if matches(mesh, 1 | 8) {
                self.towers.push((at, radius));
            }
            self.city.push(v);
        }
        self.lots[(lot / 10) as usize][(lot % 10) as usize] = (start, self.city.len());
    }
    query cover_index(from: Pos, to: Pos, radius: i32) -> Option<usize> {
        let mut nearest = None;
        let mut best = i32::MAX;
        // All discs fit in their own 160-point lot. Include both borders
        // for grazing hits without scanning an entire city per projectile.
        let margin = radius;
        let x0 = ((from.0.min(to.0) - margin) / 160).max(0);
        let x1 = ((from.0.max(to.0) + margin) / 160).min(9);
        let y0 = ((from.1.min(to.1) - margin - 160) / 160).max(0);
        let y1 = ((from.1.max(to.1) + margin - 160) / 160).min(4);
        for row in y0..=y1 {
            for col in x0..=x1 {
                let (start, end) = self.lots[row as usize][col as usize];
                for j in start..end {
                    let v = self.city[j];
                    if v.kind != CIVILIAN || v.r == 0 { continue; }
                    let q = Pos(v.x, v.y);
                    if screened(@[(q, v.r)], from, to, radius) && from.dist(q) < best {
                        nearest = Some(j);
                        best = from.dist(q);
                    }
                }
            }
        }
        nearest
    }
    update hit_cover(from: Pos, to: Pos, radius: i32) -> bool {
        let Some(j) = self.cover_index(from, to, radius) else { return false; };
        let v = ~self.city[j];
        v.angle -= 1;
        let mut hit = to.glyph(MASONRY, 13, 0xffc776);
        if v.angle == 0 {
            v.kind = RUBBLE;
            if matches(v.aux, 1 | 8) {
                self.towers.retain(|@(c, _)| c != Pos(v.x, v.y));
            }
            hit = Pos(v.x, v.y).glyph(MASONRY, v.r, 0xff7541);
            hit.aux = v.aux;
        }
        self.fx.push(hit);
        true
    }
}
