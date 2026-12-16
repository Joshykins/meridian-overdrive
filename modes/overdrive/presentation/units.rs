//! Native model instances for guest-controlled pilots, bosses and encounters.
//! The guest owns all movement and hits. Model choices never alter collision.
use super::world::Scene;

use glam::{Vec2, Vec3};

use crate::protocol::{Sprite, BASE, CORE, NODE, PILOT, PLANE, RING, SHIP, STRUCTURE, TURRET};
use mc_view::scene::*;
use std::f32::consts::{FRAC_PI_2, TAU};

/// Shrike, Injunction, Rebuke, Maul and Finality. Their native radii match
/// the three hit regions at the default metres per arena point.
pub(super) const DEFAULT_MODELS: [&str; 5] = [
    "aster_t1_interceptor",
    "edict_t2_interceptor",
    "edict_t3_gunship",
    "regency_t3_strategic_bomber",
    "edict_t3_strategic_bomber",
];

// Indices into the game's team paint palette, matching the four pilot lights.
pub(super) const PILOT_COLORS: [u32; 4] = [5, 2, 10, 3];
const HOSTILE: u32 = 1;

// Keep the same identities through a pilot going down or a core respawning,
// separate from the simulation's opening units when the stage changes.
const FIRST_ID: u32 = 0x0D00_0000;
pub(super) const CORE_ID: u32 = FIRST_ID + 4;
pub(super) const ENCOUNTERS: u32 = CORE_ID + 1;
const SLOTS: usize = 5 + 64 + 4 + 8;

const HULLS: [&str; 2] = ["edict_t2_gunship", "regency_t2_interceptor"];
const FALLBACK: [&str; 8] = [
    "aster_t1_air_factory",
    "aster_t1_naval_factory",
    "aster_t1_radar",
    "aster_t2_sonar",
    "aster_t2_aa",
    "aster_t1_attack_boat",
    "aster_t2_hover",
    "aster_t1_bomber",
];

pub(super) fn default_hulls() -> [String; 2] {
    HULLS.map(str::to_owned)
}

pub(super) fn default_encounters() -> [[String; 8]; 3] {
    std::array::from_fn(|_| FALLBACK.map(str::to_owned))
}

pub(super) struct Formation<'a> {
    pub scene: &'a Scene,
    pub airframes: [u8; 4],
    pub boss: u8,
    pub yaw: f32,
}

fn fits(slot: usize, bp: &UnitBlueprint) -> bool {
    match slot {
        0..=4 => bp.motion.is_none(),
        5 => bp
            .motion
            .is_some_and(|m| matches!(m.layer, MoveLayer::Naval | MoveLayer::Littoral)),
        6 => bp
            .motion
            .is_some_and(|m| matches!(m.layer, MoveLayer::Hover | MoveLayer::Littoral)),
        _ => bp.motion.is_some_and(|m| m.layer == MoveLayer::Air),
    }
}

// Select once as a target enters the field. Keep its model through a
// shoreline crossing, including a glancing pass on an island or ice floe.
fn encounter<'a>(
    book: &'a Blueprints,
    scene: &Scene,
    s: &Sprite,
    sea: bool,
    previous: Option<u32>,
) -> Option<&'a UnitBlueprint> {
    let keys = &scene.encounters[usize::from((s.shield & 0x7f).min(2))];
    let (dry, wet) = match s.kind {
        BASE => (0, 1),
        STRUCTURE => (2, 3),
        TURRET => (4, 4),
        SHIP => (6, 5),
        _ => (7, 7),
    };
    if let Some(bp) = previous.and_then(|id| book.units.get(id as usize)) {
        if [dry, wet].iter().any(|&i| bp.key == keys[i] && fits(i, bp)) {
            return Some(bp);
        }
    }
    let i = if sea { wet } else { dry };
    book.unit_by_key(&keys[i])
        .filter(|bp| fits(i, bp))
        .or_else(|| book.unit_by_key(FALLBACK[i]))
}

fn aircraft<'a>(book: &'a Blueprints, key: &str, slot: usize) -> Option<&'a UnitBlueprint> {
    book.unit_by_key(key)
        .filter(|b| b.motion.is_some_and(|m| m.layer == MoveLayer::Air))
        .or_else(|| book.unit_by_key(DEFAULT_MODELS[slot]))
}

pub(super) fn populate(
    frame: &mut RenderFrame,
    blueprints: &Blueprints,
    sprites: &[Sprite],
    at: impl Fn(&Sprite) -> Vec3,
    surface: impl Fn(Vec3) -> (Vec3, bool),
    formation: Formation<'_>,
) {
    let Formation {
        scene,
        airframes,
        boss,
        yaw,
    } = formation;
    let scale = scene.metres_per_point;
    // Give the normal trail pass both ends of this step. A jump to a new
    // spawn point starts a fresh trail instead of streaking across the map.
    let mut previous = [None; SLOTS];
    for u in frame.units.drain(..) {
        if let Some(slot) = previous.get_mut(u.unit_id.wrapping_sub(FIRST_ID) as usize) {
            *slot = Some((u.blueprint, Vec3::from(u.pos), u.heading, u.bank[1]));
        }
    }
    frame.shields.clear();
    let mut slots = [None; SLOTS];
    for s in sprites {
        match s.kind {
            RING if s.tint == 0xffb045 && s.seat < 4 => slots[69 + usize::from(s.seat)] = Some(s),
            NODE if s.seat < 8 => slots[73 + usize::from(s.seat)] = Some(s),
            CORE => slots[4] = Some(s),
            PILOT if s.seat < 4 => slots[s.seat as usize] = Some(s),
            BASE | STRUCTURE | TURRET | SHIP | PLANE if s.seat < 64 => {
                slots[5 + usize::from(s.seat)] = Some(s);
            }
            _ => {}
        }
    }
    let mut target = Vec2::ZERO;
    let mut pilots = 0;
    for (i, s) in slots.into_iter().enumerate() {
        let Some(s) = s else { continue };
        let in_air = matches!(s.kind, PILOT | CORE | PLANE | RING | NODE);
        let (pos, sea) = if in_air {
            (at(s), false)
        } else {
            surface(at(s))
        };
        let old = previous[i].filter(|(_, p, _, _)| p.distance(pos) <= 100.0 * scale);
        // The guest points right at zero, clockwise in screen space.
        let facing = -yaw - f32::from(s.angle) * TAU / 65536.0;
        let dir = target - pos.truncate() * pilots as f32;
        let aim = if dir.length_squared() > 0.01 {
            dir.to_angle()
        } else {
            -FRAC_PI_2 - yaw
        };
        let (bp, owner, heading) = match s.kind {
            PILOT => {
                pilots += 1;
                target += pos.truncate();
                let airframe = airframes[i];
                let key = match airframe {
                    1 | 2 => &scene.hulls[usize::from(airframe - 1)],
                    _ => &scene.models[0],
                };
                (aircraft(blueprints, key, 0), PILOT_COLORS[i], facing)
            }
            NODE => (
                aircraft(
                    blueprints,
                    &scene.encounters[match boss {
                        1 => 0,
                        2 | 4 => 2,
                        _ => 1,
                    }][7],
                    1,
                ),
                HOSTILE,
                facing,
            ),
            RING => (
                aircraft(blueprints, &scene.support[0], 0),
                PILOT_COLORS[s.seat as usize],
                facing,
            ),
            CORE if (4..=5).contains(&boss) => (
                aircraft(blueprints, &scene.support[usize::from(boss - 3)], 4),
                HOSTILE,
                aim,
            ),
            CORE => {
                // The core's angle is the pattern spin. Face the squadron.
                let model = 1 + usize::from(boss.min(3));
                (
                    aircraft(blueprints, &scene.models[model], model),
                    HOSTILE,
                    aim,
                )
            }
            _ => {
                let bp = encounter(blueprints, scene, s, sea, old.map(|u| u.0));
                let heading = if matches!(s.kind, BASE | STRUCTURE | TURRET) {
                    old.map_or(-FRAC_PI_2 - yaw, |u| u.2)
                } else {
                    facing
                };
                (bp, HOSTILE, heading)
            }
        };
        let Some(bp) = bp else { continue };
        let turret = match s.kind {
            TURRET => facing - heading,
            SHIP => aim - heading,
            _ => 0.0,
        };
        let blueprint = u32::from(bp.id.0);
        let (_, from, facing, bank) = old
            .filter(|(id, _, _, _)| *id == blueprint)
            .unwrap_or((blueprint, pos, heading, 0.0));
        let sideways = (pos - from)
            .truncate()
            .dot(Vec2::from_angle(heading).perp());
        let lean = if in_air {
            (-sideways / (scale * 14.0)).clamp(-0.48, 0.48)
        } else {
            0.0
        };
        let unit_id = if s.kind == CORE {
            CORE_ID
        } else {
            FIRST_ID + i as u32
        };
        let radius = bp.radius.to_f32();
        frame.units.push(UnitInstance {
            unit_id,
            blueprint,
            owner_flags: owner,
            pos: pos.to_array(),
            prev_pos: from.to_array(),
            heading,
            prev_heading: facing,
            turret_yaw: turret,
            prev_turret_yaw: turret,
            bank: [bank, bank + (lean - bank) * 0.25],
            radius,
            health: if s.kind == PILOT {
                1.0
            } else {
                f32::from(s.strength.min(100)) / 100.0
            },
            build: 1.0,
            ..UnitInstance::default()
        });
        let dome = s.kind == BASE && s.shield & 128 != 0;
        if dome || s.kind == PILOT && s.shield > 0 {
            let look = bp.shield_look;
            let open = (f32::from(s.shield) / 6.0).min(1.0);
            frame.shields.push(ShieldInstance {
                pos: pos.to_array(),
                radius: if dome {
                    (f32::from(s.radius.min(120)) * scale).max(radius) * 1.18
                } else {
                    radius * 1.35
                },
                height: bp.height.to_f32(),
                packed: owner
                    | (u32::from(bp.tech) << 16)
                    | (((if dome {
                        ShieldKind::Dome
                    } else {
                        ShieldKind::Hull
                    }) as u32)
                        << 25)
                    | ((look as u32) << SHIELD_LOOK_SHIFT),
                unit_id,
                open,
                prev_open: open,
                health: 1.0,
                ..ShieldInstance::default()
            });
        }
    }
}

#[cfg(test)]
mod tests {
    fn catalog() -> Blueprints {
        use mc_view::scene as v;
        let book = mc_data::Blueprints::load(
            &std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../../.meridian/data"),
        )
        .unwrap();

        use mc_data::MoveLayer;
        v::Blueprints {
            units: book
                .units
                .iter()
                .map(|bp| v::UnitBlueprint {
                    key: bp.key.clone(),
                    id: v::BlueprintId(bp.id.0),
                    radius: bp.radius,
                    height: bp.height,
                    tech: bp.tech,
                    shield_look: bp
                        .visual
                        .effects
                        .shield_look
                        .unwrap_or(book.factions[bp.faction.0 as usize].shield_look)
                        as u32,
                    motion: bp.motion.map(|m| v::Motion {
                        layer: match m.layer {
                            MoveLayer::Air => v::MoveLayer::Air,
                            MoveLayer::Naval => v::MoveLayer::Naval,
                            MoveLayer::Littoral => v::MoveLayer::Littoral,
                            MoveLayer::Hover => v::MoveLayer::Hover,
                            _ => v::MoveLayer::Ground,
                        },
                    }),
                })
                .collect(),
        }
    }

    use super::*;

    #[test]
    fn all_models_exist_and_follow_their_surface_slot_and_heading() {
        let book = catalog();
        let scene = Scene::read(include_str!("../src/scene.ron")).unwrap();
        for (i, key) in scene.patrons.iter().enumerate() {
            assert!(book.unit_by_key(key).is_some(), "{key}");
            assert!(!scene.patrons[..i].contains(key), "{key}");
        }
        for (faction, keys) in scene.encounters.iter().enumerate() {
            for (i, key) in keys.iter().enumerate() {
                assert!(fits(i, book.unit_by_key(key).unwrap()), "{key}");
            }
            let mut sprites = [BASE, STRUCTURE, TURRET, SHIP, PLANE, PILOT].map(|kind| Sprite {
                kind,
                shield: faction as u8,
                ..Sprite::default()
            });
            for (i, s) in sprites[..5].iter_mut().enumerate() {
                s.seat = i as u8;
            }
            let mut frame = RenderFrame::default();
            for sea in [true, false] {
                populate(
                    &mut frame,
                    &book,
                    &sprites,
                    |_| Vec3::Z * 90.0,
                    |_| (Vec3::ZERO, sea),
                    Formation {
                        scene: &scene,
                        airframes: [faction as u8; 4],
                        boss: 0,
                        yaw: 0.7,
                    },
                );
                let hull = [&scene.models[0], &scene.hulls[0], &scene.hulls[1]][faction];
                let pilot = &frame.units[0];
                assert_eq!(
                    pilot.blueprint,
                    u32::from(book.unit_by_key(hull).unwrap().id.0)
                );
                assert!((pilot.heading + 0.7).abs() < 1.0e-5);
                assert_eq!(frame.units.len(), 6);
                for (i, model) in [1, 3, 4, 5, 7].into_iter().enumerate() {
                    let u = &frame.units[i + 1];
                    assert_eq!(
                        u.blueprint,
                        u32::from(book.unit_by_key(&keys[model]).unwrap().id.0)
                    );
                    assert_eq!(u.unit_id, ENCOUNTERS + i as u32);
                    assert_eq!(u.pos[2], if i == 4 { 90.0 } else { 0.0 });
                }
            }
        }
    }

    #[test]
    fn a_downed_pilot_does_not_shift_the_other_fighters() {
        let book = catalog();
        let scene = Scene::read(include_str!("../src/scene.ron")).unwrap();
        let mut frame = RenderFrame::default();
        let pilots = [2, 0].map(|seat| Sprite {
            kind: PILOT,
            seat,
            ..Sprite::default()
        });
        populate(
            &mut frame,
            &book,
            &pilots,
            |_| Vec3::Z,
            |pos| (pos, false),
            Formation {
                scene: &scene,
                airframes: [1, 0, 2, 0],
                boss: 0,
                yaw: 0.0,
            },
        );
        assert_eq!(frame.units.len(), 2);
        for (unit, key) in frame.units.iter().zip(&scene.hulls) {
            assert_eq!(
                unit.blueprint,
                u32::from(book.unit_by_key(key).unwrap().id.0)
            );
        }
    }

    #[test]
    fn aircraft_face_their_targets_and_keep_trails_and_shields_by_seat() {
        let book = catalog();
        let mut frame = RenderFrame::default();
        let mut scene = Scene::default();
        fn formation(scene: &Scene, boss: u8) -> Formation<'_> {
            Formation {
                scene,
                boss,
                airframes: [0; 4],
                yaw: 0.0,
            }
        }
        let at = |s: &Sprite| Vec3::new(f32::from(s.x), -f32::from(s.y), 70.0);
        let mut pilot = Sprite {
            kind: PILOT,
            seat: 2,
            angle: 49152,
            y: 100,
            shield: 14,
            strength: 100,
            ..Sprite::default()
        };
        let enemy = Sprite {
            kind: CORE,
            strength: 25,
            ..Sprite::default()
        };
        for boss in 0..=3 {
            populate(
                &mut frame,
                &book,
                &[enemy, pilot],
                at,
                |pos| (pos, false),
                formation(&scene, boss),
            );
            assert_eq!(frame.units.len(), 2);
            let [fighter, target] = frame.units[..] else {
                unreachable!()
            };
            assert!(fighter.heading.sin() > 0.99 && target.heading.sin() < -0.99);
            assert_ne!(fighter.owner_flags, target.owner_flags);
            assert_eq!(target.health, 0.25);
            assert_eq!(frame.shields[0].unit_id, fighter.unit_id);
            for (u, slot) in [(fighter, 0), (target, 1 + usize::from(boss))] {
                assert_eq!(
                    u.blueprint,
                    u32::from(book.unit_by_key(&scene.models[slot]).unwrap().id.0)
                );
            }
        }
        pilot.x = 2;
        pilot.shield = 0;
        scene.models[0] = "missing".into();
        populate(
            &mut frame,
            &book,
            &[pilot],
            at,
            |pos| (pos, false),
            formation(&scene, 0),
        );
        assert_eq!(frame.units.len(), 1);
        assert!(frame.shields.is_empty());
        assert_eq!(frame.units[0].prev_pos, [0.0, -100.0, 70.0]);
        assert_ne!(frame.units[0].bank[1], 0.0);
        pilot.x = 200;
        populate(
            &mut frame,
            &book,
            &[pilot],
            at,
            |pos| (pos, false),
            formation(&scene, 0),
        );
        assert_eq!(frame.units[0].prev_pos, frame.units[0].pos);
    }
}
