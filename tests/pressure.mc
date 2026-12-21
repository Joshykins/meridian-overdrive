// Six five-second encounters at maximum pressure. Like the normal scenario,
// this runs twice at one and four seats. Keep the pilots alive so a wipe
// cannot turn the last part of a load test into an idle results screen.
extend Sortie {
    update pressure_scenario() -> HostResult<()> {
        if self.t % 150 == 0 {
            self.b.pressure = MAX_PRESSURE;
            self.b.room = 26;
            self.difficulty = 100 + 20 * self.b.pressure;
            self.pace = 100 + 12 * self.b.pressure;
            self.enter([0, 1, 3, 5, 6, 9][(self.t / 150) as usize], 19);
            for (i, p) in self.pilots.iter_mut().enumerate() {
                p.h.craft = i as i32 % 3;
            }
        }
        for p in ~self.pilots {
            p.h.hp = p.h.max;
            p.input.x = 710;
            p.input.y = 160;
            p.input.value = CONFIRM | if self.t % 150 < 75 {
                CAST
            } else if self.t % 24 < 20 {
                SHOOT
            } else {
                0
            };
        }
        self.advance();
        assert(self.b.phase == FLIGHT && self.foes.len() <= 60 && self.shots.len() <= 164);
        self.publish()
    }
}
