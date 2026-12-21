// Menu numbers are one plus the advertised reward. All mutations happen on
// the simulation edge, never on hover, opening a shop or approaching an exit.
const BOSS_ROOMS: [i32; 4] = [7, 14, 22, 29];
const MARKET: i32 = 17;
const KIT: i32 = 10;
const MODS: i32 = 11;
const PROMOTE: i32 = 16;
const WILD: i32 = 18;
const GATE_TABLE: [i32; 16] = [9, 9, 10, 10, 10, 11, 11, 12, 13, 13, 14, 14, 15, 18, 18, 19];
extend Pilot {
    update offer(kind: i32) {
        let h = ~self.h;
        let previous = h.offers;
        h.menu = kind + 1;
        h.offers = [-1; 3];
        if kind == MODS {
            for j in 0..3 {
                if !h.fitted(j) {
                    h.offers[j as usize] = j;
                }
            }
        } else if kind == MARKET {
            return;
        } else {
            let mut pool = List::new();
            for c in 0..171 {
                let card = @CARDS[c];
                if kind == KIT || kind == PROMOTE {
                    if !tunable(c)
                        || (c == FULL_NEST && h.boost(c) >= 2)
                        || !h.has(c)
                        || (kind == KIT && h.level(c) & 15 >= 3)
                        || (kind == PROMOTE && h.level(c) >> 4 >= 3)
                    {
                        continue;
                    }
                } else if !h.eligible(c) {
                    continue;
                }
                let mut weight = roll(~self.seed, 100);
                if kind < 9 && card.owners.contains(@(kind as usize)) {
                    weight += 400;
                }
                if kind != KIT && kind != PROMOTE {
                    if c >= 135 || c % 15 == 14 {
                        weight += 95;
                    } else if c % 15 >= 8 {
                        weight += 36;
                    } else if c % 15 < 4 {
                        weight += 70;
                    }
                }
                if previous.contains(@(c as i32)) {
                    weight -= 110;
                }
                pool.push((weight, c as i32));
            }
            pool.sort_unstable();
            for x in ~h.offers {
                if let Some((_, v)) = pool.pop() {
                    *x = v;
                }
            }
        }
        if h.offers == [-1; 3] {
            if kind != WILD {
                self.offer(WILD);
            } else {
                self.h.menu = 0;
                self.h.credits += 60;
            }
        }
    }
    update reward(kind: i32) {
        match kind {
            9 => self.h.credits += 80,
            12 => {
                self.h.max += 1600;
                self.h.heal(1600);
            }
            13 => self.h.heal(3500 + self.h.stat(FORAGER, 100, 20)),
            14 => self.h.earned += 25,
            15 => {
                self.h.credits += 40;
                let kind = if roll(~self.seed, 3) == 0 { PROMOTE } else { WILD };
                self.offer(kind);
            }
            19 => {
                self.h.credits += 100;
                self.offer(WILD);
            }
            _ => self.offer(kind),
        }
    }
}
extend Sortie {
    update choose(i: usize) {
        let p = ~self.pilots[i];
        let kind = p.h.menu - 1;
        if p.h.installing > 0 {
            return;
        }
        if p.input.value >> 10 == 4 && p.h.rerolls > 0 && ((0..9).contains(@kind) || kind == WILD) {
            p.h.rerolls -= 1;
            p.offer(kind);
            return;
        }
        if p.input.value & USE == 0 {
            return;
        }
        let Some(j) = p.h.station() else { return; };
        if kind == MARKET {
            let bit = 2 << j;
            if p.h.shop & bit != 0 || p.h.credits < PRICES[j] {
                return;
            }
            p.h.credits -= PRICES[j];
            p.h.shop |= bit;
            p.reward([13, KIT, WILD][j]);
            if p.h.menu == 0 {
                p.offer(MARKET);
            }
            p.h.installing = INSTALL_TIME;
        } else if kind >= 0 && p.h.offers[j] >= 0 {
            let k = p.h.offers[j] as usize;
            match kind {
                KIT => p.h.cards[k / 15][k % 15] += 1,
                PROMOTE => p.h.cards[k / 15][k % 15] += 16,
                MODS => p.h.mods |= 1 << k,
                _ if p.h.eligible(k) => p.h.install(k),
                _ => return,
            }
            p.h.installing = INSTALL_TIME;
            if self.b.phase == STORE {
                p.offer(MARKET);
            } else {
                p.h.claimed = 1;
                p.h.menu = 0;
                p.h.credits += match self.b.reward { 15 => 40, 19 => 100, _ => 0 };
            }
        }
    }
    update routes() {
        let next = self.b.room + 1;
        let boss = BOSS_ROOMS.contains(@next);
        let sponsor = roll(~self.seed, 9);
        self.b.gates = [
            sponsor,
            GATE_TABLE[roll(~self.seed, GATE_TABLE.len() as i32) as usize],
            (sponsor + 1 + roll(~self.seed, 8)) % 9,
        ];
        if next == 29 {
            self.b.gates = [14, 14, 14];
        }
        if next == 14 {
            self.b.gates[1] = PROMOTE;
        }
        if next == 22 {
            self.b.gates[2] = PROMOTE;
        }
        if [5, 12, 20, 27].contains(@next) {
            self.b.gates[1] = MARKET;
        }
        if next == 1 {
            self.b.gates[1] = MODS;
        }
        // Leave one gate open to chase a pilot's existing technology.
        if !boss && next % 2 == 0 {
            let hunter = roll(~self.seed, self.pilots.len() as i32) as usize;
            if let Some(c) =
                (0..135).find(|@c| self.pilots[hunter].h.has(c) && c / 15 != sponsor as usize)
            {
                self.b.gates[2] = (c / 15) as i32;
            }
        }
        for j in 0..3 {
            self.b.routes[j] = if boss {
                9
            } else if self.b.gates[j] == MARKET {
                8
            } else {
                roll(~self.seed, 8)
            };
        }
    }
    update clear() {
        if self.b.phase != FLIGHT {
            return;
        }
        self.b.phase = if self.b.room == 29 { VICTORY } else { RECOVERY };
        self.shots.clear();
        self.bolts.clear();
        self.zones.clear();
        self.foes.clear();
        self.swarm.clear();
        self.loot.clear();
        for p in ~self.pilots {
            p.reset_weapons();
            p.h.claimed = 0;
            p.h.installing = 0;
            if p.h.hp <= 0 {
                p.h.hp = p.h.max / 3;
            }
            // Deal once, including for pilots who may rejoin during the vote.
            if self.b.phase == RECOVERY && !matches(self.b.reward, 9 | 12..=14) {
                let kind = match self.b.reward {
                    15 if roll(~p.seed, 3) == 0 => PROMOTE,
                    15 | 19 => WILD,
                    n => n,
                };
                p.offer(kind);
                if p.h.menu == 0 {
                    p.h.claimed = 1;
                }
            }
            if p.h.offline != 0 {
                continue;
            }
            p.h.earned += if self.b.mission == 9 { 25 } else { 5 };
            p.h.credits += 20 + if self.b.bonus == 2 { 30 } else { 0 };
            p.h.heal(p.h.max * p.h.rank[3] / 200);
            // Final approaches pay Salvage. There is no vote after victory.
            if self.b.phase == VICTORY {
                p.reward(self.b.reward);
            }
        }
        self.routes();
    }
    update collect_reward() {
        let mut ready = true;
        let mut present = false;
        for p in ~self.pilots {
            if !p.active() {
                continue;
            }
            present = true;

            // USE is a key edge. Holding E for a revive, firing and sending
            // stale menu commands cannot claim this pickup or vote at a gate.
            if p.h.menu == 0 && p.h.claimed == 0 && p.input.value & USE != 0
                && p.h.station().is_some()
            {
                p.h.claimed = 1;
                p.reward(self.b.reward);
                if p.h.menu == 0 {
                    p.h.installing = INSTALL_TIME;
                }
            }
            ready &= p.h.claimed != 0 && p.h.menu == 0 && p.h.installing == 0;
        }
        if present && ready {
            self.b.phase = EXITS;
        }
    }
    update gates() {
        if self.b.phase == EXITS && self.pilots.iter().any(|p| {
            p.active() && (p.h.claimed == 0 || p.h.menu != 0 || p.h.installing > 0)
        }) {
            // A pilot who reconnects before departure still gets their pick.
            self.b.phase = RECOVERY;
            for p in ~self.pilots {
                p.h.selection = 0;
            }
            return;
        }
        let mut ready = 0;
        for p in ~self.pilots {
            if p.h.offline != 0 {
                continue;
            }
            if (p.h.menu != 0 && !p.h.shopping()) || p.h.installing > 0 {
                p.h.selection = 0;
                continue;
            }
            let gate = (0..3).find(|@g| p.pos().near(Pos(GATE_X[g], GATE_Y), GATE_RANGE));
            if gate.map(|g| g as i32 + 1) != Some(p.h.selection) {
                p.h.selection = 0;
            }
            if p.input.value & USE != 0 {
                if let Some(g) = gate {
                    p.h.selection = g as i32 + 1;
                }
            }
        }
        for p in self.pilots.iter().filter(|p| p.h.offline == 0) {
            if (p.h.menu != 0 && !p.h.shopping()) || p.h.selection == 0 || (ready != 0 && p.h.selection != ready) {
                return;
            }
            ready = p.h.selection;
        }
        if ready != 0 {
            let j = (ready - 1) as usize;
            self.b.room += 1;
            self.enter(self.b.routes[j], self.b.gates[j]);
            if self.b.room == 29 {
                for p in ~self.pilots {
                    p.h.x += GATE_X[j] - 800;
                }
            }
        }
    }
}
