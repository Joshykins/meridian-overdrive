// Use one simulation clock for gate confirmation, terrain handoff and arrival.
// A jump is a short movement, with no combat or input queue while in transit.
import parent::*;

struct Warp [copy] {
    index: usize,
    gate: Point,
    tick: u8,
    tint: u32,
}

extend Run {
    update warp_to(index: usize, gate: Point, opening: bool) {
        let tint = match self.status.choices[index] {
            n if (1..=9).contains(@n) => PATRON_COLORS[usize::from(n - 1)],
            HULL_YARD | REPAIR_BAY | WAKE_DEPOT => GOLD,
            _ => CYAN,
        };
        self.progress.midwave = 0;
        self.warp = Some(Warp {
            index,
            gate,
            tick: if opening { WARP_OUT } else { 0 },
            tint,
        });
        for p in ~self.pilots {
            p.thrust = 0;
            p.velocity = Point::default();
            p.released = 0;
            p.near_misses = 0;
        }
    }

    update transit() {
        var w = self.warp.take().unwrap();
        w.tick += 1;
        if w.tick < WARP_OUT {
            self.withdraw();
            let remaining = i32::from(WARP_OUT - w.tick);
            for p in ~self.pilots {
                let delta = Point(w.gate.0 - p.pos.0, w.gate.1 - p.pos.1);
                if delta.0 != 0 || delta.1 != 0 {
                    p.facing = p.pos.bearing(w.gate);
                }
                p.pos = p
                    .pos
                    .offset(Point(delta.0 / remaining, delta.1 / remaining));
            }
        } else {
            if w.tick == WARP_OUT {
                let routed = !matches(self.mission.offers[0], CORE | TURRET);
                self.depart();
                if routed {
                    self.enter(w.index);
                }
            }
            let n = self.pilots.len() as i32;
            let remaining = i32::from(WARP_END - w.tick);
            let y = 620 + 240 * remaining.pow(3) / i32::from(WARP_END - WARP_OUT).pow(3);
            for (i, p) in self.pilots.iter_mut().enumerate() {
                p.pos = Point::at(600 + 45 * (2 * i as i32 + 1 - n), y);
                p.facing = Angle(49152);
                p.shield = p.shield.max(30);
            }
        }
        if w.tick < WARP_END {
            self.warp = Some(w);
        }
    }

    query warp_sprite() -> Option<Sprite> {
        let w = self.warp?;
        var fx = w.gate.sprite(WARP_FX, w.tint, 0, Angle::ZERO);
        fx.strength = w.tick;
        Some(fx)
    }
}
