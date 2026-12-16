//! Flight instruments and effects drawn at the guest collision coordinates.
//! Meridian's renderer owns the terrain, aircraft, projectiles and explosions.
mod feedback;
mod flares;
mod gates;
mod instruments;
mod signals;
mod warp;
use super::*;
pub(super) use instruments::Score;
use std::f32::consts::{PI, TAU};
pub(super) use warp::warp;

pub(super) fn field(
    ui: &mut Ui,
    r: Rect,
    rt: &Runtime,
    ready: [f32; 4],
    score: &Score,
    local_seat: usize,
) {
    let k = r.w / WIDTH as f32;
    let origin = Vec2::new(r.x, r.y);
    let shade = rgb(0x040c17, 0.63);
    let clear = rgb(0x040c17, 0.0);
    let deep = rgb(0x040c17, 0.91);
    ui.gradient_v(Rect::new(0.0, 0.0, ui.size.x, r.y), deep, shade);
    ui.gradient_v(
        Rect::new(0.0, r.bottom(), ui.size.x, ui.size.y - r.bottom()),
        shade,
        deep,
    );
    ui.gradient_h(Rect::new(0.0, r.y, r.x, r.h), deep, shade);
    ui.gradient_h(Rect::new(r.right(), r.y, r.x, r.h), shade, deep);
    ui.gradient_v(
        Rect::new(r.x, r.y, r.w, r.h * 0.10),
        rgb(0x040c17, 0.25),
        clear,
    );
    let clip = ui.clip_begin(r);
    let sprites = &rt.guest.backend().sprites;
    let core = sprites.iter().find(|s| s.kind == CORE);
    let time = rt.tick as f32 / 60.0;
    let visibility = mc_render::tune!("overdrive.contrast", 1.0).clamp(0.6, 1.5);
    score.shockwave(ui, origin, k);
    let b = rt.guest.backend();
    let owned: [bool; 9] =
        std::array::from_fn(|i| b.log.levels[1 + i * 4..=4 + i * 4].iter().any(|&v| v > 0));
    for s in sprites {
        let c = origin + Vec2::new(s.x as f32, s.y as f32) * k;
        if s.kind == AEB_FX
            || (s.kind == ATTACK_FX && s.tint == ARC_BLUE && s.radius == 2 && s.shield != 0)
        {
            signals::beam(ui, c, k, s, time);
        }
        if matches!(s.kind, PILOT | BURST | BOLT | DISC | SEEKER | ARC | AEB_FX) {
            signals::sponsor_fx(ui, c, k, s, &owned, time);
        }
    }
    let mut pilots = [None; 4];
    for p in sprites.iter().filter(|p| p.kind == PILOT && p.seat < 4) {
        pilots[p.seat as usize] = Some(origin + Vec2::new(p.x as f32, p.y as f32) * k);
    }
    for s in sprites {
        let c = origin + Vec2::new(s.x as f32, s.y as f32) * k;
        let radius = f32::from(s.radius.clamp(1, 160)) * k;
        let tint = s.tint;
        match s.kind {
            LOADOUT_FX | SURGE_FX | LANDING_FX => flares::special(ui, c, k, s, time),
            ATTACK_FX => feedback::attack(ui, c, k, s, time),
            MARK_FX => signals::marks(ui, c, radius, k, s, time),
            ORB => {
                let size = (radius * visibility).max(3.7);
                ui.dot(c, size + 1.25, rgb(0x230719, 0.94));
                ui.dot(c, size, rgb(tint, 1.0));
                ui.dot(c, size * 0.51, rgb(0xfff8cf, 1.0));
            }
            BURST => flares::burst(ui, c, k, s, &pilots),
            REARM_FX => feedback::rearm(ui, c, k, s),
            CACHE | RENOWN | REPAIR | WAKE_DROP => flares::pickup(ui, c, radius, s, time),
            NODE => {
                if let Some(core) = core {
                    let center = origin + Vec2::new(core.x as f32, core.y as f32) * k;
                    let dir = (c - center).normalize_or_zero();
                    let start = center.lerp(c, 0.32);
                    let end = c - dir * radius;
                    ui.stroke(start, end, 5.0 * k, rgb(tint, 0.16));
                    ui.stroke(start, end, 1.4 * k, rgb(tint, 0.83));
                    let flare = start.lerp(end, (time * 1.5 + s.seat as f32 * 0.24).fract());
                    ui.dot(flare, 3.0 * k, rgb(tint, 1.0));
                    ui.dot(c, radius * 1.1, rgb(tint, 0.22));
                    ui.dot(c, 4.0 * k, rgb(tint, 1.0));
                    ui.dot(c, 2.1 * k, rgb(WHITE, 1.0));
                }
            }
            CORE => {
                // The health strip follows the boss.
                let w = radius * 1.95;
                let top = c.y - radius * 1.18;
                ui.fill(
                    Rect::new(c.x - w * 0.5 - 1.0, top - 1.0, w + 2.0, 5.0),
                    rgb(0x081120, 0.8),
                );
                ui.fill(
                    Rect::new(
                        c.x - w * 0.5,
                        top,
                        w * f32::from(s.strength.min(100)) / 100.0,
                        3.0,
                    ),
                    rgb(tint, 1.0),
                );
            }
            BASE | STRUCTURE | TURRET | SHIP | PLANE => {
                // Open brackets leave the silhouette clear while marking
                // the guest hit radius over snow, forests and dark water.
                for i in 0..4 {
                    let a = (i as f32 + 0.5) * PI * 0.5;
                    ui.arc(c, radius, a - 0.24, a + 0.24, 3.0, rgb(0x13101d, 0.7));
                    ui.arc(c, radius, a - 0.24, a + 0.24, 1.5, rgb(tint, 0.95));
                }
                if s.strength < 100 || s.kind == BASE {
                    let w = (radius * 1.6).clamp(22.0, 90.0);
                    let x = c.x - w * 0.5;
                    let y = c.y - radius - 7.0;
                    ui.fill(
                        Rect::new(x - 1.0, y - 1.0, w + 2.0, 4.0),
                        rgb(0x081120, 0.9),
                    );
                    ui.fill(
                        Rect::new(x, y, w * f32::from(s.strength.min(100)) / 100.0, 2.0),
                        rgb(tint, 1.0),
                    );
                }
            }
            PILOT => {
                let seat = usize::from(s.seat.min(3));
                let (until, weapon) = score.muzzle[seat];
                if until > rt.tick || s.strength < 3 {
                    let strength = if s.strength < 3 { s.strength } else { weapon };
                    let alpha = if s.strength < 3 {
                        1.
                    } else {
                        ((until - rt.tick) as f32 * 0.25).min(1.)
                    };
                    let d = Vec2::from_angle(f32::from(s.angle) * TAU / 65536.);
                    feedback::muzzle(ui, c, d, radius, strength, alpha);
                }
                ui.dot(c, 6.5 * k, rgb(0x061120, 0.94));
                ui.dot(c, 4.0 * k, rgb(0xffffff, 1.0));
                for i in 0..4 {
                    let a = i as f32 * PI * 0.5;
                    ui.arc(c, radius * 1.38, a - 0.29, a + 0.29, 2.0, rgb(tint, 0.94));
                }
                let charge = f32::from(rt.guest.backend().status.recharge[seat]) / 100.0;
                let start = PI * 0.23;
                let span = PI * 0.54;
                ui.arc(
                    c,
                    radius * 1.82,
                    start,
                    start + span,
                    5.0,
                    rgb(0x041020, 0.92),
                );
                ui.arc(
                    c,
                    radius * 1.82,
                    start,
                    start + span * charge,
                    3.0,
                    rgb(ICE, 1.0),
                );
                if ready[seat] > 0.0 {
                    let a = ready[seat] * 2.;
                    for j in 0..8 {
                        let d = Vec2::from_angle(j as f32 * TAU / 8. + a * 0.6);
                        let start = c + d * radius * (1.7 + a * 1.7);
                        ui.stroke(start, start + d * radius * a * 0.8, 2.4 * k, rgb(WHITE, a));
                    }
                    ui.arc(
                        c,
                        radius * (2.0 + (0.5 - ready[seat]) * 2.0),
                        0.0,
                        TAU,
                        2.6,
                        rgb(ICE, ready[seat] * 2.0),
                    );
                }
                if rt.players > 1 {
                    let label = format!("P{}", s.seat as u16 + 1);
                    let y = c.y + radius * 2.2 + 11.0;
                    ui.fill(
                        Rect::new(c.x - 16.0, y - 10.0, 32.0, 20.0),
                        rgb(0x061120, 0.88),
                    );
                    ui.text_centred(c.x, y, type_scale::CAPTION, rgb(tint, 1.0), &label);
                }
            }
            RING => {
                ui.arc(c, radius, 0.0, TAU, 3.0, rgb(0x250513, 0.8));
                ui.arc(c, radius, 0.0, TAU, 1.6, rgb(tint, 1.0));
            }
            _ => {}
        }
    }
    for (i, pilot) in pilots.into_iter().enumerate() {
        if let Some(c) = pilot {
            score.near[i].draw(ui, r, c, rt.tick, i == local_seat);
        }
    }
    let status = rt.guest.backend().status;
    if status.boss_hp > 0 && status.remaining > 0 {
        let left = 1.0 - status.remaining.min(60) as f32 / 60.0;
        let gap = rt
            .guest
            .backend()
            .sprites
            .iter()
            .find(|s| s.kind == CORE)
            .map_or(0, |s| s.seat);
        for i in 0u8..13 {
            if i.abs_diff(gap) <= 1 {
                continue;
            }
            let a = origin + Vec2::new((60.0 + 90.0 * f32::from(i)) * k, 0.0);
            ui.triangle(
                a + Vec2::new(-9.0, 2.0),
                a + Vec2::new(9.0, 2.0),
                a + Vec2::new(0.0, 12.0 + 18.0 * left),
                rgb(0xff5578, 0.58 + 0.4 * left),
            );
        }
    }
    let i = local_seat.min(3);
    let low = signals::critical(status.hp[i], b.log.capacity[i]) && b.progress.midwave != EXITING;
    signals::damage(ui, r, pilots[i], low, score.hurt, time);
    if ui.interactive && r.contains(ui.cursor) {
        ui.arc(ui.cursor, 11.0, 0.0, TAU, 2.5, rgb(0x031220, 0.8));
        ui.arc(ui.cursor, 11.0, 0.0, TAU, 1.0, rgb(ICE, 1.0));
        for i in 0..4 {
            let d = Vec2::from_angle(i as f32 * PI * 0.5);
            ui.stroke(
                ui.cursor + d * 7.0,
                ui.cursor + d * 15.0,
                1.5,
                rgb(ICE, 1.0),
            );
        }
    }
    ui.clip_end(clip);
    ui.frame(r, rgb(palette::LINE, 0.22));
    ui.brackets(r, 17.0, rgb(palette::LINE, 0.78));
}
