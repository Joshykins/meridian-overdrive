// Local presentation. Only the gameplay module participates in simulation.
session TUNING: Dict<literal, f32>;
fn tuning(key: literal, fallback: f32) -> f32 {
    TUNING.with_borrow(|values| values.get(key).copied().unwrap_or(fallback))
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
module boon_art;
module deck;
module designer;
module draft;
module editor;
module effects;
module friends;
module lobby;
module paint;

module protocol;
module refit;
module report;
module runtime;
module units;
module view;
module world;
import paint::Score;
include studio;
import canvas::{call, query, send, Callback, Output, Request};
fn music(audio: @Audio, route: u8, boss: bool, duck: bool) {
    audio.music(
        if boss {
            "overdrive_boss"
        } else {
            [
                "overdrive_twin_shoals",
                "overdrive_amber_veld",
                "overdrive_frostline",
                "overdrive_erebus_strait",
                "overdrive_cinder_cauldron",
                "overdrive_maple_sound",
            ][route.min(5) as usize]
        },
        duck,
    )
}
module catalog;
module theatre;
module cockpit;
enum Screen { Campaign(Studio), Sortie(cockpit::Deck) }
canvas (Screen, Option<canvas::scene::Blueprints>) {
    open(launch) {
        load_tuning();
        let screen=if launch.def.design.is_some() {Screen::Campaign(Studio::new(launch)?)}
            else {Screen::Sortie(cockpit::Deck::new(launch)?)};
        (screen,None)
    }
    frame(f) {
        let (s, _) = state;
        let s=match s {
            Screen::Sortie(deck)=>{deck.frame(~f.ui(),~output)?;return Ok(output);}
            Screen::Campaign(v)=>v,
        };
        s.world.begin_frame();
        var ui = f.ui();
        output.exit = s.draw(~ui, Some(~previews::Previews))?;
        output.reload = take(~s.reload);
        output.world = s.world.active();
        output.destination = take(~s.destination);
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
    world(size, viewport, water, time) {
        let (s, book) = state;
        let s=match s {
            Screen::Sortie(deck)=>{
                deck.world(size,viewport,water,time,book.get_or_insert_with(||call(Request::Models)))?;
                return Ok(output);
            }
            Screen::Campaign(v)=>v,
        };
        s.world.render(
            size,
            viewport,
            water,
            time,
            book.get_or_insert_with(|| call(Request::Models)),
        )?;
    }
}
module emblem {
    import parent::*;
    share canvas::ui::Art;
    fn symbol(_: ~Ui, art: Art, r: Rect, a: f32) {
        send(Draw::Symbol(art, r, a))
    }
}
module previews {
    import parent::*;
    struct Previews;
    extend Previews {
        update draw(_: ~Ui, _: Option<@str>, title: @str, r: Rect, a: f32) {
            send(Draw::Preview(r, title.into(), a))
        }
    }
}
module lineup {
    import parent::*;
    const MAX_CHART_SIDE: f32 = 420.;
    fn named_header(_: ~Ui, a: @str, b: @str, k: f32) {
        send(Draw::Header(a.into(), b.into(), k))
    }
    fn panels(_: ~Ui) -> (Rect, Rect) {
        query(Draw::Panels)
    }
    fn match_layout(_: ~Ui, r: Rect) -> Layout {
        query(Draw::Layout(r))
    }
    fn chart_frame(_: ~Ui, r: Rect, size: [f32; 2]) {
        send(Draw::Chart(r, size))
    }
    fn start_marker(_: ~Ui, p: Vec2, i: usize, c: Option<[f32; 3]>, a: f32, b: f32) {
        send(Draw::Marker(p, i, c, a, b))
    }
    fn seat_surface(_: ~Ui, r: Rect, l: f32, a: bool, b: bool, c: bool) {
        send(Draw::Seat(r, l, a, b, c))
    }
    fn seat_swatch(_: ~Ui, r: Rect, s: Rect, c: [f32; 3], l: f32, b: f32) {
        send(Draw::Swatch(r, s, c, l, b))
    }
    fn footer(
        _: ~Ui,
        back: @str,
        launch: (@str, ButtonKind, bool),
        beside: Option<(@str, bool)>,
        line: @str,
        tone: u32,
        notice: Option<@str>,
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
module options {
    import parent::*;
    import mode::OptionKind;
    fn value_words(_: @runtime::Strings, o: @mode::OptionDef, v: i64) -> String {
        call(Request::OptionLabel(o.key.clone(), v))
    }
    fn stepped(kind: @OptionKind, v: i64, dir: i32, fast: bool) -> i64 {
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
