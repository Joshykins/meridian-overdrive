import root::{catalog::*,theatre::*,music};
import vectors::Vec2;
import canvas::{ui::*,scene::*,call,Request,room,RoomAction::*,RoomEvent,Records,Output};
import mode::{ModeInput,OptionValues};
include radios;
include livery;
include insignia;
include panels;
include flight_log;
include upgrades;
include district;
include perimeter;
include portals;
include warning;
include beam_warning;
include ordnance;
include airspace;
include wreckage;
const FRAMES: [literal; 3] = ["aster_t1_interceptor", "edict_t2_gunship", "regency_t2_interceptor"];
const KITS: [literal; 3] =
    ["Railgun  /  Nine flechettes", "Repeaters  /  Blast", "Crescent  /  Carillon"];
const BLUE: u32 = 0x73e9ff;
const GOLD: u32 = 0xffc869;
const RED: u32 = 0xff6959;
const WHITE: u32 = 0xe9f5ff;
const DARK: u32 = 0x071420;
struct Deck [default] {
    seed: u32,
    pressure: i32,
    peaks_available: bool,
    air_trails: List<(i32, Vec2)>,
    seen: List<(i32, i32)>,
    flashes: List<Glyph>,
    overview: bool,
    benefit_page: usize,
    flight: i64,
    paid: i32,
    career: Career,
    selected: usize,
    practice: bool,
    editor: bool,
    preview: bool,
    mission: i32,
    room: i32,
    pace: i32,
    threat: i32,
    active: bool,
    paused: bool,
    settings: bool,
    fx_gain: f32,
    music_off: bool,
    reduced_motion: bool,
    panel_id: i32,
    panel_time: f32,
    panel_size: Vec2,
    preview_key: (i32, usize, i32),
    preview_start: f32,
    preview_last: f32,
    transition: bool,
    elapsed: f32,
    focus: Vec2,
    scale: f32,
    zoom: f32,
    map: Brief,
    pilots: List<PilotLog>,
    objects: List<Glyph>,
    tick: u32,
    net: Option<Radio>,
    local: usize,
    notice: String,
    keys: i64,
    action: i64,
    detail: usize,
    waiting: bool,
    queued: Queue<[Command; 4]>,
    jump: u32,
    hurt_at: u32,
    lost_hp: i32,
    alarm: u32,
    installed: i32,
    install_kind: usize,
    opened: u32,
    recovery_tick: u32,
    station_heights: List<f32>,
    drawn_tick: u32,
    drawn_viewport: Vec2,
    drawn_zoom: f32,
    civic_meshes: List<(i32, List<UnitInstance>)>,
    losses: List<(Glyph, u32)>,
    // How far each ship had fallen when its rebuild began.
    fell: [i32; 4],
    pad_heights: List<f32>,
    stage: String,
    tree: usize,
}
extend Deck {
    fn new(l: canvas::Launch) -> Result<Self, String> {
        let fixed = matches(l.stage.as_str(), "reef" | "mesa" | "assault" | "boss" | "flight");
        let mut d = Self {
            seed: if fixed { 111 } else { l.seed },
            editor: l.practice || l.stage == "studio",
            preview: l.preview,
            stage: l.stage,
            threat: 100,
            pace: 100,
            zoom: 1.,
            fx_gain: 1.,
            ..Default::default()
        };
        if d.editor || fixed {
            d.practice = true;
            d.room = match d.stage.as_str() {
                "mesa" => 8,
                "boss" => 5,
                _ => 0,
            };
            if d.stage == "boss" {
                d.mission = 9;
            }
            if d.editor {
                let read = |key: @str, fallback: i64| {
                    l.def.options.options.iter().find(|v| v.key == key).map_or(fallback, |v| v.default)
                };
                d.selected = read("airframe", 0).clamp(0, 2) as usize;
                d.mission = read("encounter", 0).clamp(0, 9) as i32;
                d.room = read("destination", 0).clamp(0, 29) as i32;
                d.threat = read("threat", 100).clamp(50, 175) as i32;
                d.pace = read("pace", 100).clamp(50, 175) as i32;
            }
            d.begin(d.seed, @[d.selected as i64], d.editor)?;
        } else {
            d.profile(0, 0)?;
            d.selected = (0..3).find(|@i| d.career.unlocked(i)).unwrap_or(0);
            if !d.preview && l.host && d.career.unlocked(d.selected) {
                d.connect();
            }
        }
        Ok(d)
    }
    update profile(buy: i64, earned: i32) -> Result<(), String> {
        let mut values = OptionValues::default();
        for (k, v) in [("buy", buy), ("flight", self.flight), ("total", earned as i64)] {
            values.0.insert(k.into(), v);
        }
        let r: Records = call(Request::Profile(ModeInput { players: 1, map: "hangar".into(), values }));
        self.career = r.read(HANGAR).ok_or("Hangar unavailable")?;
        self.paid = earned;
        Ok(())
    }
    update apply(r: Records) -> Result<(), String> {
        let room = self.map.room;
        let phase = self.map.phase;
        if self.tick == 0 {
            self.peaks_available = r.vars.get("canvas.peaks").copied() == Some(1);
        }
        self.map = r.read(MAP).ok_or("Missing operation")?;
        if self.tick == 0 || room != self.map.room {
            self.recovery_tick = 0;
            self.station_heights.clear();
            self.pad_heights.clear();
            self.civic_meshes.clear();
            self.drawn_tick = 0;
            self.losses.clear();
            self.air_trails.clear();
            self.seen.clear();
            self.flashes.clear();
        }
        if phase == FLIGHT && self.map.phase == RECOVERY {
            self.recovery_tick = self.tick + 1;
        }
        self.pilots = r.rows(LOG, 4).ok_or("Missing pilots")?;
        self.objects = r.rows(DRAW, 800).ok_or("Missing scene")?;
        if self.pilots.len() <= self.local {
            return Err("Invalid roster".into());
        }
        self.tick = self.tick.wrapping_add(1);
        self.collect_flashes();
        // Several simulation steps may precede a draw. Record every
        // loss once, even the last kill before the reward phase.
        for v in @self.objects {
            if v.kind == 33 || (v.kind == 44 && v.aux != 0) {
                self.losses.push((*v, self.tick));
            }
        }
        Ok(())
    }
    update begin(seed: u32, seats: @[i64], preview: bool) -> Result<(), String> {
        let mut values = OptionValues::default();
        for (k, v) in [
            ("seed", seed as i64),
            ("canvas.peaks", 1),
            ("mission", self.mission as i64),
            ("room", self.room as i64),
            ("threat", self.threat as i64),
            ("pace", self.pace as i64),
            ("pressure", self.pressure as i64),
            ("preview", preview as i64),
        ] {
            values.0.insert(k.into(), v);
        }
        for (i, @v) in seats.iter().enumerate() {
            values.0.insert(format("seat{i}"), v);
        }
        self.active = true;
        self.paused = false;
        self.settings = false;
        self.transition = true;
        self.elapsed = 0.;
        self.paid = 0;
        self.keys = 0;
        self.action = 0;
        self.queued.clear();
        self.tick = 0;
        self.jump = 0;
        self.hurt_at = 0;
        self.alarm = 0;
        self.opened = 0;
        self.tree = 0;
        self.overview = true;
        self.benefit_page = 0;
        self.detail = 0;
        self.flight = seed as i64 + 1;
        self.apply(canvas::start(ModeInput { map: "sortie".into(), players: seats.len() as u8, values }))
    }
    update solo(practice: bool, preview: bool) -> Result<(), String> {
        self.practice = practice || self.editor;
        if !self.practice {
            self.room = 0;
            self.mission = 0;
            self.threat = 100;
            self.pace = 100;
        }
        self.local = 0;
        let setup = self.selected as i64 | if self.practice { 0 } else { self.career.pack() << 2 };
        self.begin(self.seed, @[setup], preview)
    }
    update reroll() {
        self.seed = self.seed.wrapping_mul(1664525).wrapping_add(1013904223);
    }
    update back() {
        if self.net.take().is_some() {
            let _ = room(Leave);
        }
        self.active = false;
        self.paused = false;
        self.settings = false;
        self.local = 0;
        self.reroll();
        self.waiting = false;
        self.flight = 0;
        self.paid = 0;
        self.practice = self.editor;
        self.action = 0;
        self.keys = 0;
    }
    query point(x: i32, y: i32, size: Vec2) -> Vec2 {
        size * 0.5 + (Vec2::new(x as f32, y as f32) - self.focus) * self.zoom
    }
    query arrival() -> f32 {
        if self.recovery_tick == 0 || self.reduced_motion { return 1.; }
        let f = (self.tick.wrapping_sub(self.recovery_tick) as f32 / 23.).min(1.);
        f * f * (3. - 2. * f)
    }
    update camera(size: Vec2) {
        let h = self.pilots[self.local];
        // Evaluate the same flight camera on both sides of the final hit.
        // Follow the moving pilot as the view widens, including while aiming.
        let stations = matches(self.map.phase, RECOVERY | EXITS | STORE);
        // Stay on the wreck when the run ends.
        let whole = (!stations && !matches(self.map.phase, FLIGHT | DEFEAT)) || self.map.mission == 9;
        self.zoom = if whole {
            (size.x / (EAST - WEST + 160) as f32).min((size.y - 170.) / (SOUTH - NORTH) as f32)
        } else {
            (size.x / 1260.).min(size.y / 850.)
        };
        let base = size / (2. * self.zoom);
        let drama = self.drama();
        self.zoom *= 1. + 0.6 * drama;
        let half = size / (2. * self.zoom);
        let follow = |v: i32, n: i32, r: f32, pad: f32| {
            if whole || 2. * r >= n as f32 {
                n as f32 * 0.5
            } else {
                (v as f32).clamp(r - pad, n as f32 - r + pad)
            }
        };
        let pad = if self.map.room == 0 && self.map.age < 165 { 138. } else { 110. };
        self.focus = Vec2::new(
            follow(h.x - WEST, EAST - WEST, half.x, 98. / self.zoom) + WEST as f32,
            follow(h.y - NORTH, SOUTH - NORTH, half.y, pad / self.zoom) + NORTH as f32,
        );
        if whole && drama > 0. {
            // Push in on the wreck without showing past the arena's edge.
            let room = (base - half).max(Vec2::ZERO);
            self.focus += (Vec2::new(h.x as f32, h.y as f32) - self.focus).clamp(-room, room);
        }
        self.focus += self.shudder();
        if stations {
            let extent = (h.x - 800).abs().max(790) as f32 + 135.;
            let rise = (h.y - 410).abs().max(550) as f32 + 110.;
            let wide = (size.x / (2. * extent)).min((size.y - 190.) / (2. * rise));
            let t = self.arrival();
            self.focus = self.focus.lerp(Vec2::new(800., 410.), t);
            self.zoom += (wide - self.zoom) * t;
        }
    }
    update frame(ui: ~Ui, out: ~Output) -> Result<(), String> {
        self.scale = ui.s;
        if self.net.is_some() {
            self.pump(ui)?;
        }
        if !self.active {
            if self.net.is_some() {
                self.lobby(ui);
            } else {
                self.hangar(ui, out)?;
            }
        }
        if !self.active {
            return Ok(());
        }
        if self.net.is_some() && !self.waiting && self.transition {
            self.waiting = true;
        }
        let inspect = ui.input.held.contains(@Key::Tab);
        let compare = self.pilots[self.local].menu != 0 && ui.input.held.contains(@Key::KeyC)
            && !self.pilots[self.local].calibrating();
        if ui.input.key(Key::Escape) {
            if self.settings {
                self.settings = false;
            } else {
                self.paused = !self.paused;
            }
        }
        if self.stage == "flight" && self.tick < 90 && self.map.phase == FLIGHT {
            self.keys = (if self.tick < 45 { 4 } else { 2 })
                | if self.tick == 1 {
                    CAST
                } else if self.tick == 47 {
                    ROLL
                } else if self.tick % 25 < 21 {
                    SHOOT
                } else {
                    0
                };
        }
        if ui.input.focus_lost && self.net.is_none() {
            self.paused = true;
        }
        self.camera(ui.size);
        if self.net.is_none() && !self.paused && !inspect && !compare && self.stage != "flight" {
            self.local_input(ui);
        }
        if self.net.is_some() || (!self.paused && !inspect && !compare) {
            self.elapsed = (self.elapsed + ui.dt.clamp(0., 0.15) * RATE as f32).min(6.);
            let mut steps = 0;
            while (self.elapsed >= 1. || self.queued.len() > 9) && steps < 8 {
                let mut events = List::new();
                let inputs = if self.net.is_some() {
                    let Some(v) = self.queued.pop_front() else {
                        self.elapsed = self.elapsed.min(1.);
                        break;
                    };
                    v
                } else {
                    [self.command(ui); 4]
                };
                for (i, c) in inputs.iter().take(self.pilots.len()).enumerate() {
                    events.push(canvas::Event {
                        kind: 100,
                        seat: i as u32,
                        x: c.x as i64,
                        y: c.y as i64,
                        value: c.bits as i64,
                        name: String::new(),
                    });
                }
                let prev = self.pilots[self.local];
                let squad = self.pilots.clone();
                let phase = self.map.phase;
                let room = self.map.room;
                self.apply(canvas::step(events))?;
                if self.map.room != room {
                    self.jump = self.tick;
                    ui.audio.cue("regency_warp_arrive", 0.5 * self.fx_gain, 0., 1.2);
                }
                let h = self.pilots[self.local];
                if (1..=9).contains(@h.menu) && (prev.menu != h.menu || prev.offers != h.offers) {
                    self.tree = (h.menu - 1) as usize;
                    self.detail = h.offers[0].max(0) as usize;
                } else if (1..=9).contains(@prev.menu) && prev.menu != h.menu {
                    if let Some(c) = prev.offers.iter().copied().find(|@k| k >= 0 && h.has(k as usize)) {
                        self.detail = c as usize;
                    }
                }
                self.weapon_audio(ui, prev, h);
                self.feedback(ui, phase, prev, h);
                self.casualty_audio(ui, @squad);
                let sound = if self.objects.iter().any(|v| v.kind == 24 && v.tint == 0xffdc59) {
                    "od_parry"
                } else if self.objects.iter().any(|v| v.kind == 29 && v.aux == 31) {
                    "od_glance"
                } else if h.earned > prev.earned {
                    "od_cache"
                } else if h.barrier > prev.barrier {
                    "od_guard"
                } else {
                    ""
                };
                if !sound.is_empty() {
                    ui.audio.cue(sound, 0.58 * self.fx_gain, 0., 1.);
                }
                self.elapsed = (self.elapsed - 1.).max(0.);
                steps += 1;
            }
        }
        let h = self.pilots[self.local];
        if !self.practice && h.earned > self.paid {
            self.profile(0, h.earned)?;
        }
        self.camera(ui.size);
        if !inspect && !compare && !h.calibrating() {
            self.hud(ui);
            self.warning(ui);
        }
        if self.music_off {
            ui.audio.music("", false);
        } else {
            music(ui.audio, self.map.region as u8, self.map.mission == 9, self.paused || h.menu != 0 || h.fall > 0);
        }
        out.world = true;
        out.destination = take(~self.transition);
        out.signals = list[
            ("seed".into(), self.seed),
            ("targets".into(), self.map.targets as u32),
            ("tick".into(), self.tick),
            ("wave".into(), self.map.room as u32 + 1),
            ("hull".into(), h.hp as u32),
        ];
        if self.paused || self.map.phase == DEFEAT || self.map.phase == VICTORY {
            self.report(ui)?;
        } else if self.map.phase == PREVIEW {
            self.generator(ui)?;
        } else if inspect {
            self.inspect(ui);
        } else if h.calibrating() || (compare && h.menu != 0) {
            self.menu(ui, h);
        } else {
            self.close_panel(ui);
            if h.menu != 0 && h.installing == 0 && self.arrival() >= 1. {
                if let Some(j) = h.station() {
                    if !h.shopping() || h.inspecting == j as i32 + 1 {
                        self.offer_preview(ui, h, j);
                    }
                }
            }
        }
        Ok(())
    }
}
