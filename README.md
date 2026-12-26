# LRL

**L**inks, **r**echts, **l**inks: left, right, left. The game is in German for now.

A funny traffic-safety game for children, made in Godot 4.6. You are a child in a small German town
and run errands: rolls from the bakery, the playground, Mats's ball that rolls over the street,
soap bubbles with Emma in the Spielstraße, sweets from the candy shop on the square, a present for Paul (whose dad backs out of the driveway),
candles from the kiosk at the corner (where cars blink and turn in), an ice cream across the
Schulstraße, a visit to Oma, Lena's gym bag to the school, bread for the
ducks in the park behind the school (over the Radweg), a letter to the mailbox and home again. At every kerb of the quiet side streets you have to look left, right and
left again. The Schulstraße you cross only at the zebra crossing (after the cars have stopped) or
at the pedestrian light (on green, and only after every car has stopped). Between parked cars you
first walk out to their edge, because behind them nobody sees anything. A car that blinks can
turn into your street: wait until it is round the corner. In the Spielstraße you can play on the
street, but when a car comes you go to the edge and let it pass. At the Radweg in the park
you look too: bikes are quiet and fast. The big Hauptstraße you
never cross on foot: there is a footbridge. Step onto the road without looking and something absurd
comes from where you are not looking, just a few metres away and never in your view (a garbage
truck, the fire brigade, an elephant ...), and knocks you over, unless you jump back in time. The
camera pulls out of your eyes into a view from above, an arrow marks the side you missed, and a
banner says what went wrong.

## Play

Download the game for Windows or Linux from the
[releases](https://github.com/oliverhaas/LRL/releases/latest), unpack it and start `LRL.exe` or
`LRL.x86_64`. It needs a graphics card that can do Vulkan. The program is not signed, so Windows
warns before the first start: "Weitere Informationen", then "Trotzdem ausführen". The first start
takes a little longer.

From the source you need [Godot 4.6](https://godotengine.org) at `~/godot/godot` or in `$GODOT`:

    tools/play.sh            # extra arguments go to the game, e.g. tools/play.sh --mute

| Action | Keyboard and mouse | Gamepad |
| --- | --- | --- |
| Walk | W A S D, Up/Down | left stick |
| Look around | mouse, Left/Right or Q/E | right stick |
| Run | Shift | shoulder buttons |
| Go on (cards) | Enter, Space or click | A |
| Pause and menu | Esc or P | Start |
| Sound on/off | M | |
| Fullscreen | F11 | |

The menu has the graphics levels Niedrig, Mittel and Hoch. Automatisch picks one for your graphics
card and goes down while the game stutters.

Game arguments (after `--`): `--mute`, `--graphics=low|medium|high|auto`, `--traffic=0`, `--punish=<id>` to always get one punisher
(`muellauto`, `feuerwehr`, `paketauto`, `elefant`, `traktor`, `rennauto`, `krankenwagen`; on the
Hauptstraße `herde`, `konvoi`, `blaulicht`; on the Radweg `radrennen`; in the Spielstraße
`dampfwalze`, `schnecke`), `--mission=1..13` to start
at an errand,
`--place=x,z,yawdeg` to start somewhere else, `--go` to skip the errand card,
`--demo=careless|careful|glance|straight|hasty|impatient|dodge` to let the autopilot walk.

## Develop

    tools/run_tests.sh                                   # GUT tests, headless
    tools/screenshot.sh shots/a.png 3,6 -- --demo=careless --punish=elefant

    tools/export.sh                                      # Windows and Linux builds in build/

Screenshots render offscreen on the GPU with the sound off and print fps and frame times. The town
alone, from any camera: `SCENE=res://tools/town_view.tscn tools/screenshot.sh shots/t.png 5 --
--cam=x,y,z,yawdeg,pitchdeg`. See [CLAUDE.md](CLAUDE.md) for the
layout of the code and [docs/design.md](docs/design.md) for the game design.
