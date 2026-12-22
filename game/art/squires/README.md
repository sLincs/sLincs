# Stage 1 character art

Open **Tactics → Squires**. Choose a character, then one of its outfits (Lincs also has **Level 1 Unarmed**, his look once the goblin takes his sword). Odran and the goblin each have one fixed outfit. The tab plays the walk and turns every three cycles. Pick a thumbnail to hold that angle. **Step** pauses and advances one frame. **Play** resumes. **Auto-turn** restores the rotation.

Each file under `frames/` is a Godot SpriteFrames resource for one character and outfit. Use it with AnimatedSprite2D or AnimatedSprite3D. Each walk loops at 7 fps. The second and fourth frames are opposite strides, with a shared passing pose between them.

- Direction sheets use 160 × 224 cells, anchored at (80, 220). Columns run S, SE, E, NE, N, NW, W, SW. S faces the viewer. The three western angles mirror the eastern ones, including asymmetric accessories.
- `atlas/sprites.png` contains standing designs. `atlas/portraits.png` and `atlas/bubbles.png` contain neutral, joyful and worried 2D faces, one row group each for the uniform and level 1 looks.
- `party.json` indexes the art, frame resources and starter items. `CharacterArt` (`src/shared/character_art.gd`) reads it for the Squires preview, world-map walk and map portrait. Battle models use the manifest for scale and rarity accents. Art never changes gameplay data.

## 3D battle models

The [four squires](../../../docs/screenshots/squire-armor.png) wear blue and keep their personal features. [Sculpted](../../../art-source/sculpted/README.md) supplies the models for battles, scripted scenes, dialogue, the job wheel, Units, Equip, pause and save slots. Each outfit shares meshes between matching units. Gear changes update the model in battle.

[Dialogue](../../../docs/screenshots/dialogue.gif) shows the speaker’s 3D head and shoulders directly on the leather panel. The text reveal drives nods, turns and pauses. Instant text gives the portrait a reading pace and lets the player advance immediately. A line's `mood` picks one of [49 emotes](../../../docs/screenshots/dialogue-emotes.gif) in `game/src/battle/dialog_emotes.gd`, such as laugh, cackle, sigh, shrug, scared, furious, weak or look_around. Each sets the brows, lids, smile, gaze and pupils, a pose, looping head and shoulder motion, an opening move, the accent on each word, and how the speaker blinks and breathes. The 2D faces borrow the nearest of neutral, joy and worry.

[Lincs](../../../docs/screenshots/lincs-hero.png) keeps his ivory forelock visible in battle, scripted scenes and chat bubbles, even with a full Glory set. His scarf sits over the cape of his current job. Helmets stay equipped for stats and set bonuses. Units and Equip show his equipped headgear on the new model. The job wheel and pause menu use the uncovered battle look. The world map keeps its 2D equipped walk and portrait.

To export each unit in its starting gear, run the following from the repository root with the pinned Godot version. Use a destination outside the project.

```bash
godot --headless --path game --script res://cli/export_models.gd -- "$HOME/sLincs-models"
```

Each GLB contains rigid parts with named pivots, vertex colors and Idle, Walk and Attack clips. The scene supplies lighting. The game drives these poses directly and also handles knockouts, revival and water depth.

### Shared job uniforms

Every job has [its own silhouette](../../../docs/screenshots/job-designs.png), never just a recolor, with its own cut for men and for women. The [nine shared jobs](../../../docs/screenshots/class-uniforms.png) use a single design per job for both teams. The allied uniform uses blue where the opposing uniform uses red. Allied Wizards wear royal blue and enemy Wizards wear purple. The character supplies skin, hair, eyes and personal details such as Lincs's scarf. Epic body armor adds violet crystal pauldrons and hip plates. Legendary armor adds gilded wings, even before the full set is complete.

Run `scripts/play.sh uniforms` or start with a job ID such as `scripts/play.sh uniforms time_caster`. Press Up to switch teams, Down to switch gender and Tab or Shift+Tab to change gear. The viewer can show the base uniform with empty hands, starting gear and both armor tiers. It lets you inspect armor independently of level and job restrictions. Battles still use the unit's actual equipment.

Export the 36 combinations to separate folders with empty hands and with the job's sample loadout.

```bash
godot --headless --path game --script res://cli/export_models.gd -- --uniforms --bare "$HOME/sLincs-uniforms/Base"
godot --headless --path game --script res://cli/export_models.gd -- --uniforms "$HOME/sLincs-uniforms/Equipped"
```

### Chapter I enemies

See the [25 enemy models](../../../docs/screenshots/chapter-1-enemies.png) or run `scripts/play.sh enemies` for a live preview. Add a unit ID to start there, for example `scripts/play.sh enemies enemy_knight`. Q/E switches models, the left and right arrows rotate, Enter cycles Idle, Move, Attack and Knockout, and Esc exits. The preview starts in the gear from the unit record. The same appearance controls are available for shared jobs. Down also switches between the two Elf models. It leaves maps, encounters and saves alone.

To export only these models, run the following command. The Walk clip covers each creature’s movement, including wingbeats for the Big Parrot and Bat. Battle movement supplies the flight path.

```bash
godot --headless --path game --script res://cli/export_models.gd -- --enemies "$HOME/sLincs-enemies"
```

Set `gender` in Tactics → Game Data → Units. Allies keep their recorded gender when changing jobs. For enemy characters, including Elves, it sets the preview. At battle entry each gets an independent 50/50 male or female roll, including reinforcements. Set `none` for monsters, including goblins and undead. They skip the roll.

The nine opponents with player jobs use `enemy_` followed by the job ID. The other sixteen share their ID with a non-assignable job. All start at level 2 for preview and can be edited in Tactics → Game Data. The Big Parrot flies up to eight tiles and the Bat up to four. Both cross obstacles and need an unoccupied, walkable, dry landing tile.

## Equipment and identity

Each character's `unit_id` maps gameplay to the art ID. Lincs keeps `sq01`. `outfits`, `frames` and `faces` match by index; an outfit key names its gameplay item IDs and `faces` names its row group in the portrait and bubble atlases. The 2D art starts with the largest outfit for which the unit wears every required item. Give every gear state the story shows its own outfit. Optional `scale` changes a character’s size in battle (Odran 1.12). Each atlas has six columns in manifest order. Odran and the goblin repeat their equipped art in both row groups so the party strip always shows the correct face.

- The 2D Squire uniform establishes the ivory and teal tunic and navy trousers. Level 1 adds leather caps, gloves, boots and sheathed Practice Swords. Lincs keeps his scarf and carries the blue-set Rare Grandfather's Sword. His unarmed sheet is the same art without the sword layer.
- Odran, the level 50 White Knight and AI ally, is a friend of Lincs's father. His Dawnsworn blade and plate are Epic. His shield, helm, gauntlets and greaves are Rare.
- The level 2 goblin carries a Common Rusty Knife. Use joy for his gleeful taunt.

These are baked outfits. For future variants keep the job silhouette, personal traits and item shape. Use `rarity_accents` for trim and UI, with transparent Common. Update all views together. Generated drafts and prompt notes live in `art-source/stage-1/` at the repository root.
