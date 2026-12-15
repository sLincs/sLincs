# Stage 1 squires

Open **Tactics → Squires**. Choose Ren, Imani, Pip or Lys, then **Uniform** or **Level 1**. The tab plays the walk and turns every three cycles. Pick a thumbnail to hold that angle. **Step** pauses and advances one frame. **Play** resumes. **Auto-turn** restores the rotation.

Each file under `frames/` is a Godot SpriteFrames resource for one character and outfit. Use it with AnimatedSprite2D or AnimatedSprite3D. Each walk loops at 7 fps. The second and fourth frames are opposite strides, with a shared passing pose between them.

- Direction sheets use 160 × 224 cells, anchored at (80, 220). Columns run S, SE, E, NE, N, NW, W, SW. S faces the viewer. The three western angles mirror the eastern ones, including asymmetric accessories.
- `atlas/sprites.png` contains the original standing designs. `atlas/portraits.png` and `atlas/bubbles.png` contain neutral, joyful and worried dialogue faces for both outfits.
- `party.json` indexes the art, frame resources and starter items. The preview leaves the battle roster and gameplay data unchanged.
