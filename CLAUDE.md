# Links, rechts, links!

Godot 4.6 (Forward+, GDScript) traffic-safety game. Godot binary: `~/godot/godot` (or `$GODOT`).

## Workflow

- Tests: `tools/run_tests.sh` (GUT, headless). Run before every commit.
- Look at changes with `tools/screenshot.sh OUT.png TIMES [WxH] [-- game args]`: offscreen on the
  real GPU, sound always off, nothing on the user's screen, fps in the log.
  `--demo=careless|careful|glance|straight` drives the player, `--mission=N`, `--place=x,z,yawdeg`
  and `--go` start anywhere, `--punish=<id>` fixes the punisher, `--traffic=0` empties the streets.
- The town without the game: `SCENE=res://tools/town_view.tscn tools/screenshot.sh OUT 5 --
  --cam=x,y,z,yawdeg,pitchdeg`.
- Every game run started by an agent is muted (`--audio-driver Dummy`, `--mute`); the user works on
  this machine.
- Commit to main, no attribution lines.

## Code

- `src/main.gd`: game flow (BRIEF, PLAY, DOOM, FLYING, LESSON, WIN), kerb tracking, errands.
  `manual = true` lets tests call `tick()`.
- `src/world/town_map.gd`: the town as data (roads, junctions, lots, hedges, bridge, errand spots)
  and every walkable-area question. `road.gd` is one street. `town.gd` builds the visible town from
  the map (MultiMesh batches); playground, bridge model, shop fronts, facades, beacon, pedestrians.
- `src/player/player.gd`: first-person walker without physics; `map.walk()` keeps it out of lots.
- `src/traffic/`: cars follow point paths; `traffic.gd` plans turns at junctions and reserves them.
- `src/game/`: missions (errands), look check, punisher, knockout, autopilot (`ROUTES`), puff, sfx.
- `src/ui/`: HUD (errand title, compass, kerb chips, Hauptstraße warning, cards, lesson banner).

## Conventions and gotchas

- yaw 0 looks north (-Z), positive yaw turns left; `look_dir() = (-sin yaw, 0, -cos yaw)`.
- Right-hand traffic: `road.lane_offset(dir, lane)`, lane 0 is the inner one. Hauptstraße along X at
  z = -62; residential streets 6 m wide. North (-Z) is the Hauptstraße, the square and the shop.
- Autopilot look spots must stand within `TownMap.CURB_ZONE` (1.3 m) of the kerb, or looks don't
  count. Looks turn 1.4 rad, never 90 degrees, so the swing never goes round the back.
- Kenney scales: road tiles x10 (10 m), buildings x10 with fronts facing -Z, cars x1.35 facing +Z,
  characters x1.9 (child) to x2.6 (adult). The elephant needs x0.0167 and yaw 90.
- Kenney colour maps are warmed; regenerate with `tools/warm_palettes.py` from `tools/palettes/`.
- Sounds come from `tools/make_sfx.py`; loop wavs get their loop mode in code.
