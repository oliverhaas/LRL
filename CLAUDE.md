# LRL

"LRL" is short for "Links, rechts, links!". The texts in the game are German; an English version is
possible later.

Godot 4.6 (Forward+, GDScript) traffic-safety game. Godot binary: `~/godot/godot` (or `$GODOT`).

## Workflow

- Tests: `tools/run_tests.sh` (GUT, headless). Run before every commit.
- Look at changes with `tools/screenshot.sh OUT.png TIMES [WxH] [-- game args]`: offscreen on the
  real GPU, sound always off, nothing on the user's screen, fps in the log.
  `--demo=careless|careful|glance|straight|hasty|impatient|dodge` drives the player (hasty: careful,
  but goes at green without looking; impatient: looks at every kerb, never waits; dodge: steps out
  without looking and back just in time), `--mission=N`,
  `--place=x,z,yawdeg` and `--go` start anywhere, `--punish=<id>` fixes the punisher,
  `--traffic=0` empties the streets, `--graphics=low|medium|high` sets the level (screenshots and
  tests are on high otherwise), `--bench` also prints the frame rate at full load. Trust that one: in
  an offscreen run the card idles at a low clock, and the gpu ms of single frames come out too high.
- The town without the game: `SCENE=res://tools/town_view.tscn tools/screenshot.sh OUT 5 --
  --cam=x,y,z,yawdeg,pitchdeg` (pitch -89.5 for straight down, -90 renders nothing); `--bikes=x,z`
  puts a town bike and a racing bike there,
  `--fleet=x,z` every vehicle, `--people=x,z` everybody, `--oddities=x,z` the elephant, the
  steamroller and the snail. Several views in one run: `--cam="a;b;c"` (OUT_1, OUT_2,
  ...). `--costs` holds the first view and prints the frame time without each part of
  the town (`--costs=plants,shadow` only those).
- Every game run started by an agent is muted (`--audio-driver Dummy`, `--mute`); the user works on
  this machine.
- Commit to main, no attribution lines.
- `tools/export.sh` builds `build/LRL-windows.zip` and `build/LRL-linux.tar.gz` (with
  `tools/liesmich.txt` and the licences). For a release: raise the version in `project.godot` and
  `export_presets.cfg`, build, start the Linux build, `gh release create`. The Windows build runs in
  the wine of Steam's Proton, not in the system's wine 9 (it crashes with any Godot 4.6 program).

## Code

- `src/main.gd`: game flow (BRIEF, PLAY, DOOM, FLYING, LESSON, WIN), kerb tracking, errands.
  `manual = true` lets tests call `tick()`. A mistake on a street sets `_threat`; `_threat_due()`
  summons the punisher when the child is about to reach its lane (or is past it, or stalls). In
  DOOM the punisher is out and the child still walks; `punisher.missed` goes back to PLAY.
- `src/world/town_map.gd`: the town as data (roads, junctions, lots, hedges, bridge, errand spots)
  and every walkable-area question. `road.gd` is one street. `town.gd` builds the visible town from
  the map (MultiMesh batches); playground, bridge model, shop fronts, facades, beacon, pedestrians.
  `ball.gd` is Mats's ball: kicked on `_go()` of an errand with `"ball": true`, rolls along
  `Ball.PATH`, lies at `Ball.REST`; a goal with `"ball": true` waits for it to lie there and picks
  it up (it then rides on the camera). `pedestrians.gd` walks people along `map.walkways()`; they
  step round `player` and wait where `halt` says (main: in front of the driveway while a car backs
  out). The park behind the school row (`TownMap.PARK`) holds the Radweg (`map.radweg`, a Road of
  Kind BIKE, last in `map.roads`, level with the paths: vehicles ride at `road.surface()`), gravel
  paths, the pond (`TownMap.POND`) and benches; `pond.gd` is its water, stones and reeds and owns `ducks.gd`,
  whose `feed(p)` runs on a goal with `"ducks": true`. `bike.gd` is a bicycle with a rider from simple shapes. The Spielstraße
  (`map.play_street`, a Road of Kind PLAY, just before the Radweg in `map.roads`) is level with its
  sides and ramps down at its ends: no kerb, no junction, no ordinary traffic, and `main` does not
  treat it as a street to cross. `bubbles.gd` is Emma with her soap bubbles there (`catch(p)` on a
  goal with `"bubbles": n`); she stands in `map.people`, circles that walkers go round.
  `chalk.gd` draws the chalk pictures on it.
- The look of the town (`src/world/`): `ground.gd` is one mesh for all ground, its shader picks the
  surface (asphalt, paving, grass, gravel, sand) and draws joints in world space. `facades.gd` puts
  the Kenney houses through `facade.gdshader` (plaster, roof tiles, glass) by palette cell, and
  collapses their bush balls; `_planters()` in `town.gd` sets real bushes there. `foliage.gd` makes
  trees, bushes and hedges from leaf cards, `grass.gd` the blades near the player (`clear(rect)`
  keeps a place bare). `shapes.gd` builds bevelled boxes, tubes and turned shapes into one mesh;
  `fences.gd`, `furniture.gd`, `shopfront.gd`, `playground.gd`, `school.gd`, `beacon.gd`,
  `fountain_jets.gd` and `ducks.gd` (`Shapes.loft`) use it.
  The pond's mirror is a second camera under the water that looks up through the ground: ground and
  water meshes must be on layer `Pond.UNMIRRORED`, or the mirror sees only their undersides
  (`--mirror` in the town view shows its picture). `countryside.gd` is what lies beyond the town, `sky.gd` the sky, light and clouds.
  `bodywork.gd` (`Bodywork.dress`, vehicle.gdshader) paints the Kenney vehicles: palette cells say what
  is glass, tyre or paint, number plates come from `plates.png`. `folk.gd` does the same for people
  (folk.gdshader draws the faces, which blink): `Folk.child("kind"|"paul"|"mats"|"emma")` has clothes
  of its own (`LOOKS`), `Folk.adult(model, variant)` other colours per variant; never load a
  character's .glb directly. `Facades.stock(n)` puts goods behind shop windows, `Facades.panes(n)` finds the panes
  (the school's paper pictures).
  `Facades.bare(...)` finds wall without windows or doors (it looks from above the plinth):
  `_climbers()` puts a trellis with a climbing rose (`Foliage` kind "kletterrose") there;
  its blossoms are modelled (`Part.rose`, petal.gdshader), because small flowers on a card turn to
  noise. `sway.gdshaderinc` is the wind for all plants. `_gate()` is the
  arch with a name at home, Oma's and Paul's, `_garden_path()` leads from it to the door.
  `Signs.street_names` and `Signs.posters` make the name signs and the column's posters.
- Textures in `assets/textures/` are made by `tools/make_textures.py`, the clouds by
  `tools/make_sky.gd`. Nothing there is downloaded.
- `src/player/player.gd`: first-person walker without physics; `map.walk()` keeps it out of lots.
  `force_look_at(node, height)` turns the head to a node (null lets go); walking still works.
- `src/traffic/`: cars follow point paths; `traffic.gd` plans turns at junctions and reserves them.
  `signals.gd` runs the zebra crossing and the pedestrian light on the Schulstraße: it gives cars a
  stop gap (same terms as the gap to the car in front) and builds the light. `ausparker.gd` is
  Paul's dad backing out of `TownMap.DRIVEWAY` on an errand with `"ausparken": true`; while it backs
  it sits in `traffic.blockers` (cars keep their distance), then `traffic.adopt()` takes it over.
  `raser.gd` is the car that runs the red on an errand with `"raser": d`: `arm()` sets
  `traffic.quiet_lane` (no new cars in that lane) and clears it, `signals.hold` keeps the cars'
  green until the lane is empty, at amber it comes via `traffic.send()` as a `reckless` car (stop
  gaps ignore it), and `vanish()` puffs it away. `signals.changed` fires on every light change.
  Cars blink before turns: `add_point(..., turn)` marks the turn points (+1 right, -1 left),
  `car.blink` is the blinker on. `car.distance_to(road, s)` is how far a car drives until it crosses
  the line across `road` at `s` (INF if never); `traffic.crossing_soon()` is the nearest such car.
  `abbieger.gd` is the car that turns into the side street of an errand with `"abbieger": street`:
  when the child comes near the corner, `traffic.send_turning()` sends it along the Schulstraße
  from beyond the side street, paced to be there 5 s after the child reaches the kerb;
  `danger(road, p)` dooms a child who steps out while it comes, and `route(p)` is the curve round
  the corner that the punisher takes instead (`punisher.spawn(..., route)`).
  `anlieger.gd` is the resident who drives through the Spielstraße at walking pace on an errand
  with `"spielstrasse": true`, each time the child has caught `Anlieger.AFTER` bubbles; it is a
  `traffic.send_route()` car with a hand-made path, and afterwards ordinary traffic. `danger(p)`
  dooms a child on the carriageway when it is close; the steamroller or snail (`oddities.gd`)
  takes its `route(p)`.
  Cyclists are Cars too (`setup_bike`, `car.bike`, a bell for a horn, a smaller `caution`); traffic
  spawns them at both ends of the Radweg and `bike_coming(p, dist)` answers the autopilot's
  `"radweg"` wait. The punisher's `RADWEG` list is the bike race (`abreast` riders per row).
  `signs.gd` (in `src/world/`) draws road signs and the little light man into images.
- `src/game/`: missions (errands), look check, punisher, knockout, autopilot (`ROUTES`), puff, sfx.
  The punisher appears `Punisher.near(e)` away (its nose), in `Punisher.lane_of(road, side)` or a
  given lane, drives straight (or along a route) without homing, and tests the child against the
  model's extents: `hit` or `missed`. It never appears in view: `punisher.eyes` is the player,
  `seen(e, base, dir)` tests its `size(e)` box with `Player.sees(Player.box(...))` (camera frustum,
  houses are no cover). `main._threat_due` tries the missed side, then the other, each at
  `Punisher.dists(e)`, and waits while all are seen; `_summon_hidden` does the same for a route
  (`_cut` shortens it) or comes from behind. `_hide_crowd` pushes a herd's crowd out of view.
  `traffic.make_way(p, reach, eyes, in_way)` removes unseen cars and returns the seen ones in the
  way; `main._sweep_on` puffs each when `punisher.reaches` it, the rest at the hit. `_cause.came`
  is the side it came from (`side` is the side not checked). Knockout: the eyes ride with the body
  and glance back at the punisher, then pull out; slow motion only from the hit on. The body gets
  dizzy eyes (folk.gdshader) and stars that circle above its head bone.
  When the punisher comes across the street (driveway), the wide shot looks along the street.
  `elephant.gd` and `oddities.gd` (steamroller, snail) are built from `Shapes` in parts, nose to +Z,
  real size: the punisher moves them with `Elephant.walk(phase, k)` and `Oddities.roll(metres)`.
  Their meshes are static; `warm()` builds them at the start, or the first one drops frames.
  `Elephant.skin(rough)` is the hide material, `Elephant.soft(rows, steps)` smooths loft sections.
  Autopilot `{"wait": "zebra"|"green"|"driveway"|"raser"|"radweg"|"abbieger"}` steps stand still until
  `autopilot.check` says go; tests that drive careful routes over the Schulstraße set
  `check = game._may_cross`. A `"near"` on a `"to"` step sets how close counts (default 0.4 m).
  `{"chase": "bubbles", "aside": true}` runs where `autopilot.target` (`game._chase`) says until
  `check` says enough; tests that drive the bubbles errand set `target = game._chase` too.
- `src/ui/`: HUD (errand title, compass, kerb chips, Hauptstraße warning, cards, lesson banner).
  `menu.gd` is the pause menu (Esc, P, Start), it pauses the tree and also handles M and F11.
- `src/util/graphics.gd` (`Graphics.LEVELS`): a node with a cheaper way to look joins the group
  "graphics" and has `set_graphics(settings)`. "auto" goes a level down after two slow windows of
  2 s. `settings.gd` keeps the choices in `user://settings.cfg`, but not in headless or `--shots` runs.

## Conventions and gotchas

- `map.people` circles keep the child away from people who stand: a radius below about 1.1 lets a
  head fill the whole view. `Anlieger.edge` keeps clear of Emma's circle.
- `hud.hint(text, sec)` can be called every frame to hold a hint; it fades in its last `HINT_FADE`.
- Normals of a squashed shape need the inverse transpose of its basis (see `Shapes._corner_quad`).
- `Foliage`: all details of a plant cell share one `custom_aabb`. The visibility range is measured to
  its middle, so different bounds make the plants vanish for a frame. No range margins either.
  `keep_clear(boxes)` drops trees that reach into houses.
- While the town is being built, remove a rejected model with `free()`, not `queue_free()`: later
  steps go through the children.
- In shaders, clamp colours before `pow` (`max(c, 0.0)`): MSAA extrapolates vertex colours below 0 on
  thin blades, and the NaN glows white.
- yaw 0 looks north (-Z), positive yaw turns left; `look_dir() = (-sin yaw, 0, -cos yaw)`.
- Right-hand traffic: `road.lane_offset(dir, lane)`, lane 0 is the inner one; along X, eastbound
  (+1) drives in the +Z half. Hauptstraße along X at z = -62; residential streets 6 m wide;
  Schulstraße (`map.collector`, Kind COLLECTOR) along X at z = 124, 7.5 m, with
  `TownMap.CROSSINGS` (zebra x = 30, ampel x = -30). North (-Z) is the Hauptstraße, the square and
  the shop; south is the Schulstraße with the ice-cream parlour, the school and Oma.
- Parked cars (`TownMap.PARKING`, on the Birkenweg): their inner edge is `park_edge(road)` from the
  centre. `map.peeking(p)` is the strip at their edge that counts as kerb, not street;
  `map.sight_blocked(p)` behind them resets the look check; `map.in_parked_row(p)` caps the walking
  speed.
- New `class_name` scripts need `~/godot/godot --headless --path . --editor --quit` once before
  headless runs find them.
- A wait step with `"relook": across` looks left, right, left again when the wait took longer than
  `Autopilot.RELOOK_SEC`; use it where traffic does not stop for the child (the Radweg), or the
  looks go stale (LookCheck.FRESH_SEC) before it goes.
- Autopilot look spots must stand within `TownMap.CURB_ZONE` (1.3 m) of the kerb, or looks don't
  count. Looks turn 1.4 rad, never 90 degrees, so the swing never goes round the back. If the
  route arrives at a kerb facing away from the street, add `{"yaw": across, "sec": 1.2}` before
  the `{"look": across}`: the look swing starts from the current yaw.
- Kenney scales: road tiles x10 (10 m), buildings x10 with fronts facing -Z, cars x1.35 facing +Z,
  characters x1.9 (child) to x2.6 (adult).
- Kenney colour maps are warmed; regenerate with `tools/warm_palettes.py` from `tools/palettes/`.
- Sounds come from `tools/make_sfx.py`; loop wavs get their loop mode in code.
- A knockout's `_cause` holds `from` (where the retry starts) and `across` (the way it faces);
  `face` overrides the facing when that is not across a street (the driveway).
