# Characters on the battle grid

The battle uses articulated 3D models. The Squires tab still previews eight-direction walks. The party and equipment screens, pause menu and dialogue keep the original 2D art.

- `game/src/battle/battle.gd` places a root at `MapBuilder.cell_to_world(map, u.cell)` and rotates its +Z axis to `u.facing`. Camera turns only affect the view and HUD compass. Keep picking, labels and the team ring relative to the root.
- `game/src/battle/models/battle_model.gd` owns the body, its rig and its poses. `dress` reads the job, team, equipped items and character ID. Units with the same outfit share immutable meshes within a battle. Each unit owns its joint transforms. Refresh gear changes through `_refresh_unit` so a stolen sword disappears immediately.
- `outfit.gd` defines parts in parent-first order. Pivots and vertices share a coordinate system with +Y up, +Z forward and 100 units per tile before scaling. `heads.gd` builds each face in local head space. `figure_mesh.gd` emits a single vertex-colored surface per joint. `enamel.gdshader` uses the battlefield sun and shadows.
- `_walk` gates the stride during moves and escapes. The stride takes two 0.16-second steps. `_lunge` drives the attack pose. Knocked-out units lie down and stand on revival. `_set_immersion` sinks the body in water and keeps its crown, label and team marker visible.
- `CharacterArt` reads the manifest for scale, gear accents and dialogue portraits. Keep the walk and gear atlases readable for compositing. Match the models to the designs in `game/art/squires/atlas/sprites.png`.

Run `scripts/test.sh --only=battle_scenery` and inspect the running battle through a full camera orbit. Check grounded feet, action poses, a gear change, water, duplicate enemies, a knockout and a revive. See the character art README for exporting animated GLBs.
