---
name: slincs-character-art
description: Design original sLincs characters, progression looks, uniforms, equipment variants and mouthless dialogue portraits. Use for art direction and static sprites before animation.
---
# Character identity and progression

Start with the approved reference or the nearest sheet under `game/art/squires/atlas/`. Read `party.json` for IDs, columns and outfit order. If the task concerns an existing character, keep its ID stable when changing its display name.

## Separate what changes

Track identity, story stage, job and worn items independently. Record what the request actually changes. Chapter progress can add age, repaired fabric or signs of travel even when a character remains a Squire. Gear alone should preserve age and story continuity. Keep Stage 1 fresh-faced. Build only the requested variants.

For the starting party, preserve the following cues unless the owner revises them.

- Ren wears an ivory forelock in indigo hair and a short red scarf. The scarf is personal clothing. His silhouette should stand out subtly among peers.
- Imani has a high puff, ochre tie, two temple curls and amber eyes.
- Pip has broad proportions, copper curls, freckles and green eyes.
- Lys has a silver-lilac bob, two gold clips and violet eyes.

Keep mouths absent on sprites and portraits. Use the eyes, brows and cheeks to act. Preserve personal features like freckles. Build original art even when the user gives a genre reference.

## Match assets across views

The shared uniform has an ivory tunic, teal edging, navy trousers and brown boots. The starting uniform has empty hands, no armor and no weapon. The level 1 look adds a Squire vest with one shoulder guard and a sheathed practice sword, plus general cuffs and a pouch. All four items start Common.

Generate the base first. Use it as the identity reference for gear and dialogue variants. Lock scale, facing, hair, eye color and pose. Carry the visible shoulder armor into the equipped portraits. Preserve original sources separately from aligned exports.

- `sprites.png` uses 128 × 224 cells, foot anchor (64, 220), uniform row then equipped row.
- `portraits.png` uses 160 × 160 cells. `bubbles.png` uses 160 × 180. Each outfit gets neutral, joy and worry in that order. Match the character columns across sheets.
- Inspect every face, silhouette and transparent edge at native size on dark and light backgrounds. Toggle outfits to catch shifted feet, eyes or hair. Compare the hero with the whole party.

Check the live manifest before extending a sheet. The current preview also contains layout assumptions. Adding a character or mood can require an editor change.
