message Command [copy,default] {
    bits: u16,
    x: i16,
    y: i16,
}
struct Radio [default] {
    data: canvas::Room,
    code: String,
    busy: bool,
    seats: List<math::PlayerId>,
}
// Fleet and six career ranks occupy 26 bits. The room owner's upper
// bits select a single difficulty for the entire deterministic roster.
const LOADOUT_MASK: i64 = (1 << 26) - 1;
fn setup(bytes: @[u8]) -> Option<i64> {
    let n = canvas::decode::<i64>(bytes).ok()?;
    (n >= 0 && n >> 26 <= MAX_PRESSURE as i64 && (n & 3) < 3
        && Career::read((n & LOADOUT_MASK) >> 2).is_some()).then_some(n)
}
fn decode_tick(tick: List<(math::PlayerId, List<List<u8>>)>, seats: @[math::PlayerId]) -> [Command; 4] {
    let mut commands = [Command::default(); 4];
    for (slot, packets) in tick {
        let Some(i) = seats.iter().position(|s| *s == slot) else {
            continue;
        };
        for bytes in packets {
            if let Ok(c) = canvas::decode::<Command>(@bytes) {
                if c.bits >> 10 <= 4 && (-2000..=3600).contains(@c.x) && (-2000..=3120).contains(@c.y) {
                    commands[i] = Command { bits: c.bits | CONFIRM as u16, ..c };
                }
            }
        }
    }
    commands
}
extend Deck {
    update connect() {
        match room(OpenResumable) {
            Ok(data) => self.net = Some(Radio { data, ..Default::default() }),
            Err(e) => self.notice = e,
        }
    }
    update local_input(ui: @Ui) {
        use KeyCode::*;
        if !ui.interactive || self.paused || ui.input.focus_lost {
            self.keys = 0;
            return;
        }
        if self.pilots[self.local].calibrating() || ui.input.held.contains(@Key::Tab)
            || (self.pilots[self.local].menu != 0 && ui.input.held.contains(@Key::KeyC))
        {
            self.keys = 0;
            return;
        }
        let input = ui.input;
        let mut v = self.keys & (ROLL | CAST | USE | SHOOT);
        for (key, n) in [(KeyA, 1), (KeyD, 2), (KeyW, 4), (KeyS, 8), (KeyE, HELD)] {
            if input.held.contains(@key) {
                v |= n;
            }
        }
        for (key, n) in [(KeyQ, CAST), (Space, ROLL), (KeyE, USE)] {
            if input.key(key) {
                v |= n;
            }
        }
        if input.key(KeyR) && self.pilots[self.local].menu != 0 {
            self.action = 4;
        }
        if input.pressed {
            v |= SHOOT;
        }
        self.keys = v;
    }
    update command(ui: @Ui) -> Command {
        let q = if self.stage == "flight" {
            Vec2::new(1080., 280.)
        } else {
            (ui.cursor - ui.size * 0.5) / self.zoom + self.focus
        };
        // Keep taps latched until sampled, but sample the held state on every
        // step. Multiple simulation steps may share one input frame.
        let active = ui.interactive && !ui.input.focus_lost && !self.paused
            && !self.pilots[self.local].calibrating() && !ui.input.held.contains(@Key::Tab)
            && !(self.pilots[self.local].menu != 0 && ui.input.held.contains(@Key::KeyC));
        let mut held = 0;
        if active && ui.input.down { held |= SHOOT; }
        if active && ui.input.held.contains(@Key::KeyQ) { held |= CAST; }
        let cmd = Command {
            bits: (self.keys | held | CONFIRM | (take(~self.action) << 10)) as u16,
            x: q.x.clamp(-2000., 3600.) as i16,
            y: q.y.clamp(-2000., 3120.) as i16,
        };
        self.keys &= !(ROLL | CAST | USE | SHOOT);
        cmd
    }
    update pump(ui: @Ui) -> Result<(), String> {
        let mut net = self.net.take().unwrap();
        let r = self.exchange(ui, ~net);
        if let Err(e) = r {
            self.notice = e;
            let _ = room(Leave);
            self.back();
        } else {
            self.net = Some(net);
        }
        Ok(())
    }
    update exchange(ui: @Ui, net: ~Radio) -> Result<(), String> {
        if self.waiting {
            room(Loaded)?;
            self.waiting = false;
        }
        if self.active {
            self.local_input(ui);
        }
        net.data = room(Poll)?;
        for e in take(~net.data.events) {
            match e {
                RoomEvent::Joined => {
                    let choice = self.selected as i64 | (self.career.pack() << 2)
                        | ((self.pressure as i64) << 26);
                    room(Setup(canvas::message(choice)))?;
                }
                RoomEvent::Started(seed, roster) => {
                    if !(2..=4).contains(@roster.len()) {
                        return Err("Invalid squad".into());
                    }
                    net.seats = roster.iter().map(|p| p.0).collect();
                    self.local = net
                        .seats
                        .iter()
                        .position(|p| Some(*p) == net.data.local)
                        .ok_or("Missing pilot")?;
                    let leader = roster.iter().find(|p| Some(p.0) == net.data.host)
                        .ok_or("Missing flight leader")?;
                    self.pressure = (setup(@leader.1).ok_or("Invalid leader setup")? >> 26) as i32;
                    let seats = roster
                        .iter()
                        .map(|p| setup(@p.1).map(|n| n & LOADOUT_MASK).ok_or("Invalid loadout"))
                        .collect::<Result<List<_>, _>>()?;
                    self.practice = false;
                    self.mission = 0;
                    self.room = 0;
                    self.threat = 100;
                    self.pace = 100;
                    self.begin(seed, @seats, false)?;
                }
                RoomEvent::Tick(tick) => {
                    if !self.active {
                        return Err("Waiting for start".into());
                    }
                    room(Submit(canvas::message(self.command(ui))))?;
                    let mut commands = decode_tick(tick, @net.seats);
                    for _ in 0..RATE / (math::TICKS_PER_SECOND as i32) {
                        self.queued.push_back(commands);
                        for c in ~commands {
                            c.bits &= (15 | SHOOT | HELD | CONFIRM) as u16;
                        }
                    }
                }
                RoomEvent::Paused(on) => self.paused = on,
            }
        }
        Ok(())
    }
    update lobby(ui: ~Ui) {
        let r = sheet(ui, 650., 450.);
        let net = self.net.as_mut().unwrap();
        let d = @net.data;
        ui.label(r.x, r.y + 20., pen::TITLE, "Private flight");
        let mut act = None;
        if d.local.is_none() {
            if button(ui, 40, Rect::new(r.x, r.y + 88., r.w, 50.), "Create room", !net.busy && d.online)
            {
                act = Some(Create);
            }
            ui.text_field(id("invite", 0), Rect::new(r.x, r.y + 165., r.w, 48.), ~net.code, 16);
            if button(
                ui,
                41,
                Rect::new(r.x, r.y + 225., r.w, 50.),
                "Join with code",
                !net.busy && d.online,
            ) {
                act = Some(Join(net.code.trim().into()));
            }
            if !d.signed_in {
                ui.label(r.x, r.y + 302., pen::BODY_WARN, "Sign in for online co-op");
            }
        } else {
            if button(
                ui,
                42,
                Rect::new(r.right() - 230., r.y, 230., 44.),
                @format("Copy  {}", d.invite),
                true,
            ) {
                act = Some(CopyInvite);
            }
            for (j, m) in d.players.iter().enumerate() {
                let craft = setup(@m.setup).map_or("Choosing", |n| NAMES[(n & 3) as usize]);
                ui.label_fit_left(
                    r.x,
                    r.y + 82. + j as f32 * 46.,
                    r.w,
                    pen::ITEM,
                    @format("{}    /    {}     {}", m.name, craft, if m.ready { "Ready" } else { "" }),
                );
            }
            let host = d.local == d.host;
            if let Some(bits) = d.players.iter().find(|p| Some(p.slot) == d.host)
                .and_then(|p| setup(@p.setup))
            {
                ui.label_fit_left(r.x, r.y + 55., r.w, pen::VALUE.tone(GOLD),
                    @format("Squad pressure    {} / {}", bits >> 26, MAX_PRESSURE));
            }
            let ready = d.players.iter().any(|p| Some(p.slot) == d.local && p.ready);
            let can = d.players.len() >= 2
                && d.players
                    .iter()
                    .all(|p| setup(@p.setup).is_some() && (Some(p.slot) == d.host || p.ready));
            if button(
                ui,
                43,
                Rect::new(r.x, r.y + 272., r.w, 48.),
                if host {
                    "Launch squad"
                } else if ready {
                    "Not ready"
                } else {
                    "Ready"
                },
                !host || can,
            ) {
                act = Some(if host { Start } else { Ready(!ready) });
            }
        }
        if let Some(a) = act {
            if matches(a, Create | Join(_)) {
                net.busy = true;
            }
            if let Err(e) = room(a) {
                net.busy = false;
                self.notice = e;
            }
        }
        ui.label_fit_left(r.x, r.bottom() - 65., r.w, pen::CAPTION_WARN, @self.notice);
        if button(ui, 44, Rect::new(r.x, r.bottom() - 42., 180., 42.), "Leave", true)
            || ui.input.key(Key::Escape)
        {
            self.back();
        }
    }
}
