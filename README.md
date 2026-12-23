# Tennis

A 3D tennis game for Linux, made with Godot 4.8.

- Play: open **Tennis** from the app menu, or run `godot --path .`
- Tests: `godot --headless --path . -s tests/run_tests.gd`
- Robot player: `godot --headless --fixed-fps 120 --path . -s tests/playtest.gd -- 120 0`
  (seconds to play, then how early (-) or late (+) it releases, in seconds)

Tuning values are at the top of `scripts/player.gd` (running, reach, charge time)
and `scripts/shots.gd` (shot speed and spin, timing windows).
