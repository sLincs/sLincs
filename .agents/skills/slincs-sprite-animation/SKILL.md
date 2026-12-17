---
name: slincs-sprite-animation
description: Produce, align, import and audit eight-direction sLincs walk cycles and Godot SpriteFrames. Use for animated turnaround sheets, foot drift, bad facings or swapped gear clips.
---
# Eight-direction sprite production

Read `game/art/squires/party.json`, one matching sheet in `atlas/` and its resource in `frames/`. Preserve the character's approved silhouette and outfit. Work on one character first and prove the loop before batching.

## Build the cycle

- The current source layout has five columns facing front, front right, right profile, back right and back. Three rows contain the passing stance and two opposite contact poses. Ask for the same body scale and canvas gaps throughout. Inspect which arm and heel lead, particularly from the back.
- Keep the stationary foot aligned. Center on the head or body axis so scarf tails and equipment do not pull the pivot sideways. Preserve relative party heights. Inspect transparent gutters on contrasting backgrounds and the moving feet against a fixed line.
- Export eight 160 × 224 cells across and three down, giving 1280 × 672. The pivot is (80, 220). Columns are S, SE, E, NE, N, NW, W, SW. S faces the viewer. The original western angles mirror NE, E and SE in that order. Draw independent western poses if asymmetric costume continuity matters.
- After texture import, create one SpriteFrames resource per character and outfit. Each facing loops at 7 fps. Frame rows are 0, 1, 0, 2. Use AtlasTexture regions with clipping. Pair each character’s `frames`, `outfits` and `faces` by index. Squires have uniform then level 1, and Lincs also level 1 unarmed. Odran and the goblin each have one equipped resource. Retain the unmodified source sheets separately.

## Check the result

Run [the walk audit](scripts/audit_walks.gd) from the repository root after texture import. It needs the art branch (`game/art/squires/`). The optional argument after `--` filters by stable character ID, for example `-- sq01`.

```bash
skill="$PWD/.agents/skills/slincs-sprite-animation"
[ -d "$skill" ] || skill="$HOME/.cloudroom/skills/slincs-sprite-animation"
engine="$(./scripts/get-godot.sh)" || exit 1
"$engine" --headless --path game --script "$skill/scripts/audit_walks.gd"
```

Also run `scripts/test.sh --only=squire_preview`. In Tactics → Squires, check each angle, pause, step and switch squire outfits. Watch the hands, scarf and soles across both contacts. Metadata checks cannot certify a convincing gait.

Battles show these walks as billboards. Read [battle presentation](references/battle-view.md) before changing how they face, walk or lie down.
