# Links, rechts, links!

A funny traffic-safety game for children, made in Godot 4.6. You are a child in a small toy city
and want to cross the street to the candy shop. At the curb you have to look left, right and left
again. Step onto the road without looking and something absurd appears out of thin air on the side
you did not check (a garbage truck, the fire brigade, an elephant ...) and knocks you over. The
camera pulls out of your eyes into a view from above, an arrow marks the side you missed, and a
banner says what went wrong.

## Play

    tools/play.sh            # extra arguments go to the game, e.g. tools/play.sh --mute

| Action | Keyboard and mouse | Gamepad |
| --- | --- | --- |
| Walk | W A S D, Up/Down | left stick |
| Look around | mouse (click into the window first), Left/Right or Q/E | right stick |
| Run | Shift | shoulder buttons |
| Again (after a card) | Enter or Space | A |
| Release the mouse | Esc or P | Start |
| Sound on/off | M | |
| Fullscreen | F11 | |

Game arguments (after `--`): `--mute`, `--traffic=0`, `--punish=<id>` to always get one punisher
(`muellauto`, `feuerwehr`, `paketauto`, `elefant`, `traktor`, `rennauto`, `krankenwagen`),
`--demo=careless|careful|glance` to let the autopilot walk.

## Develop

    tools/run_tests.sh                                   # GUT tests, headless
    tools/screenshot.sh shots/a.png 3,6 -- --demo=careless --punish=elefant

Screenshots render offscreen on the GPU with the sound off. See [CLAUDE.md](CLAUDE.md) for the
layout of the code and [docs/design.md](docs/design.md) for the game design.
