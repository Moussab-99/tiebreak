<div align="center">

<img src="media/banner.png" width="100%" alt="Tiebreak. Dead level. Someone has to break.">

# Tiebreak

**A 3D tennis game with real ball physics, eight star players and a training centre.**

For Linux and Windows. Play with a keyboard or a PS5 or Xbox controller.

![Godot 4.8](https://img.shields.io/badge/Godot-4.8-478cbf?style=for-the-badge&logo=godotengine&logoColor=white)
![Linux](https://img.shields.io/badge/Linux-ready-d6ee3c?style=for-the-badge&logo=linux&logoColor=black)
![Windows](https://img.shields.io/badge/Windows-untested-lightgrey?style=for-the-badge)

<img src="media/gameplay.webp" width="100%" alt="A rally on clay at night, then a slow-motion replay">

</div>

## Contents

- [About the game](#about-the-game)
- [Screenshots](#screenshots)
- [Run it on your computer](#run-it-on-your-computer)
- [Controls](#controls)
- [How to win points](#how-to-win-points)
- [How the project is organised](#how-the-project-is-organised)
- [Problems?](#problems)
- [Credits](#credits)

## About the game

- **Real ball physics.** Air drag, spin and the surface decide where the ball goes. Topspin dips and kicks, slice stays low.
- **Timing matters.** Hold a shot, aim, and let go as the ball reaches you.
- **Every shot in tennis:** flat, topspin, slice, lob, drop shot, volleys and smashes, four serves, and a quick block when you're in trouble.
- **Eight players with their own strengths:** Alcaraz's drop shot, Shelton's left-handed serve, Musetti's one-handed backhand and more.
- **Four levels:** Easy, Medium, Hard and Pro.
- **Eight courts:** hard, clay and grass by day, at sunset or at night, plus an indoor arena.
- **Training centre:** seven short lessons that teach every shot, and free practice.
- **Like on television:** player introductions, slow-motion replays, a live crowd and match statistics.

## Screenshots

| | |
|---|---|
| <img src="media/menu.jpg" alt="Main menu"> | <img src="media/choose-player.jpg" alt="Choosing players, level and court"> |
| <img src="media/clay-night.jpg" alt="A tiebreak begins, on clay at night"> | <img src="media/grass-sunset.jpg" alt="Grass court at sunset"> |
| <img src="media/replay.jpg" alt="Slow-motion replay of a serve"> | <img src="media/training.jpg" alt="Drop shot lesson in the training centre"> |

## Run it on your computer

You don't need to install a game engine. The first start downloads Godot (about 65 MB) into the game's folder and prepares the game, which takes a minute or so. After that it starts in seconds.

You need about 300 MB of free space and a graphics chip that supports Vulkan, as most from the last ten years do.

### Linux

```bash
# Ubuntu, Debian, Mint. Other systems: install the same three tools.
sudo apt install git curl unzip

git clone https://github.com/Moussab-99/tiebreak.git
cd tiebreak
./play.sh
```

### Windows 10 or 11

1. On this page, choose **Code**, then **Download ZIP**.
2. Unpack the whole folder.
3. Double-click **`play.bat`**.

If Windows says it doesn't know the program, choose **More info**, then **Run anyway**.

### In the Godot editor

Install [Godot 4.8](https://godotengine.org/download), choose **Import**, and open `project.godot`.

## Controls

| Action | Keyboard | PS5 | Xbox |
|---|---|---|---|
| Move, and aim while holding a shot | `W` `A` `S` `D` or arrows | Left stick | Left stick |
| Flat | `J` | ✕ | A |
| Topspin | `K` or `Space` | ○ | B |
| Slice | `L` | □ | X |
| Lob | `I` | △ | Y |
| Drop shot | `U` | R1 | RB |
| Sprint | `Shift` | L1 or R2 | LB or RT |
| Change camera | `C` | R3 | RS |
| Pause | `Esc` | Options | Menu |
| Full screen | `F11` | | |
| Graphics level | `F9` | | |

When you serve, flat, slice and topspin give a flat, slice and kick serve, and drop shot gives an underarm serve.

Keys go by their position, so AZERTY keyboards work too: the game shows the right letters. It also shows the buttons of whichever you used last, keyboard or controller.

**To connect a PS5 controller,** plug it in with a USB cable. For Bluetooth, hold **Create** and the **PS button** until the light flashes, then pick it in your computer's Bluetooth settings.

## How to win points

1. **Hold a shot early,** and **let go when the ring above your player meets the circle.**
2. **Aim while you hold.** Holding longer also gives more power.
3. **In trouble? Tap** a shot quickly to block the ball back safely.
4. **Pick the right shot:** topspin is the safe one, slice buys time, lob a player at the net, and play a drop shot when they stand far back.
5. **Watch the energy bars.** Sprinting tires you, and your opponent too.

New to the game? Choose **Training centre** and start with lesson 1.

## How the project is organised

```
play.sh, play.bat     start the game
project.godot         the Godot project
scripts/
  rules/              court sizes, ball physics, shots, scoring, players and courts
  players/            movement, controls, the computer opponent, animation, racket
  match/              matches, training, camera, replays
  stadium/            court, stands, crowd, sky and light
  interface/          menus and everything drawn over the court
  system/             settings, key bindings, graphics levels, sound
shaders/              court, net, clothes, crowd
assets/               player models, skies, font
tools/                Python scripts that made the models
tests/                automatic tests
docs/                 developer guide
```

To change something or run the tests, see the [developer guide](docs/DEVELOPER.md).

## Problems?

- **Slow or stuttering?** Plug in the charger if it's a laptop, and press `F9` to lower the graphics level.
- **It doesn't start?** Update your graphics driver, then try again.
- **The Windows launcher hasn't been tested yet.** If it doesn't work, use the Godot editor steps above.
- **macOS:** there's no launcher for it, and it hasn't been tried.

## Credits

- [Godot Engine](https://godotengine.org), MIT license
- Bodies, faces, hair and clothes made from [MakeHuman](https://static.makehumancommunity.org) and its community asset packs, CC0. The faces are generic, not likenesses.
- Skies from [Poly Haven](https://polyhaven.com), CC0: Kloofendal 48d Partly Cloudy and Belfast Sunset (pure sky)
- Font: Saira Semi Condensed, [SIL Open Font License](assets/font/OFL.txt)
- Some ideas for the stadium, the block shot and this page came from [Baseline Tennis](https://github.com/Thabetahmed/baseline-tennis). No code or files were taken from it.

Player ratings are estimates made up for this game. It is a fan project, not connected to or approved by the players named in it.
It also has no connection with *TIEBREAK: Official game of the ATP and WTA* by Big Ant Studios and Nacon.
