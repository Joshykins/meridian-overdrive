//! Draw across the entire viewport, including the terrain beyond the flight box.
//! The guest keeps flying the real hulls. The peak covers both sides of the map swap.
use super::*;

pub(in crate::ui::arena) fn warp(ui: &mut Ui, field: Rect, sprites: &[Sprite]) {
    let Some(fx) = sprites.iter().find(|s| s.kind == WARP_FX) else {
        return;
    };
    let out = f32::from(WARP_OUT);
    let tick = f32::from(fx.strength.min(WARP_END));
    let entry = (tick - out).max(0.) / f32::from(WARP_END - WARP_OUT);
    let exit = (tick / out).min(1.);
    let power = (exit * (1. - entry)).clamp(0., 1.);
    let k = field.w / WIDTH as f32;
    let pos = |s: &Sprite| Vec2::new(field.x + f32::from(s.x) * k, field.y + f32::from(s.y) * k);
    let center = pos(fx).lerp(
        Vec2::new(field.x + field.w * 0.5, field.y + field.h * 0.42),
        exit.powi(3),
    );
    let tint = fx.tint;
    let gain = mc_render::tune!("overdrive.warp_glow", 1.).clamp(0., 2.);
    let screen = Rect::new(0., 0., ui.size.x, ui.size.y);
    let veil = (power * 1.48).min(1.);
    ui.fill(screen, rgb(0x030a1c, veil * veil));
    let span = ui.size.length() * 0.86;
    let phase = (tick + 1.) / f32::from(WARP_END);
    // Perspective speeds up toward the edge, while the horizon stays at the gate.
    for i in 0..118 {
        let seed = i as f32;
        let d = Vec2::from_angle(seed * 2.39996 + phase * 0.22);
        let z = (seed * 0.3173 + phase * (1.4 + (i % 5) as f32 * 0.17)).fract();
        let r = 32. * k + z.powi(3) * span;
        let tail = 32. * k + (z - power * 0.17).max(0.).powi(3) * span;
        let alpha = ((1. - z) * 5.).min(1.) * power * (0.32 + 0.68 * z);
        let color = [tint, ICE, WHITE, 0x7475ff][i % 4];
        let head = center + d * r;
        let start = center + d * tail;
        ui.stroke(
            start,
            head,
            k * (2. + z * 6.),
            rgb(color, alpha * 0.23 * gain),
        );
        ui.stroke(start, head, k * (0.7 + z * 2.), rgb(color, alpha));
    }
    for j in 0..5 {
        let z = (j as f32 * 0.2 + phase * 1.22).fract();
        let r = (30. + 550. * z.powi(3)) * k;
        let alpha = (z * PI).sin() * power;
        for n in 0..6 {
            let a = n as f32 * TAU / 6. + 1.2 * phase + z;
            ui.arc(
                center,
                r,
                a,
                a + 0.91,
                8. * k,
                rgb(tint, 0.18 * alpha * gain),
            );
            ui.arc(center, r, a, a + 0.91, 1.75 * k, rgb(ICE, 0.83 * alpha));
        }
    }
    let flare = (power * 3. - 2.).max(0.);
    for i in (1..=7).rev() {
        let f = i as f32 / 7.;
        ui.dot(
            center,
            (12. + 115. * f) * k,
            rgb(tint, power * (1. - f * 0.8) * 0.34 * gain),
        );
        let w = (15. + f * 390.) * flare * k;
        if w > 0. {
            ui.stroke(
                center - Vec2::X * w,
                center + Vec2::X * w,
                (2. + f * 15.) * k,
                rgb(ICE, 0.18 * flare * gain),
            );
        }
    }
    ui.dot(center, k * (6. + 29. * flare), rgb(WHITE, power));
    for s in sprites.iter().filter(|p| p.kind == PILOT) {
        let ship = pos(s);
        let d = Vec2::from_angle(f32::from(s.angle) * TAU / 65536.);
        let tail = d * (36. + 220. * power) * k;
        let a = (power * 2.).min(1.);
        for sign in [-1., 1.] {
            let engine = ship + d.perp() * sign * 10. * k - d * 9. * k;
            ui.triangle(
                engine + d.perp() * 5. * k,
                engine - d.perp() * 5. * k,
                engine - tail,
                rgb(tint, a * 0.76),
            );
            ui.stroke(engine, engine - tail * 0.56, 1.8 * k, rgb(WHITE, a));
        }
        ui.dot(ship, 25. * k, rgb(ICE, a * 0.2 * gain));
        ui.dot(ship, 5. * k, rgb(WHITE, a));
    }
}
