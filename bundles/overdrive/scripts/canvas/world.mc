// Ground targets live in map coordinates. The guest advances their screen
// coordinates by exactly the distance the camera travels. Aircraft and
// effects are projected onto the flight plane above those coordinates.
import parent::*;
import vectors::Vec3;
import canvas::scene::*;

settings Scene [clone] {
    models: [String; 5],
    support: [String; 3] = extra_models,
    hulls: [String; 2] = units::default_hulls,
    patrons: [String; 9] = default_patrons,
    encounters: [[String; 8]; 3] = units::default_encounters,
    metres_per_point: f32,
    altitude: f32,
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

extend Scene {
    fn read(text: @str) -> Option<Self> {
        let s: Self = ron::Options::default()
            .with_recursion_limit(8)
            .from_str(text)
            .ok()?;
        s.valid().then_some(s)
    }

    query valid() -> bool {
        self.models
            .iter()
            .chain(@self.hulls)
            .chain(@self.patrons)
            .chain(@self.support)
            .chain(self.encounters.iter().flatten())
            .all(|key| !key.is_empty() && key.len() <= 96)
            && (0.2..=0.6).contains(@self.metres_per_point)
            && (45.0..=250.0).contains(@self.altitude)
    }
}

defaults Scene {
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

struct Flight {
    scene: Shared<Scene>,
    frame: RenderFrame,
    airframes: [u8; 4],
    tick: Option<u32>,
    field: Rect,
    sprites: List<Sprite>,
    boss: u8,
    reproject: bool,
    requested: u32,
    wave: u32,
    scroll: u32,
    time: f32,
    wrecks: List<effects::Wreck>,
    camera: Option<mode::design::Camera>,
    chapter: usize,
    entered: u32,
}

struct World [default] {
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

extend Corridor {
    fn new(wave: u32, scroll: u32, scale: f32, water: f32) -> Self {
        let [east, north] = SKYLINE_AIRFIELDS[wave.clamp(1, 4) as usize - 1];
        let approach = root::tuning("overdrive.skyline_approach", 540.0).clamp(440.0, 780.0);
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

    query position(x: i32, y: i32) -> Vec2 {
        // Subtract in integer points before scaling. Even a skipped frame
        // or a hold at a base leaves the exact same anchor, without a cache
        // keyed on the guest's recycled enemy slots.
        self.origin
            + Vec2::new(
                (x - WIDTH / 2) as f32,
                (self.advance + HEIGHT / 2 - y) as f32,
            ) * self.scale
    }

    query camera(size: Vec2, viewport: Vec2, field: Rect) -> Camera {
        var camera = Camera::new(size, viewport);
        camera.pitch_free = Some(angles::FRAC_PI_2);
        let mpp = self.scale * WIDTH as f32 / field.w;
        camera.distance = camera.projection_scale() * mpp;
        let offset = viewport * 0.5 - Vec2::new(field.x + field.w * 0.5, field.mid_y());
        let centre = self.position(WIDTH / 2, HEIGHT / 2);
        camera.focus = (centre + offset * Vec2::new(mpp, -mpp)).extend(self.ground);
        camera
    }

    query project(camera: @Camera, altitude: f32, s: @Sprite) -> Vec3 {
        let ground = self
            .position(i32::from(s.x), i32::from(s.y))
            .extend(self.ground);
        // Buildings and surface craft go directly to their terrain sample.
        // For aircraft the same pixel is higher along the camera ray.
        if matches(s.kind, BASE | STRUCTURE | TURRET | SHIP) {
            ground
        } else {
            ground.lerp(camera.eye(), (altitude / camera.distance).min(0.6))
        }
    }
}

extend World {
    update begin_frame() {
        self.active = false;
    }
    query active() -> bool {
        self.active
    }
    update release() -> bool {
        self.flight.take().is_some()
    }

    update queue(field: Rect, scale: f32, rt: @Runtime, airframes: [u8; 4]) {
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
                sprites: List::new(),
                boss: 0,
                reproject: false,
                requested: 0,
                wave: 1,
                scroll: 0,
                time: 0.0,
                wrecks: List::new(),
                camera: None,
                chapter: usize::MAX,
                entered: 0,
            })
        });
        if let Some(scene) = @backend.scene {
            if !Shared::ptr_eq(@flight.scene, scene) {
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
                    .map_or(@d.camera, |m| @m.camera)
                    .clone()
            });
            flight.wrecks.clear();
        }
        flight.scroll = backend.mission.scroll;
        flight.boss = backend.status.boss;
        if flight.tick != Some(rt.tick) {
            flight.sprites.clone_from(@backend.sprites);
        }
    }

    update render(
        size: Vec2,
        viewport: Vec2,
        water: f32,
        time: f32,
        book: @Blueprints,
    ) -> Result<(), String> {
        let Some(f) = self.flight.as_mut() else {
            return Ok(());
        };
        let fresh = take(~f.reproject) || f.tick != Some(f.requested);
        let steps = f
            .tick
            .map_or(1, |last| f.requested.saturating_sub(last).min(8));
        if f.tick.is_none() {
            f.time = time;
        }
        f.time += steps as f32 / HZ as f32;
        let scene = @f.scene;

        let scale = f
            .camera
            .as_ref()
            .map_or(scene.metres_per_point, |c| f32::from(c.scale) / 100.);
        let altitude = f
            .camera
            .as_ref()
            .map_or(scene.altitude, |c| f32::from(c.altitude));
        var corridor = Corridor::new(f.wave, f.scroll, scale, water);
        if let Some(c) = @f.camera {
            use mode::design::View;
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
        let camera = corridor.camera(size, viewport, f.field);
        let yaw = camera.yaw;
        if fresh {
            // The RTS renderer clears persistent terrain effects for the
            // first 50 ticks of a newly created match. Keep the host map intact.
            f.frame.tick = f.requested.saturating_add(51);
            let at = |s: @Sprite| corridor.project(@camera, altitude, s);
            // Death events use the previous frame's native blueprint and
            // surface position, before the destroyed units leave the mirror.
            // Distances at flight height are shorter than on the ground.
            // The projected end of a beam must still meet the guest hit point.
            let flight = effects::FlightFx {
                scale: scale * (1. - (altitude / camera.distance).min(0.6)),
                time: f.time,
                yaw,
                steps,
                reprisal: book.unit_by_key("edict_t2_gunship").map(|bp| bp.id),
            };
            effects::populate(~f.frame, @f.sprites, @at, flight);
            effects::falling(~f.wrecks, @f.frame);
            let surface = |pos: Vec3| {
                let h = ground_height(pos.truncate());
                (pos.truncate().extend(h.max(water)), h <= water + 0.05)
            };
            units::populate(
                ~f.frame,
                book,
                @f.sprites,
                at,
                surface,
                units::Formation {
                    scene,
                    airframes: f.airframes,
                    boss: f.boss,
                    yaw,
                },
            );
            effects::crashes(~f.wrecks, ~f.frame, steps, |p| {
                ground_height(p.clamp(Vec2::ZERO, size)).max(water)
            });
            f.tick = Some(f.requested);
        }
        canvas::call::<()>(canvas::Request::Scene(Box::new(Submission {
            camera,
            time: f.time,
            frame: fresh.then(|| f.frame.clone()),
        })));
        Ok(())
    }
}
fn ground_height(p: Vec2) -> f32 {
    canvas::call(canvas::Request::Ground(p))
}
