// Faction crests come from the same artwork as the skirmish picker.
// Keep the engraving behind the content so a panel can share any sponsor hue.
fn crest(ui: ~Ui, s: usize, center: Vec2, d: f32, a: f32) {
    let art = [Art::Eagle, Art::Compass, Art::Crown][s / 3];
    root::emblem::symbol(ui, art, Rect::new(center.x - d * 0.5, center.y - d * 0.5, d, d), a);
}
fn foil(ui: ~Ui, r: Rect, tone: u32, strength: f32) {
    let clip = ui.clip_begin(r);
    let n = ((r.w + r.h) / 10.) as i32;
    for j in 0..n {
        let f = j as f32 / n as f32;
        let p = Vec2::new(r.x + f * (r.w + r.h), r.y);
        ui.stroke(
            p,
            p + Vec2::new(-r.h, r.h),
            if j % 6 == 0 { 2.5 } else { 1. },
            rgb(tone, strength * (f - 0.46).abs() * 1.8),
        );
    }
    ui.clip_end(clip);
}
fn banner(ui: ~Ui, r: Rect, s: usize) {
    let tone = PAINT[s];
    let clip = ui.clip_begin(r);
    let o = Vec2::new(r.x + r.w * 0.60, r.mid_y());
    let size = r.h * 2.45;
    ui.gradient_h(r, rgb(tone, 0.08), rgb(tone, 0.005));
    for n in 0..12 {
        let p = o + Vec2::new((n as f32 - 5.5) * r.h * 0.68, 0.);
        ui.stroke(
            p + Vec2::new(r.h * 0.68, -r.h),
            p + Vec2::new(-r.h * 0.68, r.h),
            r.h * 0.22,
            rgb(tone, 0.022),
        );
    }
    crest(ui, s, o, size, 0.24);
    ui.hline(r.x, r.bottom() - 2., r.w * 0.36, rgb(tone, 0.72));
    for j in 0..3 {
        let dx = 27. + j as f32 * 8.;
        let p = Vec2::new(r.x + r.w * 0.36 + dx - 20., r.bottom() - 2.);
        ui.stroke(p, p + Vec2::new(6., -7.), 3., rgb(tone, 0.9 - j as f32 * 0.22));
    }
    ui.clip_end(clip);
}
fn engraving(ui: ~Ui, r: Rect, s: usize, hot: bool) {
    let c = PAINT[s];
    let o = Vec2::new(r.x + r.w * 0.5, r.mid_y());
    ui.fill(r, rgb(0x07152b, 1.));
    ui.gradient_v(r, rgb(c, if hot { 0.19 } else { 0.09 }), rgb(c, 0.005));
    let clip = ui.clip_begin(r);
    match s / 3 {
        0 => {
            // Tessellated shield cells under twin swept wings.
            for row in 0..7 {
                for col in 0..12 {
                    let p = o + Vec2::new(
                        (col as f32 - 5.5) * 34. + (row % 2) as f32 * 17.,
                        (row as f32 - 3.) * 29.45,
                    );
                    let corners = [0, 1, 2, 3, 4, 5].map(|j| {
                        p + Vec2::from_angle(angles::FRAC_PI_2 + j as f32 * angles::TAU / 6.) * 18.
                    });
                    ui.polyline(@corners, 1., rgb(c, 0.088), true);
                }
            }
            for side in [-1., 1.] {
                for j in 0..6 {
                    let t = j as f32;
                    let a = o + Vec2::new(side * (38. + t * 3.), -17. + 9. * t);
                    let b = a + Vec2::new(side * (158. - t * 18.), -58. + 4. * t);
                    ui.triangle(a, b, a + Vec2::new(side * 27., 1.), rgb(c, 0.27 - 0.035 * t));
                    ui.stroke(a, b, 1.4, rgb(c, 0.44 - t * 0.05));
                }
            }
        }
        1 => {
            for j in 0..48 {
                let a = j as f32 * angles::TAU / 48.;
                let d = Vec2::from_angle(a);
                let p = o + d * 59.;
                ui.triangle(
                    p - d.perp() * 4.,
                    p + d.perp() * 4.,
                    o + d * if j % 3 == 0 { 229. } else { 106. },
                    rgb(c, if j % 3 == 0 { 0.31 } else { 0.115 }),
                );
            }
            for j in 0..7 {
                ring(ui, o, 67. + j as f32 * 16., c, 0.11);
            }
        }
        _ => {
            for j in 0..14 {
                let d = (j as f32 - 6.5) * 28.;
                let p = o + Vec2::new(d, r.h * 0.5);
                let top = p + Vec2::new(d * 0.56, -r.h * (0.74 + 0.20 * (j % 3) as f32));
                ui.triangle(p - Vec2::X * 11., p + Vec2::X * 11., top, rgb(c, 0.18));
                ui.stroke(p, top, 2., rgb(c, 0.4));
                ui.diamond(top, 4., rgb(c, 0.64));
            }
        }
    }
    crest(ui, s, o, r.h * 1.42, 0.18);
    ui.clip_end(clip);
}
