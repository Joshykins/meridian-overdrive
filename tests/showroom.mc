// The "panels" recording tests presentation independently of the seed and
// rewards drawn in a real run. It only edits a copy of the pilot's log.
// Capture 132 ticks at stride 6, with 18 ticks per panel.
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
            _ => self.hangar(ui, out)?,
        }
        Ok(())
    }
}
