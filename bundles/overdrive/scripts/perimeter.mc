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
            ui.stroke(
                q - inward * 6.,
                q - inward * 19. + along * 13.,
                7.,
                rgb(bright, 0.48 + near * 0.26),
            );
            if i % 4 == 0 {
                ui.stroke(q, q + inward * 6., 2., rgb(bright, 0.85));
                ui.diamond(q, 3., rgb(WHITE, 0.95));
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
        for side in [-1., 1.] {
            let tip = q + along * side * 76.;
            for i in 0..3 {
                let t = tip + along * (side * 14. * i as f32);
                let v = along * (side * 7.);
                ui.polyline(
                    @[t + v - inward * 7., t, t + v + inward * 7.],
                    2.5,
                    rgb(bright, (1. - i as f32 * 0.26) * (0.7 + 0.3 * pulse)),
                    false,
                );
            }
        }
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
// Show the four approach limits without masking the building or its lot.
fn restriction(ui: ~Ui, q: Vec2, r: f32, near: bool) {
    let span = if near { 0.48 } else { 0.19 };
    for j in 0..4 {
        let a = j as f32 * angles::FRAC_PI_2;
        ui.arc(q, r, a - span, a + span, 3., rgb(DARK, 0.68));
        ui.arc(q, r, a - span, a + span, 1.4, rgb(0xffcf7e, if near { 1. } else { 0.74 }));
    }
}
// Trace only the exposed, playable side of the union of the slopes.
// Project the same footprint used for swept flight and projectile collision.
fn ridgelines(ui: ~Ui, objects: @[Glyph], lo: Vec2, hi: Vec2, zoom: f32) {
    for (edge, inward, pixel) in [(WEST, 1, lo.x), (EAST, -1, hi.x)] {
        let reach = pixel + inward as f32 * 310. * zoom;
        if pixel.min(reach) > ui.size.x || pixel.max(reach) < 0. { continue; }
        let slopes = objects.iter()
            .filter(|v| v.kind == 15 && (v.x - edge).abs() < 310)
            .collect::<List<_>>();
        let Some(top) = slopes.iter().map(|v| v.y - v.r).min() else { continue; };
        let bottom = slopes.iter().map(|v| v.y + v.r).max().unwrap();
        let steps = (bottom - top + 7) / 8;
        let mut line = List::new();
        for j in 0..=steps {
            let y = top + j * (bottom - top) / steps;
            let mut depth = 0.;
            for v in @slopes {
                let chord = v.r * v.r - (y - v.y).pow(2);
                if chord >= 0 {
                    let x = ((v.x - edge) * inward) as f32 + (chord as f32).sqrt();
                    depth = x.max(depth);
                }
            }
            line.push(Vec2::new(
                pixel + inward as f32 * (depth - 2.).max(0.) * zoom,
                lo.y + (y - NORTH) as f32 * zoom,
            ));
        }
        ui.polyline(@line, 3., rgb(DARK, 0.48), false);
        ui.polyline(@line, 1.2, rgb(0xffdc98, 0.78), false);
    }
}
