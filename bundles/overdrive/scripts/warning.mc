// Feedback is local to the pilot. Check every simulated tick so a second
// packet in the same frame cannot swallow a hit or a pickup sound.
extend Deck {
    update feedback(ui: ~Ui, phase: i32, prev: PilotLog, h: PilotLog) {
        let gain = self.fx_gain;
        if h.hp < prev.hp {
            self.lost_hp = prev.hp - h.hp;
            self.hurt_at = self.tick;
            let force = (self.lost_hp as f32 / 1500.).min(1.);
            ui.audio.cue("od_hull_hit", gain * (0.76 + force * 0.24), 0., 1.08 - force * 0.24);
        }
        if h.hp > 0 && h.hp * 3 <= h.max && self.map.phase == FLIGHT {
            let red = h.hp * 6 <= h.max;
            if self.tick >= self.alarm {
                ui.audio.cue("od_warning", gain * if red { 0.9 } else { 0.67 }, 0., if red { 1.15 } else { 1. });
                self.alarm = self.tick + if red { 57 } else { 104 };
            }
        } else {
            self.alarm = 0;
        }
        if self.map.phase == EXITS && phase != EXITS {
            self.opened = self.tick;
            ui.audio.cue("regency_warp_arrive", gain * 0.68, 0., 0.85);
        }
        if self.map.phase == RECOVERY && phase == FLIGHT {
            ui.audio.cue("od_spawn_boon", gain, 0., 1.);
        }
        if h.installing > prev.installing {
            self.installed = -1;
            let mut kind = self.map.reward as usize;
            // The purchase can already have changed the menu. Use the
            // offer from before the step at the actual collection position.
            let here = PilotLog { x: h.x, y: h.y, ..prev };
            let mut location = (h.x, h.y);
            if prev.calibrating() {
                for c in prev.offers {
                    if c >= 0 && h.level(c as usize) != prev.level(c as usize) {
                        self.installed = c;
                        kind = CARDS[c as usize].owners[0];
                        break;
                    }
                }
            } else if let Some(j) = here.station() {
                location = (GATE_X[j], PAD_Y);
                if prev.shopping() {
                    kind = [13, 10, 18][j];
                } else if prev.menu == 12 {
                    kind = 11;
                } else if prev.menu > 0 && prev.offers[j] >= 0 {
                    self.installed = prev.offers[j];
                    kind = CARDS[self.installed as usize].owners[0];
                }
            }
            self.install_kind = kind;
            self.flashes.push(Glyph {
                kind: 65, x: location.0, y: location.1, tint: reward_color(kind), id: self.tick as i32,
                ..Default::default()
            });
            let cue = match kind {
                0..=8 => ACCENTS[kind],
                9 | 14 => "od_spawn_salvage",
                12 | 13 => "od_spawn_repair",
                _ => "od_seat",
            };
            ui.audio.cue(cue, gain, 0., 1.03 + 0.035 * (self.installed.max(0) % 5) as f32);
            ui.audio.cue("od_ready", gain * 0.78, 0., 1.18);
        }
        if !matches(phase, VICTORY | DEFEAT) {
            if let Some(e) = self.objects.iter().find(|v| v.kind == 33 || (v.kind == 44 && v.aux > 0)) {
                let pan = ((e.x - h.x) as f32 / 740.).clamp(-0.75, 0.75);
                ui.audio.cue("od_collapse", gain * 0.84, pan, if e.r > 44 { 0.72 } else { 1.1 });
            } else if self.objects.iter().any(|v| v.kind == 44) {
                ui.audio.cue("od_fracture", gain * 0.55, 0., 1.27);
            }
        }
    }
    query warning(ui: ~Ui) {
        let h = self.pilots[self.local];
        if self.map.phase != FLIGHT || h.hp <= 0 {
            return;
        }
        let age = self.tick.wrapping_sub(self.hurt_at);
        let hit = if self.hurt_at == 0 { 0. } else { (1. - age as f32 / 19.).max(0.) };
        let low = h.hp * 3 <= h.max;
        if hit <= 0. && !low {
            return;
        }
        let q = self.point(h.x, h.y, ui.size);
        let pulse = if self.reduced_motion { 0.5 } else { 0.5 + 0.5 * (ui.time * 5.3).sin() };
        let energy = if self.reduced_motion { hit * 0.24 } else { hit * hit * 0.66 };
        let edge = rgb(0xff253c, energy + if low { 0.13 + pulse * 0.15 } else { 0. });
        let clear = rgb(0x8e0918, 0.);
        let w = ui.size.x;
        let y = ui.size.y;
        let d = y * 0.15;
        ui.gradient_h(Rect::new(0., 0., d, y), edge, clear);
        ui.gradient_h(Rect::new(w - d, 0., d, y), clear, edge);
        ui.gradient_v(Rect::new(0., 0., w, d), edge, clear);
        ui.gradient_v(Rect::new(0., y - d, w, d), clear, edge);
        if hit > 0. {
            for j in 0..8 {
                let a = j as f32 * angles::FRAC_PI_4;
                let r = 43. + if self.reduced_motion { 0. } else { 43. * (1. - hit) };
                ui.arc(q, r, a + 0.12, a + 0.64, 4., rgb(RED, hit));
            }
            let at = q + Vec2::new(46., -38. - 29. * (1. - hit));
            ui.fill_cut(Rect::new(at.x - 42., at.y - 14., 84., 28.), 6., rgb(0x370d19, 0.93));
            ui.label_centred(at.x, at.y, pen::ITEM.tone(0xff9487), @format("−{:.1}", self.lost_hp as f32 / 100.));
        }
        if low {
            let a = Rect::new(w * 0.5 - 135., y - 123., 270., 32.);
            ui.fill_cut(a, 8., rgb(0x440f1c, 0.96));
            ui.brackets(a, 9., rgb(RED, 0.55 + pulse * 0.45));
            ui.label_centred(w * 0.5, a.mid_y(), pen::ITEM.tone(0xffb4a0),
                @format("!   HULL CRITICAL    {}%", (h.hp * 100 / h.max).max(1)));
        }
    }
}
fn civilian_fx(ui: ~Ui, v: Glyph, q: Vec2, r: f32) {
    if v.kind != 32 { return; }
    let hover = q.distance(ui.cursor) < r;
    if matches(v.aux, 1 | 8) {
        restriction(ui, q, r, hover);
        if hover {
            let p = q + Vec2::Y * (r + 18.);
            let x = p.x.clamp(148., ui.size.x - 148.);
            ui.fill_cut(Rect::new(x - 147., p.y - 14., 294., 28.), 6., rgb(DARK, 0.97));
            ui.label_centred(x, p.y, pen::CAPTION.tone(GOLD), "Tower    /    Blocks flight and fire");
        }
    }
    if v.angle < v.turret || hover {
        for j in 0..v.turret {
            let p = q + Vec2::new((2 * j + 1 - v.turret) as f32 * 4., -r - 6.);
            ui.diamond(p, 4., rgb(DARK, 0.95));
            ui.diamond(p, 3., rgb(if j < v.angle { GOLD } else { 0x593831 }, 1.));
        }
    }
}
