// The "panels" recording tests presentation independently of the seed and
// rewards drawn in a real run. It only edits a copy of the pilot's log.
// Capture 162 ticks at stride 6, with 18 ticks per panel.
extend Deck {
    update showroom(ui: ~Ui, out: ~Output) -> Result<(), String> {
        let mut h = self.pilots[self.local];
        let step = self.tick / 18;
        h.credits = 170;
        h.earned = 35;
        match step {
            0 => {
                h.offers = [ARC_STEP as i32, SCATTER as i32, LANCE_TIP as i32];
                h.menu = 19;
                self.menu(ui, h);
            }
            1 | 2 => {
                h.menu = 11;
                let picks = [ARC_SHOT, HIVE_QUEEN, CUT_THROUGH];
                for (j, k) in picks.into_iter().enumerate() {
                    h.offers[j] = k as i32;
                    h.install(k);
                }
                // Rare, level two. Stacked rarity and level change the preview.
                h.cards[ARC_SHOT / 15][ARC_SHOT % 15] = 18;
                if step == 1 {
                    self.menu(ui, h);
                } else {
                    self.offer_preview(ui, h, 2);
                }
            }
            3 | 4 => {
                self.settings = step == 4;
                self.report(ui)?;
            }
            5 => {
                h.menu = 18;
                self.menu(ui, h);
            }
            7 | 8 => {
                // Show a flown branch, skipped gates and the unknown route ahead.
                let saved = self.map;
                let pilot = self.pilots[self.local];
                self.map.room = 9;
                self.map.region = 1;
                self.map.branches = [0; 30];
                for j in 0..11 {
                    self.map.branches[j] = if j == 0 || j == 5 { 2 } else { 7 };
                    if j < 10 { self.map.trail[j] = [2, 3, 1, 1, 3, 2, 3, 2, 1, 3][j]; }
                }
                for k in [ARC_SHOT, HIVE_QUEEN, CUT_THROUGH, DEEP_CELL, TAILWIND] {
                    h.install(k);
                }
                self.pilots[self.local] = h;
                self.overview = step == 7;
                self.inspect(ui);
                self.map = saved;
                self.pilots[self.local] = pilot;
            }
            _ => self.hangar(ui, out)?,
        }
        Ok(())
    }
}
