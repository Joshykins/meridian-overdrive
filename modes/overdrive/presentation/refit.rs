//! Solo launch checkpoint. The guest validates every purchase and unlock.
use super::*;
use std::f32::consts::{FRAC_PI_2, TAU};

const CHALLENGES: [&str; 8] = [
    "",
    "",
    "Clear your first sector",
    "Clear after 25 near misses",
    "Defeat Tempest",
    "Clear with 2 active pairs",
    "Defeat Eclipse",
    "Defeat Oblivion",
];
const TINT: [u32; 8] = [
    ICE, 0x8fa8ff, 0x64eac7, 0xc4a2ff, 0xff8e86, GOLD, 0xdf90ff, 0xffbb93,
];

/// A permanent path with one bright notch per purchase and its next cost.
fn refit_row(ui: &mut Ui, b: Rect, i: usize, log: &FlightLog, balance: u32) -> bool {
    let rank = log.ranks[i];
    let cost = log.costs[i];
    let affordable = cost > 0 && cost <= balance;
    let stat = |n: u8| match i {
        0 => format!("+{n} max hull"),
        1 => format!("{:.2}s base dash", (120. - 10. * f32::from(n)) / 60.),
        2 => format!("+{}% damage", n * 5),
        3 if n == 0 => "No revival".into(),
        3 => format!("Revive at {} hull", n + 2),
        4 => format!("-{}% recovery", n * 5),
        5 => format!("-{}% Q cooldown", n * 5),
        6 => format!("+{} pickup radius", n * 12),
        _ => format!("{} hull per repair", n + 1),
    };
    let x = b.x + 14.0;
    let w = b.w - 138.0;
    ui.fill_cut(b, 5.0, rgb(palette::LINE, 0.05));
    ui.label_fit_left(
        x,
        b.mid_y() - 9.0,
        w - 52.0,
        pen::VALUE_TEXT,
        REFIT_NAMES[i],
    );
    ui.label_right(
        x + w,
        b.mid_y() - 9.0,
        pen::NOTE_TEXT,
        &format!("{rank} / {}", REFIT_CAPS[i]),
    );
    let y = b.mid_y() + 8.;
    if cost == 0 {
        ui.label_fit_left(x, y, w, pen::NOTE_TEXT, &stat(rank));
    } else {
        let mid = x + w * 0.5;
        ui.label_fit_left(x, y, w * 0.45, pen::NOTE_DIM, &stat(rank));
        draft::rank_arrow(ui, mid, y);
        ui.label_fit_left(
            mid + w * 0.05,
            y,
            w * 0.45,
            pen::NOTE.tone(0x77ffac),
            &stat(rank + 1),
        );
    }
    let pitch = w / f32::from(REFIT_CAPS[i]);
    for j in 0..REFIT_CAPS[i] {
        ui.fill(
            Rect::new(x + pitch * f32::from(j), b.bottom() - 5.0, pitch - 3.0, 2.0),
            if j < rank {
                rgb(ICE, 0.90)
            } else {
                rgb(DIM, 0.19)
            },
        );
    }
    let buy = Rect::new(b.right() - 108.0, b.mid_y() - 18.0, 98.0, 36.0);
    if affordable {
        ui.button(
            id("refit-buy", i),
            buy,
            &format!("Buy  {cost}"),
            ButtonKind::Secondary,
            true,
        )
    } else {
        let price = if cost == 0 {
            "Max".into()
        } else {
            format!("{cost} renown")
        };
        ui.label_fit(
            buy.x + buy.w * 0.5,
            buy.mid_y(),
            buy.w,
            if cost == 0 {
                pen::VALUE.tone(ICE)
            } else {
                pen::NOTE_DIM
            },
            &price,
        );
        false
    }
}

// Each artifact has a distinct silhouette. Only the carried one has a moving halo.
fn seal(ui: &mut Ui, c: Vec2, i: usize, color: u32, active: bool) {
    let (points, length, width, twist) = [
        (4, 17., 5., 0.),
        (7, 13., 5., 0.38),
        (3, 16., 5., 0.84),
        (8, 16., 2., 0.),
        (5, 14., 6., 0.),
        (4, 14., 7., 0.67),
        (6, 16., 4., 0.9),
        (3, 16., 7., 0.),
    ][i];
    ui.dot(c, 20., rgb(color, if active { 0.17 } else { 0.06 }));
    for j in 0..points {
        let a = TAU * j as f32 / points as f32 - FRAC_PI_2;
        let d = Vec2::from_angle(a);
        let base = c + d * 5.;
        ui.triangle(
            c + Vec2::from_angle(a + twist) * length,
            base - d.perp() * width,
            base + d.perp() * width,
            rgb(color, 0.88),
        );
    }
    ui.dot(c, 2.4, rgb(color, 0.9));
    if active {
        for j in 0..3 {
            let a = ui.time * 0.86 + j as f32 * TAU / 3.;
            ui.arc(c, 21., a, a + 1.45, 1.4, rgb(color, 0.9));
        }
    }
}

fn artifact_card(ui: &mut Ui, b: Rect, i: usize, log: &FlightLog, equipped: u8) -> bool {
    let active = usize::from(equipped) == i;
    let open = log.artifacts & (1 << i) != 0;
    let hit = ui.tile(id("refit-artifact", i), b, active, open);
    let color = if open { TINT[i] } else { DIM };
    let xp = log.experience[i];
    let rank = attunement(xp);
    let effect = match i {
        0 => format!("+{}% damage", rank * 3),
        1 => format!("+{:.2}s dash protection", (rank * 2) as f32 / HZ as f32),
        2 => format!("+{}% flight speed", rank * 4),
        3 => format!("-{}% enemy shot speed", rank * 3),
        4 => format!("+{:.1}s protection after hits", rank as f32 * 0.2),
        5 => format!("+{} renown per clear", rank * 8),
        6 => format!("-{}% special cooldown", rank * 6),
        _ => format!("-{}% light recovery", rank * 5),
    };
    let y = b.y + b.h * 0.33;
    let x = b.x + 65.;
    let w = b.w - 78.;
    ui.gradient_h(
        b.inset(4.),
        rgb(color, 0.055 + 0.08 * hit.glow),
        rgb(color, 0.),
    );
    seal(ui, Vec2::new(b.x + 33., y), i, color, active);
    ui.label_fit_left(x, y - 10., w, pen::ITEM.tone(color), ARTIFACT_NAMES[i]);
    ui.label_fit_left(x, y + 11., w, pen::NOTE_TEXT, &effect);
    let footer = b.bottom() - 24.;
    if open {
        let label = if active { "Carried" } else { "Equip" };
        ui.label_fit_left(
            b.x + 13.,
            footer,
            b.w * 0.45,
            pen::CAPTION.tone(color),
            &format!("{label}  ·  {rank}/5"),
        );
        let (text, fraction) = match ATTUNEMENT.get(rank as usize) {
            None => ("Fully attuned".into(), 1.0),
            Some(&next) => (format!("{xp} / {next} clears"), xp as f32 / next as f32),
        };
        ui.label_right(b.right() - 13., footer, pen::NOTE_TEXT, &text);
        meter(
            ui,
            Rect::new(b.x + 13., b.bottom() - 11., b.w - 26., 3.),
            color,
            fraction,
        );
    } else {
        ui.label_fit_left(
            b.x + 13.,
            footer,
            b.w - 26.,
            pen::NOTE.tone(GOLD),
            &format!("Locked   ·   {}", CHALLENGES[i]),
        );
    }
    hit.clicked && !active
}

impl Studio {
    pub(super) fn refit(&mut self, ui: &mut Ui, field: Rect) -> Result<bool, String> {
        let state = self.rt.guest.backend();
        let d = state.deck;
        let log = &state.log;
        // Use the full menu width on short displays instead of clipping the
        // card grid to the playfield, which is narrower to allow for the HUD.
        let area = Rect::new(12.0, field.y - 10.0, ui.size.x - 24.0, field.h);
        let height = (ui.size.y - 28.).clamp(666., 854.);
        let r = deck::panel(ui, area, 1190., height, false);
        let mut action = None;
        ui.label(
            r.x,
            r.y + 8.,
            pen::OVERLINE_ACCENT,
            "OVERDRIVE    /    SOLO",
        );
        ui.label(r.x, r.y + 44., pen::TITLE_TEXT, "Flight deck");
        ui.label_right(r.right(), r.y + 12., pen::CAPTION_DIM, "AVAILABLE RENOWN");
        ui.label_right(
            r.right(),
            r.y + 42.,
            pen::TITLE.tone(GOLD),
            &d.balance.to_string(),
        );
        let left = r.w * 0.43;
        let x = r.x + left + 26.;
        let right = r.right() - x;
        ui.section(r.x, r.y + 83., left, "Permanent upgrades");
        ui.section(
            x,
            r.y + 83.,
            right,
            &format!(
                "Carry one artifact    ·    {} / 8 unlocked",
                log.artifacts.count_ones()
            ),
        );
        let top = r.y + 102.;
        let end = r.bottom() - 133.;
        let pitch = (end - top + 6.) / 8.;
        for (i, &value) in REFIT_ACTIONS.iter().enumerate() {
            let b = Rect::new(r.x, top + i as f32 * pitch, left, pitch - 6.);
            if refit_row(ui, b, i, log, d.balance) {
                action = Some(value);
            }
        }
        let pitch = (end - top + 10.) / 4.;
        for (i, &value) in ARTIFACT_ACTIONS.iter().enumerate() {
            let row = Rect::new(x, top + (i / 2) as f32 * pitch, right, pitch - 10.);
            if artifact_card(ui, deck::cell(row, i % 2, 2), i, log, d.artifact) {
                action = Some(value);
            }
        }
        ui.label_fit_left(
            r.x,
            end + 17.,
            left,
            pen::NOTE_DIM,
            "Collect renown from wrecks. Purchases last across flights.",
        );
        ui.label_fit_left(
            x,
            end + 17.,
            right,
            pen::NOTE_DIM,
            "Clear sectors, airfields and guardians with your artifact equipped to raise its rank.",
        );
        if d.cleared != 0 {
            ui.label(
                r.x,
                end + 49.,
                pen::VALUE_TEXT,
                &format!("Pressure    {} / 3", d.pressure.count_ones()),
            );
            for (i, text) in [
                "+20% shot speed",
                "+35% shot density",
                "+40% fighter traffic",
            ]
            .into_iter()
            .enumerate()
            {
                let b = deck::cell(Rect::new(r.x + 165., end + 32., r.w - 165., 34.), i, 3);
                let active = d.pressure & (1 << i) != 0;
                if ui.tile(id("pressure", i), b, active, true).clicked {
                    action = Some(PRESSURE + i as i64);
                }
                ui.label_fit(
                    b.x + b.w * 0.5,
                    b.mid_y(),
                    b.w - 14.,
                    if active {
                        pen::VALUE_ACCENT
                    } else {
                        pen::VALUE_TEXT
                    },
                    text,
                );
            }
        } else {
            ui.label_fit_left(
                r.x,
                end + 48.,
                r.w,
                pen::BODY_DIM,
                "Defeat Oblivion in the Caldera to unlock Pressure and an extra shot.",
            );
        }
        if ui.button(
            id("refit-back", 0),
            Rect::new(r.x, r.bottom() - 50., 160., 50.),
            "Hangar",
            ButtonKind::Secondary,
            true,
        ) || ui.interactive && ui.input.key(Key::Escape)
        {
            self.reset()?;
            self.paused = true;
            return Ok(false);
        }
        if ui.button(
            id("refit-launch", 0),
            Rect::new(r.right() - 246., r.bottom() - 50., 246., 50.),
            "Launch",
            ButtonKind::Primary,
            true,
        ) || ui.interactive && ui.input.key(Key::Enter)
        {
            action = Some(LAUNCH);
        }
        if let Some(value) = action {
            self.rt.event(inbox::CLICK, "", value);
            self.rt.step(&[AUTO; 4], (600, 200))?;
            ui.audio.play(Sfx::Commit);
            if value == LAUNCH {
                self.paused = false;
            }
        }
        Ok(false)
    }
}
