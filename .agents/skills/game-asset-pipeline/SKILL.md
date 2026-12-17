---
name: game-asset-pipeline
description: Create, import and audit game art and audio for Godot. Covers character sheets, pixel art and sprite atlases, 2D billboards in 3D scenes, 3D models from Blender, textures, fonts, music and sound effects, naming, Git LFS, licensing and originality. Use when making or importing assets, fixing blurry or misaligned sprites, or planning an asset list.
---
# Game asset pipeline

## Originality and licensing

- Make original assets. Don't trace, paint over or prompt for named characters, logos or "the style of <game>". Describe the look in your own words: palette, proportions, rendering.
- For AI-generated images, keep the prompt and source with the asset and check for accidental likeness. Treat the output as a draft for the owner to approve.
- For third-party fonts, sounds and textures, record the source, license and attribution in `CREDITS.md` or the asset manifest before committing. Prefer CC0, OFL and other permissive licenses. Avoid "personal use only" assets in a game that may be sold.

## Organize

- Version source files (`.kra`, `.psd`, `.blend`, `.aseprite`, raw audio) through Git LFS as the project's `.gitattributes` says. Exports go into the Godot project. Keep each export traceable to its source.
- Use lowercase names with hyphens or underscores, and a numbered prefix when order matters (`01-lincs-uniform.png`). Renaming outside the editor needs the matching `.import` file moved too.
- Describe sheets in a JSON manifest (IDs, files, cell sizes, anchors, frames) so code never hardcodes atlas coordinates.

## 2D sprites and pixel art

- Fix canvas size, scale and foot anchor for the whole character set before drawing, and record them in the manifest.
- For pixel art, use Nearest filtering (the project default under Rendering → Textures → Canvas Textures, or per node), no mipmaps and lossless compression. Scale by whole numbers only.
- Painted or high-resolution sprites use Linear filtering with mipmaps.
- Give atlases a constant cell size with transparent gutters, and keep an untouched source. Check edges on light and dark backgrounds for halos.
- Billboards in 3D (`Sprite3D` or `AnimatedSprite3D` with billboard on) need the pivot at the feet and a `pixel_size` that matches the tile scale. Use alpha cut or scissor so sprites don't sort badly against tiles.
- For four or eight directions, pick the frame from the camera-relative facing, never the raw world facing.

## 3D from Blender

- Export glTF 2.0 (`.glb`) with transforms applied. Blender's exporter converts to Godot's +Y up. Use one unit per meter or the game's tile size.
- Name meshes and materials clearly. Set polygon and texture budgets per asset type.
- Check every silhouette from the game camera angle.

## Audio

- Music: OGG Vorbis, looping through the import settings or loop points. Normalize all tracks to one loudness target, for example -16 LUFS integrated with true peak below -1 dBTP. `ffmpeg -af loudnorm` or Audacity's Loudness Normalization can do this.
- Sound effects: short, trimmed files at consistent loudness. Give repeated sounds two to four variants or slight pitch variation.
- Route audio through buses (Master, Music, SFX, UI, Voice) so the volume sliders work.
- Crossfade music between scenes and battle phases instead of hard cuts. Duck music under dialogue.
- Cap simultaneous copies of one sound (`max_polyphony`) so mass hits don't clip.
- Never rely on sound alone for important events. Pair every cue with a visual one.

## Audit before commit

View every new asset in-game at native size and at each camera zoom, over representative backgrounds. Check import settings, file sizes, LFS tracking of sources and the manifest entries.
