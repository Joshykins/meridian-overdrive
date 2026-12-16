//! Ground targets live in map coordinates. The guest advances their screen
//! coordinates by exactly the distance the camera travels. Aircraft and
//! effects are projected onto the flight plane above those coordinates.
use super::*;
use glam::Vec3;
use mc_data::Blueprints;
use mc_render::{Camera, FrameInput, GpuError, Renderer};
use mc_sim::RenderFrame;
use std::sync::Arc;

#[derive(Clone, serde::Deserialize)]
#[serde(deny_unknown_fields)]
pub(super) struct Scene {
    pub(super) models: [String; 5],
    #[serde(default = "extra_models")]
    pub(super) support: [String; 3],
    #[serde(default = "units::default_hulls")]
    pub(super) hulls: [String; 2],
    #[serde(default = "default_patrons")]
    pub(super) patrons: [String; 9],
    #[serde(default = "units::default_encounters")]
    pub(super) encounters: [[String; 8]; 3],
    pub(super) metres_per_point: f32,
    pub(super) altitude: f32,
}

fn default_patrons() -> [String; 9] {
    [
        "aster_t3_sniper",
        "aster_t1_engineer",
        "aster_t2_mobile_shield",
        "edict_t1_mobile_artillery",
        "edict_t1_tank",
        "edict_t1_scout",
        "regency_t1_scout",
        "regency_t1_mobile_aa",
        "regency_t1_raider",
    ]
    .map(str::to_owned)
}

fn extra_models() -> [String; 3] {
    [
        "aster_t1_air_scout",
        "aster_t3_strategic_bomber",
        "edict_t2_assault_aircraft",
    ]
    .map(str::to_owned)
}

impl Scene {
    pub(super) fn read(text: &str) -> Option<Self> {
        let s: Self = ron::Options::default()
            .with_recursion_limit(8)
            .from_str(text)
            .ok()?;
        s.valid().then_some(s)
    }

    fn valid(&self) -> bool {
        self.models
            .iter()
            .chain(&self.hulls)
            .chain(&self.patrons)
            .chain(&self.support)
            .chain(self.encounters.iter().flatten())
            .all(|key| !key.is_empty() && key.len() <= 96)
            && (0.2..=0.6).contains(&self.metres_per_point)
            && (45.0..=250.0).contains(&self.altitude)
    }
}

impl Default for Scene {
    fn default() -> Self {
        Self {
            models: units::DEFAULT_MODELS.map(str::to_owned),
            support: extra_models(),
            metres_per_point: 0.32,
            altitude: 76.0,
            hulls: units::default_hulls(),
            patrons: default_patrons(),
            encounters: units::default_encounters(),
        }
    }
}

struct Flight {
    scene: Arc<Scene>,
    frame: RenderFrame,
    airframes: [u8; 4],
    tick: Option<u32>,
    field: Rect,
    sprites: Vec<Sprite>,
    boss: u8,
    reproject: bool,
    requested: u32,
    wave: u32,
    scroll: u32,
    time: f32,
    wrecks: Vec<effects::Wreck>,
    camera: Option<mc_mode::design::Camera>,
    chapter: usize,
    entered: u32,
}

#[derive(Default)]
pub(crate) struct World {
    active: bool,
    flight: Option<Box<Flight>>,
}

// Keep the scale on the ground constant, including in a resized or offset
// studio viewport. The reference plane bisects the water and the 4 m apron.
struct Corridor {
    origin: Vec2,
    advance: i32,
    scale: f32,
    ground: f32,
}

impl Corridor {
    fn new(wave: u32, scroll: u32, scale: f32, water: f32) -> Self {
        let [east, north] = SKYLINE_AIRFIELDS[wave.clamp(1, 4) as usize - 1];
        let approach = mc_render::tune!("overdrive.skyline_approach", 540.0).clamp(440.0, 780.0);
        // A very long attempt makes another pass, from open water to open
        // water. Never ease the camera while targets are moving at full speed.
        let lap = (3072.0 / (scale * GROUND_STEP as f32)) as u32;
        Self {
            origin: Vec2::new(
                east as f32,
                north as f32 - if wave == 4 { 0.0 } else { approach },
            ),
            advance: (scroll % lap) as i32 * GROUND_STEP,
            scale,
            ground: water + 2.0,
        }
    }

    fn position(&self, x: i32, y: i32) -> Vec2 {
        // Subtract in integer points before scaling. Even a skipped frame
        // or a hold at a base leaves the exact same anchor, without a cache
        // keyed on the guest's recycled enemy slots.
        self.origin
            + Vec2::new(
                (x - WIDTH / 2) as f32,
                (self.advance + HEIGHT / 2 - y) as f32,
            ) * self.scale
    }

    fn camera(&self, size: Vec2, viewport: Vec2, field: Rect) -> Camera {
        let mut camera = Camera::new(size, viewport);
        camera.pitch_free = Some(std::f32::consts::FRAC_PI_2);
        let mpp = self.scale * WIDTH as f32 / field.w;
        camera.distance = camera.projection_scale() * mpp;
        let offset = viewport * 0.5 - Vec2::new(field.x + field.w * 0.5, field.mid_y());
        let centre = self.position(WIDTH / 2, HEIGHT / 2);
        camera.focus = (centre + offset * Vec2::new(mpp, -mpp)).extend(self.ground);
        camera
    }

    fn project(&self, camera: &Camera, altitude: f32, s: &Sprite) -> Vec3 {
        let ground = self
            .position(i32::from(s.x), i32::from(s.y))
            .extend(self.ground);
        // Buildings and surface craft go directly to their terrain sample.
        // For aircraft the same pixel is higher along the camera ray.
        if matches!(s.kind, BASE | STRUCTURE | TURRET | SHIP) {
            ground
        } else {
            ground.lerp(camera.eye(), (altitude / camera.distance).min(0.6))
        }
    }
}

impl World {
    pub(crate) fn begin_frame(&mut self) {
        self.active = false;
    }
    pub(crate) fn active(&self) -> bool {
        self.active
    }
    pub(crate) fn release(&mut self) -> bool {
        self.flight.take().is_some()
    }

    pub(super) fn queue(&mut self, field: Rect, scale: f32, rt: &Runtime, airframes: [u8; 4]) {
        self.active = true;
        let backend = rt.guest.backend();
        let field = Rect::new(
            field.x * scale,
            field.y * scale,
            field.w * scale,
            field.h * scale,
        );
        let flight = self.flight.get_or_insert_with(|| {
            Box::new(Flight {
                scene: backend.scene.clone().unwrap_or_default(),
                frame: RenderFrame::default(),
                airframes,
                tick: None,
                field,
                sprites: Vec::new(),
                boss: 0,
                reproject: false,
                requested: 0,
                wave: 1,
                scroll: 0,
                time: 0.0,
                wrecks: Vec::new(),
                camera: None,
                chapter: usize::MAX,
                entered: 0,
            })
        });
        if let Some(scene) = &backend.scene {
            if !Arc::ptr_eq(&flight.scene, scene) {
                flight.scene = scene.clone();
                flight.tick = None;
                flight.frame.units.clear();
                flight.wrecks.clear();
            }
        }
        // A camera kick can move the field without advancing guest time.
        // Refresh the projection without replaying impact events or losing
        // coalesced simulation steps at low draw rates.
        flight.reproject |= flight.field != field || flight.airframes != airframes;
        flight.airframes = airframes;
        flight.field = field;
        flight.requested = rt.tick;
        if flight.wave != backend.status.wave {
            flight.wave = backend.status.wave;
            flight.wrecks.clear();
            flight.frame.units.clear();
        }
        let chapter = rt.chapter();
        if flight.chapter != chapter || flight.tick.is_none() || flight.entered > rt.tick {
            flight.entered = rt.tick;
            flight.chapter = chapter;
            flight.camera = rt.def.design.as_ref().map(|d| {
                d.chapters
                    .get(chapter)
                    .filter(|m| m.own_camera)
                    .map_or(&d.camera, |m| &m.camera)
                    .clone()
            });
            flight.wrecks.clear();
        }
        flight.scroll = backend.mission.scroll;
        flight.boss = backend.status.boss;
        if flight.tick != Some(rt.tick) {
            flight.sprites.clone_from(&backend.sprites);
        }
    }

    pub(crate) fn render(
        &mut self,
        renderer: &mut Renderer,
        book: &Blueprints,
        water: f32,
        base: FrameInput<'_>,
    ) -> Result<bool, GpuError> {
        let Some(f) = self.flight.as_mut() else {
            return renderer.render(&base);
        };
        let fresh = std::mem::take(&mut f.reproject) || f.tick != Some(f.requested);
        let steps = f
            .tick
            .map_or(1, |last| f.requested.saturating_sub(last).min(8));
        if f.tick.is_none() {
            f.time = base.time;
        }
        f.time += steps as f32 / HZ as f32;
        let scene = &f.scene;
        let size = base.camera.map_size;
        let scale = f
            .camera
            .as_ref()
            .map_or(scene.metres_per_point, |c| f32::from(c.scale) / 100.);
        let altitude = f
            .camera
            .as_ref()
            .map_or(scene.altitude, |c| f32::from(c.altitude));
        let mut corridor = Corridor::new(f.wave, f.scroll, scale, water);
        if let Some(c) = &f.camera {
            use mc_mode::design::View;
            let start = size * Vec2::new(c.x.into(), c.y.into()) / 1000.;
            let end = size * Vec2::new(c.end_x.into(), c.end_y.into()) / 1000.;
            let elapsed = f.requested.saturating_sub(f.entered) as f32 / HZ as f32;
            let origin = match c.view {
                View::Fixed => start,
                View::Pan => start.lerp(end, (elapsed / f32::from(c.seconds)).min(1.)),
                View::Follow => f
                    .sprites
                    .iter()
                    .find(|s| s.kind == PILOT)
                    .map_or(start, |s| {
                        start + Vec2::new(f32::from(s.x) - 600., 400. - f32::from(s.y)) * scale
                    }),
                View::Scroll => start.lerp(
                    end,
                    (f.scroll as f32 * GROUND_STEP as f32 * scale / start.distance(end).max(1.))
                        .fract(),
                ),
            };
            let margin = (Vec2::new(610., 410.) * scale).min(size * 0.49);
            corridor.origin = origin.clamp(margin, size - margin);
            corridor.advance = 0;
        }
        let camera = corridor.camera(size, base.camera.viewport, f.field);
        let yaw = camera.yaw;
        if fresh {
            if let Some(map) = base.latest {
                f.frame.terrain_edits.clone_from(&map.terrain_edits);
                f.frame
                    .terrain_edit_factions
                    .clone_from(&map.terrain_edit_factions);
                f.frame.props_dead.clone_from(&map.props_dead);
                f.frame.city.clone_from(&map.city);
            }
            // The RTS renderer clears persistent terrain effects for the
            // first 50 ticks of a newly created match. Keep the host map intact.
            f.frame.tick = f.requested.saturating_add(51);
            let at = |s: &Sprite| corridor.project(&camera, altitude, s);
            // Death events use the previous frame's native blueprint and
            // surface position, before the destroyed units leave the mirror.
            // Distances at flight height are shorter than on the ground.
            // The projected end of a beam must still meet the guest hit point.
            let flight = effects::FlightFx {
                scale: scale * (1. - (altitude / camera.distance).min(0.6)),
                time: f.time,
                yaw,
                steps,
                reprisal: book
                    .unit_by_key("edict_t2_gunship")
                    .filter(|bp| {
                        bp.weapons
                            .first()
                            .is_some_and(|w| w.edict_shot == Some(mc_data::EdictShot::Casimir))
                    })
                    .map(|bp| bp.id),
            };
            effects::populate(&mut f.frame, &f.sprites, &at, flight);
            effects::falling(&mut f.wrecks, &f.frame);
            let surface = |pos: Vec3| {
                let h = renderer.ground_height(pos.truncate());
                (pos.truncate().extend(h.max(water)), h <= water + 0.05)
            };
            units::populate(
                &mut f.frame,
                book,
                &f.sprites,
                at,
                surface,
                units::Formation {
                    scene,
                    airframes: f.airframes,
                    boss: f.boss,
                    yaw,
                },
            );
            effects::crashes(&mut f.wrecks, &mut f.frame, steps, |p| {
                renderer.ground_height(p.clamp(Vec2::ZERO, size)).max(water)
            });
            f.tick = Some(f.requested);
        }
        renderer.render(&FrameInput {
            camera: &camera,
            time: f.time,
            alpha: 1.0,
            sim: fresh.then_some(&f.frame),
            latest: Some(&f.frame),
            ghosts: &[],
            marks: &[],
            ranges: &[],
            ranges_drawn: 0,
            overlay: base.overlay,
            build_grid: false,
            icons: false,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn skyline_uses_three_routes_and_a_fixed_arena() {
        let mut edge = 0.0;
        for (i, [x, y]) in SKYLINE_AIRFIELDS.into_iter().enumerate() {
            let strip = Corridor::new(i as u32 + 1, 0, 0.32, 0.0);
            assert_eq!(strip.origin.x, x as f32);
            assert_eq!(strip.origin.y == y as f32, i == 3);
            assert!(strip.position(0, HEIGHT).x > edge);
            edge = strip.position(WIDTH, 0).x;
            assert!(
                edge < 4096.0 && strip.origin.y + if i == 3 { 128.0 } else { 3200.0 } < 16384.0
            );
        }
    }

    #[test]
    fn emplacements_are_fixed_through_scroll_hold_and_resize() {
        let size = Vec2::new(4096.0, 16384.0);
        let viewport = Vec2::new(1280.0, 720.0);
        for wave in 1..=3 {
            for kind in [BASE, STRUCTURE, TURRET] {
                let mut anchor = None;
                for scroll in [0, 1, 8, 175, 175, 367, 450] {
                    let strip = Corridor::new(wave, scroll, 0.32, 0.0);
                    let s = Sprite {
                        kind,
                        x: 227,
                        y: (scroll as i32 * GROUND_STEP - 150) as i16,
                        ..Default::default()
                    };
                    for field in [
                        Rect::new(180.0, 70.0, 900.0, 600.0),
                        Rect::new(23.0, 92.0, 756.0, 504.0),
                    ] {
                        let camera = strip.camera(size, viewport, field);
                        let pos = strip.project(&camera, 76.0, &s);
                        assert_eq!(*anchor.get_or_insert(pos), pos);
                        let expected = Vec2::new(field.x, field.y)
                            + Vec2::new(s.x as f32, s.y as f32) * (field.w / WIDTH as f32);
                        for point in [
                            pos,
                            strip.project(&camera, 76.0, &Sprite { kind: PILOT, ..s }),
                        ] {
                            assert!(camera.project(point).unwrap().distance(expected) < 0.1);
                        }
                    }
                }
            }
        }
    }

    #[test]
    fn scene_rejects_invalid_projections() {
        let mut cfg = Scene::default();
        assert!(cfg.valid());
        cfg.metres_per_point = f32::NAN;
        assert!(!cfg.valid());
        cfg.metres_per_point = 0.32;
        cfg.altitude = -1.0;
        assert!(!cfg.valid());
    }
}
