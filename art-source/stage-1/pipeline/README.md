# Stage 1 gear pipeline

`build.py` made the level 1 squire walks, Odran, the goblin and the face atlases (commit 3f48ce7). It layers cut-out gear over the original art: the cap, recolored hands for gloves, and the sword. `lincs_unarmed.py` rebuilds Lincs' level 1 walk with and without the sword layer. It stops unless the armed rebuild matches the committed sheet pixel for pixel, then writes the unarmed sheet.

The scripts need Python 3 with Pillow, NumPy and SciPy. They read their inputs from `/tmp/artb`. Gather them there from the repository root:

```sh
w=/tmp/artb; mkdir -p "$w"
cp art-source/stage-1/pipeline/cap.png art-source/stage-1/pipeline/sword.png "$w/"
cp art-source/stage-1/faces.png "$w/f.png"
cp art-source/stage-1/odran.png "$w/w0.png"
cp art-source/stage-1/goblin.png "$w/w1.png"
for f in sprites portraits bubbles 01-ren-uniform 02-imani-uniform 03-pip-uniform 04-lys-uniform; do
  git show "3f58d3c:game/art/squires/atlas/$f.png" > "$w/$f.png"  # the art before gear
done
python art-source/stage-1/pipeline/build.py  # writes into game/art/squires/atlas/
python art-source/stage-1/pipeline/lincs_unarmed.py game/art/squires/atlas/01-lincs-level-1.png game/art/squires/atlas/01-lincs-level-1-unarmed.png
```

For a new gear variant, copy the matching step and change only that layer. Then import, make its SpriteFrames from a neighbor in `frames/`, and add the outfit to `party.json`.
