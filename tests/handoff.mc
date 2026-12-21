// Recording only. Preserve the two intermissions and the normal clear,
// pickup and vote handlers. Give the demonstrator a known Market budget.
extend Sortie {
    update demo() {
        if self.b.room != 2 || self.b.phase != FLIGHT { return; }
        let p = ~self.pilots[0];
        p.h.guard = 3;
        if self.t == 1 {
            p.h.credits = 150;
            p.h.install(HOT_LEAD);
            p.h.install(HIVE_QUEEN);
        }
        if self.t == 53 { p.h.hp = 2900; }
        if self.t == 84 { p.h.hp = p.h.max - 3500; }
        if self.t == 115 {
            for e in ~self.foes { e.hp = 0; }
        }
    }
}
