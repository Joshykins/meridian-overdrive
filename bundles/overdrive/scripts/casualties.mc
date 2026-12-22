// A lost ship keeps its last heading to the ground. Recovery rebuilds it
// there once, or a squadmate does by holding E beside the wreck. The run
// ends only when nobody is flying, falling or being rebuilt.
extend Pilot {
    query settling() -> bool {
        self.h.offline == 0 && (self.h.rebuild > 0
            || (self.h.hp == 0 && self.h.fall < self.h.landing() + EMBERS))
    }
    update lose() {
        self.course = if self.dash_time > 0 {
            self.direction
        } else if self.fast > 0 {
            self.move_dir
        } else {
            self.h.face
        };
        self.drift = if self.dash_time > 0 { 14 } else if self.fast > 0 { 9 } else { 4 };
        self.reset_weapons();
        self.fast = 0;
        self.h.dome = 0;
        self.h.revive = 0;
        self.h.rebuild = 0;
        self.h.fall = 1;
    }
    update rebuild(hp: i32) {
        self.h.hp = hp;
        self.h.fall = 0;
        self.h.revive = 0;
        self.h.rebuild = REBUILD;
        // Held through the rebuild, then 2.5 s of cover to get clear.
        self.h.guard = 75;
    }
}
extend Sortie {
    update casualties() {
        for i in 0..self.pilots.len() {
            let p = ~self.pilots[i];
            if p.h.rebuild > 0 {
                p.h.rebuild -= 1;
                continue;
            }
            if p.h.hp > 0 {
                continue;
            }
            let landing = p.h.landing();
            p.h.fall = (p.h.fall + 1).min(landing + EMBERS);
            if p.h.fall <= landing {
                let speed = (p.drift * (landing - p.h.fall) + landing / 2) / landing;
                let from = p.pos();
                let to = from.go(p.course, speed);
                let to = Pos(to.0.clamp(WEST + 20, EAST - 20), to.1.clamp(NORTH + 20, SOUTH - 20));
                let end = self.glide(from, to, PILOT_CLEARANCE, 20);
                self.pilots[i].h.x = end.0;
                self.pilots[i].h.y = end.1;
            } else if p.h.spare != 0 && p.h.fall >= landing + RECOVERY_WAIT {
                p.h.spare = 0;
                p.rebuild(p.h.max * (25 + 5 * p.h.rank[2]) / 100);
            }
        }
    }
    update rescue() {
        for i in 0..self.pilots.len() {
            let h = self.pilots[i].h;
            // A wreck can be reached once it's down. Recovery needs no help.
            if h.hp > 0 || h.fall < h.landing() || h.spare != 0 {
                continue;
            }
            let revive = self.pilots.iter().any(|p| {
                p.active() && p.input.value & HELD != 0 && p.pos().near(self.pilots[i].pos(), 90)
            });
            let p = ~self.pilots[i];
            p.h.revive = if revive { p.h.revive + 1 } else { 0 };
            if p.h.revive >= 60 {
                p.rebuild(p.h.max / 3);
            }
        }
    }
}
