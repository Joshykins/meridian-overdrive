import parent::*;
import canvas::{Event, Records};
struct Strings;
extend Strings {
    query say(text: @Text) -> String {
        call(Request::Say(text.clone()))
    }
}
struct Guest(view::Frame);
extend Guest {
    query backend() -> @view::Frame {
        @self.0
    }
}
struct Runtime {
    def: Shared<mode::ModeDef>,
    strings: Strings,
    guest: Guest,
    title: String,
    preview: bool,
    players: u8,
    tick: u32,
    fuel: u64,
    cues: u64,
    fighters: Option<[u8; 4]>,
    events: List<Event>,
    seed: u32,
}
extend Runtime {
    fn new(def: mode::ModeDef, title: String, preview: bool, seed: u32) -> Self {
        Self {
            def: Shared::new(def),
            title,
            preview,
            strings: Strings,
            guest: Guest(Default::default()),
            players: 1,
            tick: 0,
            fuel: 0,
            cues: 0,
            fighters: None,
            events: list[],
            seed,
        }
    }
    query chapter() -> usize {
        self.guest
            .0
            .vars
            .get("local.chapter")
            .copied()
            .unwrap_or_default() as usize
    }
    update restart(v: @OptionValues, players: u8, practice: bool) -> Result<(), String> {
        self.seed = self.seed.wrapping_mul(1664525).wrapping_add(1013904223);
        self.fighters = None;
        self.start(v.clone(), players, practice, self.seed)
    }
    update squad(roster: @[u8], seed: u32) -> Result<(), String> {
        var values = self.def.options.defaults();
        var fighters = [0; 4];
        for (i, @n) in roster.iter().enumerate() {
            fighters[i] = n;
            values.0.insert(format("pilot.{i}"), n.into());
        }
        self.fighters = Some(fighters);
        self.start(values, roster.len() as u8, false, seed)
    }
    update start(
        values: OptionValues,
        players: u8,
        practice: bool,
        seed: u32,
    ) -> Result<(), String> {
        self.players = players;
        self.tick = 0;
        self.guest.0 = Default::default();
        self.events.clear();
        self.apply(call(Request::Start(mode::ModeInput {
            players,
            values,
            map: if self.def.design.is_some() {
                "designer"
            } else if practice {
                "practice"
            } else {
                "arena"
            }
            .into(),
        })))?;
        if let (Some(d), Some(scene)) = (self.def.design.as_deref(), self.guest.0.scene.as_mut()) {
            let s = Shared::make_mut(scene);
            s.altitude = f32::from(d.camera.altitude);
            s.metres_per_point = f32::from(d.camera.scale) / 100.;
            for (i, name) in d.models.iter().enumerate().filter(|(_, n)| !n.is_empty()) {
                let slot = match i {
                    0 => ~s.models[0],
                    1 | 2 => ~s.hulls[i - 1],
                    3..=5 => ~s.models[i - 1],
                    _ => ~s.support[i - 5],
                };
                slot.clone_from(name);
            }
        }
        self.event(inbox::SIGNAL, "seed", seed.into());
        self.step(@[0; 4], (600, 200))
    }
    update apply(r: Records) -> Result<(), String> {
        self.fuel = r.fuel;
        self.cues |= r.vars.get("local.sounds").copied().unwrap_or_default() as u64;
        self.guest.0.vars = r.vars;
        for (k, v) in r.channels {
            if !self.guest.0.publish(k, @v) {
                return Err(format("Invalid frame channel {k}"));
            }
        }
        Ok(())
    }
    update event(kind: u32, name: @str, value: i64) {
        self.events.push(Event {
            kind,
            name: name.into(),
            value,
            seat: 0,
            x: 0,
            y: 0,
        })
    }
    update step(buttons: @[i64; 4], (x, y): (i64, i64)) -> Result<(), String> {
        for (i, b) in buttons.iter().take(self.players as usize).enumerate() {
            self.events.push(Event {
                kind: CONTROL,
                seat: i as u32,
                x,
                y,
                value: *b,
                name: String::new(),
            })
        }
        let records = call(Request::Step(take(~self.events)));
        self.apply(records)?;
        self.tick += 1;
        Ok(())
    }
}
type Backend = view::Frame;
