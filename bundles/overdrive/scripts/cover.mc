// Each civic mesh owns its own collision disc and three armour pips. The
// drawing record survives demolition to leave a persistent scorch mark.
// No foe slot means no bounty, targeting, chain reactions or objective credit.
const CIVILIAN: i32 = 32;
const ARMOUR: i32 = 3;
const RUBBLE: i32 = 43;
const MASONRY: i32 = 44;
extend Sortie {
    update block(q: Pos, lot: i32, plan: i32) {
        let start = self.city.len();
        let side = if q.0 < 800 { 40 } else { -40 };
        let buildings = if plan % 3 == 0 {
            list[(3, 0, 0)]
        } else {
            list[(4, -side, -40), (4, -side, 40), (5, side, -40), (6, side, 40)]
        };
        for (slot, (mesh, x, y)) in buildings.into_iter().enumerate() {
            let metres = [[17, 11, 5, 5], [27, 15, 11, 0], [27, 15, 8, 0]]
                [self.b.faction as usize][mesh - 3];
            let radius = if self.b.coast() >= 6 { (metres * 14 + 2) / 5 } else { (metres * 5 + 1) / 2 };
            let mut v = Pos(q.0 + x, q.1 + y).glyph(CIVILIAN, radius, 0);
            v.id = lot * 4 + slot as i32;
            v.aux = mesh as i32;
            v.angle = ARMOUR;
            self.city.push(v);
        }
        self.lots[(lot / 10) as usize][(lot % 10) as usize] = (start, self.city.len());
    }
    update hit_cover(from: Pos, to: Pos, radius: i32) -> bool {
        let mut nearest = None;
        let mut best = i32::MAX;
        // Mesh centres are at most 40 from the centre of their 160-point
        // lot and the largest off-centre radius is 42. Include bordering
        // lots even on grazing hits, without scanning an entire city per shot.
        let margin = radius + 3;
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
        let Some(j) = nearest else { return false; };
        let v = ~self.city[j];
        v.angle -= 1;
        let mut hit = to.glyph(MASONRY, 13, 0xffc776);
        if v.angle == 0 {
            v.kind = RUBBLE;
            hit = Pos(v.x, v.y).glyph(MASONRY, v.r, 0xff7541);
            hit.aux = v.aux;
        }
        self.fx.push(hit);
        true
    }
}
