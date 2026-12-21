// Each flank runs north to south. Twelve uneven crests are connected by
// off-centre shoulders and narrow cuts. The two ends return to the wall.
extend Sortie {
    update ridges() {
        if self.b.coast() == OCEAN { return; }
        let mut seed = roll(~self.seed, 65536) as u32;
        for (edge, side) in [(WEST, 1), (EAST, -1)] {
            self.peaks.push(Pos(edge, -175));
            let mut last = 0;
            let mut y = 0;
            for k in 0..RIDGE_CRESTS as i32 {
                let next_y = -100 + 120 * k + roll(~seed, 41) - 20;
                let depth = if k == 0 || k + 1 == RIDGE_CRESTS as i32 {
                    95 + roll(~seed, 56)
                } else if last > 246 {
                    146 + roll(~seed, 77)
                } else {
                    211 + roll(~seed, RIDGE_REACH - 211)
                };
                if k > 0 {
                    let split = 26 + roll(~seed, 17);
                    let cut = 19 + roll(~seed, 38);
                    let spur = 8 + roll(~seed, 35);
                    let offsets = if roll(~seed, 2) == 0 { [-cut, spur] } else { [spur, -cut] };
                    for (f, offset) in [(split, offsets[0]), (split + 33, offsets[1])] {
                        let x = (last + (depth - last) * f / 100 + offset).clamp(68, RIDGE_REACH);
                        self.peaks.push(Pos(edge + side * x, y + (next_y - y) * f / 100));
                    }
                }
                self.peaks.push(Pos(edge + side * depth, next_y));
                last = depth;
                y = next_y;
            }
            self.peaks.push(Pos(edge, 1295));
        }
    }
}

// Segment against circle, including tangencies. Use integers for lockstep.
fn touches(a: Pos, b: Pos, c: Pos, radius: i32) -> bool {
    let dx = b.0 - a.0;
    let dy = b.1 - a.1;
    let len = dx * dx + dy * dy;
    let x = c.0 - a.0;
    let y = c.1 - a.1;
    let along = x * dx + y * dy;
    if along <= 0 { return a.near(c, radius); }
    if along >= len { return b.near(c, radius); }
    let cross = (x * dy - y * dx) as i64;
    cross * cross <= (radius * radius) as i64 * len as i64
}
fn disc_hit(discs: @[(Pos, i32)], from: Pos, to: Pos, margin: i32) -> bool {
    discs.iter().any(|@(c, r)| touches(from, to, c, r + margin))
}
fn cross(a: Pos, b: Pos, p: Pos) -> i32 {
    (b.0 - a.0) * (p.1 - a.1) - (b.1 - a.1) * (p.0 - a.0)
}
fn screened(peaks: @[Pos], from: Pos, to: Pos, margin: i32) -> bool {
    ridge_contact(peaks, from, to, margin).is_some()
}
// Sweep against each rock face, including the solid ground behind it.
// Two non-intersecting segments are closest at an endpoint of at least
// one segment. Project onto the touched face for the glide normal.
fn ridge_contact(peaks: @[Pos], p: Pos, q: Pos, margin: i32) -> Option<Pos> {
    let left = p.0.min(q.0) - margin;
    let right = p.0.max(q.0) + margin;
    if left > WEST + RIDGE_REACH && right < EAST - RIDGE_REACH { return None; }
    for slope in peaks.chunks(RIDGE_POINTS) {
        let west = slope[0].0 == WEST;
        if (west && left > WEST + RIDGE_REACH) || (!west && right < EAST - RIDGE_REACH) { continue; }
        for pair in slope.windows(2) {
            let a = pair[0];
            let b = pair[1];
            if a.1 > p.1.max(q.1) + margin { break; }
            if b.1 < p.1.min(q.1) - margin { continue; }
            if (west && left > a.0.max(b.0)) || (!west && right < a.0.min(b.0)) { continue; }
            let side = if west { 1 } else { -1 };
            let u = side * cross(a, b, p);
            let v = side * cross(a, b, q);
            let inside = (u >= 0 && (a.1..=b.1).contains(@p.1))
                || (v >= 0 && (a.1..=b.1).contains(@q.1));
            let crosses = (u < 0) != (v < 0) && (cross(p, q, a) < 0) != (cross(p, q, b) < 0);
            if inside || crosses || touches(a, b, p, margin) || touches(a, b, q, margin)
                || touches(p, q, a, margin) || touches(p, q, b, margin)
            {
                let dx = b.0 - a.0;
                let dy = b.1 - a.1;
                let len = a.dist(b);
                let t = ((p.0 - a.0) * dx + (p.1 - a.1) * dy).clamp(0, len);
                return Some(Pos(a.0 + dx * t / len, a.1 + dy * t / len));
            }
        }
    }
    None
}
