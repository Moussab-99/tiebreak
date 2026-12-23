# Tennis

A 3D tennis game for Linux, made with Godot 4.8. Pick a professional, an opponent
and a level, or learn the shots in the training centre.

Play: open **Tennis** from the app menu, or run `godot --path .`

## Where to change things

- `scripts/roster.gd`: players, their ratings and style, and the four opponent levels
- `scripts/courts.gd`: courts, their colours, bounce and grip
- `scripts/shots.gd`: speed, spin and height of every shot, and the timing windows
- `scripts/training.gd`: the lessons

Player ratings are estimates made up for this game. Real players' names are used
for private play only; publishing the game would need their permission.

## Tests

    godot --headless --path . -s tests/run_tests.gd
    # a robot that plays through the menus with real key presses
    godot --headless --fixed-fps 120 --path . -s tests/robot.gd -- lessons 900 0.04
    godot --headless --fixed-fps 120 --path . -s tests/robot.gd -- match 3000 0.07 1 0 1
    # computer against computer: player, level, player, level, court, seconds
    godot --headless --fixed-fps 120 --path . -s tests/simulate.gd -- 0 2 1 2 0 1200
    # frame rate on every court, and pictures of every screen (these open a window)
    godot --path . -s tests/speed.gd
    godot --path . -s tests/pictures.gd -- /some/folder
