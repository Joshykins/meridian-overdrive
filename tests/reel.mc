// Input track for the headless camera. The temporary build includes this
// in the view only. Every hit, clear, draft and gate goes through the guest.
extend Deck {
    query recording() -> bool {
        matches(self.stage.as_str(), "beams" | "handoff" | "loss" | "perimeter" | "testudo" | "siege" | "duel" | "carillon" | "casimir")
    }
    update shot_list(ui: ~Ui) -> bool {
        if !self.recording() {
            return false;
        }
        let h = self.pilots[0];
        if self.stage == "handoff" {
            return false;
        }
        if h.menu != 0 && self.took == 0 {
            self.delay += 1;
            if self.delay >= 102 && h.station() == Some(1) {
                self.took = self.tick + 1;
            }
        }
        if self.took != 0 && self.tick >= self.took + 10 && self.held < 112 {
            self.held += 1;
            self.tree = h.offers[1].max(0) as usize / 15;
            self.detail = if self.held < 69 { h.offers[1].max(0) as usize } else { self.tree * 15 + 14 };
            return true;
        }
        false
    }
    query flyby() -> Command {
        let h = self.pilots[0];
        let t = self.tick;
        let mut keys = CONFIRM;
        let mut aim = (800, 385);
        if self.stage == "beams" {
            if (28..44).contains(@t) { keys |= 2; }
            if (70..86).contains(@t) { keys |= 1; }
        } else if self.stage == "handoff" {
            aim = (1015, 550);
            if t < 22 || (29..49).contains(@t) || (150..220).contains(@t) || (288..313).contains(@t) {
                keys |= SHOOT;
            }
            if t == 33 { keys |= CAST; }
            if t == 64 { keys |= ROLL; }
            if t < 38 { keys |= 4; }
            if self.map.phase == RECOVERY {
                if h.x < 785 { keys |= 2; }
                if h.x > 815 { keys |= 1; }
                if h.y > 570 { keys |= 4; }
                if h.y < 550 { keys |= 8; }
                if t == 270 { keys |= USE; }
            } else if self.map.phase == EXITS {
                if h.y > 110 { keys |= 4; }
                if t == 374 { keys |= USE; }
            } else if self.map.phase == STORE {
                if h.x > 410 { keys |= 1; }
                if h.y > 570 { keys |= 4; }
                if t == 480 || t == 504 { keys |= USE; }
            }
        } else if self.map.phase == RECOVERY {
            if h.x < 775 { keys |= 2; }
            if h.x > 825 { keys |= 1; }
            if h.y > 585 { keys |= 4; }
            if h.y < 535 { keys |= 8; }
            if self.delay >= 102 { keys |= USE; }
        } else if self.map.phase == EXITS {
            if h.x < 775 {
                keys |= 2;
            } else if h.x > 825 {
                keys |= 1;
            }
            if h.y > 125 {
                keys |= 4;
            } else if h.y < 75 {
                keys |= 8;
            }
            if t > self.took + 90 {
                keys |= USE;
            }
        } else if self.stage == "perimeter" {
            if t < 32 {
                keys |= 8;
            } else if t < 137 {
                keys |= 1;
            } else if t < 190 {
                keys |= 4;
            } else {
                keys |= 2;
            }
            if t == 45 {
                keys |= ROLL;
            }
            aim = (400, 560);
        } else if self.stage == "duel" {
            // Practice with the starter railgun, no perks or extra health.
            // Dodge incoming rounds on the longer regional fights.
            let (leg, row, danger) = match self.map.region {
                1 => (45, 900, 64),
                2 => (35, 710, 42),
                3 => (55, 900, 42),
                _ => (45, 805, 0),
            };
            if h.y > row {
                keys |= 4;
            }
            let sweep = t % (4 * leg);
            keys |= if sweep < leg || sweep >= 3 * leg { 2 } else { 1 };
            if (danger == 0 && sweep == 8)
                || (danger > 0 && h.dash == 0 && self.objects.iter().any(|v| {
                    v.kind == 19 && (h.x - v.x).pow(2) + (h.y - v.y).pow(2) < danger * danger
                }))
            {
                keys |= ROLL;
            }
            if h.charge < 20 {
                keys |= SHOOT;
            }
            if h.special_ready() && h.charge == 0 && t % 90 < 30 {
                keys |= CAST;
            }
            aim.0 = if danger == 0 { h.x.clamp(675, 925) } else { h.x.clamp(528, 1072) };
        } else {
            let is_rail = h.craft == 0;
            if let Some(e) =
                self.objects.iter().filter(|v| v.kind < 14).min_by_key(|v| {
                    (v.kind != 0, v.aux & 256 == 0, (v.x - h.x).pow(2) + (v.y - h.y).pow(2))
                })
            {
                aim = (e.x, e.y);
                if aim.0 - h.x > 150 {
                    keys |= 2;
                } else if aim.0 - h.x < -150 {
                    keys |= 1;
                }
                if aim.1 - h.y > 150 {
                    keys |= 8;
                } else if aim.1 - h.y < -150 {
                    keys |= 4;
                }
            }
            if !is_rail || h.charge < 20 {
                keys |= SHOOT;
            }
            if t % 121 == 0 || (h.craft != 0 && t < 55) {
                keys |= CAST;
            }
            if is_rail && aim.0 - h.x > 535 {
                keys |= ROLL;
            }
        }
        Command { bits: keys as u16, x: aim.0 as i16, y: aim.1 as i16 }
    }
}
