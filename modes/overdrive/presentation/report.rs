//! The same flight record powers the in-flight inspection and the final tally.
use super::*;
use deck::cell;

const FACTIONS: [u32; 3] = [0x74d8ff, 0xc4a6ff, 0xff9278];

impl Studio {
    pub(super) fn flight_report(&self, ui: &mut Ui, field: Rect, inspecting: bool) -> Rect {
        let b = self.rt.guest.backend();
        let (s, log, p) = (b.status, &b.log, b.progress);
        let solo = !self.practice && self.friends.is_none();
        let width = (if self.practice { field.w } else { ui.size.x } - 44.).min(1110.);
        let h = (ui.size.y - 36.).min(720.);
        let r = Rect::new(
            field.x + (field.w - width) * 0.5,
            (ui.size.y - h) * 0.5,
            width,
            h,
        );
        let (title, tint) = match s.phase {
            LOST => ("You died", 0xff715e),
            WON => ("Campaign clear", GOLD),
            _ if inspecting => ("Flight record", ICE),
            _ => ("Paused", ICE),
        };
        if self.practice {
            ui.fill(field, mc_view::ui::ink(0.66));
        } else {
            ui.veil(0.68);
        }
        ui.panel(r);
        ui.fill_cut(r.inset(2.), 8., rgb(0x07101d, 0.95));
        let head = Rect::new(r.x + 3., r.y + 3., r.w - 6., h * 0.204);
        ui.gradient_h(head, rgb(tint, 0.20), rgb(tint, 0.015));
        let r = r.inset(26.);
        let title_y = head.mid_y();
        let fighter = self.option("airframe").min(2);
        let who = self.word("airframe", fighter);
        let pilot = self
            .friends
            .as_ref()
            .and_then(friends::Room::local_index)
            .unwrap_or(0);
        let seconds = log.ticks / HZ;
        let name = if s.boss != 0 {
            self.word("boss", s.boss)
        } else {
            self.chapter_name()
                .map(str::to_owned)
                .unwrap_or_else(|| self.word("mission", s.wave as u8))
        };
        let location = format!(
            "{}    /    {}    /    {:02}:{:02}",
            if self.chapter_name().is_some() {
                self.rt.title.to_uppercase()
            } else {
                LANES[s.wave.clamp(1, 4) as usize - 1].to_uppercase()
            },
            name.to_uppercase(),
            seconds / 60,
            seconds % 60
        );
        ui.text_fit_left(
            r.x,
            title_y - 36.,
            r.w * 0.44,
            type_scale::OVERLINE,
            rgb(tint, 1.),
            &location,
        );
        let mut hero = type_scale::ITEM;
        hero.size = (head.h * 0.37).min(54.);
        ui.text_fit_left(r.x, title_y + 2., r.w * 0.43, hero, rgb(WHITE, 1.), title);
        let status = if s.phase == WON {
            "All five guardians defeated".to_string()
        } else if s.boss != 0 && s.boss_max > 0 {
            format!(
                "Phase {} of {}    ·    {}% guardian hull remaining",
                b.deck.stage,
                b.deck.stages,
                (100 * u64::from(s.boss_hp)).div_ceil(u64::from(s.boss_max))
            )
        } else {
            format!(
                "{}    ·    {} / {}",
                self.word("target", b.mission.target),
                b.mission.done,
                b.mission.goal
            )
        };
        ui.label_fit_left(r.x, title_y + 39., r.w * 0.42, pen::BODY, &status);
        let center = Vec2::new(r.x + r.w * 0.56, title_y);
        let reach = (head.h * 0.48).min(r.w * 0.10);
        for i in 0..12 {
            let p = center + Vec2::new(-reach * 0.35, (i as f32 - 5.5) * reach * 0.13);
            let d = (ui.time * 0.22 + i as f32 * 0.31).fract();
            let tx = Vec2::new(-reach * 1.55, reach * 0.27);
            ui.stroke(
                p + tx * d,
                p + tx * (d + 0.32),
                1.,
                rgb(tint, 0.42 * (1. - d)),
            );
        }
        ui.arc(
            center,
            reach * 0.89,
            0.,
            std::f32::consts::TAU,
            1.,
            rgb(tint, 0.34),
        );
        if let Ok(key) = self.model(fighter as usize) {
            ui.unit_showcase(
                0,
                key,
                Rect::new(center.x - reach, center.y - reach, 2. * reach, 2. * reach),
                -0.76,
            );
        }
        let best = solo && s.score > log.previous_best;
        ui.label_right(
            r.right(),
            title_y - 34.,
            pen::OVERLINE.tone(if best { GOLD } else { DIM }),
            if best { "NEW BEST" } else { "SCORE" },
        );
        hero.size = 38.;
        let (style, score) = ui.fitted(hero, &format!("{:08}", s.score), r.w * 0.28);
        ui.text_right(r.right(), title_y, style, rgb(WHITE, 1.), &score);
        ui.label_right(
            r.right(),
            title_y + 34.,
            pen::VALUE.tone(DIM),
            &if solo {
                format!("Previous best    {:08}", log.previous_best)
            } else {
                "Unranked flight".into()
            },
        );
        let band = Rect::new(r.x, head.bottom() + 9., r.w, h * 0.085);
        for (i, (label, n)) in [
            ("Kills", p.kills),
            ("Best streak", log.best_streak),
            ("Near misses", s.grazes),
            ("Boons", u32::from(log.picks)),
            ("Missed", u32::from(log.missed)),
            ("Renown", log.earned),
        ]
        .into_iter()
        .enumerate()
        {
            let c = cell(band, i, 6);
            ui.fill(c, rgb(if i == 5 { GOLD } else { WHITE }, 0.055));
            ui.text_fit(
                c.x + c.w * 0.5,
                c.mid_y() - 11.,
                c.w - 4.,
                type_scale::CAPTION,
                rgb(DIM, 1.),
                label,
            );
            ui.text_fit(
                c.x + c.w * 0.5,
                c.mid_y() + 10.,
                c.w - 4.,
                type_scale::ITEM,
                rgb(if i == 5 { GOLD } else { WHITE }, 1.),
                &if i == 5 {
                    if solo {
                        format!("+{n}")
                    } else {
                        "—".into()
                    }
                } else {
                    n.to_string()
                },
            );
        }
        let footer = Rect::new(r.x, r.bottom() - 44., r.w, 44.);
        let body = Rect::new(
            r.x,
            band.bottom() + 16.,
            r.w,
            footer.y - band.bottom() - 32.,
        );
        let left = Rect::new(body.x, body.y, body.w * 0.31, body.h);
        let right = Rect::new(left.right() + 34., body.y, body.w - left.w - 34., body.h);
        ui.vline(left.right() + 16., body.y, body.h, rgb(DIM, 0.24));
        ui.label_fit_left(
            left.x,
            left.y + 9.,
            left.w,
            pen::OVERLINE.tone(ICE),
            &format!("{}    /    {} HULL", who.to_uppercase(), s.hp[pilot]),
        );
        let step = left.h / 14.;
        for (i, (key, group)) in [
            ("LMB", "weapon"),
            ("Finish", "finisher"),
            ("Q", "special"),
            ("SPACE", "maneuver"),
        ]
        .into_iter()
        .enumerate()
        {
            let y = left.y + (i as f32 + 1.6) * step;
            ui.label(left.x, y, pen::CAPTION.tone(DIM), key);
            ui.label_fit_left(
                left.x + 60.,
                y,
                left.w - 62.,
                pen::VALUE,
                &self.word(group, fighter),
            );
        }
        if solo {
            let a = usize::from(b.deck.artifact.min(7));
            let xp = log.experience[a];
            let rank = attunement(xp);
            let desc = if rank < 5 {
                format!("{xp} / {} clears", ATTUNEMENT[rank as usize])
            } else {
                "Mastered".into()
            };
            let y = left.y + step * 6.1;
            ui.label_fit_left(
                left.x,
                y,
                left.w,
                pen::ITEM.tone(GOLD),
                &format!("{}    ·    Rank {rank}", ARTIFACT_NAMES[a]),
            );
            ui.label_fit_left(
                left.x,
                y + step,
                left.w,
                pen::NOTE.tone(WHITE),
                &format!(
                    "{desc}   (+{})     ·     {} banked",
                    xp.saturating_sub(log.start_xp),
                    b.deck.balance
                ),
            );
            meter(
                ui,
                Rect::new(left.x, y + step * 1.55, left.w, 4.),
                GOLD,
                xp as f32 / ATTUNEMENT[(rank as usize).min(4)] as f32,
            );
            for (i, label) in REFIT_NAMES.iter().enumerate() {
                let c = cell(left, i % 2, 2);
                let y = left.y + step * (8.9 + (i / 2) as f32);
                ui.label_fit_left(c.x, y, c.w - 18., pen::NOTE_DIM, label);
                ui.label_right(c.right(), y, pen::VALUE, &log.ranks[i].to_string());
            }
            let new = ARTIFACT_NAMES
                .iter()
                .enumerate()
                .filter(|(i, _)| log.new_artifacts & (1 << i) != 0)
                .map(|(_, s)| *s)
                .collect::<Vec<_>>();
            if !new.is_empty() {
                ui.label_fit_left(
                    left.x,
                    left.bottom() - 8.,
                    left.w,
                    pen::CAPTION.tone(GOLD),
                    &format!("Unlocked   {}", new.join(" · ")),
                );
            }
        } else {
            ui.label_fit_left(
                left.x,
                left.y + step * 7.,
                left.w,
                pen::BODY_DIM,
                "Career unchanged",
            );
        }
        self.boon_inventory(ui, right);
        if inspecting {
            ui.text_fit(
                footer.x + footer.w * 0.5,
                footer.mid_y(),
                footer.w,
                type_scale::BUTTON,
                rgb(ICE, 1.),
                if self.friends.is_some() {
                    "LIVE FLIGHT    /    RELEASE TAB TO RETURN"
                } else {
                    "RELEASE TAB TO RESUME"
                },
            );
        }
        footer
    }

    fn boon_inventory(&self, ui: &mut Ui, r: Rect) {
        let b = self.rt.guest.backend();
        let mut hover = None;
        for (i, &color) in FACTIONS.iter().enumerate() {
            let col = cell(r, i, 3);

            ui.label_fit_left(
                col.x,
                r.y + 9.,
                col.w,
                pen::OVERLINE.tone(color),
                &format!(
                    "{}   {}",
                    ["ARC", "EDICT", "REGENCY"][i],
                    b.progress.ranks[i]
                ),
            );
            let mut row = 0;
            let pitch = (r.h - 114.) / 12.;
            for n in 1 + i * 12..=12 + i * 12 {
                let level = b.log.levels[n];
                if level == 0 {
                    continue;
                }
                let line = Rect::new(col.x, r.y + 25. + row as f32 * pitch, col.w, pitch - 1.);
                let hot = line.contains(ui.cursor);
                if hot {
                    hover = Some(n as u8);
                }
                let tier = usize::from(b.log.rarities[n].min(3));
                let owner = PATRON_COLORS[(n - 1) / 4];
                ui.fill(line, rgb(owner, if hot { 0.24 } else { 0.055 }));
                ui.vline(line.x, line.y, line.h, rgb(BOON_COLORS[tier], 1.));
                ui.label_fit_left(
                    line.x + 5.,
                    line.mid_y(),
                    line.w * 0.25,
                    pen::MICRO.tone(color),
                    &self.word("slot", n as u8),
                );
                ui.label_fit_left(
                    line.x + line.w * 0.29,
                    line.mid_y(),
                    line.w * 0.68,
                    pen::CAPTION.tone(owner),
                    &format!("{}  ×{level}", self.word("upgrade", n as u8)),
                );
                row += 1;
            }
            if row == 0 {
                ui.label_fit_left(col.x, r.y + 42., col.w, pen::NOTE_DIM, "No boons collected");
            }
        }
        let mut special = Vec::new();
        for i in 0..6 {
            if b.mission.links & (1 << i) != 0 {
                special.push((self.word("combo", i), self.word("combo_detail", i), GOLD));
            }
        }
        for unit in [3, 5, 7] {
            if b.log.levels[unit * 4 + 1..=unit * 4 + 4]
                .iter()
                .any(|&v| v > 0)
            {
                let (title, effect) = draft::ROLES[unit];
                special.push((title.into(), effect.into(), PATRON_COLORS[unit]));
            }
        }
        for (i, (name, effect)) in LEGENDS.into_iter().enumerate() {
            if b.log.legends & (1 << i) != 0 {
                special.push((name.to_owned(), effect.to_owned(), GOLD));
            }
        }
        let mut inspect = None;
        let per_row = special.len().max(1).div_ceil(2);
        for (i, (name, effect, color)) in special.iter().enumerate() {
            let mut rect = cell(
                Rect::new(r.x, r.bottom() - 84., r.w, 19.),
                i % per_row,
                per_row,
            );
            rect.y += 21. * (i / per_row) as f32;
            let hot = rect.contains(ui.cursor);
            if hot {
                inspect = Some((name.clone(), effect.clone()));
            }
            ui.fill(rect, rgb(*color, if hot { 0.25 } else { 0.09 }));
            ui.label_fit(
                rect.x + rect.w * 0.5,
                rect.mid_y(),
                rect.w - 4.,
                pen::CAPTION.tone(*color),
                name,
            );
        }
        let (label, detail) = if let Some(n) = hover {
            let rank = b.log.levels[n as usize];
            let tier = b.log.rarities[n as usize].min(3);
            (
                format!(
                    "{}    /    {}    ·    {}    ·    Rank {rank}    ·    {}",
                    self.word("patron", (n - 1) / 4),
                    self.word("upgrade", n),
                    BOON_RARITIES[tier as usize],
                    self.boon_target(n)
                ),
                self.boon_effect(n, rank, tier),
            )
        } else if let Some(hint) = inspect {
            hint
        } else {
            (
                if special.is_empty() {
                    "Pair two units for a chance at a Duo".into()
                } else {
                    "Sponsor, Duo and Legendary effects".into()
                },
                if b.log.picks == 0 {
                    "Fly through a boon cache to choose your first boon."
                } else {
                    "Hover over a boon or combination to inspect its effect."
                }
                .into(),
            )
        };
        ui.label_fit_left(r.x, r.bottom() - 30., r.w, pen::VALUE.tone(GOLD), &label);
        ui.label_fit_left(r.x, r.bottom() - 9., r.w, pen::BODY, &detail);
    }
}
