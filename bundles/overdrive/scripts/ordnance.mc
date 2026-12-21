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
        // One voice per event and tick, even for a three-lane broadside.
        // Pan to the nearest locked point, not the moving ship.
        for (kind, name) in [(LANCE_LOCK, "od_lance_lock"), (62, "od_lance_fire"),
                             (30, "od_lane_charge"), (48, "od_lane_fire")] {
            let target = |v: @Glyph| if kind == LANCE_LOCK || kind == 62 { v.r } else { v.x };
            let cue = self.objects.iter().filter(|v| v.kind == kind && match kind {
                LANCE_LOCK => v.id == LANCE_TICKS,
                30 => v.id == 1,
                _ => true,
            }).min_by_key(|v| (target(v) - h.x).abs());
            if let Some(v) = cue {
                let pan = ((target(v) - h.x) as f32 / 760.).clamp(-0.72, 0.72);
                let speed = if kind == 30 { 33. / v.aux as f32 } else { 1. };
                ui.audio.cue(name, gain, pan, speed);
            }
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
        if h.windup > 0 && prev.windup == 0 {
            ui.audio.cue("od_seat", gain * 0.72, 0., [1.14, 0.9, 1.3][craft]);
        }
        // One report for the entire seeker salvo.
        if h.impulse > 0 && prev.volley == 0 {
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

import vectors::Vec3;
include flight_fx;
include flight_deck;

// The same loadout colors drive the aircraft, weapon core, and the muzzle.
fn linear(tint: u32) -> [f32; 3] {
    [16, 8, 0].map(|shift| {
        let channel = ((tint >> shift) & 255) as f32 / 255.;
        channel * channel
    })
}
fn enamel(tint: u32, amount: f32, brightness: f32) -> Paint {
    Paint {
        tint: linear(tint).map(|v| 1. + (v - 1.) * amount),
        brightness,
        saturation: 1. - amount * 0.55,
    }
}
fn disc(f: ~RenderFrame, at: Vec3, dir: Vec3, r: f32, tint: u32, blade: f32, gain: f32) {
    let hue = linear(tint);
    f.projectiles.push(ProjectileInstance {
        pos: at.to_array(),
        prev_pos: (at - dir * r).to_array(),
        size: r,
        ..Default::default()
    }.spinning_disc(blade, 19., hue.map(|c| c * gain),
        hue.map(|c| (0.26 + c * 0.68) * gain)));
}
fn ripple(f: ~RenderFrame, at: Vec3, scale: f32, radius: f32, width: f32, tint: u32, gain: f32) {
    let extent = radius + 80. * width.abs();
    let color = linear(tint);
    f.projectiles.push(ProjectileInstance {
        pos: at.to_array(), prev_pos: at.to_array(), size: extent * scale,
        aim: [extent, radius, width.abs(), gain],
        ..Default::default()
    }.pulse_ring(width.signum(), color, color.map(|c| 0.16 + c * 0.84)));
}
// A bolt's luminous nose and two conducted filaments. The ideal rail fires
// an extra, much hotter core. Overheld shots lose it again.
fn ordnance(f: ~RenderFrame, head: Vec3, dir: Vec3, unit: f32, v: Glyph) {
    let radius = v.r as f32 * unit;
    match v.kind {
        19 => {
            // Hot tracers stay short, so a tight fan leaves readable gaps.
            f.projectiles.push(ProjectileInstance {
                pos: head.to_array(), prev_pos: (head - dir * radius).to_array(),
                color: WeaponColor::Orange as u32, size: radius * 1.7,
                look: [2., 0.], ..Default::default()
            });
            disc(f, head, dir, radius, v.tint, 3., 0.85);
        }
        56 => {
            f.projectiles.push(ProjectileInstance {
                pos: head.to_array(), prev_pos: (head - dir * radius * 2.).to_array(),
                color: PROJECTILE_MISSILE, size: radius * 0.75, wake: -0.14,
                ..Default::default()
            });
            disc(f, head, dir, radius, v.tint, -2., 1.);
        }
        21 => ripple(f, head, unit, v.r as f32, 0.62, v.tint, 1.24),
        22 => disc(f, head, dir, radius, v.tint, 1., 0.97),
        _ => {
            let power = v.id as f32 * 0.01;
            let rail = v.turret == 0;
            let perfect = rail && v.id == 125;
            let fan = v.turret == 3;
            let seeker = v.turret == 5;
            let width = if rail { 0.64 + power * 0.35 } else if fan { 0.53 } else { 0.92 };
            let style = if seeker { 2. } else if v.aux & 1 != 0 { -1. } else { 3. };
            disc(f, head, dir, radius * width, v.tint, style, 1.);
            if perfect || seeker || (v.turret == 1 && v.id == 100) {
                disc(f, head - dir * radius, dir, radius * 0.72,
                    if perfect { GOLD } else { v.tint }, 3., 1.25);
            }
            if perfect {
                let wing = Vec3::Z.cross(dir) * radius * 0.86;
                for side in [-1., 1.] {
                    disc(f, head + wing * side, dir, radius * 0.66, GOLD, 3., 0.85);
                }
            }
        }
    }
}
// Continuous thrust on the two engine pylons, with a separate plume on
// either wing during a vent. The ship also supplies its actual displacement
// for the renderer's moving exhaust and contrails.
fn engines(f: ~RenderFrame, p: PilotLog, at: Vec3, dir: Vec3, unit: f32, dash: bool, t: f32) {
    if p.hp == 0 { return; }
    let side = Vec3::Z.cross(dir);
    let tint = FLAME[p.craft as usize];
    let drive = if dash { 10. } else { 4.3 + 0.48 * (t * 29.).sin() };
    let width = [7., 13., 9.][p.craft as usize];
    for sign in [-1., 1.] {
        let nozzle = at - dir * (19. * unit) + side * (sign * width * unit);
        disc(f, nozzle, dir, drive * unit, tint, 3., 0.94);
        if p.vent > 0 {
            let jet = (dir - side * (sign * 0.66)).normalize();
            disc(f, nozzle + side * (sign * 7. * unit), jet, unit * 8.,
                p.core(1).map_or(tint, |c| PAINT[c / 15]), 3., p.vent as f32 / 15.);
        }
    }
    if p.windup > 0 {
        let power = 1. - p.windup as f32 / p.special_windup() as f32;
        let color = p.core(1).map_or(tint, |c| PAINT[c / 15]);
        for sign in [-1., 1.] {
            let tip = at + (dir * (6. + power * 14.) + side * sign * (28. - power * 13.)) * unit;
            disc(f, tip, dir, (5. + power * 6.) * unit, color, 3., 0.65 + power * 0.65);
        }
    }
    if p.charge > 0 {
        let power = p.rail_power();
        let lock = power == 125;
        let tint = if lock { GOLD } else { p.core(0).map_or(tint, |c| PAINT[c / 15]) };
        let glow = if lock { 1.2 + 0.36 * (t * 46.).sin() } else { 0.88 };
        let muzzle = at + dir * (29. * unit);
        disc(f, muzzle, dir, (3. + 0.086 * power as f32) * unit * glow, tint, 3., glow);
        for sign in [-1., 1.] {
            let gap = (16. - 0.08 * power as f32) * unit;
            let coil = muzzle + side * sign * gap - dir * gap;
            disc(f, coil, (dir - side * sign * 0.6).normalize(), 4.5 * glow * unit, tint, 3., glow);
        }
    }
}

// Small status ticks supplement the hit and burn seen on the actual hull.
fn status_fx(ui: ~Ui, q: Vec2, r: f32, v: Glyph, _: f32) {
    for (slot, bit) in [10, 11, 13, 14, 15].into_iter().enumerate() {
        if v.aux & (1 << bit) != 0 {
            let tint = [BLUE, GOLD, PAINT[3], PAINT[1], PAINT[5]][slot];
            ui.diamond(q + Vec2::new((slot as f32 - 2.) * 7., -r - 13.), 3.4, rgb(tint, 1.));
        }
    }
}
