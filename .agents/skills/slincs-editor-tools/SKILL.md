---
name: slincs-editor-tools
description: Build or fix native panels in the sLincs Godot Tactics plugin, including Map Editor, Game Data, Balance Lab and Squires. Use for editor controls, previews and panel lifecycle bugs.
---
# Tactics editor tools

Trace `game/addons/tactics_tools/plugin.gd` to `main_panel.gd` and the nearest sibling panel. The EditorPlugin owns one Tactics main screen. Its TabContainer owns the individual tools. A new tab normally needs a typed `@tool` Control and one registration in that container.

- Keep editor and battle consumers on the same core data. Game Data's `data_saved` signal currently refreshes Map Editor and Balance Lab. Subscribe only if the new view consumes those records. Preserve dirty forms on refresh.
- Use the existing code-built controls, resizing flags and theme. Check a narrow center pane with Inspector and FileSystem visible. Override selected-icon tint for character art so the editor skin preserves the palette.
- Import can run before a texture exists. Resolve preview resources when the tab becomes visible. Pause animation on hide, resume only if the user was playing, and avoid re-creating controls on every tab switch. Release owned nodes on plugin unload.
- Assigning new SpriteFrames can stop playback. After an outfit or character swap, restore the intended facing, selection and playback state. Keep the eight direction thumbnails on the same beat.

## Test the interaction

Follow `game/tests/test_tools.gd` or `test_squire_preview.gd`. Mount a real control under the SceneTree root, exercise signals or actions, assert resulting state and free it. Keep editor-only calls guarded so scripted tests can run outside the editor.

Use `scripts/test.sh --only=tools` or `scripts/test.sh --only=squire_preview`. Then check the live tab. For Squires, verify auto-turn, manual angle lock, step, pause through a costume swap and return after hiding. For editing tools, try save, reload, validation and undo as relevant. Work on a disposable fixture for destructive interactions. Inspect the diff for incidental project metadata rewrites.
