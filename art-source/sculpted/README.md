# Sculpted characters

These are the editable sources for style B. The game loads [figures.res](../../game/art/sculpted/figures.res) and assembles the current outfit at runtime. The world map still uses the [2D art](../../game/art/squires/README.md).

## Design one item

Edit [equipment.json](../../game/art/sculpted/equipment.json) using the item ID from Game Data. A new item can start with the recipe of a similar piece. For example, this amulet has an icy blue stone and a silver chain.

```json
"harbor_amulet": {"shape": "Pendant", "metal": "a5e2ed", "trim": "edb450", "jewel": "04adf3"}
```

- `shape` selects a piece from [gear.py](gear.py). Use a shape made for the same slot. Without a recipe the game uses the weapon class or the slot's default shape.
- `metal`, `trim` and `jewel` are six-digit RGB colors. Each shape uses the channels it needs. The helmet, breastplate, gloves, greaves and boots each have their own palette.
- `detail` attaches an ornament to the same anchor. `shoulder`, `wings` and `hip` let a suit of armor span multiple joints. A belt, pendant or ring can still change separately.
- A job ID can select a fitted version. For example, the Oak Staff gets an hourglass for a Time Caster. A player sword can name a `sheath` that stays on the hip during a strike.
- A piece named after a complete equipment set attaches to the mantle. For example, wearing all eight Glory pieces adds a split train.
- For a color change or a different existing shape, reopen the game to reload the JSON. Check the result with Equip and Job Assignment. The recipe controls appearance only. Combat, allowed hands, rarity, inventory and saves still use the underlying item.

## Make a new shape

Work in [gear.py](gear.py) for equipment, [people.py](people.py) for faces and uniforms, and [creatures.py](creatures.py) for monsters. [mesh.py](mesh.py) provides the modeling tools. The bind pose faces +Z with +Y up. Dimensions are in centimeters. Define joints parent first. Gear uses the local origin of its socket. Model one shoulder, boot, glove or greave on the wearer's left and the game mirrors it on the right.

The builder uses Python 3 with NumPy, as in the Stage 1 art tools, and the pinned Godot executable. From the repository root run

```sh
GODOT="$(scripts/get-godot.sh)" python3 art-source/sculpted/build.py
scripts/test.sh --only=battle_scenery
scripts/test.sh --only=job_screen
```

Commit the source and the rebuilt resource together. [bake.gd](bake.gd) packs local positions, normals, color channels, eye controls and triangle indices. At runtime [Outfit](../../game/src/battle/models/outfit.gd) picks the pieces and [FigureMesh](../../game/src/battle/models/figure_mesh.gd) shares each finished joint across matching outfits. A fitted helmet replaces the upper hair volume. Add only the locks or braids that clear its edge.

Inspect the actual battle rigs with `scripts/play.sh enemies` or `scripts/play.sh uniforms`. The [animation exporter](../../game/art/squires/README.md#3d-battle-models) produces GLBs with separate Idle, Walk and Attack clips.
