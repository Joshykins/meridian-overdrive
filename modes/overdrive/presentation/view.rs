//! Consumer of the versioned records in src/protocol.
use super::protocol::*;
use std::sync::Arc;

#[derive(Default)]
pub(crate) struct Frame {
    pub status: Status,
    pub progress: Progress,
    pub mission: Mission,
    pub deck: FlightDeck,
    pub log: FlightLog,
    pub sprites: Vec<Sprite>,
    pub(super) scene: Option<Arc<super::world::Scene>>,
}

impl crate::ui::canvas::Presentation for Frame {
    fn publish(&mut self, channel: i32, bytes: &[u8]) -> bool {
        macro_rules! record {
            ($kind:ty) => {{
                let Ok(value) = bytemuck::try_pod_read_unaligned::<$kind>(bytes) else {
                    return false;
                };
                value
            }};
        }
        match channel {
            STATUS => {
                let frame = record!(Status);
                if frame.phase > REFIT || frame.boss > 5 || frame.choices.iter().any(|&id| id >= 64)
                {
                    return false;
                }
                self.status = frame;
            }
            PROGRESS => self.progress = record!(Progress),
            MISSION => self.mission = record!(Mission),
            FLIGHT => self.deck = record!(FlightDeck),
            FLIGHT_LOG => self.log = record!(FlightLog),
            SCENE if self.scene.is_none() && (1..=4096).contains(&bytes.len()) => {
                let Some(scene) = std::str::from_utf8(bytes)
                    .ok()
                    .and_then(super::world::Scene::read)
                else {
                    return false;
                };
                self.scene = Some(Arc::new(scene));
            }
            SPRITES => {
                let stride = size_of::<Sprite>();
                if bytes.len() > MAX_SPRITES * stride || !bytes.len().is_multiple_of(stride) {
                    return false;
                }
                self.sprites.clear();
                self.sprites.extend(
                    bytes
                        .chunks_exact(stride)
                        .map(bytemuck::pod_read_unaligned::<Sprite>),
                );
            }
            _ => return false,
        }
        true
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ui::canvas::Presentation;

    #[test]
    fn invalid_frames_leave_last_good_view_intact() {
        let mut frame = Frame::default();
        let good = Status {
            score: 42,
            ..Default::default()
        };
        assert!(frame.publish(STATUS, bytemuck::bytes_of(&good)));
        let invalid = Status {
            choices: [255; 3],
            ..Default::default()
        };
        assert!(!frame.publish(STATUS, bytemuck::bytes_of(&invalid)));
        assert!(!frame.publish(STATUS, &[]));
        assert!(!frame.publish(SCENE, &[255]));
        assert!(!frame.publish(SPRITES, &[0; 3]));
        assert!(!frame.publish(SPRITES, &vec![0; size_of::<Sprite>() * (MAX_SPRITES + 1)]));
        assert_eq!(frame.status, good);
    }
}
