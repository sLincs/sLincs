# Stage 1 character art

Open **Tactics → Squires**. Choose a character, then one of its outfits (Lincs also has **Level 1 Unarmed**, his look once the goblin takes his sword). Odran and the goblin each have one fixed outfit. The tab plays the walk and turns every three cycles. Pick a thumbnail to hold that angle. **Step** pauses and advances one frame. **Play** resumes. **Auto-turn** restores the rotation.

Each file under `frames/` is a Godot SpriteFrames resource for one character and outfit. Use it with AnimatedSprite2D or AnimatedSprite3D. Each walk loops at 7 fps. The second and fourth frames are opposite strides, with a shared passing pose between them.

- Direction sheets use 160 × 224 cells, anchored at (80, 220). Columns run S, SE, E, NE, N, NW, W, SW. S faces the viewer. The three western angles mirror the eastern ones, including asymmetric accessories.
- `atlas/sprites.png` contains standing designs. `atlas/portraits.png` and `atlas/bubbles.png` contain neutral, joyful and worried dialogue faces, one row group each for the uniform and level 1 looks.
- `party.json` indexes the art, frame resources and starter items. `CharacterArt` (`src/shared/character_art.gd`) reads it for the preview, for battles, which draw these walks and chat-bubble faces in place of the stand-in capsules, and for the party and equipment screens, which draw the standing frame and portrait faces for the gear being tried. Art never changes gameplay data.

## Equipment and identity

Each character's `unit_id` maps gameplay to the art ID. Lincs keeps `sq01`. `outfits`, `frames` and `faces` match by index; an outfit key names its gameplay item IDs and `faces` names its row group in the portrait and bubble atlases. A battle draws the biggest outfit whose items the unit is all wearing, so the art never shows gear the unit lacks. Give every gear state the story shows its own outfit. Optional `scale` draws a character larger in battle (Odran 1.12) because every walk sheet shares one pixel scale. Each atlas has six columns in manifest order. Odran and the goblin repeat their equipped art in both row groups so the party strip always shows the correct face.

- The Squire uniform establishes the ivory and teal tunic and navy trousers. Level 1 adds leather caps, gloves, boots and sheathed Practice Swords. Lincs keeps his scarf and carries the blue-set Rare Grandfather's Sword. His unarmed sheet is the same art without the sword layer.
- Odran, the level 50 White Knight and AI ally, is a friend of Lincs's father. His Dawnsworn blade and plate are Epic. His shield, helm, gauntlets and greaves are Rare.
- The level 2 goblin carries a Common Rusty Knife. Use joy for his gleeful taunt.

These are baked outfits. For future variants keep the job silhouette, personal traits and item shape. Use `rarity_accents` for trim and UI, with transparent Common. Update all views together. Generated drafts and prompt notes live in `art-source/stage-1/` at the repository root.
