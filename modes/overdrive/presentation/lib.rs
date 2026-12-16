//! Local presentation. Only the gameplay module participates in simulation.
macro_rules! tune {
    ($name:expr,$default:expr) => {{
        crate::TUNING.with_borrow(|values| values.get($name).copied().unwrap_or($default as f32))
    }};
}
thread_local! {
    static TUNING: std::cell::RefCell<std::collections::BTreeMap<&'static str, f32>> = Default::default();
}
fn load_tuning() {
    TUNING.with_borrow_mut(|values| {
        values.clear();
        for key in [
            "overdrive.aeb_glow",
            "overdrive.antimatter_size",
            "overdrive.antimatter_wake",
            "overdrive.arc_width",
            "overdrive.blade_size",
            "overdrive.bolt_size",
            "overdrive.boon_motion",
            "overdrive.boon_seconds",
            "overdrive.boon_trail",
            "overdrive.cache_seconds",
            "overdrive.carillon_size",
            "overdrive.casimir_glow",
            "overdrive.censor_size",
            "overdrive.charge_size",
            "overdrive.contrast",
            "overdrive.finisher_kick",
            "overdrive.glaive_size",
            "overdrive.hit_shake",
            "overdrive.impact",
            "overdrive.near_miss_seconds",
            "overdrive.orb_size",
            "overdrive.phase_shake",
            "overdrive.pickup_glow",
            "overdrive.score_rate",
            "overdrive.skyline_approach",
            "overdrive.spawn_glow",
            "overdrive.surge_width",
            "overdrive.tracer_length",
            "overdrive.warp_glow",
        ] {
            let raw: String = call(Request::Say(Text::key(key)));
            if let Some(v) = raw.parse::<f32>().ok().filter(|v| v.is_finite()) {
                values.insert(key, v);
            }
        }
    })
}
mod boon_art;
mod deck;
mod designer;
mod draft;
mod editor;
mod effects;
mod friends;
mod lobby;
mod paint;
#[path = "../src/protocol/mod.rs"]
mod protocol;
mod refit;
mod report;
mod runtime;
mod units;
mod view;
mod world;
use paint::Score;
include!("studio.rs");
use mc_view::{call, query, send, Callback, Output, Request};
fn music(audio: &Audio, route: u8, boss: bool, duck: bool) {
    audio.music(
        if boss {
            "overdrive_boss"
        } else {
            [
                "overdrive_twin_shoals",
                "overdrive_frostline",
                "overdrive_amber_veld",
                "overdrive_erebus_strait",
                "overdrive_cinder_cauldron",
                "overdrive_maple_sound",
            ][route.min(5) as usize]
        },
        duck,
    )
}
thread_local! {static GAME:std::cell::RefCell<Option<(Studio,Option<mc_view::scene::Blueprints>)>>=const{std::cell::RefCell::new(None)};}
mc_view::export_view!(run);
fn run(input: Callback) -> Result<Output, String> {
    GAME.with_borrow_mut(|state| {
        let mut output = Output::default();
        match input {
            Callback::Open(launch) => {
                load_tuning();
                *state = Some((Studio::new(*launch)?, None));
            }
            Callback::Frame(f) => {
                let (s, _) = state.as_mut().ok_or("No session")?;
                s.world.begin_frame();
                let mut ui = Ui {
                    size: f.size,
                    cursor: f.cursor,
                    s: f.scale,
                    dt: f.dt,
                    time: f.time,
                    interactive: f.interactive,
                    editing: f.editing,
                    input: &f.input,
                    audio: &Audio,
                };
                output.exit = s.draw(&mut ui, Some(&mut previews::Previews))?;
                output.reload = std::mem::take(&mut s.reload);
                output.world = s.world.active();
                output.destination = std::mem::take(&mut s.destination);
                let b = s.rt.guest.backend();
                output.signals = [
                    ("tick", s.rt.tick),
                    ("seconds", s.rt.tick / HZ),
                    ("score", b.status.score),
                    ("phase", b.status.phase.into()),
                    ("wave", b.status.wave),
                    ("kills", b.progress.kills),
                    ("hull", b.status.hp[0].into()),
                    ("renown", b.progress.renown),
                    ("airframe", s.option("airframe").into()),
                ]
                .map(|(k, v)| (k.to_owned(), v))
                .into();
            }
            Callback::World {
                size,
                viewport,
                water,
                time,
            } => {
                let (s, book) = state.as_mut().ok_or("No session")?;
                s.world.render(
                    size,
                    viewport,
                    water,
                    time,
                    book.get_or_insert_with(|| call(Request::Models)),
                )?;
            }
        }
        Ok(output)
    })
}
mod emblem {
    use super::*;
    pub use mc_view::ui::Art;
    pub fn symbol(_: &mut Ui, art: Art, r: Rect, a: f32) {
        send(Draw::Symbol(art, r, a))
    }
}
mod previews {
    use super::*;
    pub struct Previews;
    impl Previews {
        pub fn draw(&mut self, _: &mut Ui, _: Option<&str>, title: &str, r: Rect, a: f32) {
            send(Draw::Preview(r, title.into(), a))
        }
    }
}
mod lineup {
    use super::*;
    pub const MAX_CHART_SIDE: f32 = 420.;
    pub fn named_header(_: &mut Ui, a: &str, b: &str, k: f32) {
        send(Draw::Header(a.into(), b.into(), k))
    }
    pub fn panels(_: &mut Ui) -> (Rect, Rect) {
        query(Draw::Panels)
    }
    pub fn match_layout(_: &mut Ui, r: Rect) -> Layout {
        query(Draw::Layout(r))
    }
    pub fn chart_frame(_: &mut Ui, r: Rect, size: [f32; 2]) {
        send(Draw::Chart(r, size))
    }
    pub fn start_marker(_: &mut Ui, p: Vec2, i: usize, c: Option<[f32; 3]>, a: f32, b: f32) {
        send(Draw::Marker(p, i, c, a, b))
    }
    pub fn seat_surface(_: &mut Ui, r: Rect, l: f32, a: bool, b: bool, c: bool) {
        send(Draw::Seat(r, l, a, b, c))
    }
    pub fn seat_swatch(_: &mut Ui, r: Rect, s: Rect, c: [f32; 3], l: f32, b: f32) {
        send(Draw::Swatch(r, s, c, l, b))
    }
    pub fn footer(
        _: &mut Ui,
        back: &str,
        launch: (&str, ButtonKind, bool),
        beside: Option<(&str, bool)>,
        line: &str,
        tone: u32,
        notice: Option<&str>,
    ) -> Footer {
        query(Draw::Footer(
            back.into(),
            (launch.0.into(), launch.1, launch.2),
            beside.map(|(s, b)| (s.into(), b)),
            line.into(),
            tone,
            notice.map(str::to_owned),
        ))
    }
}
mod options {
    use super::*;
    use mc_mode::OptionKind;
    pub fn value_words(_: &runtime::Strings, o: &mc_mode::OptionDef, v: i64) -> String {
        call(Request::OptionLabel(o.key.clone(), v))
    }
    pub(crate) fn stepped(kind: &OptionKind, v: i64, dir: i32, fast: bool) -> i64 {
        let dir = i64::from(dir.signum());
        match kind {
            OptionKind::Choice { choices } => {
                let at = choices.iter().position(|c| c.value == v).unwrap_or(0) as i64;
                let to = (at + dir).clamp(0, choices.len().saturating_sub(1) as i64);
                choices.get(to as usize).map_or(v, |c| c.value)
            }
            OptionKind::Steps { min, max, step, .. } => v
                .saturating_add(dir.saturating_mul((*step).max(1)))
                .clamp(*min, *max),
            OptionKind::Range { min, max, .. } => v
                .saturating_add(dir * if fast { 10 } else { 1 })
                .clamp(*min, *max),
            OptionKind::Toggle => i64::from(dir > 0),
            OptionKind::Mask { .. } => v,
        }
    }
}
