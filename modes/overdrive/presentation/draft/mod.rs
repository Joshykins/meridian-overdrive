//! Keep the guest frozen until the selected card has finished its flourish.
use super::{
    deck::{cell, panel},
    *,
};
use std::f32::consts::TAU;

mod duo;
mod rank;
pub(super) use rank::rank_arrow;

// A role describes the whole pool. Only the three on-hit effects are
// granted by every card from their respective sponsors.
pub(super) const ROLES: [(&str, &str); 9] = [
    ("Lightning", "Chain hits or strike groups of enemies"),
    ("Repair", "Extend hull, heal or prolong protection"),
    ("Reflection", "Return fire or intercept it with a drone"),
    ("Sentence", "Hits mark foes for 60 damage after 0.75s"),
    (
        "Split fire",
        "Add side shots, faster fire or piercing rings",
    ),
    ("Weakness", "Hit foes fire 25% slower shots for 2s"),
    ("Mobility", "Boost speed or improve your dash"),
    ("Corrosion", "Hits deal 6 per 0.5s for 2s · 5 stacks"),
    ("Control", "Slow or clear shots, or gain protection"),
];

// A moving landscape behind each insignia. The foreground travels faster
// than the ridgeline. All geometry is clipped to the top of the card.
fn landscape(ui: &mut Ui, r: Rect, category: usize, color: u32) {
    let sky = 0x091124;
    ui.gradient_v(r, rgb(sky, 1.0), rgb(color, 0.67));
    let sun = Vec2::new(r.x + r.w * [0.75, 0.24, 0.77][category], r.y + 81.0);
    for i in (1..=5).rev() {
        ui.dot(sun, 21.0 + i as f32 * 6.0, rgb(color, 0.085));
    }
    ui.dot(sun, 22.0, rgb(0xffefce, 0.94));
    for j in 0..2 {
        let pitch = r.w / 6.0;
        let dx = (ui.time * (3.0 + 4.0 * j as f32)) % pitch;
        for i in -1..9 {
            let x = r.x + i as f32 * pitch - dx;
            let y = r.y + 86.0 + j as f32 * 25.0 + 12.0 * ((i as f32 * pitch - dx) * 0.044).sin();
            let bottom = r.bottom() + 1.0;
            ui.triangle(
                Vec2::new(x - pitch, bottom),
                Vec2::new(x, y),
                Vec2::new(x + pitch, bottom),
                rgb(if j == 0 { sky } else { 0x101f39 }, 1.0),
            );
        }
    }
    for j in 0..26 {
        let x = r.x + r.w * (j as f32 / 25.0);
        let h = 9.0 + ((j * 17 + category * 9) % 31) as f32;
        let y = r.bottom() - h;
        ui.fill(Rect::new(x, y, r.w / 24.0, h), rgb(0x081528, 1.0));
        ui.fill(Rect::new(x + 1.0, y + 2.0, 1.0, 4.0), rgb(color, 0.72));
        if j % 4 == 1 {
            ui.fill(Rect::new(x + 3.0, y - 12.0, 1.0, 12.0), rgb(0x081528, 1.0));
            ui.dot(Vec2::new(x + 3.5, y - 12.0), 1.4, rgb(color, 1.0));
        }
    }
}

// One motif per unit, behind the live model.
fn motif(ui: &mut Ui, r: Rect, unit: usize, color: u32) {
    let center = Vec2::new(r.x + r.w * 0.5, r.mid_y());
    for j in 0..18 {
        let u = j as f32 / 17.0;
        let phase = (ui.time * 0.2 + u * 7.0).fract();
        let c = rgb(color, 0.06 + 0.11 * (ui.time * 1.8 + u * 9.0).sin().abs());
        let point = Vec2::new(r.x + u * r.w, r.bottom() - r.h * phase);
        match unit {
            0 => {
                let mut from = center;
                let d = Vec2::from_angle(u * TAU);
                for k in 1..=6 {
                    let bend = (j as f32 * 33.1 + k as f32 * 13.5 + (ui.time * 5.0).floor()).sin();
                    let to = center + d * (k as f32 * 29.0) + d.perp() * 14.0 * bend;
                    ui.stroke(from, to, 1.6, c);
                    from = to;
                }
            }
            1 => {
                let arm = 3.0 + phase * 5.0;
                for d in [Vec2::X, Vec2::Y] {
                    ui.stroke(point - d * arm, point + d * arm, 3.0, c);
                }
            }
            2 => {
                let radius = 56.0 + phase * 145.0;
                let vertices: [Vec2; 6] = std::array::from_fn(|i| {
                    center + Vec2::from_angle(TAU * i as f32 / 6.0) * radius
                });
                ui.polyline(&vertices, 1.6, c, true);
            }
            3 | 4 => {
                let dir = if unit == 4 && j % 2 == 1 { -1.0 } else { 1.0 };
                ui.stroke(point, point + Vec2::new(110.0 * dir, -105.0), 2.5, c);
            }
            5 => {
                let d = Vec2::from_angle(u * TAU + ui.time * 0.24);
                ui.stroke(center + d * 70.0, center + d * 116.0, 1.5, c);
                ui.arc(center, 115.0, d.to_angle(), d.to_angle() + 0.22, 2.0, c);
            }
            6 => ui.stroke(point, point + Vec2::new(-88.0, 145.0), 2.0 + 4.0 * u, c),
            7 => {
                ui.triangle(
                    point,
                    point + Vec2::new(-8.0, 43.0),
                    point + Vec2::new(4.0, 19.0),
                    c,
                );
            }
            _ => ui.arc(center, 12.0 + phase * 200.0, 0.0, TAU, 3.5, c),
        }
    }
}

impl Studio {
    fn route_card(&self, ui: &mut Ui, row: Rect, i: usize) -> bool {
        let b = self.rt.guest.backend();
        let reward = b.status.choices[i];
        let objective = b.mission.offers[i];
        let unit = reward.saturating_sub(1) as usize;
        let sponsored = (1..=9).contains(&reward);
        let color = if sponsored { PATRON_COLORS[unit] } else { GOLD };
        let mut r = cell(row, i, 3);
        let chosen = self.selection.is_some_and(|(slot, _)| slot == i);
        if chosen {
            r.y -= 10.;
        }
        let enabled = self.selection.is_none()
            && self
                .friends
                .as_ref()
                .is_none_or(|room| room.host() && room.choice == 0);
        let hit = ui.interact_with(id("arena-route", i), r, enabled, false);
        let glow = if chosen { 1. } else { hit.glow };
        let x = r.x + r.w * 0.5;
        ui.fill_cut(r, 6., rgb(0x07111f, 0.98));
        ui.gradient_v(r, rgb(color, 0.19 + glow * 0.2), rgb(color, 0.02));
        let art = Rect::new(r.x + 2., r.y + 2., r.w - 4., 155.);
        let clip = ui.clip_begin(art);
        landscape(ui, art, (unit / 3).min(2), color);
        if sponsored {
            motif(ui, art, unit, color);
            if let Some(scene) = &b.scene {
                let side = art.w.min(158.);
                ui.unit_showcase(
                    i,
                    &scene.patrons[unit],
                    Rect::new(x - side * 0.5, art.mid_y() - side * 0.5, side, side),
                    -0.58 + 0.25 * ui.time.sin(),
                );
            }
        } else {
            let c = Vec2::new(x, art.mid_y());
            ui.dot(c, 50., rgb(0x081625, 0.92));
            for j in 0..6 {
                let a = ui.time * 0.55 + j as f32 * TAU / 6.;
                ui.arc(c, 47., a, a + 0.84, 3., rgb(color, 1.));
            }
            for n in -1..=1 {
                let p = c + Vec2::Y * n as f32 * 14.;
                match reward {
                    WAKE_DEPOT => ui.arc(p, 23., 3.55, 5.88, 4., rgb(color, 1.)),
                    HULL_YARD => {
                        ui.stroke(p - Vec2::X * 20., p + Vec2::X * 20., 8., rgb(color, 1.))
                    }
                    _ => {}
                }
            }
            if reward == REPAIR_BAY {
                ui.dot(c, 33., rgb(0x081625, 1.));
                for d in [Vec2::X, Vec2::Y] {
                    ui.stroke(c - d * 22., c + d * 22., 10., rgb(color, 1.));
                }
            }
        }
        ui.clip_end(clip);
        ui.frame(r, rgb(color, 0.42 + glow * 0.55));
        ui.brackets(r, 12., rgb(color, 1.));
        ui.key_cap(
            r.x + 14.,
            r.y + 14.,
            &(i + 1).to_string(),
            chosen || hit.held,
        );
        let line = |ui: &mut Ui, y, style, tone, text: &str| {
            ui.text_fit(x, r.y + y, r.w - 26., style, rgb(tone, 1.), text);
        };
        line(
            ui,
            177.,
            type_scale::CAPTION,
            color,
            if sponsored {
                "SPONSORED FLIGHT"
            } else {
                "SUPPLY FLIGHT"
            },
        );
        let (name, benefit) = match reward {
            HULL_YARD => ("Hull yard".into(), "+1 current and maximum hull"),
            WAKE_DEPOT => ("Wake depot".into(), "+1 stored Wake per pilot · max 2"),
            REPAIR_BAY => ("Repair bay".into(), "Restore 2 missing hull per pilot"),
            1..=9 => (
                self.word("patron", unit as u8),
                "First two caches favor this unit",
            ),
            _ => ("Open channel".into(), "Three mixed boon caches"),
        };
        line(ui, 207., type_scale::ITEM, WHITE, &name);
        line(ui, 237., type_scale::BODY, color, benefit);
        if sponsored {
            let gifts: Vec<_> = (0..4)
                .filter(|j| b.log.offers[i] & (1 << j) != 0)
                .map(|j| self.word("upgrade", 1 + unit as u8 * 4 + j))
                .collect();
            for (j, pair) in gifts.chunks(2).enumerate() {
                line(
                    ui,
                    267. + 21. * j as f32,
                    type_scale::CAPTION,
                    WHITE,
                    &pair.join("   ·   "),
                );
            }
            let (role, effect) = ROLES[unit];
            line(
                ui,
                316.,
                type_scale::NOTE,
                color,
                &format!("{role} · {effect}"),
            );
        } else if reward != 0 {
            line(ui, 271., type_scale::BODY, WHITE, "Two mixed boon caches");
            line(
                ui,
                296.,
                type_scale::BODY,
                WHITE,
                "Collect supplies at sector clear",
            );
        }
        ui.fill(
            Rect::new(r.x + 4., r.bottom() - 52., r.w - 8., 48.),
            rgb(color, 0.13),
        );
        line(
            ui,
            368.,
            type_scale::VALUE,
            WHITE,
            &format!(
                "{}   × {}",
                self.word("target", objective),
                self.goal(b.status.wave, objective)
            ),
        );
        enabled
            && (hit.clicked
                || ui.interactive
                    && ui
                        .input
                        .tapped
                        .contains(&[KeyCode::Digit1, KeyCode::Digit2, KeyCode::Digit3][i]))
    }

    fn local_pilot(&self) -> usize {
        self.friends
            .as_ref()
            .and_then(friends::Room::local_index)
            .unwrap_or(0)
            .min(3)
    }

    fn loadout(&self) -> (u8, u8) {
        let pilot = self
            .rt
            .fighters
            .map_or_else(|| self.option("airframe"), |f| f[self.local_pilot()]);
        (
            pilot,
            if self.practice {
                self.option("weapon")
            } else {
                pilot
            },
        )
    }

    pub(super) fn boon_effect(&self, n: u8, rank: u8, rarity: u8) -> String {
        let w = usize::from(self.loadout().1);
        let v = boon_value(n, rank, rarity);
        match n {
            20 => format!(
                "{} releases {v} piercing bolts in a ring.",
                ["Convergence launch", "Casimir launch", "Swarm launch"][w]
            ),
            24 if w == 2 => format!("Shorten orb recharge by {v}%."),
            23 => format!(
                "Shorten {} by {v}%.",
                [
                    "magazine reload",
                    "third strike recovery",
                    "fourth disc recovery"
                ][w]
            ),
            _ => boon_detail(n, rank, rarity),
        }
    }

    pub(super) fn boon_target(&self, n: u8) -> String {
        let (pilot, weapon) = self.loadout();
        let slot = self.word("slot", n);
        match slot.as_str() {
            "LMB" => format!("LMB · {}", self.word("weapon", weapon)),
            "Finish" => format!("LMB · {}", self.word("finisher", weapon)),
            "Q" => format!("Q · {}", self.word("special", weapon)),
            "Dash" => format!("Space · {}", self.word("maneuver", pilot)),
            _ => slot,
        }
    }

    fn boon_card(&self, ui: &mut Ui, row: Rect, i: usize) -> bool {
        let s = self.status();
        let mut b = cell(row, i, 3);
        let selected = self.selection.is_some_and(|(j, _)| i == j);
        let t = self.selection.map_or(0.0, |(_, t)| t);
        b.y += if selected {
            -15.0 * (1.0 - (1.0 - t).powi(3))
        } else {
            12.0 * t
        };
        let reveal = ((self.draft_time - 0.075 * i as f32) / 0.36).clamp(0.0, 1.0);
        b.y += (1.0 - reveal).powi(3) * 80.0;
        let n = s.choices[i];
        let enabled = self.selection.is_none()
            && self
                .friends
                .as_ref()
                .is_none_or(|room| room.host() && room.choice == 0);
        let hit = ui.interact_with(id("arena-upgrade", i), b, enabled, false);
        ui.fill_cut(b, 5.0, rgb(0x070e1c, 0.96));
        let glow = if selected { 1.0 } else { hit.glow };
        if let Some(pair) = duo_index(n) {
            self.duo_card(ui, b, i, pair, glow, if selected { t } else { 0. });
        } else {
            self.single_card(ui, b, i, glow, if selected { t } else { 0. });
        }
        ui.key_cap(
            b.x + 14.,
            b.y + 14.,
            &(i + 1).to_string(),
            selected || hit.held,
        );
        if !selected && t > 0.0 {
            ui.fill(b, rgb(0x030817, 0.78 * t));
        }
        if reveal < 1.0 {
            ui.fill(b, rgb(0x07101b, 1.0 - reveal));
        }
        enabled
            && (hit.clicked
                || (ui.interactive
                    && ui
                        .input
                        .tapped
                        .contains(&[KeyCode::Digit1, KeyCode::Digit2, KeyCode::Digit3][i])))
    }

    fn single_card(&self, ui: &mut Ui, b: Rect, i: usize, glow: f32, t: f32) {
        let log = &self.rt.guest.backend().log;
        let mission = self.rt.guest.backend().mission;
        let x = b.x + b.w * 0.5;
        let n = self.status().choices[i];
        let unit = usize::from(n.saturating_sub(1) / 4).min(8);
        let color = PATRON_COLORS[unit];
        let rarity = log.offers[i].min(3);
        let tone = BOON_COLORS[usize::from(rarity)];
        let action = self.boon_target(n);
        let art_box = Rect::new(b.x + 2.0, b.y + 2.0, b.w - 4.0, 154.0);
        let clip = ui.clip_begin(art_box);
        landscape(ui, art_box, unit / 3, color);
        motif(ui, art_box, unit, color);
        if let Some(scene) = &self.rt.guest.backend().scene {
            boon_art::Offer {
                slot: i,
                model: &scene.patrons[unit],
                id: n,
                rarity,
                glow,
                selection: t,
            }
            .draw(ui, art_box);
        }
        boon_art::crest(ui, Vec2::new(art_box.x + 28., art_box.bottom() - 28.), unit);
        ui.clip_end(clip);
        let body = Rect::new(b.x + 2., art_box.bottom(), b.w - 4., b.h - art_box.h - 4.);
        ui.gradient_v(body, rgb(color, 0.11 + glow * 0.09), rgb(color, 0.008));
        if t > 0. {
            let sweep = body.y + (body.h - 30.) * t;
            let flash = rgb(color, 0.42 * (t * std::f32::consts::PI).sin().max(0.));
            ui.gradient_v(Rect::new(body.x, sweep, body.w, 15.), rgb(color, 0.), flash);
            ui.gradient_v(
                Rect::new(body.x, sweep + 15., body.w, 15.),
                flash,
                rgb(color, 0.),
            );
        }
        ui.frame(b.inset(1.0), rgb(color, 0.52 + glow * 0.48));
        ui.brackets(b, 14.0, rgb(color, 0.85 + glow * 0.15));
        let rank = mission.offers[i];
        rank::badge(ui, b, rank);
        let rarity_badge = Rect::new(x - 49.0, b.y + 128.0, 98.0, 21.0);
        ui.fill_cut(rarity_badge, 5.0, rgb(tone, 1.0));
        ui.text_centred(
            x,
            rarity_badge.mid_y(),
            type_scale::CAPTION,
            rgb(0x050b16, 1.0),
            &BOON_RARITIES[usize::from(rarity)].to_uppercase(),
        );
        let strip = Rect::new(b.x + 2., b.y + 156., b.w - 4., 24.);
        ui.fill(strip, rgb(0x050b16, 0.86));
        ui.fill(Rect::new(strip.x, strip.y, 4., strip.h), rgb(color, 1.));
        ui.text_fit(
            x,
            b.y + 168.0,
            b.w - 18.0,
            type_scale::CAPTION,
            rgb(color, 1.0),
            &format!("{action}    /    {}", self.word("patron", unit as u8)).to_uppercase(),
        );
        ui.text_fit(
            x,
            b.y + 197.0,
            b.w - 18.0,
            type_scale::ITEM,
            rgb(WHITE, 1.0),
            &self.word("upgrade", n),
        );
        let effect = self.boon_effect(n, rank, rarity);
        let mut lines = ui.wrap(type_scale::BODY, &effect, (b.w - 30.).max(238.));
        if lines.len() > 2 {
            lines = ui.wrap(type_scale::BODY, &effect, 410.);
        }
        for (j, line) in lines.iter().enumerate() {
            ui.text_fit(
                x,
                b.y + 218.0 + j as f32 * 17.0,
                b.w - 18.0,
                type_scale::BODY,
                rgb(WHITE, 0.95),
                line,
            );
        }
        let owned = log.levels[unit * 4 + 1..=unit * 4 + 4]
            .iter()
            .filter(|&&v| v != 0)
            .count();
        if rank > 1 {
            rank::compare(ui, b, n, rank, log.rarities[usize::from(n)], rarity);
        } else {
            let (name, detail) = ROLES[unit];
            let caption = if matches!(unit, 3 | 5 | 7) {
                if owned == 0 {
                    format!("Gain {name} · {detail}")
                } else {
                    format!("{name} active · {detail}")
                }
            } else {
                format!("{name} · {detail}")
            };
            ui.text_fit(
                x,
                b.y + 258.,
                b.w - 20.,
                type_scale::CAPTION,
                rgb(color, 1.),
                &caption,
            );
        }
        let unlock = rank == 1 && owned == 2;
        let active = log.legends & (1 << unit) != 0;
        let (legend, effect) = LEGENDS[unit];
        let mastery = if active {
            format!("Legendary active   ·   {legend}")
        } else if unlock {
            format!("Unlocks Legendary   ·   {legend}")
        } else {
            let progress = owned + usize::from(rank == 1);
            format!("Legendary locked   ·   {legend}   /   {progress} of 3 after pick")
        };
        let color = if unlock || active { GOLD } else { DIM };
        let bar = Rect::new(b.x + 7.0, b.y + 274.0, b.w - 14.0, 39.0);
        ui.fill(bar, rgb(color, if unlock { 0.22 } else { 0.065 }));
        ui.text_fit(
            x,
            bar.y + 11.0,
            bar.w - 6.0,
            type_scale::CAPTION,
            rgb(color, 1.0),
            &mastery,
        );
        ui.text_fit(
            x,
            bar.y + 27.0,
            bar.w - 6.0,
            type_scale::NOTE,
            rgb(WHITE, 0.92),
            effect,
        );
        // Reserve two lines per pair so the effect is legible before picking.
        let pairs = BOON_PAIRS
            .iter()
            .filter(|&&(a, b)| a == unit || b == unit)
            .count();
        let mut y = b.bottom() - 11.0 - pairs as f32 * 34.0;
        for (pair, (a, other)) in BOON_PAIRS.into_iter().enumerate() {
            let partner = if a == unit {
                other
            } else if other == unit {
                a
            } else {
                continue;
            };
            let active = mission.links & (1 << pair) != 0;
            let ready = log.levels[partner * 4 + 1..=partner * 4 + 4]
                .iter()
                .any(|&rank| rank != 0);
            let combo = self.word("combo", pair as u8);
            let name = self.word("patron", partner as u8);
            let (tone, text) = if active {
                (ICE, format!("DUO ACTIVE   /   {combo}"))
            } else if ready && owned != 0 {
                (GOLD, format!("DUO ELIGIBLE   /   {combo}"))
            } else if ready {
                (GOLD, format!("DUO CHANCE AFTER PICK   /   {combo}"))
            } else {
                (DIM, format!("DUO   /   {combo} needs {name}"))
            };
            ui.fill(
                Rect::new(b.x + 7.0, y, b.w - 14.0, 32.0),
                rgb(tone, if ready && !active { 0.16 } else { 0.065 }),
            );
            ui.text_fit(
                x,
                y + 8.0,
                b.w - 20.0,
                type_scale::CAPTION,
                rgb(tone, 1.0),
                &text,
            );
            ui.text_fit(
                x,
                y + 23.0,
                b.w - 20.0,
                type_scale::NOTE,
                rgb(WHITE, 0.88),
                &self.word("combo_detail", pair as u8),
            );
            y += 34.0;
        }
    }

    pub(super) fn draft(&mut self, ui: &mut Ui, field: Rect) -> Result<bool, String> {
        self.draft_time += ui.dt;
        let duration = mc_render::tune!("overdrive.cache_seconds", 0.40).clamp(0., 0.8);
        if self.draft_time < duration && self.selection.is_none() {
            if let Some(contact) = self
                .rt
                .guest
                .backend()
                .sprites
                .iter()
                .find(|s| s.kind == BURST && s.shield == CACHE_OPEN_FX && s.radius == 0)
            {
                boon_art::open_cache(ui, field, contact, self.draft_time / duration);
                return Ok(false);
            }
        }
        let area = if self.practice {
            field
        } else {
            Rect::new(0., 0., ui.size.x, ui.size.y)
        };
        let r = panel(ui, area, 1130.0, 578.0, self.practice);
        let s = self.status();
        let progress = self.rt.guest.backend().progress;
        let deck = self.rt.guest.backend().deck;
        let routing = progress.midwave == ROUTING;
        let mid = r.x + r.w * 0.5;
        ui.text_fit(
            mid,
            r.y + 10.0,
            r.w,
            type_scale::OVERLINE,
            rgb(ICE, 1.0),
            &if routing {
                let log = &self.rt.guest.backend().log;
                let seat = self.local_pilot();
                format!(
                    "MISSION {:02}    /    SECTOR {} OF 3    /    HULL {} OF {}    /    WAKE ×{}",
                    s.wave,
                    deck.sector + 1,
                    s.hp[seat],
                    log.capacity[seat],
                    log.wakes[seat]
                )
            } else if deck.intermission != 0 {
                format!(
                    "MISSION {:02} CLEAR    /    CHECKPOINT   +{} HULL    /    NEXT   {}",
                    s.wave,
                    deck.repaired,
                    self.word("mission", s.wave as u8 + 1).to_uppercase()
                )
            } else if s.boss != 0 && s.boss_hp == 0 {
                format!(
                    "{} DOWN    /    {} KILLS",
                    self.word("boss", s.boss).to_uppercase(),
                    progress.kills
                )
            } else {
                let sector = if deck.sector >= 3 {
                    "AIRFIELD".to_owned()
                } else {
                    format!("SECTOR {} OF 3", deck.sector + 1)
                };
                format!(
                    "MISSION {:02}    /    {sector}    /    {} BOONS    /    {} KILLS",
                    s.wave,
                    self.rt.guest.backend().log.picks,
                    progress.kills
                )
            },
        );
        ui.text_fit(
            mid,
            r.y + 49.0,
            r.w,
            type_scale::TITLE,
            rgb(WHITE, 1.0),
            &if routing {
                "Choose your sector route".into()
            } else if let Some((i, _)) = self.selection {
                let target = self.boon_target(s.choices[i]);
                if let Some(pair) = duo_index(s.choices[i]) {
                    format!("{} active", self.word("combo", pair as u8))
                } else if target == "Passive" {
                    format!("{} active", self.word("upgrade", s.choices[i]))
                } else {
                    format!("{target} upgraded")
                }
            } else {
                "Choose a boon".into()
            },
        );
        let row = Rect::new(r.x, r.y + 96.0, r.w, 396.0);
        let mut picked = None;
        for i in 0..s.choices.len() {
            if if routing {
                self.route_card(ui, row, i)
            } else {
                self.boon_card(ui, row, i)
            } {
                picked = Some(i);
            }
        }
        if let Some((i, t)) = self.selection.filter(|_| !routing) {
            let card = cell(row, i, 3);
            let from = Vec2::new(
                card.right() - 2. - (card.w - 4.).min(370.) * 0.164,
                card.y + 81. - 15. * (1. - (1. - t).powi(3)),
            );
            let to = Vec2::new(mid - (r.w * 0.37).min(241.), r.y + 49.);
            let from = if duo_index(s.choices[i]).is_some() {
                Vec2::new(card.x + card.w * 0.5, from.y)
            } else {
                from
            };
            boon_art::install(ui, from, to, s.choices[i], t);
        }
        let hint = if self.friends.as_ref().is_some_and(|r| !r.host()) {
            "Waiting for the flight leader to choose"
        } else if routing {
            "1 / 2 / 3    ·    Fly through each cache to claim it    ·    Missed caches drift away"
        } else {
            "1 / 2 / 3    ·    Pair units for a chance at a Duo    ·    Three distinct boons from one unit grant a Legendary"
        };
        ui.text_fit(
            mid,
            r.bottom() - 9.0,
            r.w,
            type_scale::BODY,
            rgb(DIM, 1.0),
            hint,
        );
        if let Some(i) = picked {
            self.start_selection(ui, i);
            if let Some(room) = &mut self.friends {
                room.choice = i as u8 + 1;
            }
        } else if let Some((i, t)) = &mut self.selection {
            if self.friends.is_some() {
                // The lockstep clock drives the flourish for the entire squad.
                return Ok(false);
            }
            if ui.interactive && !self.staged_still {
                let duration = mc_render::tune!("overdrive.boon_seconds", 0.58).clamp(0.1, 1.5);
                *t += ui.dt.clamp(0.0, 0.1) / duration;
            }
            if *t >= 1.0 {
                self.rt.event(inbox::CLICK, "", *i as i64 + 1);
                self.rt.step(&[AUTO; 4], (600, 200))?;
                self.score.spawn_cues(ui, &self.rt);
                self.selection = None;
                self.draft_time = 0.;
                self.paused = false;
                effects::install(ui.audio, routing);
            }
        }
        Ok(false)
    }

    pub(super) fn start_selection(&mut self, ui: &Ui, i: usize) {
        self.selection = Some((i, 0.0));
        let b = self.rt.guest.backend();
        let tier = if b.progress.midwave == ROUTING {
            0
        } else if duo_index(b.status.choices[i]).is_some() {
            4
        } else {
            b.log.offers[i].min(3)
        };
        effects::cue(
            ui.audio,
            "od_cache",
            0.58,
            0.0,
            0.91 + f32::from(tier) * 0.14,
        );
    }
}
