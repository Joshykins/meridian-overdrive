// All marks are projected from the same limits and radius as the simulation.
fn perimeter(ui: ~Ui, lo: Vec2, hi: Vec2, pilot: Vec2) {
    let a = Vec2::new(hi.x, lo.y);
    let b = Vec2::new(lo.x, hi.y);
    for (start, end) in [(lo, a), (a, hi), (hi, b), (b, lo)] {
        let along = (end - start).normalize();
        let inward = along.perp();
        let d = (pilot - start).dot(inward);
        let near = (1. - d / 180.).clamp(0., 1.);
        let span = (end - start).length();
        let width = if along.x == 0. { ui.size.y } else { ui.size.x };
        let center = (ui.size * 0.5 - start).dot(along);
        let edge = start + along * center;
        if (ui.size * 0.5 - edge).dot(inward) > (ui.size * 0.5).dot(inward).abs() + 38. {
            continue;
        }
        let pulse = 0.5 + 0.5 * (ui.time * 3.6).sin();
        let hot = 0xff593d;
        let bright = 0xffc373;
        let mid = start.lerp(end, 0.5);
        let outside = mid - inward * 320.;
        ui.stroke(outside - along * span, outside + along * span, 640., rgb(0x0d0921, 0.67));
        for i in 0..12 {
            let t = i as f32 / 12.;
            ui.stroke(
                start - inward * (t * 96. + 4.),
                end - inward * (t * 96. + 4.),
                8.1,
                rgb(if i < 3 { hot } else { 0xe31960 }, 0.46 * (1. - t).powi(2)),
            );
        }
        for i in 0..4 {
            ui.stroke(start, end, 6. + i as f32 * 11., rgb(hot, 0.075 + near * 0.043));
        }
        for i in 0..(span / 21.) as i32 {
            let x = i as f32 * 21.;
            if (x - center).abs() > width * 0.5 + 48. {
                continue;
            }
            let q = start + along * x;
            warning_slash(ui, q - inward * 12.5 + along * 6.5, -inward, 1., bright, 0.48 + near * 0.26);
            if i % 4 == 0 {
                warning_tick(ui, q, inward, 1., bright);
            }
        }
        ui.stroke(start, end, 3., rgb(hot, 1.));
        ui.stroke(start + inward * 2., end + inward * 2., 1.35, rgb(bright, 0.92));
        let q = start + along * center.clamp(85., span - 85.)
            - inward * if along.x == 0. { 38. } else { 12. };
        // The objective, introduction and cooldown strips own the top
        // and bottom gutters. Keep the warning in the actual hazard band.
        if along.x != 0. && (q.y < 73. || q.y > ui.size.y - 86.) {
            continue;
        }
        warning_arrows(ui, q, along, 76., bright, pulse);
        if along.x != 0. {
            ui.fill_cut(Rect::new(q.x - 64., q.y - 12., 128., 24.), 5., rgb(0x310f22, 0.95));
            ui.label_centred(q.x, q.y, pen::OVERLINE.tone(bright), "NO ENTRY");
        } else {
            for (i, word) in ["NO", "ENTRY"].into_iter().enumerate() {
                ui.label_centred(q.x, q.y - 9. + 18. * i as f32, pen::CAPTION.tone(bright), word);
            }
        }
    }
}
// The map perimeter and the mountain contour use the same stencil.
// The normal points into restricted ground, with the tangent along the edge.
fn warning_slash(ui: ~Ui, q: Vec2, normal: Vec2, scale: f32, color: u32, alpha: f32) {
    let slash = (normal + normal.perp()) * (6.5 * scale);
    ui.stroke(q - slash, q + slash, 7. * scale, rgb(color, alpha));
}
fn warning_tick(ui: ~Ui, q: Vec2, inward: Vec2, scale: f32, bright: u32) {
    ui.stroke(q, q + inward * (6. * scale), 2. * scale, rgb(bright, 0.85));
    ui.diamond(q, 3. * scale, rgb(WHITE, 0.95));
}
fn warning_arrows(ui: ~Ui, q: Vec2, along: Vec2, gap: f32, bright: u32, pulse: f32) {
    let inward = along.perp();
    for side in [-1., 1.] {
        for i in 0..3 {
            let t = q + along * (side * (gap + 14. * i as f32));
            let v = along * (side * 7.);
            ui.polyline(
                @[t + v - inward * 7., t, t + v + inward * 7.],
                2.5,
                rgb(bright, (1. - i as f32 * 0.26) * (0.7 + 0.3 * pulse)),
                false,
            );
        }
    }
}
// Show the four approach limits without masking the building or its lot.
fn restriction(ui: ~Ui, q: Vec2, r: f32, near: bool) {
    let span = if near { 0.48 } else { 0.19 };
    for j in 0..4 {
        let a = j as f32 * angles::FRAC_PI_2;
        ui.arc(q, r, a - span, a + span, 3., rgb(DARK, 0.68));
        ui.arc(q, r, a - span, a + span, 1.4, rgb(0xffcf7e, if near { 1. } else { 0.74 }));
    }
}
// A swept pilot touches either a face translated along its normal or
// the clearance arc at a vertex. Trace their outer envelope, so a cut
// narrower than the fighter never advertises a way through.
fn ridgelines(ui: ~Ui, objects: @[Glyph], lo: Vec2, hi: Vec2, zoom: f32, pilot: Vec2, time: f32) {
    let radius = PILOT_CLEARANCE as f32;
    for (edge, side, pixel) in [(WEST, 1., lo.x), (EAST, -1., hi.x)] {
        let reach = pixel + side * (RIDGE_REACH as f32 + radius) * zoom;
        if pixel.min(reach) > ui.size.x + 40. || pixel.max(reach) < -40. { continue; }
        let slope = objects.iter()
            .filter(|v| v.kind == 15 && (v.x - edge).abs() < (EAST - WEST) / 2)
            .map(|v| Vec2::new((v.x - edge) as f32 * side, v.y as f32))
            .collect::<List<_>>();
        if slope.is_empty() { continue; }
        let top = slope[0].y - radius;
        let bottom = slope[slope.len() - 1].y + radius;
        let steps = ((bottom - top) / 2.).ceil() as usize;
        let step = (bottom - top) / steps as f32;
        let mut depths = list[0f32; steps + 1];
        for @a in @slope {
            let first = ((a.y - radius - top) / step).ceil() as usize;
            let last = (((a.y + radius - top) / step) as usize).min(steps);
            for j in first..=last {
                let dy = top + j as f32 * step - a.y;
                let dx = (radius * radius - dy * dy).max(0.).sqrt();
                depths[j] = depths[j].max(a.x + dx);
            }
        }
        for pair in slope.windows(2) {
            let delta = pair[1] - pair[0];
            let a = pair[0] - delta.normalize().perp() * radius;
            let first = ((a.y - top) / step).ceil() as usize;
            let last = ((a.y + delta.y - top) / step) as usize;
            for j in first..=last {
                let dy = top + j as f32 * step - a.y;
                depths[j] = depths[j].max(a.x + delta.x * dy / delta.y);
            }
        }
        // Retain the fine samples at corners. Along straight faces one
        // in three is enough for the glow, ticks and ship clearance.
        let mut line = List::new();
        for (j, @depth) in depths.iter().enumerate() {
            if j % 3 != 0 && j < steps
                && (depths[j - 1] + depths[j + 1] - 2. * depth).abs() < 0.001
            {
                continue;
            }
            line.push(Vec2::new(
                pixel + side * depth * zoom,
                lo.y + (top + j as f32 * step - NORTH as f32) * zoom,
            ));
        }
        ridge_warning(ui, @line, side, zoom, pilot, time);
    }
}

// Offset the warning band toward the rock. The thin white line stays on
// the flight limit even as the camera zooms out to show both flanks.
fn ridge_warning(ui: ~Ui, line: @[Vec2], side: f32, zoom: f32, pilot: Vec2, time: f32) {
    let bright = 0xffffff;
    let scale = zoom.clamp(0.43, 1.);
    let mut band = List::new();
    let mut rim = List::new();
    let mut distance = 180.;
    let mid = ui.size.y * 0.5;
    let mut space = ui.size.x;
    for (i, @q) in line.iter().enumerate() {
        // Average the normal across a bend to keep the wide strokes
        // from folding over themselves at a sharp join.
        let a = line[i.saturating_sub(2)];
        let b = line[(i + 2).min(line.len() - 1)];
        let normal = (b - a).normalize().perp() * side;
        band.push(q + normal * (12.5 * scale));
        rim.push(q - normal * 2.);
        distance = q.distance(pilot).min(distance);
        if (q.y - mid).abs() <= 80. {
            space = ((q.x - line[0].x) * side).min(space);
        }
    }
    let near = 1. - distance / 180.;
    // Feather the shadow and bloom in layers. Leave a little more
    // room for the pilot in each layer, keeping the limit itself intact.
    for (i, (width, alpha)) in [(72., 0.08), (52., 0.12), (36., 0.19), (25., 0.34)].into_iter().enumerate() {
        let clear = (26. + i as f32 * 7.) * zoom;
        let mut start = 0;
        for j in 0..=line.len() {
            if j < line.len() && (distance >= clear || line[j].distance(pilot) >= clear) {
                continue;
            }
            if j > start + 1 {
                ui.polyline(@band[start..j], width * scale, rgb(0x081322, alpha), false);
                ui.polyline(@line[start..j], (6. + i as f32 * 11.) * scale,
                    rgb(WHITE, 0.07 + near * 0.035), false);
            }
            start = j + 1;
        }
    }

    // Integrate arc length even offscreen so the moving stripes never
    // restart at the viewport. Every fourth tick stays fixed to the rock.
    let pitch = 21. * scale;
    let mut next = (-side * time * 1.25).rem_euclid(1.) * pitch;
    let mut tick = 0.;
    for i in 1..line.len() {
        let length = line[i - 1].distance(line[i]);
        while next < length {
            let t = next / length;
            let q = band[i - 1].lerp(band[i], t);
            let normal = (q - line[i - 1].lerp(line[i], t)).normalize();
            // Leave the fighter's wings and muzzle clear while sliding.
            let fade = ((q.distance(pilot) / zoom - 36.) / 32.).clamp(0., 1.);
            warning_slash(ui, q, normal, scale * 0.9, bright, (0.58 + 0.24 * near) * fade);
            next += pitch;
        }
        if tick < length {
            let t = tick / length;
            let q = line[i - 1].lerp(line[i], t);
            let inward = (q - band[i - 1].lerp(band[i], t)).normalize();
            warning_tick(ui, q, inward, scale, bright);
            tick += 4. * pitch;
        }
        next -= length;
        tick -= length;
    }
    ui.polyline(line, 5., rgb(DARK, 0.61), false);
    ui.polyline(line, 3., rgb(WHITE, 0.98), false);
    ui.polyline(@rim, 1.35, rgb(bright, 0.92), false);

    // Keep the callout inside the slope, away from both the pilot and
    // the red perimeter. Omit it on the wide overview and at the tips.
    if near > 0. && scale > 0.75 && space > 120.
        && line[0].y < mid - 80. && line[line.len() - 1].y > mid + 80.
    {
        let q = Vec2::new(line[0].x + side * (space - 64.), mid);
        ui.fill_cut(Rect::new(q.x - 25., q.y - 20., 50., 40.), 5., rgb(DARK, 0.77));
        for (i, word) in ["NO", "FLY"].into_iter().enumerate() {
            ui.label_centred(q.x, q.y - 9. + 18. * i as f32, pen::CAPTION.tone(bright), word);
        }
        warning_arrows(ui, q, Vec2::Y, 34., bright, 0.5 + 0.5 * (time * 3.6).sin());
    }
}
