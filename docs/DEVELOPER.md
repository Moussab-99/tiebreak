# Developer guide

Tiebreak is written in GDScript on Godot 4.8. Almost everything is built in code; `main.tscn` only starts `scripts/main.gd`.
Run all commands from the project's folder. If `godot` isn't installed, use `./play.sh` in its place.

## Where to change things

| I want to... | Look at |
|---|---|
| change a player's abilities or kit, or the four levels | `scripts/rules/roster.gd` |
| change or add a court | `scripts/rules/courts.gd` |
| change speed, spin or timing of a shot | `scripts/rules/shots.gd` |
| change the lessons | `scripts/match/training.gd` |
| change how players move | the stroke tables at the top of `scripts/players/player_model.gd` |
| change how the computer plays | `scripts/players/ai.gd` |
| change stands, boards, staff, sky or light | `scripts/stadium/stadium.gd` |
| change keys and buttons | `scripts/system/controls.gd` |
| change the look of the menus | colours and `SLANT` in `scripts/interface/ui.gd`, then `logo.gd` and `backdrop.gd` |
| change the graphics levels | `scripts/system/quality.gd` |

Distances are in metres. The net is at z = 0, you play from +z and the opponent from -z.

## Tests

    # rules, physics and shots
    godot --headless --path . -s tests/run_tests.gd
    # a robot that plays through the menus with real key presses (ROBOT_PAD=1 before it uses a controller)
    godot --headless --fixed-fps 120 --path . -s tests/robot.gd -- lessons 900 0.04
    godot --headless --fixed-fps 120 --path . -s tests/robot.gd -- match 3000 0.07 1 0 1
    # quick taps come back as safe blocks
    godot --headless --fixed-fps 120 --path . -s tests/block.gd
    # every menu screen and its buttons
    godot --headless --path . -s tests/screens.gd
    # computer against computer: player, level, player, level, court, seconds
    godot --headless --fixed-fps 120 --path . -s tests/simulate.gd -- 0 2 1 2 0 1200

These open a window:

    # menus and pause with controller events
    godot --path . --disable-vsync -s tests/controller.gd
    # frame rate on every court
    godot --path . --disable-vsync -s tests/speed.gd
    # the banner of the front page
    godot --path . --disable-vsync --resolution 1600x500 -s tests/banner.gd -- media/banner.png
    # pictures of every screen
    godot --path . --disable-vsync -s tests/pictures.gd -- /some/folder

## Models

The finished models are in `assets/`, so this is only needed to change how people look.
Both scripts need Python with numpy and pillow, and MakeHuman's data files.

    python tools/build_players.py <makehuman data folder> .    # the eight players
    python tools/build_people.py <makehuman data folder> .     # spectators, ball kids, line judges, umpire

## Settings

Saved in `~/.local/share/godot/app_userdata/Tiebreak/settings.cfg` on Linux and
`%APPDATA%\Godot\app_userdata\Tiebreak\settings.cfg` on Windows. Delete the file to start fresh.
