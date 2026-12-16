use super::*;

impl Studio {
    pub(in crate::ui::arena) fn gates(&self, ui: &mut Ui, field: Rect, seat: usize) {
        let b = self.rt.guest.backend();
        if b.progress.midwave != EXITING {
            return;
        }
        let k = field.w / WIDTH as f32;
        let time = self.rt.tick as f32 / HZ as f32;
        let pos = |s: &Sprite| Vec2::new(field.x + s.x as f32 * k, field.y + s.y as f32 * k);
        let pilot = b
            .sprites
            .iter()
            .find(|p| p.kind == PILOT && p.seat as usize == seat);
        for gate in b.sprites.iter().filter(|s| s.kind == GATE) {
            let c = pos(gate);
            let r = f32::from(gate.radius.min(100)) * k;
            let ready = pilot.is_some_and(|p| {
                Vec2::new(
                    f32::from(p.x) - f32::from(gate.x),
                    f32::from(p.y) - f32::from(gate.y),
                )
                .length_squared()
                    <= f32::from(gate.radius).powi(2)
            });
            let wave = u32::from(gate.angle).clamp(1, 4);
            let target = gate.strength;
            let reward = gate.shield;
            let color = if (1..=9).contains(&reward) {
                PATRON_COLORS[reward as usize - 1]
            } else {
                GOLD
            };
            let (name, detail) = if target == CORE {
                (self.word("boss", gate.seat), "Guardian".to_string())
            } else if target == TURRET {
                ("Airfield".into(), "Break shield towers".into())
            } else {
                let name = match reward {
                    HULL_YARD => "Hull yard   +1 max hull".into(),
                    REPAIR_BAY => "Repair bay   +2 hull".into(),
                    WAKE_DEPOT => "Wake depot   +1 Wake".into(),
                    1..=9 => format!(
                        "{}   ·   {}",
                        self.word("patron", reward - 1),
                        draft::ROLES[usize::from(reward - 1)].0
                    ),
                    _ => "Mixed boons".into(),
                };
                (
                    name,
                    format!(
                        "{}  × {}",
                        self.word("target", target),
                        self.goal(wave, target)
                    ),
                )
            };
            let a = if ready { 1. } else { 0.65 };
            ui.dot(c, r * 1.12, rgb(color, 0.17 * a));
            ui.arc(c, r, 0., TAU, 9. * k, rgb(0x071320, 0.88));
            ui.arc(c, r, 0., TAU, 2. * k, rgb(color, a));
            for i in 0..8 {
                let angle = i as f32 * TAU / 8. + time * 0.85;
                ui.arc(c, r * 1.08, angle, angle + 0.46, 4. * k, rgb(color, a));
                let d = Vec2::from_angle(angle);
                let f = (time * 0.8 + i as f32 * 0.38).fract();
                ui.diamond(
                    c + d * r * (1.5 - 0.4 * f),
                    3.4 * k,
                    rgb(WHITE, (PI * f).sin() * a),
                );
            }
            let w = 340. * k;
            let tab = Rect::new(c.x - w * 0.5, c.y + r + 24. * k, w, 86. * k);
            ui.fill_cut(tab, 6., rgb(0x050e19, 0.94));
            ui.hline(tab.x + 6., tab.y, tab.w - 12., rgb(color, a));
            ui.text_fit(
                c.x,
                tab.y + 23. * k,
                w - 12.,
                type_scale::ITEM,
                rgb(color, 1.),
                &name,
            );
            ui.text_fit(
                c.x,
                tab.y + 49. * k,
                w - 12.,
                type_scale::BODY,
                rgb(WHITE, 1.),
                &detail,
            );
            let prompt = if ready { "F    ENTER" } else { "FLY INTO RING" };
            ui.text_fit(
                c.x,
                tab.y + 72. * k,
                w - 12.,
                type_scale::CAPTION,
                rgb(if ready { WHITE } else { DIM }, 1.),
                prompt,
            );
            if ready {
                let tag = Rect::new(c.x - 63. * k, c.y - r - 58. * k, 126. * k, 34. * k);
                ui.fill_cut(tag, 5., rgb(color, 1.));
                ui.text_fit(
                    c.x,
                    tag.mid_y(),
                    tag.w - 8.,
                    type_scale::VALUE,
                    rgb(0x040d1b, 1.),
                    prompt,
                );
            }
        }
    }
}
