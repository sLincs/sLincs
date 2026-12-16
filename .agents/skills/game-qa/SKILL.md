---
name: game-qa
description: Find, reproduce and prevent game bugs. Covers seeded repro steps, AI-vs-AI smoke runs, headless rule tests, screenshots and frame captures of the running game (also on headless Cloud machines), playtest scripts and bug reports. Use for bug hunts, "it looks wrong" reports, playtests and before showing a build.
---
# Game QA

## Reproduce

- Capture the exact state: commit or build, map, party, seed, turn number, last inputs and settings. A bug without a seed is a guess.
- Shrink it to the smallest map, fewest units and fewest turns. Turn the repro into a failing headless test before fixing it.
- Rules bugs (wrong numbers, illegal moves) get unit tests. Presentation bugs (animation, camera, UI) get frame captures from before and after the fix.

## Automated layers

1. Rule tests: deterministic, table-driven, with edge cases (minimum, maximum, first invalid value, ties).
2. Content validation: every data table and map passes schema and reference checks.
3. Smoke runs: AI vs AI on every map until a result line, under a turn limit. Fail on any `SCRIPT ERROR` or `ERROR:` line.
4. Soak runs: many seeds (for example 200) to find crashes, stalemates and outlier battle lengths. If the game has no randomness yet, repeated runs are identical, so vary maps, rosters and starting positions instead.
5. Replays: record a battle's seed and inputs with its turn-by-turn results as a fixture. Replaying it after a change shows exactly which turn diverged. Update a fixture only when the change was intended.

## See the game without a screen

Headless Godot renders nothing. Use a virtual display, the Compatibility renderer and Movie Maker mode to write real frames:

```bash
GODOT="$(./scripts/get-godot.sh)"   # or the project's own engine path
shots="$(mktemp -d /tmp/shots.XXXXXX)"
Xvfb :97 -screen 0 1600x900x24 & xvfb=$!
DISPLAY=:97 LIBGL_ALWAYS_SOFTWARE=1 "$GODOT" --path game --rendering-method gl_compatibility \
  --write-movie "$shots/frame.png" --fixed-fps 10 --quit-after 30 -- <game arguments>
kill $xvfb
```

- Frames land as `$shots/frame00000000.png` and onward. The last one shows the state after N frames. Add the game's autoplay flag to record an AI-vs-AI run. Then open the images and look.
- Captures follow game time, so a given frame number shows the same moment of a deterministic run. Pixels can still differ between machines and drivers. Image size follows the project's window size.
- If display `:97` is taken, pick another number. `xvfb-run` also works where `xauth` is installed.
- This works in a Cloudroom Cloud sandbox without a GPU, at a few frames per second. On the owner's computer, use the real display instead.
- For interactive checks on the Cloud virtual screen, use `room-cli computer-use` (the `cloud-computer-use` skill).

## Playtests

- Write a short script: goal, build, what to try, what to watch for (confusion, dead turns, unfair moments). Keep it under 30 minutes.
- Observe without coaching. Note where the player hesitates, misreads a forecast or asks a question.
- File one issue per problem, with severity, repro steps or a quote, and a suggested direction.

## Bug report template

Title (symptom and place) · build or commit · steps with seed, map and turn · expected · actual · frequency · evidence (frames, log lines) · suspected area.

## Before showing a build

The full test suite passes, smoke runs pass on every map, fresh frame captures of the main screens look right, the version string is correct and no debug overlays are left on.
