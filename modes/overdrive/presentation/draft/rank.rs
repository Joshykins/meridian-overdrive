//! Present the same total values as the guest, including rarity promotions.
use super::*;

const GAIN: u32 = 0x77ffac;

pub(super) fn badge(ui: &mut Ui, b: Rect, rank: u8) {
    let new = rank <= 1;
    let w = (if new { 78_f32 } else { 162. }).min(b.w - 55.);
    let rect = Rect::new(b.right() - w - 10., b.y + 10., w, 26.);
    let y = rect.mid_y();
    if new {
        ui.fill_cut(rect, 7., rgb(GOLD, 1.));
        ui.diamond(Vec2::new(rect.x + 14., y), 5., rgb(0x30180a, 1.));
        ui.text_fit(
            rect.x + w * 0.58,
            y,
            w - 24.,
            type_scale::CAPTION,
            rgb(0x221208, 1.),
            "NEW",
        );
    } else {
        ui.fill(rect, rgb(0x031c19, 0.97));
        ui.frame(rect, rgb(GAIN, 0.82));
        ui.text_fit(
            rect.x + w * 0.28,
            y,
            w * 0.48,
            type_scale::CAPTION,
            rgb(GAIN, 1.),
            "RANK UP",
        );
        for (offset, value) in [(0.61, rank - 1), (0.91, rank)] {
            ui.text_fit(
                rect.x + w * offset,
                y,
                w * 0.15,
                type_scale::CAPTION,
                rgb(GAIN, 1.),
                &value.to_string(),
            );
        }
        rank_arrow(ui, rect.x + w * 0.76, y);
    }
}

fn metric(id: u8, rank: u8, tier: u8) -> String {
    let v = boon_value(id, rank, tier);
    let seconds = |v| format!("{:.2}s", v as f32 / HZ as f32);
    match id {
        1..=4 => format!("{v} targets"),
        5 => format!("+{v} hull"),
        7 | 8 | 28 | 36 => seconds(v),
        10 | 11 | 34 | 35 => format!("{v} range"),
        17 => format!("{rank} shots × {v}%"),
        19 => format!("{v} shots"),
        20 | 30 | 32 => format!("{v} bolts"),
        22 => format!("+{} · {}", u32::from(rank) * 100, seconds(v)),
        25 => format!(
            "-{:.1}%",
            100. * (1. - (1. - v as f32 * 0.01).powi(i32::from(rank)))
        ),
        26 => format!("{} bolts · {}", 4 + rank * 2, seconds(v)),
        23 | 24 | 33 => format!("-{v}%"),
        _ => format!("+{v}%"),
    }
}

pub(super) fn compare(ui: &mut Ui, b: Rect, id: u8, rank: u8, old: u8, new: u8) {
    let x = b.x + b.w * 0.5;
    let y = b.y + 258.;
    let width = b.w * 0.46 - 10.;
    ui.fill_cut(
        Rect::new(b.x + 7., y - 12., b.w - 14., 24.),
        4.,
        rgb(GAIN, 0.095),
    );
    ui.text_fit(
        x - b.w * 0.245,
        y,
        width,
        type_scale::VALUE,
        rgb(0xc3cdd9, 1.),
        &metric(id, rank - 1, old),
    );
    ui.text_fit(
        x + b.w * 0.245,
        y,
        width,
        type_scale::VALUE,
        rgb(GAIN, 1.),
        &metric(id, rank, new),
    );
    rank_arrow(ui, x, y);
}

// The HUD font atlas doesn't include a right arrow.
pub(in crate::ui::arena) fn rank_arrow(ui: &mut Ui, x: f32, y: f32) {
    let arrow = Vec2::new(x + 7., y);
    ui.stroke(arrow - Vec2::X * 15., arrow, 2., rgb(GAIN, 1.));
    for sign in [-1., 1.] {
        ui.stroke(arrow, arrow + Vec2::new(-5., sign * 5.), 2., rgb(GAIN, 1.));
    }
}

#[test]
fn comparisons_show_improvement_even_for_compounding_and_multi_stat_cards() {
    for id in 1..=36 {
        if !matches!(id, 6 | 9 | 12 | 13 | 21 | 29 | 31) {
            assert_ne!(metric(id, 1, 0), metric(id, 2, 0), "{id}");
        }
    }
    assert_eq!(metric(7, 2, 2), "28.00s");
    assert_eq!(metric(25, 2, 0), "-36.0%");
    assert_eq!(metric(17, 2, 3), "2 shots × 34%");
}
