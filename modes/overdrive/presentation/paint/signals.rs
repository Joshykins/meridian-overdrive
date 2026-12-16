//! Screen-space effects stay in the guest's coordinate system. Draw the
//! broad beam and the sponsor trails below hostile shots and the hit point.
use super::*;

pub(super) fn critical(hp: u8, cap: u8) -> bool {
    hp > 0 && (hp <= 2 || u16::from(hp) * 3 <= u16::from(cap))
}

pub(super) fn damage(ui: &mut Ui, r: Rect, pos: Option<Vec2>, low: bool, hurt: f32, time: f32) {
    let impact = (hurt / 0.48).powi(2);
    if !low && impact == 0. {
        return;
    }
    let pulse = if low {
        0.5 + 0.5 * (time * 6.).sin()
    } else {
        0.
    };
    let red = 0xff3657;
    let a = (impact * 0.8 + if low { 0.18 + pulse * 0.2 } else { 0. }).min(0.9);
    let edge = rgb(red, a);
    let clear = rgb(red, 0.);
    let w = r.h * (0.075 + 0.16 * impact);
    ui.gradient_v(Rect::new(r.x, r.y, r.w, w), edge, clear);
    ui.gradient_v(Rect::new(r.x, r.bottom() - w, r.w, w), clear, edge);
    ui.gradient_h(Rect::new(r.x, r.y, w, r.h), edge, clear);
    ui.gradient_h(Rect::new(r.right() - w, r.y, w, r.h), clear, edge);
    ui.brackets(r.inset(3.), r.h * 0.12, rgb(red, (a * 2.).min(1.)));
    if let Some(c) = pos {
        let k = r.w / WIDTH as f32;
        if impact > 0. {
            for i in 0..12 {
                let d = Vec2::from_angle(i as f32 * TAU / 12.);
                let p = c + d * (24. + (1. - impact) * 104.) * k;
                ui.stroke(p, p + d * impact * 34. * k, 3. * k, rgb(0xffe6d8, impact));
            }
        }
        if low {
            for sign in [-1., 1.] {
                let p = c + Vec2::X * sign * (39. + pulse * 5.) * k;
                for side in [-1., 1.] {
                    let q = p + Vec2::new(sign * 9., side * 10.) * k;
                    ui.stroke(p, q, 6. * k, rgb(0x280512, 0.92));
                    ui.stroke(p, q, 3. * k, rgb(red, 1.));
                }
            }
        }
    }
    if low {
        let x = r.x + r.w * 0.5;
        let y = if pos.is_some_and(|p| p.y < r.y + 84. && (p.x - x).abs() < 140.) {
            r.bottom() - 33.
        } else {
            r.y + 9.
        };
        let label = Rect::new(x - 79., y, 158., 24.);
        ui.fill_cut(label, 6., rgb(0x310816, 0.93));
        ui.text_centred(
            x,
            label.mid_y(),
            type_scale::CAPTION,
            rgb(0xffb5b1, 1.),
            "!   CRITICAL HULL",
        );
    }
}

pub(super) fn beam(ui: &mut Ui, c: Vec2, k: f32, s: &Sprite, time: f32) {
    let d = Vec2::from_angle(f32::from(s.angle) * TAU / 65536.);
    let side = d.perp();
    let start = c + d * 23. * k;
    let end = c + d * 1500. * k;
    let glow = mc_render::tune!("overdrive.aeb_glow", 1.).clamp(0., 2.);
    if s.kind == ATTACK_FX {
        let t = f32::from(s.strength) * 0.01;
        let focus = start + d * 28. * k;
        ui.stroke(focus, end, k, rgb(ICE, 0.2 + t * 0.4));
        for sign in [-1., 1.] {
            let wing = c + side * sign * 26. * k;
            ui.stroke(wing, focus, 3. * k, rgb(ICE, t));
            let p = wing.lerp(focus, (time * 6.).fract());
            ui.dot(p, 3. * k, rgb(WHITE, 0.95));
        }
        for i in 0..12 {
            let dir = Vec2::from_angle(i as f32 * 2.4 + time * 3.);
            let f = (time * 3. + i as f32 * 0.381).fract();
            let p = focus + dir * (1. - f) * k * 100.;
            ui.stroke(p, p + dir * 15. * k, 2. * k, rgb(ICE, f * t));
        }
        ui.dot(focus, (6. + 24. * t) * k, rgb(ICE, 0.27 * glow));
        ui.dot(focus, (3. + 10. * t) * k, rgb(WHITE, t));
        return;
    }
    let power = (f32::from(s.strength) / 6.).min(1.);
    let r = f32::from(s.radius) * k;
    for (scale, tint, alpha) in [
        (2.8, 0x347fff, 0.12 * glow),
        (2., ICE, 0.31 * glow),
        (1.26, ICE, 0.6),
        (0.56, WHITE, 0.96),
    ] {
        ui.stroke(start, end, r * scale * power, rgb(tint, alpha * power));
    }
    for sign in [-1., 1.] {
        let wing = c + side * sign * 26. * k;
        ui.stroke(wing, start + d * 52. * k, 5. * k, rgb(WHITE, power));
        for j in 0..11 {
            let phase = (time * 2.7 + j as f32 / 11.).fract();
            let p = start.lerp(end, phase)
                + side * sign * r * (0.7 + 0.28 * (time * 36. + phase * 49.).sin());
            ui.stroke(p, p + d * 67. * k, 2. * k, rgb(WHITE, 0.76 * power));
        }
    }
    ui.dot(start + d * r, r * 1.6, rgb(ICE, 0.33 * glow * power));
    ui.dot(start + d * r, r * 0.51, rgb(WHITE, power));
}

pub(super) fn marks(ui: &mut Ui, c: Vec2, r: f32, k: f32, s: &Sprite, time: f32) {
    if s.strength > 0 {
        let t = f32::from(s.strength) / f32::from(SENTENCE_TICKS);
        for i in 0..3 {
            let a = i as f32 * TAU / 3. + t * 1.7;
            let p = c + Vec2::from_angle(a) * r * (0.45 + t * 0.76);
            ui.triangle(
                p,
                p + Vec2::from_angle(a - 0.48) * 13. * k,
                p + Vec2::from_angle(a + 0.48) * 13. * k,
                rgb(PATRON_COLORS[3], 1.),
            );
        }
    }
    if s.shield != 0 {
        let p = c - Vec2::Y * (r + 19. * k);
        for sign in [-1., 1.] {
            ui.stroke(
                p,
                p + Vec2::new(sign * 10., -7.) * k,
                4. * k,
                rgb(PATRON_COLORS[5], 1.),
            );
        }
    }
    for i in 0..s.seat.min(5) {
        let a = i as f32 * TAU / 5. + time * 2.;
        let p = c + Vec2::from_angle(a) * r * 0.8;
        ui.dot(p, 6. * k, rgb(0x345020, 0.92));
        ui.dot(p, 3.5 * k, rgb(CORROSION_COLOR, 1.));
        ui.dot(
            p - Vec2::Y * (time * 2. + i as f32 * 0.3).fract() * 20. * k,
            2. * k,
            rgb(0xdeff86, 0.7),
        );
    }
}

pub(super) fn sponsor_fx(ui: &mut Ui, c: Vec2, k: f32, s: &Sprite, owned: &[bool; 9], time: f32) {
    let d = Vec2::from_angle(f32::from(s.angle) * TAU / 65536.);
    let side = d.perp();
    if s.kind == BOLT && PATRON_COLORS.contains(&s.tint) {
        // A boon-generated shot carries its own source. Do not decorate a
        // whole nova with every effect on the pilot's primary weapon.
        let tail = mc_render::tune!("overdrive.boon_trail", 1.).clamp(0.4, 2.) * k;
        let color = rgb(s.tint, 0.96);
        ui.stroke(c - d * 25. * tail, c, 6. * k, rgb(s.tint, 0.24));
        ui.stroke(c - d * 18. * tail, c, 2.2 * k, color);
        if s.tint == PATRON_COLORS[2] {
            for sign in [-1., 1.] {
                ui.stroke(c, c + (side * sign - d) * 7. * k, 3. * k, color);
            }
        } else if s.tint == PATRON_COLORS[7] {
            ui.triangle(
                c - d * 22. * tail,
                c - side * 4. * k,
                c + side * 4. * k,
                color,
            );
        } else if s.tint == PATRON_COLORS[6] {
            ui.stroke(
                c - side * 3. * k,
                c - (d * 13. + side * 3.) * tail,
                2. * k,
                color,
            );
        } else {
            ui.diamond(c, 5. * k, color);
        }
        ui.dot(c, 2.2 * k, rgb(WHITE, 0.96));
    } else if s.kind == PILOT {
        for sign in [-1., 1.] {
            if owned[1] {
                let p = c - d * 16. * k + side * sign * 18. * k;
                for axis in [side, d] {
                    ui.stroke(
                        p - axis * 4. * k,
                        p + axis * 4. * k,
                        2. * k,
                        rgb(PATRON_COLORS[1], 0.96),
                    );
                }
            }
            if owned[2] {
                let a = time * 1.8 + sign * PI / 2.;
                for i in 0..2 {
                    let p = a + i as f32 * 0.47;
                    ui.stroke(
                        c + Vec2::from_angle(p) * 38. * k,
                        c + Vec2::from_angle(p + 0.41) * 38. * k,
                        3. * k,
                        rgb(PATRON_COLORS[2], 0.9),
                    );
                }
            }
            if owned[6] {
                let p = c - d * 15. * k + side * sign * 10. * k;
                ui.triangle(
                    p + side * 3. * k,
                    p - side * 3. * k,
                    p - d * k * (37. + 8. * (time * 29.).sin()),
                    rgb(PATRON_COLORS[6], 0.75),
                );
            }
        }
    } else if s.kind == BURST
        && (s.shield == CAST_FX || (s.shield == 0 && matches!(s.tint, ARC_BLUE | PILUM_RED)))
    {
        if owned[8] {
            let t = (34. - f32::from(s.radius)) / 24.;
            for j in 0..3 {
                let a = j as f32 * TAU / 3. + t;
                ui.arc(
                    c,
                    (25. + (1. - t) * 114.) * k,
                    a,
                    a + 1.7,
                    4. * k,
                    rgb(PATRON_COLORS[8], t),
                );
            }
        }
    } else if matches!(s.kind, BOLT | DISC | SEEKER | ARC | AEB_FX) {
        let ray = matches!(s.kind, ARC | AEB_FX);
        let length = if ray {
            if s.kind == ARC {
                f32::from(s.radius)
            } else {
                1500.
            }
        } else {
            -24.
        };
        let power = if s.kind == ARC {
            f32::from(s.strength) * 0.01
        } else {
            1.
        };
        let width = if s.kind == AEB_FX {
            34.
        } else if ray {
            7.
        } else {
            4.
        };
        if owned[4] {
            for sign in [-1., 1.] {
                let p = c + side * sign * width * k;
                ui.stroke(
                    p,
                    p + d * length * k,
                    1.7 * k,
                    rgb(PATRON_COLORS[4], power * 0.74),
                );
            }
        }
        if owned[0] {
            let p = c + d * length * k * (time * 4.).fract();
            ui.stroke(p, p + (d * 8. + side * 7.) * k, 2. * k, rgb(ICE, power));
            ui.stroke(
                p + (d * 8. + side * 7.) * k,
                p + d * 16. * k,
                2. * k,
                rgb(WHITE, power),
            );
        }
        for (i, tint) in [
            (3, PATRON_COLORS[3]),
            (5, PATRON_COLORS[5]),
            (7, CORROSION_COLOR),
        ] {
            if owned[i] {
                let p = c + d * length * k * (time * 2.4 + i as f32 * 0.17).fract();
                ui.diamond(p, 3.8 * k, rgb(tint, power));
            }
        }
    }
}
