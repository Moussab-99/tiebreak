# Tennis

A 3D tennis game for Linux, made with Godot 4.8. Pick a professional, an opponent
and a level, or learn the shots in the training centre.

<p>
<img src="media/menu.jpg" width="49%" alt="Main menu">
<img src="media/clay.jpg" width="49%" alt="Clay court">
<img src="media/night.jpg" width="49%" alt="Night match">
<img src="media/grass.jpg" width="49%" alt="Grass at sunset">
</p>

- Eight players with their own strengths, four levels, eight courts by day, sunset, night and indoors
- Every shot: flat, topspin, slice, lob, drop, volleys, smashes and four serves, plus a quick tap to block
- A training centre with seven lessons, slow-motion replays, and keyboard or controller

Play: open **Tennis** from the app menu, or run `godot --path .`
Use the keyboard or a controller. The game shows the buttons of whichever you used last.

## Where to change things

- `scripts/roster.gd`: players, their ratings and style, and the four opponent levels
- `scripts/courts.gd`: courts, their colours, bounce and grip
- `scripts/stadium.gd`: stands, boards, staff, sky and light
- `scripts/quality.gd`: the graphics levels
- `scripts/shots.gd`: speed, spin and height of every shot, and the timing windows
- `scripts/training.gd`: the lessons
- `scripts/player_model.gd`: how the players move; the stroke tables are at the top
- `tools/build_players.py`: rebuilds the player models in `assets/players` (body, face, hair, kit).
  Needs MakeHuman's data files, numpy and pillow. Not needed to play.

Player ratings are estimates made up for this game. Real players' names are used
for private play only; publishing the game would need their permission.

`tools/build_people.py` makes the spectators and court staff in the same way.

The bodies, faces, hair and clothes are built from MakeHuman and its community asset
packs, released as CC0 (free for any use). The faces are generic, not likenesses.
The skies are from Poly Haven (CC0): Kloofendal 48d Partly Cloudy and Belfast Sunset, pure sky versions.
The font is Saira Semi Condensed, under the SIL Open Font License (`assets/font/OFL.txt`).
Some ideas for the stadium and the block shot came from the game Baseline Tennis; no code or files were taken from it.

Settings and last choices are kept in `~/.local/share/godot/app_userdata/Tennis/settings.cfg`.

## Tests

    godot --headless --path . -s tests/run_tests.gd
    # a robot that plays through the menus with real key presses
    godot --headless --fixed-fps 120 --path . -s tests/robot.gd -- lessons 900 0.04
    godot --headless --fixed-fps 120 --path . -s tests/robot.gd -- match 3000 0.07 1 0 1
    # computer against computer: player, level, player, level, court, seconds
    godot --headless --fixed-fps 120 --path . -s tests/simulate.gd -- 0 2 1 2 0 1200
    # quick taps come back as safe blocks
    godot --headless --fixed-fps 120 --path . -s tests/block.gd
    # every menu screen and its buttons
    godot --headless --path . -s tests/screens.gd
    # menus and pause with controller events; add ROBOT_PAD=1 before robot.gd to play with one
    godot --path . --disable-vsync -s tests/controller.gd
    # frame rate on every court, and pictures of every screen (these open a window)
    godot --path . --disable-vsync -s tests/speed.gd
    godot --path . --disable-vsync -s tests/pictures.gd -- /some/folder
