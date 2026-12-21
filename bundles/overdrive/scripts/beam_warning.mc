// Project the simulation's capsule and lane edges before pilot marks.
// All progress is measured in guest ticks, including after a network catch-up.
const WARNING_RED: u32 = 0xff344a;
const WARNING_HOT: u32 = 0xffde99;

fn lance_warning(ui: ~Ui, a: Vec2, b: Vec2, radius: f32, charge: f32) {
    let dir = (b - a).normalize_or_zero();
    let hot = charge * charge;
    if a.distance(b) > 1. {
        ui.stroke(a, b, 2. * radius, rgb(WARNING_RED, 0.13 + 0.15 * hot));
        for side in [-1., 1.] {
            let edge = dir.perp() * (radius * side);
            ui.stroke(a + edge, b + edge, 1.3, rgb(RED, 0.65 + 0.3 * hot));
        }
        ui.stroke(a, b, 4., rgb(0x37091e, 0.75));
        ui.stroke(a, b, 2., rgb(WARNING_RED, 1.));
        ui.stroke(a, a.lerp(b, charge), 1.6, rgb(WARNING_HOT, 1.));
    }
    // The four arcs close around the fixed point. Keep the centre clear
    // for the pilot hit dot until the pilot moves out of the way.
    for j in 0..4 {
        let start = j as f32 * angles::FRAC_PI_2 + 0.10;
        let r = radius.max(9.);
        ui.arc(b, r, start, start + 1.37, 5., rgb(0x37091e, 0.92));
        ui.arc(b, r, start, start + 1.37, 2.6, rgb(WARNING_RED, 1.));
        ui.arc(b, r, start, start + 1.37 * charge, 2.6, rgb(WARNING_HOT, 1.));
        let tip = Vec2::from_angle(start - 0.10);
        ui.stroke(b + tip * (r + 2.), b + tip * (r + 6.), 2., rgb(WHITE, 0.96));
    }
}

fn lane_warning(ui: ~Ui, x: f32, top: f32, bottom: f32, r: f32, charge: f32) {
    let h = bottom - top;
    let hot = charge * charge;
    let a = Vec2::new(x, top);
    let b = Vec2::new(x, bottom);
    let tint = rgb(WARNING_RED, 0.32 + hot * 0.26);
    let inner = rgb(WARNING_RED, 0.09 + hot * 0.18);
    ui.gradient_h(Rect::new(x - r, top, r, h), tint, inner);
    ui.gradient_h(Rect::new(x, top, r, h), inner, tint);
    // Fixed rails bound the unsafe strip. Light grows from both ends
    // and meets at the centre of the arena on the damage tick.
    for side in [-1., 1.] {
        let edge = Vec2::X * (side * r);
        ui.stroke(a + edge, b + edge, 4.5, rgb(0x3a0b21, 0.88));
        ui.stroke(a + edge, b + edge, 2.5, rgb(WARNING_RED, 1.));
        for (from, to) in [(a, b), (b, a)] {
            let tip = from.lerp(to, charge * 0.5) + edge;
            ui.stroke(from + edge, tip, 2.1, rgb(WARNING_HOT, 1.));
            ui.diamond(tip, 3., rgb(WHITE, 1.));
        }
    }
    // Inward brackets make the dangerous side of each rail unambiguous.
    for j in 0..8 {
        let q = a.lerp(b, (j as f32 + 0.5) / 8.);
        for side in [-1., 1.] {
            let base = q + Vec2::X * (side * (r - 2.));
            let tip = base - Vec2::X * (side * 5.);
            ui.polyline(@[base - Vec2::Y * 5., tip, base + Vec2::Y * 5.],
                2., rgb(WARNING_HOT, 0.62 + 0.38 * hot), false);
        }
    }
    ui.stroke(a, b, 1. + hot * 2., rgb(WARNING_HOT, 0.24 + hot * 0.67));
}

extend Deck {
    query beam_warnings(ui: ~Ui, top: f32, bottom: f32) {
        for v in @self.objects {
            if v.kind == LANCE_LOCK {
                lance_warning(ui, self.point(v.x, v.y, ui.size), self.point(v.r, v.aux, ui.size),
                    LANCE_RADIUS as f32 * self.zoom, 1. - v.id as f32 / LANCE_TICKS as f32);
            } else if v.kind == 30 {
                lane_warning(ui, self.point(v.x, v.y, ui.size).x, top, bottom,
                    v.r as f32 * self.zoom, v.id as f32 / (v.id + v.aux) as f32);
            }
        }
    }
}
