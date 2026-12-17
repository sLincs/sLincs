# Stage 1 character art

Open **Tactics → Squires**. Choose Lincs, Imani, Pip or Lys, then **Uniform** or **Level 1**. Odran and the goblin each have one fixed outfit. The tab plays the walk and turns every three cycles. Pick a thumbnail to hold that angle. **Step** pauses and advances one frame. **Play** resumes. **Auto-turn** restores the rotation.

Each file under `frames/` is a Godot SpriteFrames resource for one character and outfit. Use it with AnimatedSprite2D or AnimatedSprite3D. Each walk loops at 7 fps. The second and fourth frames are opposite strides, with a shared passing pose between them.

- Direction sheets use 160 × 224 cells, anchored at (80, 220). Columns run S, SE, E, NE, N, NW, W, SW. S faces the viewer. The three western angles mirror the eastern ones, including asymmetric accessories.
- `atlas/sprites.png` contains standing designs. `atlas/portraits.png` and `atlas/bubbles.png` contain neutral, joyful and worried dialogue faces for both outfits.
- `party.json` indexes the art, frame resources and starter items. The preview leaves the battle roster and gameplay data unchanged.

## Equipment and identity

Each character's `unit_id` maps gameplay to the art ID. Lincs keeps `sq01`. Match `outfits` and `frames` by index, then look up the outfit key for gameplay item IDs. Each atlas has six columns in manifest order. Odran and the goblin repeat their equipped art in both row groups so the party strip always shows the correct face.

- The Squire uniform establishes the ivory and teal tunic and navy trousers. Level 1 adds leather caps, gloves, boots and sheathed Practice Swords. Lincs keeps his scarf and carries the blue-set Rare Grandfather's Sword.
- Odran, the level 50 White Knight and AI ally, is a friend of Lincs's father. His Dawnsworn blade and plate are Epic. His shield, helm, gauntlets and greaves are Rare.
- The level 2 goblin carries a Common Rusty Knife. Use joy for his gleeful taunt.

These are baked outfits. For future variants keep the job silhouette, personal traits and item shape. Use `rarity_accents` for trim and UI, with transparent Common. Update all views together. Generated drafts and prompt notes live in `art-source/stage-1/` at the repository root.
