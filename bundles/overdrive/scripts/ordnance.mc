// Keep attack audio on the simulation edge. A weapon that hits a target
// immediately still gets one report, and a fan of nine gets just one.
const WINGS: [literal; 9] = [
    "aster_t2_gunship", "aster_t3_assault_aircraft", "aster_t2_fire_bomber",
    "edict_t1_bomber", "edict_t3_air_scout", "edict_t2_interceptor",
    "regency_t2_gravity_bomber", "regency_t1_air_scout", "regency_t5_shard",
];
const ACCENTS: [literal; 9] = [
    "od_guard", "od_arc", "od_ignite", "od_seat", "od_focus", "od_split",
    "od_drift", "od_skip", "od_swarm",
];
extend Deck {
    query weapon_audio(ui: ~Ui, prev: PilotLog, h: PilotLog) {
        let gain = self.fx_gain;
        if gain <= 0. || h.hp <= 0 || matches(self.map.phase, DEFEAT | VICTORY) {
            return;
        }
        let craft = h.craft as usize;
        let pitch = 0.97 + (self.tick % 7) as f32 * 0.01;
        if h.dash > prev.dash {
            ui.audio.cue("od_dash", gain, 0., pitch);
            if let Some(c) = h.core(2) {
                ui.audio.cue(ACCENTS[c / 15], gain * 0.64, 0., 0.83);
            }
        }
        if h.charge > 0 && h.charge != prev.charge {
            let ready = h.sweet_spot();
            if h.charge == 1 {
                ui.audio.cue("od_seat", gain * 0.8, 0., 1.32);
                ui.audio.cue("od_charge", gain, 0., 1.);
            } else if h.charge == ready / 2 {
                ui.audio.cue("od_charge_mid", gain, 0., 1.);
            } else if h.charge == ready - 4 {
                ui.audio.cue("od_charge_high", gain, 0., 1.);
            } else if h.charge == ready {
                ui.audio.cue("od_lock", gain * 0.82, 0., 1.);
            } else if h.charge == ready + 6 {
                ui.audio.cue("od_vent", gain * 0.78, 0., 0.88);
            }
        }
        if h.vent == 10 && prev.vent > h.vent {
            ui.audio.cue("od_vent", gain * 0.9, 0., [1., 0.78, 1.21][craft]);
        }
        if h.special == 0 && prev.special > 0 {
            ui.audio.cue("od_ready", gain * 0.64, 0., 1.);
        }
        if h.impulse > 0 {
            let special = h.vent == 15;
            if special {
                ui.audio.cue(["od_salvo", "od_quake", "od_carillon"][craft], gain, 0., pitch);
            } else if craft == 0 {
                let power = h.impulse as f32 * 0.01;
                let cue = if h.impulse == 125 { "od_perfect" } else { "od_rail" };
                ui.audio.cue(cue, gain * (0.74 + 0.2 * power), 0., pitch + 0.24 - power * 0.28);
            } else if craft == 1 {
                ui.audio.cue(if h.impulse == 100 { "od_cannon" } else { "od_arc" }, gain, 0., pitch);
            } else {
                ui.audio.cue("od_disc", gain, 0., pitch);
            }
            if let Some(c) = h.core(if special { 1 } else { 0 }) {
                ui.audio.cue(ACCENTS[c / 15], gain * 0.55, 0., pitch);
            }
        }
        if let Some(v) = self.objects.iter().find(|v| v.kind == 47 && v.id as usize == self.local) {
            ui.audio.cue(ACCENTS[v.r as usize], gain * 0.6, ((v.x - h.x) as f32 / 140.).clamp(-0.4, 0.4), 1.27);
        }
    }
}
// A rising, broken flame front with white-hot roots, embers and darker tips.
fn blaze(ui: ~Ui, q: Vec2, r: f32, t: f32) {
    for j in 0..5 {
        let f = (t * 1.75 + j as f32 * 0.37).fract();
        let root = q + Vec2::new((j - 2) as f32 * 0.33, 0.22 - f * 0.25) * r;
        let tip = root + Vec2::new(0.2 * (f * 7.).sin(), -0.45 - f * 0.94) * r;
        let w = Vec2::X * (r * (0.31 - f * 0.14));
        ui.triangle(root - w, root + w, tip, rgb(0xff4818, 0.88 - f * 0.45));
        ui.triangle(root - w * 0.62, root + w * 0.62, root.lerp(tip, 0.67), rgb(0xffce56, 0.9));
        ui.dot(tip - Vec2::Y * r * f * 0.42, 1.7, rgb(0xffac40, 1. - f));
    }
}
fn arc_link(ui: ~Ui, from: Vec2, to: Vec2, tint: u32, t: f32) {
    let across = (to - from).normalize_or_zero().perp();
    let mut p = from;
    for k in 1..=8 {
        let offset = if k == 8 { 0. } else { 7. * (k as f32 * 9. + t * 43.).sin() };
        let next = from.lerp(to, k as f32 / 8.) + across * offset;
        ui.stroke(p, next, 6., rgb(tint, 0.32));
        ui.stroke(p, next, 2., rgb(WHITE, 0.98));
        p = next;
    }
}
fn burn_trail(ui: ~Ui, start: Vec2, end: Vec2, dir: Vec2, z: f32, v: Glyph, calm: bool) {
    let fade = (v.id as f32 / 9.).min(1.);
    let side = dir.perp() * z;
    let tail = end.lerp(start, fade);
    for sign in [-1., 1.] {
        let wing = end + side * (sign * 19.);
        let base = tail + side * (sign * 6.);
        ui.triangle(base, wing, end + side * (sign * 9.), rgb(v.tint, 0.55 * fade));
        ui.stroke(base, wing, 2.5 * z, rgb(WHITE, 0.93 * fade));
        if !calm {
            for j in 0..3 {
                let d = side * (sign * (24. + 8. * j as f32));
                let p = tail.lerp(end, 0.15 + 0.24 * j as f32) + d;
                ui.stroke(p, p + dir * 23. * z, 1.5, rgb(v.tint, 0.78 * fade));
            }
        }
    }
    if !calm {
        let age = (14 - v.id) as f32 / 14.;
        ring(ui, start, z * (19. + 62. * age), v.tint, 1. - age);
        if v.id <= 9 {
            ring(ui, end, z * (26. + 45. * (1. - fade)), WHITE, fade);
        }
    }
}
// Show both the current rail energy and the release window before entry.
fn winding(ui: ~Ui, p: PilotLog, q: Vec2, r: f32, dir: Vec2, t: f32) {
    if p.charge > 0 {
        let step = angles::TAU / 36.;
        let start = -angles::FRAC_PI_2;
        let power = p.rail_power() as f32 / 100.;
        let ready = start + p.sweet_spot() as f32 * step;
        let tint = if p.rail_power() == 125 { GOLD } else { BLUE };
        let muzzle = q + dir * r;
        if p.charge <= 4 {
            ring(ui, muzzle, r * (0.85 - p.charge as f32 * 0.14), tint, 0.92);
            ui.diamond(muzzle, 5., rgb(WHITE, 0.98));
        }
        ui.arc(q, r + 14., start, start + angles::TAU, 6., rgb(DARK, 0.92));
        ui.arc(q, r + 14., start, start + step * p.charge as f32, 3., rgb(tint, 1.));
        ui.arc(q, r + 19., ready, ready + 6. * step, 4., rgb(GOLD, 1.));
        for side in [-1., 1.] {
            let wing = dir.perp() * (side * (15. - power * 9.));
            ui.stroke(muzzle + wing, muzzle + wing + dir * r * power, 2., rgb(tint, 0.95));
        }
        ui.dot(muzzle, r * (0.12 + 0.5 * power), rgb(tint, 0.32));
        ui.dot(muzzle, r * (0.08 + 0.18 * power), rgb(WHITE, 1.));
        if p.rail_power() == 125 {
            ui.diamond(muzzle + dir * (r * 1.35), 5., rgb(GOLD, 1.));
        }
    }
    if p.vent > 0 {
        let f = p.vent as f32 / 15.;
        let tint = p.core(1).map_or([GOLD, RED, BLUE][p.craft as usize], |c| PAINT[c / 15]);
        for sign in [-1., 1.] {
            let wing = q + dir.perp() * (sign * r * 0.7) - dir * (r * 0.4);
            let jet = dir.perp() * (sign * r) - dir * (r * 1.6);
            ui.triangle(wing + dir * 4., wing - dir * 4., wing + jet * f, rgb(tint, 0.88 * f));
            for j in 0..3 {
                let age = (1. - f + j as f32 * 0.24).fract();
                let mist = wing + jet * age + dir.perp() * (t * 16. + j as f32).sin() * 4.;
                ui.dot(mist, 2. + age * 6., rgb(WHITE, 0.63 * f * (1. - age)));
            }
        }
    }
}
fn status_fx(ui: ~Ui, q: Vec2, r: f32, v: Glyph, t: f32) {
    let flags = v.aux;
    if flags & (1 << 24) != 0 {
        for j in 0..5 {
            let d = Vec2::from_angle(j as f32 * 1.257 + t * 2.);
            ui.stroke(q + d * (r * 0.62), q + d * (r + 7.), 2.5, rgb(0xffedb3, 0.9));
        }
    }
    if flags & (1 << 10) != 0 {
        ui.arc(q, r + 4., 0.45, 2.7, 3., rgb(BLUE, 0.9));
    }
    if flags & (1 << 11) != 0 {
        for j in 0..4 {
            let d = Vec2::from_angle(j as f32 * angles::FRAC_PI_2);
            ui.stroke(q + d * (r * 0.55), q + d * (r + 6.), 2., rgb(GOLD, 0.95));
        }
    }
    if flags & (1 << 12) != 0 {
        blaze(ui, q + Vec2::Y * r * 0.38, r.min(36.) * 0.84, t + v.id as f32);
    }
    if flags & (1 << 13) != 0 {
        for j in 0..6 {
            let a = t * 3. + j as f32 * angles::TAU / 6.;
            ui.arc(q, r + 5., a, a + 0.68, 3., rgb(PAINT[3], 0.9));
        }
    }
    if flags & (1 << 14) != 0 {
        arc_link(ui, q - Vec2::X * r, q + Vec2::X * r, PAINT[1], t);
    }
    if flags & (1 << 15) != 0 {
        let blade = Vec2::new(0.76, -0.76) * r;
        ui.stroke(q - blade, q + blade, 2., rgb(PAINT[5], 0.92));
    }
}
fn round_fx(ui: ~Ui, q: Vec2, r: f32, v: Glyph, dir: Vec2, t: f32) {
    let rail = v.turret == 0;
    let fan = v.turret == 3;
    let missile = v.turret == 5;
    let perfect = rail && v.id == 125;
    let power = v.id as f32 / 100.;
    let tint = if perfect { GOLD } else { v.tint };
    let side = dir.perp() * r;
    let length = if rail { 2.2 + power * 5. } else if fan || missile { 3.5 } else { 2. };
    let tail = q - dir * r * length;
    if v.aux & 2 != 0 {
        ui.diamond(q, r, rgb(GOLD, 1.));
    }
    if v.aux & 1 != 0 {
        ring(ui, q, r, BLUE, 0.95);
    }
    if v.tint == PAINT[1] {
        arc_link(ui, tail, q, v.tint, t);
    } else if v.tint == PAINT[2] {
        blaze(ui, tail, r, t);
    }
    if missile || fan {
        ui.triangle(q + dir * r, q - side * 0.66 - dir * r, q + side * 0.66 - dir * r, rgb(tint, 1.));
        if missile {
            for sign in [-1., 1.] {
                ui.stroke(q - dir * r, q - dir * (r * 1.55) + side * sign, 2., rgb(WHITE, 1.));
            }
        }
    }
    if perfect {
        for sign in [-1., 1.] {
            let wing = side * (sign * 0.78);
            ui.stroke(q, tail + wing, 2., rgb(v.tint, 0.92));
            ui.stroke(q + wing, q - wing, 2., rgb(WHITE, 0.88));
        }
    }
    let width = if rail { 0.8 + power * 0.53 } else if fan { 0.67 } else { 1. };
    ui.stroke(tail, q, r * width * 1.5, rgb(tint, 0.27));
    ui.stroke(tail.lerp(q, 0.16), q, r * width * 0.87, rgb(tint, 0.94));
    ui.stroke(tail.lerp(q, 0.25), q, r * width * 0.37, rgb(WHITE, 1.));
}
// Anchor the discharge to the launch point even after a bank or a dash.
fn muzzle_flash(ui: ~Ui, q: Vec2, dir: Vec2, z: f32, v: Glyph, calm: bool) {
    let special = v.aux >= 3;
    let fade = v.id as f32 / if special { 8. } else { 5. };
    let power = v.r as f32 * 0.01;
    let bloom = if calm { 0.3 } else { 1. - fade };
    if v.aux == 4 {
        let radius = z * 196.;
        let front = radius * (0.23 + bloom * 0.86);
        ring(ui, q, front, v.tint, fade);
        ring(ui, q, front * 0.94, WHITE, fade * 0.7);
        return;
    }
    let tip = q + dir * z * 27.;
    let size = z * (12. + 21. * power) * fade;
    let color = if v.r == 125 { GOLD } else { v.tint };
    ui.dot(tip, size, rgb(color, fade * 0.27));
    ui.dot(tip, size * 0.36, rgb(WHITE, fade * 0.83));
    if special || v.r == 125 {
        ring(ui, q, z * (26. + bloom * 62.), color, fade);
        for sign in [-1., 1.] {
            let edge = dir.perp() * (sign * size * 1.7);
            ui.triangle(tip - dir * size, tip + dir * size, tip + edge, rgb(color, 0.56 * fade));
        }
    }
}
