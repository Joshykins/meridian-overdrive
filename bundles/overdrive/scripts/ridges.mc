// The base of each slope comes from Skyline's heightfield. Only add
// summits on real banks. Keep the same footprint for terrain and collision.
include relief;
extend Sortie {
    update ridges() {
        self.summits.clear();
        let coast = self.b.coast();
        if coast == OCEAN { return; }
        let mut seed = roll(~self.seed, 65536) as u32;
        let step = (SOUTH - NORTH) / (RIDGE_POINTS as i32 - 1);
        for (k, edge, side) in [(0, WEST, 1), (1, EAST, -1)] {
            let mut depths = RIDGE_DEPTH[coast][k];
            if depths.iter().all(|@x| x == 0) { continue; }
            // Twelve possible spurs per flank. Keep their shoulders off
            // water, and within the outer belt reserved for terrain.
            for i in (2..RIDGE_POINTS).step_by(4) {
                if depths[i] < 60 || depths[i - 1] == 0 || depths[i + 1] == 0 { continue; }
                let center = depths[i] - 24 - roll(~seed, 20);
                let r = (46 + roll(~seed, 34)).min(RIDGE_REACH - center);
                if r < step { continue; }
                self.summits.push((Pos(edge + side * center, NORTH + i as i32 * step), r));
                let shoulder = center + (r * r - step * step).isqrt();
                depths[i - 1] = depths[i - 1].max(shoulder);
                depths[i] = depths[i].max(center + r);
                depths[i + 1] = depths[i + 1].max(shoulder);
            }
            for (i, depth) in depths.into_iter().enumerate() {
                self.peaks.push(Pos(edge + side * depth, NORTH + i as i32 * step));
            }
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
        let west = slope[0].0 < (WEST + EAST) / 2;
        let wall = if west { WEST } else { EAST };
        if (west && left > WEST + RIDGE_REACH) || (!west && right < EAST - RIDGE_REACH) { continue; }
        for pair in slope.windows(2) {
            let a = pair[0];
            let b = pair[1];
            if a.0 == wall && b.0 == wall { continue; }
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
