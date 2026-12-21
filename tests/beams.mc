// Isolate one deck lance followed by Resolute's three-lane broadside.
// Only the initial phase and cooldowns are staged. Use live targeting,
// movement, ordnance and collision throughout the recording.
extend Sortie {
    update beam_demo() {
        self.b.stage = 3;
        self.foes[0].hp = self.foes[0].max / 4;
        for (j, e) in self.foes.iter_mut().enumerate() {
            e.cd = match j { 0 => 76, 1 => 42, _ => 180 };
        }
    }
}
