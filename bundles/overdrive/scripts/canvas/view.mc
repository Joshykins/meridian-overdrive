// Consumer of the versioned records in src/protocol.
import parent::protocol::*;

struct Frame [default] {
    status: Status,
    vars: Dict<String, i64>,
    progress: Progress,
    mission: Mission,
    deck: FlightDeck,
    log: FlightLog,
    sprites: List<Sprite>,
    scene: Option<Shared<parent::world::Scene>>,
}

extend Frame {
    update publish(channel: i32, bytes: @[u8]) -> bool {
        match channel {
            STATUS => {
                let frame = { let Some(row) = packet::<Status>(bytes) else { return false; }; row };
                if frame.phase > REFIT || frame.boss > 5 || frame.choices.iter().any(|@id| id >= 64)
                {
                    return false;
                }
                self.status = frame;
            }
            PROGRESS => self.progress = { let Some(row) = packet::<Progress>(bytes) else { return false; }; row },
            MISSION => self.mission = { let Some(row) = packet::<Mission>(bytes) else { return false; }; row },
            FLIGHT => self.deck = { let Some(row) = packet::<FlightDeck>(bytes) else { return false; }; row },
            FLIGHT_LOG => self.log = { let Some(row) = packet::<FlightLog>(bytes) else { return false; }; row },
            SCENE if self.scene.is_none() && (1..=4096).contains(@bytes.len()) => {
                let Some(scene) = utf8(bytes)
                    .ok()
                    .and_then(parent::world::Scene::read)
                else {
                    return false;
                };
                self.scene = Some(Shared::new(scene));
            }
            SPRITES => {
                let Some(rows) = packets(bytes, MAX_SPRITES) else { return false; };
                self.sprites = rows;
            }
            _ => return false,
        }
        true
    }
}
