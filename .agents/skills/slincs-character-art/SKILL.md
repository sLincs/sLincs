---
name: slincs-character-art
description: Design original sLincs characters, progression looks, uniforms, equipment variants and mouthless dialogue portraits. Use for art direction and static sprites before animation.
---
# Character identity and progression

Start with the approved reference or the nearest sheet under `game/art/squires/atlas/`. Read `party.json` for IDs, columns and outfit order. If the task concerns an existing character, keep its ID stable when changing its display name.

## Separate what changes

Track identity, story stage, job and worn items independently. Record what the request actually changes. Chapter progress can add age, repaired fabric or signs of travel even when a character remains a Squire. Gear alone should preserve age and story continuity. Keep Stage 1 squires fresh-faced. Build only the requested variants.

For the starting party, preserve the following cues unless the owner revises them.

- Lincs wears an ivory forelock in indigo hair and a short red scarf. Draw the scarf with the job's cape. In battle, cutscenes and chat bubbles, Lincs always shows his hair. Hide equipped helms, set crowns and job headwear. Keep the full gear for stats and set checks. World-map, roster and equipment art still show the equipped look. Job Assignment photographs the battle model, so he is bareheaded there too.
- Imani has a high puff, ochre tie, two temple curls and amber eyes.
- Pip has broad proportions, copper curls, freckles and green eyes.
- Odran is a veteran in his prime with silver temples, dark beard and ice-blue eyes. Age him only with story direction.
- The goblin has a teal crest, yellow eyes and a single hoop.
- Lys has a silver-lilac bob, two gold clips and violet eyes.

Keep mouths absent on sprites and portraits. Use the eyes, brows and cheeks to act. Preserve personal features like freckles. Build original art even when the user gives a genre reference.

## Match assets across views

The job sets the silhouette. Every job needs its own garments and headwear, never only new colors, and its own cut for women (softer face, bust, natural waist); see `art-source/sculpted/jobs.py` and `docs/screenshots/job-designs.png`. A changed job changes for both teams. Don't add enemy versions of player-only jobs. The 2D Squire sheets use an ivory tunic with teal edging, navy trousers and brown boots. In 3D, Squire, Brawler, Knight, Fletcher, Chemist, Priest, Wizard, Time Caster and White Mage share models across teams. Keep allied blue, enemy red and the enemy Wizard's purple robe. Use `scripts/play.sh uniforms [job_id]` to compare team, gender and armor, including an empty-handed base uniform. Epic body armor adds crystal pauldrons and Legendary adds gold wings. Preserve the team color on the remaining cloth.

Layer equipped items onto the job look with the hero exception above. Match visible gear in standing art, every animation and the dialogue crop. Give everyone a unique mouthless chat face. Keep special characters Lincs and Odran recognizable under any gear. At level 1 the squires wear a Common Cloth Tunic, Leather Cap, Leather Gloves and Leather Boots. Sheathe a Common Practice Sword for Imani, Pip and Lys. Give Lincs his Rare Grandfather's Sword with blue wrapping and a blue stone. Once the goblin steals it, Lincs wears his level 1 unarmed look.

Keep item shape constant. Follow `party.json` → `rarity_accents` for shared art and UI colors (`CharacterArt.rarity_accent`; menus lift it slightly for text on dark panels and draw one exact-color pip per tier above Common).

- Common uses plain materials with no rarity accent (transparent).
- Uncommon adds green trim.
- Rare adds blue trim or inlay.
- Epic adds purple trim and a small gem or etched glow.
- Legendary uses orange-gold trim, the most ornate detailing and a soft glow.

Use the base as reference for gear and dialogue variants. Lock scale, facing, hair, eye color and pose. Preserve original sources separately from aligned exports.

- `sprites.png` uses 128 × 224 cells, foot anchor (64, 220), uniform row then equipped row.
- `portraits.png` uses 160 × 160 cells. `bubbles.png` uses 160 × 180. Each face row group (uniform, level 1) has neutral, joy and worry in that order (`CharacterArt.FACE_MOODS`). Other dialogue moods borrow the nearest of them (`CharacterArt.face_mood`). A character's `faces` names the group for each outfit, so outfits whose bust looks the same share one. Match the character columns across sheets.
- Battle models in `game/src/battle/models/` keep the same identities and equipment, with the team colors above. See [battle presentation](../slincs-sprite-animation/references/battle-view.md) for poses and gear changes.
- Dialogue uses the 3D head and shoulders from the current battle outfit. Keep the background transparent. The `bubbles.png` sheet remains available for the Squires preview.
- Job Assignment's dais shows `FigureBooth` photos of the 3D battle model (`game/src/party/figure_booth.gd`), so the nine shared jobs stand in their allied uniforms. Keep new hats, plumes and weapons inside the booth's film; `test_job_screen.gd` checks every party look.
- Draw what the hands rules allow (`docs/design/party-and-equipment.md`): staves, scepters (the Priest's sun) and rifles stand upright in the right hand, wands rise from the fist, pistols point ahead, and an off-hand book (`Outfit._hand`) or shield goes in the left hand. Casters and Chemists never show a shield.
- Units and Equip use `FigureBooth` with equipped headgear previews enabled. Static portraits on cards, pause and save slots use `DialogPortrait.show_still`. Only world travel and the sprite editor use the 2D sheets. Leave the world-map walk and portrait on `CharacterArt`.
- Edit item designs by ID in `game/art/sculpted/equipment.json`. Model new shapes in `art-source/sculpted/` and follow its README to rebuild `figures.res`. Use fitted hair under helmets. Check rings with gauntlets, boots with greaves and armor with belts. Keep the original vertex and index streams immutable.
- Inspect every face, silhouette and transparent edge at native size on dark and light backgrounds. Toggle outfits to catch shifted feet, eyes or hair. Compare the hero with the whole party.

Check the live manifest before extending a sheet. Adding a character or mood can require new rows or columns. The preview and `audit_walks.gd` read outfits, frames and faces from the manifest.
