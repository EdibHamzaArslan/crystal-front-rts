# Crystal Front

A small, original real-time strategy game made with Godot 4 (3D low-poly):
build a base, harvest crystal ore, train an army and destroy the enemy base.
Pick one of two factions (Azure Coalition or Crimson Front) and play a full match against the computer.

![A battle in the middle of the map](assets/screenshot.png)

## Install Godot

You need Godot 4.8 (standard build, not .NET). Download it from https://godotengine.org/download
and put the `godot` program on your PATH (or use its full path in the commands below).

## Play

```
godot --headless --path . --import          # first time only: imports the assets
godot --path .                              # starts the game at the main menu
```

You can also open the folder in the Godot editor and press F5.

## Controls

| Input | Action |
| --- | --- |
| WASD / arrow keys / mouse at the screen edge / middle-mouse drag | Move the camera |
| Mouse wheel | Zoom |
| Left click / left drag | Select a unit or building / box select |
| Shift + left click or drag | Add to the selection |
| Right click | Order: move, attack, harvest (on selected units) |
| X | Stop |
| Esc | Cancel building placement, otherwise open the pause menu |
| F9 | Save a playtest report (screenshot + game state) to `reports/` for bug reports |
| Click on the minimap | Jump the camera there |

## Run the tests

```
godot --headless --path . tests/test_runner.tscn
godot --headless --path . tests/test_runner.tscn -- --only=test_combat
```

The last line is `PASSED n` (exit code 0) or `FAILED n: <names>` (exit code 1).
The full suite takes about 3 minutes.

## Performance

`godot --path . -- --bench` loads a match, puts 75 tanks, soldiers and rocket soldiers on each side
(150 units) in the middle of the map and orders them to fight. It measures the real frame rate for 20 s
after a 3 s warm-up and prints `BENCH avg_fps=<n> min_fps=<n> units=<n>`. The computer opponent is switched off for this test.
Add `--vsync` to leave vsync on (the default for the bench is off, to show the headroom).

Result on the dev machine (NVIDIA GeForce RTX 4070 Laptop GPU, Linux, Vulkan Forward+, window 1920x1080):

| Run | avg_fps | min_fps | units |
| --- | --- | --- | --- |
| vsync off | 358 | 52 | 150 |
| vsync on (120 Hz display) | 119 | 57 | 150 |

The target is an average of 60 FPS or more. `min_fps` is the slowest single frame (probably short spikes when
units die), not a sustained rate. No performance fixes were needed.

## Export a build

Install the export templates once: in the Godot editor open *Editor > Manage Export Templates* and download them,
or download `Godot_v4.8-stable_export_templates.tpz` from the Godot releases page and unzip its `templates/`
folder into `~/.local/share/godot/export_templates/4.8.stable/`.

```
godot --headless --path . --export-release "Linux" export/crystal-front.x86_64
godot --headless --path . --export-release "Windows Desktop" export/crystal-front.exe
```

The presets are in `export_presets.cfg`; builds go to `export/` (git-ignored).
The Windows preset is defined but only the Linux build has been run.

## Playtest reports

Press F9 in a match to save a report (screenshot and game state) to `reports/`.
To browse them, run `python3 tools/reports.py` and open http://localhost:8765.
Write a note and a label on each report, then ask Claude to "read the new reports".

## Playtest checklist

`docs/PLAYTEST.md` lists the manual checks to run before calling a build done.
The game design is in `docs/superpowers/specs/`.

## Credits

All assets are original (CC0). See `CREDITS.md`.
