//! One Duo per draft leaves the fourth showcase slot for the second partner.
use super::*;

impl Studio {
    pub(super) fn duo_card(
        &self,
        ui: &mut Ui,
        b: Rect,
        slot: usize,
        pair: usize,
        glow: f32,
        t: f32,
    ) {
        let (left, right) = BOON_PAIRS[pair];
        let x = b.x + b.w * 0.5;
        let c = Vec2::new(x, b.y + 81.);
        let art = Rect::new(b.x + 2., b.y + 2., b.w - 4., 154.);
        let clip = ui.clip_begin(Rect::new(art.x, art.y, art.w, art.h + 25.));
        for (j, unit) in [left, right].into_iter().enumerate() {
            let sign = 2. * j as f32 - 1.;
            let color = PATRON_COLORS[unit];
            let half = Rect::new(art.x + art.w * 0.5 * j as f32, art.y, art.w * 0.5, art.h);
            let crop = ui.clip_begin(half);
            landscape(ui, art, unit / 3, color);
            motif(ui, art, unit, color);
            ui.clip_end(crop);
            if let Some(scene) = &self.rt.guest.backend().scene {
                let side = (art.w * 0.46).min(146.) * (1. + 0.04 * glow);
                let p = c + Vec2::new(sign * art.w * 0.265, -6.);
                ui.unit_showcase(
                    if j == 0 { slot } else { 3 },
                    &scene.patrons[unit],
                    Rect::new(p.x - side * 0.5, p.y - side * 0.5, side, side),
                    sign * 0.66 + 0.16 * ui.time.sin(),
                );
            }
            boon_art::crest(
                ui,
                Vec2::new(x + sign * (art.w * 0.5 - 28.), art.bottom() - 28.),
                unit,
            );
            let tab = Rect::new(half.x, art.bottom(), half.w, 25.);
            ui.fill(tab, rgb(color, 0.14));
            ui.text_fit(
                tab.x + tab.w * 0.5,
                tab.mid_y(),
                tab.w - 8.,
                type_scale::CAPTION,
                rgb(color, 1.),
                &self.word("patron", unit as u8).to_uppercase(),
            );
        }
        ui.clip_end(clip);
        let id = FIRST_DUO + pair as u8;
        boon_art::seal(ui, c, id, 24.);
        rank::badge(ui, b, 1);
        let badge = Rect::new(x - 49., b.y + 128., 98., 21.);
        ui.fill_cut(badge, 5., rgb(GOLD, 1.));
        ui.text_centred(
            x,
            badge.mid_y(),
            type_scale::CAPTION,
            rgb(0x050b16, 1.),
            "DUO",
        );
        let body = Rect::new(b.x + 2., b.y + 181., b.w - 4., b.h - 183.);
        ui.gradient_v(body, rgb(GOLD, 0.13 + glow * 0.09), rgb(GOLD, 0.008));
        ui.text_fit(
            x,
            b.y + 205.,
            b.w - 24.,
            type_scale::ITEM,
            rgb(GOLD, 1.),
            &self.word("combo", pair as u8),
        );
        let effect = self.word("combo_detail", pair as u8);
        for (i, line) in ui
            .wrap(type_scale::BODY, &effect, b.w - 32.)
            .iter()
            .enumerate()
        {
            ui.text_fit(
                x,
                b.y + 235. + i as f32 * 19.,
                b.w - 16.,
                type_scale::BODY,
                rgb(WHITE, 1.),
                line,
            );
        }
        for i in 0..12 {
            let f = (i as f32 * 0.618 + ui.time * 0.26).fract();
            let p = Vec2::new(
                b.x + 12. + (i as f32 * 0.381).fract() * (b.w - 24.),
                b.bottom() - 96. * f,
            );
            ui.diamond(p, 2. + f, rgb(GOLD, (f * TAU * 0.5).sin() * 0.68));
        }
        ui.hline(b.x + 32., b.y + 297., b.w - 64., rgb(GOLD, 0.48));
        ui.diamond(Vec2::new(x, b.y + 297.), 5., rgb(GOLD, 1.));
        ui.text_fit(
            x,
            b.y + 327.,
            b.w - 26.,
            type_scale::CAPTION,
            rgb(GOLD, 1.),
            "BOTH PARTNERS COLLECTED",
        );
        ui.text_fit(
            x,
            b.y + 353.,
            b.w - 24.,
            type_scale::BODY,
            rgb(WHITE, 1.),
            "Choose to activate for this flight.",
        );
        ui.frame(b.inset(1.), rgb(GOLD, 0.72 + glow * 0.28));
        ui.brackets(b, 24., rgb(GOLD, 1.));
        if t > 0. {
            ui.arc(c, 24. + t * 116., 0., TAU, 3., rgb(GOLD, 1. - t));
        }
    }
}
