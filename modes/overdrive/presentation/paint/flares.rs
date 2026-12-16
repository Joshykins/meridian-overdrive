//! Keep all trails behind their hit points. These only decorate the guest's
//! instantaneous strike and collision markers.
use super::*;

fn direction(s: &Sprite) -> Vec2 {
    Vec2::from_angle(f32::from(s.angle) * TAU / 65536.)
}

pub(super) fn burst(ui: &mut Ui, c: Vec2, k: f32, s: &Sprite, pilots: &[Option<Vec2>; 4]) {
    let life = 34. - f32::from(s.radius);
    let tint = s.tint;
    let cyan = 0x54f6ff;
    match s.shield {
        BOLT | HEAVY_HIT_FX if tint == ANTIMATTER => {
            // Leave the centre to the native Casimir implosion and its dark core.
            let a = life / 8.;
            let r = k * if s.shield == HEAVY_HIT_FX { 64. } else { 32. };
            for i in 0..6 {
                let d = Vec2::from_angle(i as f32 * TAU / 6. + f32::from(s.x));
                let p = c + d * r * (0.2 + 0.8 * a * a);
                ui.stroke(p, p + d * r * 0.29 * a, 2. * k, rgb(tint, a));
                ui.dot(p, 1.65 * k, rgb(WHITE, a));
            }
        }
        BOUNCE_FX | SEEKER => {
            let a = (life / if s.shield == SEEKER { 8. } else { 12. }).clamp(0., 1.);
            let radius = (8. + (1. - a * a) * if s.shield == SEEKER { 52. } else { 34. }) * k;
            ui.dot(c, radius * 0.8, rgb(PILUM_RED, 0.32 * a));
            ui.arc(c, radius, 0., TAU, 3. * k, rgb(PILUM_RED, a));
            ui.arc(c, radius * 0.83, 0., TAU, 1.5 * k, rgb(WHITE, a));
            for i in 0..9 {
                let d = Vec2::from_angle(i as f32 * TAU / 9. + a * 0.46);
                let p = c + d * radius * (0.92 + 0.23 * (i % 3) as f32);
                ui.triangle(
                    p - d.perp() * 2. * k,
                    p + d.perp() * 2. * k,
                    p + d * 19. * k * a,
                    rgb(0xff657b, a),
                );
                ui.diamond(p, 2.6 * k, rgb(WHITE, a));
            }
        }
        BOLT | HEAVY_HIT_FX | BLOCK_FX | RECALL_FX => {
            let a = (life
                / match s.shield {
                    BOLT | HEAVY_HIT_FX => 8.,
                    RECALL_FX => 12.,
                    _ => 16.,
                })
            .clamp(0., 1.);
            let r = k * if s.shield == HEAVY_HIT_FX { 59. } else { 30. };
            ui.dot(c, r * a * 0.84, rgb(tint, a * 0.25));
            ui.dot(c, r * a * 0.39, rgb(tint, a * 0.65));
            ui.dot(c, r * a * 0.23, rgb(WHITE, a * 0.96));
            for n in 0..7 {
                let d = Vec2::from_angle(n as f32 * 2.4 + f32::from(s.x)) * r;
                let p = c + d * ((1. - a) * 0.74 + 0.1);
                ui.stroke(p, p + d * a * 0.33, 2. * k, rgb(tint, a));
                ui.dot(p, 2.3 * k, rgb(WHITE, a));
            }
            if s.shield == BLOCK_FX {
                let a0 = f32::from(s.x);
                ui.arc(c, (1.14 - a) * r, a0, a0 + PI, 2.5 * k, rgb(WHITE, a));
            }
        }
        0 if tint == cyan || tint == PILUM_RED => {
            let a = (life / 16.).clamp(0., 1.);
            if let Some(p) = pilots[usize::from(s.seat.min(3))] {
                let side = (p - c).normalize_or_zero().perp() * k;
                for i in [-1., 1.] {
                    let wing = p + side * i * 12.;
                    ui.triangle(c, wing, p, rgb(tint, a * 0.33));
                    ui.stroke(c + side * i * 24., wing, 3.3 * k, rgb(tint, a * 0.72));
                }
                ui.stroke(c, p, 5. * k, rgb(WHITE, a * 0.67));
            }
            ui.arc(
                c,
                (15. + (1. - a) * 111.) * k,
                0.,
                TAU,
                3. * k,
                rgb(tint, a),
            );
        }
        CACHE | REPAIR | WAKE_DROP | RENOWN => collected(ui, c, k, s, life),
        MARK_FX => {
            let a = (life / 12. - 1.).clamp(0., 1.);
            if s.seat > 0 {
                // Mark bursts carry the HP actually removed, including a
                // simultaneous Sentence detonation and poison tick.
                let alpha = (life / 9.).min(1.);
                let y = c.y - (32. + (24. - life) * 1.9) * k;
                let label = format!("-{}", s.seat);
                ui.text_centred(
                    c.x + 1.,
                    y + 1.,
                    type_scale::VALUE,
                    rgb(0x07121b, alpha),
                    &label,
                );
                ui.text_centred(c.x, y, type_scale::VALUE, rgb(tint, alpha), &label);
            }
            if a <= 0. {
                return;
            }
            let r = k * (1. - a) * if tint == PATRON_COLORS[3] { 82. } else { 36. };
            for i in 0..6 {
                let d = Vec2::from_angle(i as f32 * TAU / 6.);
                ui.stroke(c + d * r * 0.35, c + d * r, 4. * k, rgb(tint, a));
            }
            ui.arc(c, r + 3. * k, 0., TAU, 2. * k, rgb(tint, a));
        }
        CAST_FX => {
            // The damaging front is SURGE_FX. Keep the launch at the hull.
            let a = life / 24.;
            let r = (25. + 46. * (1. - a * a)) * k;
            for i in 0..3 {
                let start = i as f32 * TAU / 3. + a * 2.8;
                ui.arc(
                    c,
                    r,
                    start,
                    start + a * 1.38,
                    5. * k * a,
                    rgb(tint, a * 0.6),
                );
                ui.arc(c, r, start, start + a * 0.65, 2. * k, rgb(WHITE, a));
            }
        }
        WAKE_FX | ARC => {
            let (duration, reach) = match s.shield {
                WAKE_FX => (30., 76.),
                ARC if tint == cyan => (14., 98.),
                ARC => (24., 250.),
                _ => unreachable!(),
            };
            let a = (life / duration).clamp(0., 1.);
            let r = k * (24. + (1. - a * a) * reach);
            ui.arc(c, r, 0., TAU, 14. * k, rgb(tint, 0.38 * a));
            ui.arc(c, r * 0.98, 0., TAU, 2. * k, rgb(WHITE, a));
            ui.dot(c, k * 42. * a, rgb(tint, 0.33 * a));
        }
        _ => {}
    }
}

/// A vertical flare gathers into the drop. At the last chime, a crown
/// of shards breaks free. Only the drawn radius changes during the reveal.
fn spawn(ui: &mut Ui, c: Vec2, r: f32, s: &Sprite, tint: u32) -> f32 {
    let salvage = s.kind == RENOWN;
    let boon = s.kind == CACHE && s.shield < HULL_YARD;
    let ticks = if salvage {
        10.
    } else if boon {
        42.
    } else {
        28.
    };
    let t = f32::from(s.strength) / ticks;
    if t >= 1. {
        return r;
    }
    let gain = mc_render::tune!("overdrive.spawn_glow", 1.0).clamp(0., 2.);
    let a = 1. - t;
    let flash = (1. - (t - 0.35).abs() * 3.).max(0.);
    let scale = 1. - 0.55 * (1. - t * 3.).max(0.).powi(2) + 0.19 * flash;
    let count = if salvage {
        4
    } else if boon {
        16
    } else {
        8
    };
    if !salvage {
        let h = r * (1. + a * 4.);
        for i in 1..=4 {
            let width = r * (0.07 + i as f32 * 0.14) * a;
            ui.gradient_v(
                Rect::new(c.x - width, c.y - h, width * 2., h),
                rgb(tint, 0.),
                rgb(tint, 0.18 * gain * a),
            );
        }
        let ring = r * (1.2 + a * a * 1.6);
        for j in 0..4 {
            let angle = t * 2.2 + j as f32 * TAU / 4.;
            ui.arc(c, ring, angle, angle + 1.1, 2., rgb(tint, a));
            ui.diamond(c + Vec2::from_angle(angle) * ring, 3.5 * a, rgb(WHITE, a));
        }
    }
    for j in 0..count {
        let d = Vec2::from_angle(j as f32 * TAU / count as f32 + t * 0.57);
        let reach = if boon { 2.9 } else { 1.9 };
        let p = c + d * r * (0.55 + (1. - a * a) * (reach + (j * 13 % 7) as f32 * 0.18));
        ui.stroke(p - d * r * a * 0.63, p, 2. * a, rgb(tint, a));
        ui.diamond(p, r * 0.14 * a, rgb(WHITE, a));
    }
    if boon {
        let ray = Vec2::X * r * (1. + flash * 3.6);
        for sign in [-1., 1.] {
            let wing = Vec2::Y * r * 0.2 * flash;
            ui.triangle(
                c - wing,
                c + wing,
                c + ray * sign,
                rgb(tint, 0.46 * gain * flash),
            );
            ui.stroke(c, c + ray * sign, 1.5, rgb(WHITE, flash));
        }
    }
    ui.dot(c, r * (1. + flash), rgb(tint, gain * 0.28 * a));
    r * scale
}

pub(super) fn pickup(ui: &mut Ui, c: Vec2, r: f32, s: &Sprite, time: f32) {
    let tint = if s.kind == CACHE && (1..=9).contains(&s.shield) {
        PATRON_COLORS[usize::from(s.shield - 1)]
    } else {
        s.tint
    };
    let r = spawn(ui, c, r, s, tint);
    let pulse = (time * 7.).sin();
    if s.kind == RENOWN {
        ui.dot(c, r * 1.8, rgb(tint, 0.24));
        ui.diamond(c, r, rgb(0x032532, 0.92));
        ui.diamond(c, r * 0.76, rgb(tint, 1.));
        ui.diamond(c, r * 0.35, rgb(WHITE, 1.));
        return;
    }
    ui.dot(c, r * (1.74 + pulse * 0.1), rgb(tint, 0.23));
    ui.dot(c, r, rgb(0x041020, 0.94));
    for i in 0..3 {
        let a = time * 2.4 + i as f32 * TAU / 3.;
        ui.arc(c, r * 1.03, a, a + 1.76, 2.7, rgb(tint, 1.));
    }
    let label = match s.kind {
        CACHE => {
            ui.diamond(c, r * 0.72, rgb(tint, 1.));
            ui.diamond(c, r * 0.46, rgb(0x111827, 1.));
            ui.diamond(c, r * 0.29, rgb(WHITE, 1.));
            match s.shield {
                HULL_YARD => "HULL",
                WAKE_DEPOT => "WAKE",
                REPAIR_BAY => "REPAIR",
                _ => "BOON",
            }
        }
        REPAIR => {
            for d in [Vec2::X, Vec2::Y] {
                ui.stroke(c - d * r * 0.58, c + d * r * 0.58, r * 0.37, rgb(tint, 1.));
            }
            "REPAIR"
        }
        _ => {
            for i in [-1., 0., 1.] {
                ui.arc(
                    c + Vec2::Y * i * r * 0.33,
                    r * 0.62,
                    PI * 1.18,
                    PI * 1.82,
                    2.7,
                    rgb(tint, 1.),
                );
            }
            "WAKE"
        }
    };
    let y = c.y + r + 17.;
    ui.fill_cut(
        Rect::new(c.x - 31., y - 10., 62., 20.),
        4.,
        rgb(0x040c1c, 0.92),
    );
    ui.text_centred(c.x, y, type_scale::CAPTION, rgb(tint, 1.), label);
}

// The advancing edge is authoritative. Keep the centre clear so pilots
// can still see hostile rounds and the ship's collision point.
pub(super) fn special(ui: &mut Ui, c: Vec2, k: f32, s: &Sprite, time: f32) {
    let r = f32::from(s.radius) * k;
    let tint = s.tint;
    let f = f32::from(s.strength) / 100.;
    let gain = mc_render::tune!("overdrive.surge_width", 1.0).clamp(0.5, 2.) * k;
    match s.kind {
        LOADOUT_FX if tint == PILUM_RED => {
            let dir = direction(s);
            let size = mc_render::tune!("overdrive.carillon_size", 1.).clamp(0.5, 1.6);
            for i in 0..s.strength.saturating_add(1).min(CARILLON_CAP) {
                let (forward, side) = carillon_slot(i);
                let pos = c + (dir * forward as f32 + dir.perp() * side as f32) * k;
                let growth = if i == s.strength {
                    f32::from(s.radius.min(100)) * 0.01
                } else {
                    1.
                };
                let r = (4.7 + 0.6 * (time * 8. + i as f32).sin()) * size * k * growth;
                ui.dot(pos, r * 2.3, rgb(tint, 0.26));
                ui.dot(pos, r, rgb(tint, 0.98));
                ui.dot(pos, r * 0.46, rgb(0xffc5d7, 0.98));
            }
        }
        LANDING_FX => {
            for i in 0..8 {
                let a = time + i as f32 * TAU / 8.;
                ui.arc(c, r, a, a + 0.56, 2. * k, rgb(tint, 0.82));
            }
            ui.arc(c, r * (1. - f), 0., TAU, 2. * k, rgb(WHITE, 0.75));
            ui.diamond(c, 6. * k, rgb(tint, 1.));
        }
        // Casimir is drawn in the two native projectile passes.
        SURGE_FX if tint != ANTIMATTER => {
            let wake = tint == WAKE_COLOR;
            let width = if wake { 30. } else { 18. };
            let alpha = (f * 3.).min(1.);
            ui.arc(c, r, 0., TAU, width * gain, rgb(tint, 0.22 * alpha));
            ui.arc(c, r, 0., TAU, 5. * gain, rgb(tint, 0.92 * alpha));
            ui.arc(c, r + gain, 0., TAU, 2. * gain, rgb(WHITE, alpha));
            for j in 0..24 {
                let a = j as f32 * TAU / 24. + time * 0.24;
                let d = Vec2::from_angle(a);
                let p = c + d * r;
                let len = (j * 31 % 43 + 12) as f32 * k * alpha;
                ui.stroke(p, p - d * len, 2. * gain, rgb(WHITE, 0.66 * alpha));
                if wake || j % 2 == 0 {
                    ui.arc(
                        c,
                        r * (0.84 + 0.04 * (j % 3) as f32),
                        a,
                        a + 0.17,
                        3. * gain,
                        rgb(tint, 0.72 * alpha),
                    );
                }
            }
        }
        _ => {}
    }
}

/// The central collision point stays visible. Salvage only flickers, while
/// the selected boon carries its card's seal and both Duo colours into flight.
fn collected(ui: &mut Ui, c: Vec2, k: f32, s: &Sprite, life: f32) {
    let boon = s.shield == CACHE && s.seat != 0;
    let salvage = s.shield == RENOWN;
    let (ticks, count, reach) = if boon {
        (34., 24, 90.)
    } else if salvage {
        (12., 5, 24.)
    } else {
        (18., 14, 60.)
    };
    let a = (life / ticks).clamp(0., 1.);
    let t = 1. - a;
    let colors = if boon {
        boon_art::colors(s.seat)
    } else {
        [s.tint; 2]
    };
    let gain = mc_render::tune!("overdrive.pickup_glow", 1.0).clamp(0., 2.);
    for j in 0..count {
        let dir = Vec2::from_angle(j as f32 * TAU / count as f32 + 0.82 * t);
        let r = 16. + (1. - a * a) * reach * (0.55 + (j * 31 % 47) as f32 / 100.);
        let p = c + dir * r * k;
        let tint = colors[j % 2];
        ui.dot(p, 6. * k * a, rgb(tint, 0.36 * a * gain));
        ui.diamond(p, 2.6 * k * a, rgb(WHITE, a));
        if !salvage {
            ui.stroke(
                p,
                p - (dir + dir.perp()) * 11. * k * a,
                2. * k,
                rgb(tint, a),
            );
        }
    }
    if salvage {
        return;
    }
    for j in 0..6 {
        let start = t * 2. + j as f32 * TAU / 6.;
        let r = k * (23. + reach * (1. - a * a));
        ui.arc(
            c,
            r,
            start,
            start + 0.87,
            8. * k * a,
            rgb(colors[j % 2], 0.27 * gain * a),
        );
        ui.arc(c, r, start, start + 0.87, 1.8 * k, rgb(colors[j % 2], a));
    }
    let p = c - Vec2::Y * (40. + 44. * (1. - a * a)) * k;
    if boon {
        if a > 0.06 {
            boon_art::seal(ui, p, s.seat, 18. * k * (a * 3.).min(1.));
        }
    } else if s.shield == REPAIR {
        for d in [Vec2::X, Vec2::Y] {
            ui.stroke(p - d * 10. * k, p + d * 10. * k, 6. * k, rgb(s.tint, a));
        }
    } else if s.shield == WAKE_DROP {
        for offset in [-5., 3.] {
            ui.arc(
                p + Vec2::Y * offset * k,
                15. * k,
                3.6,
                5.83,
                3.5 * k,
                rgb(s.tint, a),
            );
        }
    } else {
        ui.diamond(p, 11. * k, rgb(s.tint, a));
    }
}
