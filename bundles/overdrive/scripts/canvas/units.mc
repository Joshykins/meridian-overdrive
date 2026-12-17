// Native model instances for guest-controlled pilots, bosses and encounters.
// The guest owns all movement and hits. Model choices never alter collision.
import parent::world::Scene;

import vectors::{Vec2, Vec3};

import root::protocol::{Sprite, BASE, CORE, NODE, PILOT, PLANE, RING, SHIP, STRUCTURE, TURRET};
import canvas::scene::*;
import angles::{FRAC_PI_2, TAU};

// Shrike, Injunction, Rebuke, Maul and Finality. Their native radii match
// the three hit regions at the default metres per arena point.
const DEFAULT_MODELS: [@str; 5] = [
    "aster_t1_interceptor",
    "edict_t2_interceptor",
    "edict_t3_gunship",
    "regency_t3_strategic_bomber",
    "edict_t3_strategic_bomber",
];

// Indices into the game's team paint palette, matching the four pilot lights.
const PILOT_COLORS: [u32; 4] = [5, 2, 10, 3];
const HOSTILE: u32 = 1;

// Keep the same identities through a pilot going down or a core respawning,
// separate from the simulation's opening units when the stage changes.
const FIRST_ID: u32 = 0x0D00_0000;
const CORE_ID: u32 = FIRST_ID + 4;
const ENCOUNTERS: u32 = CORE_ID + 1;
const SLOTS: usize = 5 + 64 + 4 + 8;

const HULLS: [@str; 2] = ["edict_t2_gunship", "regency_t2_interceptor"];
const FALLBACK: [@str; 8] = [
    "aster_t1_air_factory",
    "aster_t1_naval_factory",
    "aster_t1_radar",
    "aster_t2_sonar",
    "aster_t2_aa",
    "aster_t1_attack_boat",
    "aster_t2_hover",
    "aster_t1_bomber",
];

fn default_hulls() -> [String; 2] {
    HULLS.map(str::to_owned)
}

fn default_encounters() -> [[String; 8]; 3] {
    array_by(|_| FALLBACK.map(str::to_owned))
}

struct Formation {
    scene: @Scene,
    airframes: [u8; 4],
    boss: u8,
    yaw: f32,
}

fn fits(slot: usize, bp: @UnitBlueprint) -> bool {
    match slot {
        0..=4 => bp.motion.is_none(),
        5 => bp
            .motion
            .is_some_and(|m| matches(m.layer, MoveLayer::Naval | MoveLayer::Littoral)),
        6 => bp
            .motion
            .is_some_and(|m| matches(m.layer, MoveLayer::Hover | MoveLayer::Littoral)),
        _ => bp.motion.is_some_and(|m| m.layer == MoveLayer::Air),
    }
}

// Select once as a target enters the field. Keep its model through a
// shoreline crossing, including a glancing pass on an island or ice floe.
fn encounter<'a>(
    book: @'a Blueprints,
    scene: @Scene,
    s: @Sprite,
    sea: bool,
    previous: Option<u32>,
) -> Option<@'a UnitBlueprint> {
    let keys = @scene.encounters[usize::from((s.shield & 0x7f).min(2))];
    let (dry, wet) = match s.kind {
        BASE => (0, 1),
        STRUCTURE => (2, 3),
        TURRET => (4, 4),
        SHIP => (6, 5),
        _ => (7, 7),
    };
    if let Some(bp) = previous.and_then(|id| book.units.get(id as usize)) {
        if [dry, wet].iter().any(|@i| bp.key == keys[i] && fits(i, bp)) {
            return Some(bp);
        }
    }
    let i = if sea { wet } else { dry };
    book.unit_by_key(@keys[i])
        .filter(|bp| fits(i, bp))
        .or_else(|| book.unit_by_key(FALLBACK[i]))
}

fn aircraft<'a>(book: @'a Blueprints, key: @str, slot: usize) -> Option<@'a UnitBlueprint> {
    book.unit_by_key(key)
        .filter(|b| b.motion.is_some_and(|m| m.layer == MoveLayer::Air))
        .or_else(|| book.unit_by_key(DEFAULT_MODELS[slot]))
}

fn populate(
    frame: ~RenderFrame,
    blueprints: @Blueprints,
    sprites: @[Sprite],
    at: callback Fn(@Sprite) -> Vec3,
    surface: callback Fn(Vec3) -> (Vec3, bool),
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
    var previous = [None; SLOTS];
    for u in frame.units.drain(..) {
        if let Some(slot) = previous.get_mut(u.unit_id.wrapping_sub(FIRST_ID) as usize) {
            *slot = Some((u.blueprint, Vec3::from(u.pos), u.heading, u.bank[1]));
        }
    }
    frame.shields.clear();
    var slots = [None; SLOTS];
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
    var target = Vec2::ZERO;
    var pilots = 0;
    for (i, s) in slots.into_iter().enumerate() {
        let Some(s) = s else { continue };
        let in_air = matches(s.kind, PILOT | CORE | PLANE | RING | NODE);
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
                    1 | 2 => @scene.hulls[usize::from(airframe - 1)],
                    _ => @scene.models[0],
                };
                (aircraft(blueprints, key, 0), PILOT_COLORS[i], facing)
            }
            NODE => (
                aircraft(
                    blueprints,
                    @scene.encounters[match boss {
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
                aircraft(blueprints, @scene.support[0], 0),
                PILOT_COLORS[s.seat as usize],
                facing,
            ),
            CORE if (4..=5).contains(@boss) => (
                aircraft(blueprints, @scene.support[usize::from(boss - 3)], 4),
                HOSTILE,
                aim,
            ),
            CORE => {
                // The core's angle is the pattern spin. Face the squadron.
                let model = 1 + usize::from(boss.min(3));
                (
                    aircraft(blueprints, @scene.models[model], model),
                    HOSTILE,
                    aim,
                )
            }
            _ => {
                let bp = encounter(blueprints, scene, s, sea, old.map(|u| u.0));
                let heading = if matches(s.kind, BASE | STRUCTURE | TURRET) {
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
