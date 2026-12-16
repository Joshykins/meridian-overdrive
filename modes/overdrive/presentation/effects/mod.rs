//! Feed the battle renderer from the arena's fixed-step output. The host draws
//! with alpha 1, so the tracer can extend back without moving the collision point.
mod ordnance;
mod voices;
use super::units::{CORE_ID, ENCOUNTERS};
use bytemuck::Zeroable;
use glam::Vec3;
use mc_core::{Fx, FxVec3};
use mc_data::{BlueprintId, WeaponColor};
use crate::ui::arena::protocol::{
    Sprite, Status, ANTIMATTER, ARC, ARC_BLUE, ATTACK_FX, BASE, BLOCK_FX, BOLT, BOUNCE_FX, BURST,
    CAST_FX, CHOICE, DISC, HEAVY_HIT_FX, LOADOUT_FX, LOB_FX, NEAR_MISS_FX, ORB, PATRON_COLORS,
    PILUM_RED, PLANE, RECALL_FX, SEEKER, SURGE_FX, WAKE_FX, WARP_FX, WARP_OUT,
};
use mc_sim::{
    mirror::{ProjectileInstance, PLASMA_LOOK_AIRBURST, PROJECTILE_TRAIL},
    RenderFrame, SimEvent,
};
use std::f32::consts::TAU;
pub(super) use voices::Voices;

#[derive(Clone, Copy, Default)]
pub(super) struct FlightFx {
    pub time: f32,
    pub yaw: f32,
    pub scale: f32,
    pub steps: u32,
    pub reprisal: Option<BlueprintId>,
}

pub(super) fn populate(
    frame: &mut RenderFrame,
    sprites: &[Sprite],
    at: impl Fn(&Sprite) -> Vec3,
    flight: FlightFx,
) {
    let FlightFx {
        scale, steps, yaw, ..
    } = flight;
    frame.projectiles.clear();
    frame.events.clear();
    let orb = mc_render::tune!("overdrive.orb_size", 1.65).clamp(0.5, 2.0);
    let bolt = mc_render::tune!("overdrive.bolt_size", 1.2).clamp(0.5, 2.0);
    let tail = mc_render::tune!("overdrive.tracer_length", 1.12).clamp(0.2, 3.0);
    // Bound the extra sparks independently of the number of live rounds.
    let mut sparks = 0;
    let mut segments = 640;
    let mut lenses = [false; 4];
    for s in sprites
        .iter()
        .filter(|s| s.kind == LOADOUT_FX && s.seat < 4)
    {
        lenses[s.seat as usize] = s.strength == 3;
    }
    let mut broken = 0;
    let mut destroyed = 0;
    for s in sprites {
        match s.kind {
            SURGE_FX if s.tint == ANTIMATTER => flight.casimir_wave(frame, s, at(s)),
            DISC | SEEKER | RECALL_FX => flight.blade(frame, s, at(s)),
            LOB_FX => flight.skyfall(frame, s, at(s)),
            ARC => flight.arc(frame, s, at(s), &mut segments),
            BOLT if s.tint == ANTIMATTER => flight.antimatter(frame, s, at(s)),
            ATTACK_FX if s.tint == ANTIMATTER && s.shield == 0 && s.radius == 0 && s.seat < 4 => {
                // The six recoil frames persist across a skipped display frame.
                let elapsed = (u32::from(s.strength) * 6).div_ceil(100);
                if elapsed > 0 && elapsed <= steps {
                    flight.lens(frame, s, at(s), lenses[s.seat as usize]);
                }
            }
            // Sponsor bolts have their own silhouettes in the flight overlay.
            BOLT if PATRON_COLORS.contains(&s.tint) => continue,
            BOLT | ORB => {
                let head = at(s);
                let (sin, cos) = (yaw + f32::from(s.angle) * TAU / 65536.0).sin_cos();
                let dir = Vec3::new(cos, -sin, 0.0);
                let radius = f32::from(s.radius.clamp(1, 12)) * scale;
                let mut p = ProjectileInstance {
                    pos: head.to_array(),
                    ..ProjectileInstance::zeroed()
                };
                let length = if s.kind == BOLT {
                    // A short blue plasma wake behind each pilot's fire.
                    p.color = PROJECTILE_TRAIL;
                    p.size = radius * bolt * 0.8;
                    p.plasma = radius * bolt * 2.0;
                    p.wake = 0.045;
                    match s.tint {
                        0xc983ff => {
                            p.color = WeaponColor::Orange as u32;
                            p._pad[0] = 1.0 + 2.0 * PLASMA_LOOK_AIRBURST as f32;
                            9.0
                        }
                        0xffb045 => {
                            p.color = WeaponColor::Orange as u32;
                            p._pad[0] = 1.0;
                            32.0
                        }
                        _ => 16.0,
                    }
                } else {
                    // Keep hostile rounds compact. The gold fan is a hot
                    // tracer, the spiral scarlet and the petals fused pearls.
                    p.color = WeaponColor::Orange as u32;
                    p.size = radius * orb * 1.6;
                    p._pad[0] = match s.tint {
                        0xffb045 => 1.0,
                        0xc983ff => 1.0 + 2.0 * PLASMA_LOOK_AIRBURST as f32,
                        _ => 2.0,
                    };
                    12.0
                };
                p.prev_pos = (head - dir * (scale * length * tail)).to_array();
                frame.projectiles.push(p);
            }
            BURST => {
                // Run::frame expands a burst by one unit per step from
                // 34 - lifetime. Fire one event if its birth fell anywhere
                // in this frame, even when several steps were coalesced.
                let born = |lifetime: u32| {
                    u32::from(s.radius)
                        .checked_sub(34 - lifetime)
                        .is_some_and(|age| age < steps)
                };
                let pos = at(s);
                let point = |pos: Vec3| {
                    FxVec3::new(
                        Fx::from_f32(pos.x),
                        Fx::from_f32(pos.y),
                        Fx::from_f32(pos.z),
                    )
                };
                match s.tint {
                    0xffb045 if born(30) && s.shield != WAKE_FX && destroyed < 8 => {
                        destroyed += 1;
                        let id = if (BASE..=PLANE).contains(&s.shield) {
                            ENCOUNTERS + u32::from(s.seat)
                        } else {
                            CORE_ID
                        };
                        frame.events.push(
                            if let Some(unit) = frame.units.iter().find(|u| u.unit_id == id) {
                                SimEvent::UnitDied {
                                    pos: point(Vec3::from(unit.pos)),
                                    blueprint: BlueprintId(unit.blueprint as u16),
                                    owner: 1,
                                    airborne: id == CORE_ID || s.shield == PLANE,
                                    complete: true,
                                }
                            } else {
                                SimEvent::ShieldBroken {
                                    pos: point(pos),
                                    radius: Fx::from_f32(40.0 * scale),
                                    owner: 1,
                                    ward: false,
                                }
                            },
                        );
                    }
                    0xff446b if born(18) && broken < 4 => {
                        broken += 1;
                        frame.events.push(SimEvent::ShieldBroken {
                            pos: point(pos),
                            radius: Fx::from_f32(18.0 * scale),
                            owner: 0,
                            ward: true,
                        });
                    }
                    // Only the birth step emits a blast. A dash and a guard
                    // intercept share the cyan tint but use a different lifetime.
                    _ if matches!(s.shield, BOLT | HEAVY_HIT_FX) && born(8) && sparks < 8 => {
                        sparks += 1;
                        if s.tint == ANTIMATTER && flight.casimir_hit(frame, s, point(pos)) {
                            continue;
                        }
                        frame.events.push(SimEvent::FogBlast {
                            pos: point(pos),
                            radius: Fx::from_f32(
                                scale
                                    * mc_render::tune!("overdrive.impact", 22.0).clamp(4.0, 60.0)
                                    * if s.shield == HEAVY_HIT_FX { 1.65 } else { 1.0 },
                            ),
                            after: Fx::ZERO,
                        });
                    }
                    _ => {}
                }
            }
            _ => {}
        }
    }
}

pub(super) fn cue(audio: &crate::audio::Audio, name: &str, gain: f32, pan: f32, pitch: f32) {
    if let Some(id) = audio.library().0.id_of(name) {
        audio.play_world(id, gain, pan, pitch);
    }
}

pub(super) fn install(audio: &crate::audio::Audio, opening: bool) {
    if opening {
        cue(audio, "regency_warp_arrive", 0.5, 0., 1.2);
        return;
    }
    cue(audio, "od_dash", 0.62, 0.0, 0.87);
    cue(audio, "od_ready", 0.66, 0.0, 1.0);
}

/// Invoked once per simulation step. At most one voice per impact type
/// can start on the same step, even in a four-pilot barrage.
pub(super) fn sound(
    before: &Status,
    status: &Status,
    sprites: &[Sprite],
    mut play: impl FnMut(&'static str, f32, f32, f32),
) {
    if let Some(fx) = sprites.iter().find(|s| s.kind == WARP_FX) {
        match fx.strength {
            0 => play("regency_warp_jump", 0.48, 0., 1.25),
            WARP_OUT => play("regency_warp_arrive", 0.5, 0., 1.2),
            _ => {}
        }
    }
    if status.hit != 0 {
        play("shield_break", 0.72, 0.0, 1.15);
    }
    if status.dashed != 0 {
        let pilum = sprites.iter().any(|s| {
            s.kind == BURST
                && s.tint == PILUM_RED
                && s.shield == 0
                && s.radius == 18
                && sprites
                    .iter()
                    .any(|l| l.kind == LOADOUT_FX && l.seat == s.seat && l.tint == PILUM_RED)
        });
        play(if pilum { "od_drift" } else { "od_dash" }, 0.88, 0.0, 1.0);
    }
    if status.grazes > before.grazes {
        let graze = sprites.iter().find(|s| s.kind == NEAR_MISS_FX);
        if graze.is_some_and(|fx| {
            sprites.iter().any(|s| {
                s.kind == LOADOUT_FX
                    && s.seat == fx.seat
                    && matches!(s.tint, PILUM_RED | ANTIMATTER)
            })
        }) {
            play("od_glance", 0.26, 0.0, 1.);
        } else {
            play("od_skip", 0.23, 0.0, 1.36);
        }
    }
    if status.wave != before.wave || (status.boss != 0 && before.boss == 0) {
        play("od_break", 0.7, 0.0, 0.8);
    }
    if status.remaining == 60 && status.boss_hp > 0 {
        play("od_parry", 0.86, 0.0, 0.63);
    }
    if status.phase == CHOICE && before.phase != CHOICE {
        play("od_cache", 0.9, 0.0, 1.0);
    }
    // A disc turning at a target emits a hit and a bounce. Give the
    // contact one voice, keeping the bank sound for free wall bounces.
    let blade_hit = |bank: &Sprite| {
        sprites.iter().any(|s| {
            s.kind == BURST
                && matches!(s.shield, BOLT | HEAVY_HIT_FX)
                && s.radius == 26
                && s.tint == PILUM_RED
                && (s.x, s.y) == (bank.x, bank.y)
        })
    };
    let mut heard = [false; 12];
    let mut blasts = 0;
    for s in sprites.iter().filter(|s| s.kind == BURST) {
        let pan = (f32::from(s.x) / 600.0 - 1.0).clamp(-1.0, 1.0) * 0.6;
        let (channel, name, gain, pitch) = match (s.shield, s.radius) {
            (BOLT, 26) if s.tint == ANTIMATTER => (4, "od_fracture", 0.59, 1. + pan * 0.09),
            (HEAVY_HIT_FX, 26) if s.tint == ANTIMATTER => (5, "od_rupture", 0.76, 1.),
            (HEAVY_HIT_FX, 26) if s.tint == PILUM_RED => (7, "od_shear", 0.8, 0.85),
            (HEAVY_HIT_FX, 26) => (6, "aster_bore_light_strike", 0.78, 1.24),
            (BOLT, 26) if s.tint == PILUM_RED => (7, "od_shear", 0.64, 1. + pan * 0.11),
            (CAST_FX, 10) if s.tint == ANTIMATTER => (8, "od_field", 0.94, 1.),
            (CAST_FX, 10) if s.tint == ARC_BLUE => (9, "aster_bore_strike", 0.92, 0.82),
            (CAST_FX, 10) => (10, "regency_carillon_fire", 0.95, 1.),
            (SEEKER, 26) => (11, "regency_carillon_hit", 0.78, 1.),
            (RECALL_FX, 22) => (11, "od_recall", 0.89, 1.),
            (BOLT, 26) => (0, "od_strike", 0.41, 1.15 + pan * 0.15),
            (BLOCK_FX, 18) if s.tint == PILUM_RED => (1, "od_guard", 0.62, 1.0 + pan * 0.1),
            (BLOCK_FX, 18) => (1, "od_parry", 0.66, 1.0 + pan * 0.2),
            (BOUNCE_FX, 22) if !blade_hit(s) => (2, "od_bank", 0.54, 1. + pan * 0.12),
            (WAKE_FX, 4) => (3, "od_break", 1.0, 0.76),
            (_, 4) if s.tint == 0xffb045 && blasts < 2 => {
                blasts += 1;
                let heavy = s.shield == BASE || (s.shield == 0 && status.boss != 0);
                play(
                    if heavy { "blast_large" } else { "blast_small" },
                    if heavy { 0.86 } else { 0.48 },
                    pan,
                    0.92 + f32::from(s.seat % 7) * 0.03,
                );
                continue;
            }
            _ => continue,
        };
        if !std::mem::replace(&mut heard[channel], true) {
            play(name, gain, pan, pitch);
        }
    }
}

// Keep a copy of the destroyed model separate from the guest's reusable
// slots. It banks into a dive, then hands the surface impact to the renderer.
pub(super) struct Wreck {
    unit: mc_sim::mirror::UnitInstance,
    start: Vec3,
    age: u32,
    air: bool,
    guardian: bool,
}
pub(super) fn falling(wrecks: &mut Vec<Wreck>, frame: &RenderFrame) {
    for event in &frame.events {
        if let SimEvent::UnitDied {
            pos,
            blueprint,
            airborne,
            ..
        } = event
        {
            let start = Vec3::from(pos.to_f32());
            if let Some(unit) = frame.units.iter().find(|u| {
                u.unit_id < CORE_ID + 65
                    && u.blueprint == u32::from(blueprint.0)
                    && Vec3::from(u.pos).distance(start) < 0.1
            }) {
                if wrecks.len() < 64 {
                    let guardian = unit.unit_id == CORE_ID;
                    let mut unit = *unit;
                    if !airborne {
                        unit.owner_flags = mc_sim::mirror::KIND_WRECK;
                        unit.prev_pos = unit.pos;
                        unit.prev_heading = unit.heading;
                        unit._pad2 = [0.; 2];
                    }
                    unit.unit_id = 0x0e00_0000 + (frame.tick % 1024) * 64 + wrecks.len() as u32;
                    unit.health = if *airborne { 0.04 } else { 0.7 };
                    wrecks.push(Wreck {
                        unit,
                        start,
                        age: 0,
                        air: *airborne,
                        guardian,
                    });
                }
            }
        }
    }
}

pub(super) fn crashes(
    wrecks: &mut Vec<Wreck>,
    frame: &mut RenderFrame,
    steps: u32,
    ground: impl Fn(glam::Vec2) -> f32,
) {
    wrecks.retain_mut(|wreck| {
        wreck.age += steps;
        let u = &mut wreck.unit;
        if !wreck.air {
            if wreck.age > 540 {
                return false;
            }
            u.gait = [
                wreck.age.saturating_sub(steps) as f32 / 60.,
                wreck.age as f32 / 60.,
                1.,
            ];
            frame.units.push(*u);
            return true;
        }
        let t = wreck.age as f32 / if wreck.guardian { 157. } else { 60. };
        let dir = glam::Vec2::from_angle(u.heading);
        let p = wreck.start.truncate() + dir * (72.0 * t) + dir.perp() * (22.0 * t * t);
        let z = wreck.start.z - 28.0 * t - 108.0 * t * t;
        let floor = ground(p);
        if z <= floor || t > 1.67 {
            frame.events.push(SimEvent::AircraftCrashed {
                pos: FxVec3::new(Fx::from_f32(p.x), Fx::from_f32(p.y), Fx::from_f32(floor)),
                blueprint: BlueprintId(u.blueprint as u16),
            });
            return false;
        }
        u.prev_pos = u.pos;
        u.pos = p.extend(z).to_array();
        u._pad2 = [u._pad2[1], t * 4.2];
        frame.units.push(*u);
        true
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    fn view(scale: f32, steps: u32) -> FlightFx {
        FlightFx {
            scale,
            steps,
            ..Default::default()
        }
    }

    #[test]
    fn shots_end_at_the_guest_coordinates_and_use_world_headings() {
        let mut frame = RenderFrame::default();
        let shots = [
            Sprite {
                kind: ORB,
                angle: 16384,
                radius: 5,
                ..Default::default()
            },
            Sprite {
                kind: BOLT,
                radius: 3,
                ..Default::default()
            },
        ];
        let head = Vec3::new(120.0, 140.0, 20.0);
        populate(&mut frame, &shots, |_| head, view(0.25, 1));
        assert_eq!(frame.projectiles.len(), 2);
        let p = &frame.projectiles;
        assert_eq!(p[0].pos, head.to_array());
        assert_eq!(p[1].pos, head.to_array());
        assert!(p[0].prev_pos[1] > head.y);
        assert!(p[1].prev_pos[0] < head.x);
        assert_eq!(p[0].color, WeaponColor::Orange as u32);
        assert!(p[1].plasma > 0.0);
        populate(&mut frame, &[], |_| head, view(0.25, 0));
        assert!(frame.projectiles.is_empty());
    }

    #[test]
    fn simultaneous_deaths_use_individual_models_and_ground_positions() {
        let mut frame = RenderFrame::default();
        let sprites = [BASE, PLANE].map(|kind| {
            frame.units.push(mc_sim::mirror::UnitInstance {
                unit_id: ENCOUNTERS + u32::from(kind),
                blueprint: u32::from(kind),
                pos: [0.0, 0.0, f32::from(kind)],
                ..mc_sim::mirror::UnitInstance::zeroed()
            });
            Sprite {
                kind: BURST,
                shield: kind,
                seat: kind,
                tint: 0xffb045,
                radius: 4,
                ..Sprite::default()
            }
        });
        populate(&mut frame, &sprites, |_| Vec3::ZERO, view(0.25, 1));
        assert_eq!(frame.events.len(), 2);
        for (e, kind) in frame.events.iter().zip([BASE, PLANE]) {
            assert!(
                matches!(e, SimEvent::UnitDied { blueprint, airborne, pos, .. }
                if blueprint.0 == u16::from(kind) && *airborne == (kind == PLANE)
                && pos.z.to_f32() == f32::from(kind))
            );
        }
        let mut wrecks = Vec::new();
        falling(&mut wrecks, &frame);
        assert_eq!(wrecks.len(), 2);
        frame.events.clear();
        frame.units.clear();
        crashes(&mut wrecks, &mut frame, 3, |_| 0.0);
        assert_eq!(frame.units[0].owner_flags, mc_sim::mirror::KIND_WRECK);
        assert!(frame.units[1].pos[2] < f32::from(PLANE));
        assert!(frame.events.is_empty());
        crashes(&mut wrecks, &mut frame, 60, |_| 0.0);
        assert_eq!(wrecks.len(), 1);
        crashes(&mut wrecks, &mut frame, 540, |_| 0.0);
        assert!(wrecks.is_empty());
        assert!(matches!(
            frame.events.as_slice(),
            [SimEvent::AircraftCrashed { .. }]
        ));
    }

    #[test]
    fn impacts_emit_a_single_blast_without_tracers() {
        let mut frame = RenderFrame::default();
        let mut hit = Sprite {
            kind: BURST,
            shield: BOLT,
            radius: 26,
            tint: 0x54f6ff,
            ..Default::default()
        };
        populate(&mut frame, &[hit], |_| Vec3::ZERO, view(0.25, 1));
        assert!(frame.projectiles.is_empty());
        assert!(matches!(
            frame.events.as_slice(),
            [SimEvent::FogBlast { .. }]
        ));
        hit.radius += 1;
        populate(&mut frame, &[hit], |_| Vec3::ZERO, view(0.25, 1));
        assert!(frame.events.is_empty());
    }

    #[test]
    fn cannon_and_wake_bursts_never_count_as_deaths() {
        let mut frame = RenderFrame::default();
        let hit = Sprite {
            kind: BURST,
            tint: 0xffb045,
            shield: BOLT,
            radius: 28,
            ..Default::default()
        };
        let wake = Sprite {
            shield: WAKE_FX,
            radius: 6,
            ..hit
        };
        populate(&mut frame, &[hit, wake], |_| Vec3::ZERO, view(0.32, 3));
        assert!(matches!(
            frame.events.as_slice(),
            [SimEvent::FogBlast { .. }]
        ));
        populate(&mut frame, &[hit, wake], |_| Vec3::ZERO, view(0.32, 0));
        assert!(
            frame.events.is_empty(),
            "camera kick must not replay the impact"
        );
    }

    #[test]
    fn coalesced_steps_emit_each_destruction_once() {
        let mut frame = RenderFrame::default();
        let mut burst = Sprite {
            kind: BURST,
            tint: 0xffb045,
            radius: 6,
            ..Default::default()
        };
        let model = BlueprintId(17);
        frame.units.push(mc_sim::mirror::UnitInstance {
            unit_id: CORE_ID,
            blueprint: u32::from(model.0),
            ..mc_sim::mirror::UnitInstance::zeroed()
        });
        for (radius, steps, first) in [(6, 3, true), (6, 0, false), (8, 2, false)] {
            burst.radius = radius;
            populate(&mut frame, &[burst], |_| Vec3::ZERO, view(0.25, steps));
            if first {
                assert!(
                    matches!(&frame.events[..], [SimEvent::UnitDied { blueprint, .. }] if *blueprint == model)
                );
            } else {
                assert!(frame.events.is_empty());
            }
        }
    }
}
