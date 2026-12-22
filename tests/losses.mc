// Recording only. Destroy the ship in ordinary flight. Seed 71034 owns the
// top Recovery rank, so the ship comes back. Seed 71033 ends the run.
extend Sortie {
    update loss_demo() {
        let p = ~self.pilots[0];
        if self.t == 1 && self.b.seed == 71034 {
            p.h.rank[2] = 5;
            p.h.spare = 1;
        }
        if self.t < 40 { p.h.guard = 3; }
        if self.t == 40 {
            p.h.guard = 0;
            p.h.barrier = 99;
            self.hurt(0, 99999, 1);
        }
    }
}
