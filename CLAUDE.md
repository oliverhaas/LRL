# Links, rechts, links!

Godot 4.6 (Forward+, GDScript) traffic-safety game. Godot binary: `~/godot/godot` (or `$GODOT`).

## Workflow

- Tests: `tools/run_tests.sh` (GUT, headless). Run before every commit.
- Look at changes with `tools/screenshot.sh OUT.png TIMES [WxH] [-- game args]`: offscreen on the
  real GPU, sound always off, nothing on the user's screen. `--demo=careless|careful|glance` drives
  the player, `--punish=<id>` fixes the punisher, `--traffic=0` empties the street.
- Every game run started by an agent is muted (`--audio-driver Dummy`, `--mute`); the user works on
  this machine.
- Commit to main, no attribution lines.

## Code

- `src/main.gd`: game flow (PLAY, DOOM, FLYING, LESSON, WIN). `manual = true` lets tests call `tick()`.
- `src/world/`: street layout (`street.gd` holds all the dimensions and walkable-area helpers),
  candy shop, sky and light, pedestrians.
- `src/player/player.gd`: first-person walker without physics; obstacles are circles.
- `src/traffic/`: cars and lanes. `src/game/`: look check, punisher, knockout, autopilot, puff, sfx.
- `src/ui/`: HUD (curb chips, comic word, win card, lesson banner).

## Conventions and gotchas

- yaw 0 looks north (-Z), positive yaw turns left; `look_dir() = (-sin yaw, 0, -cos yaw)`.
- The player starts south (z > 0) and crosses north; the south lane (z = +1.7) drives east (+X),
  so it comes from the player's left.
- Kenney scales: road tiles x10 (10 m), buildings x10 with fronts facing -Z, cars x1.35 facing +Z,
  characters x1.9 (child) to x2.6 (adult). The elephant needs x0.0167 and yaw 90.
- Kenney colour maps are warmed; regenerate with `tools/warm_palettes.py` from `tools/palettes/`.
- Sounds come from `tools/make_sfx.py`; loop wavs get their loop mode in code.
