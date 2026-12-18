---
name: slincs-omarchy-studio
description: Locate the sLincs checkout on Omarchy, open the pinned Godot editor or Tactics → Squires, and verify that the intended preview is actually running. Use for studio launches and display failures.
---
# Open Tactics Studio on Omarchy

For a Cloud thread, confirm the paired computer with `room-cli mac status`, then check the host, OS and checkout with a read-only `room-cli mac run`. The known Omarchy VM is named `kali-vm`. Recheck the OS and project rather than trusting that name alone. In a Local thread already on that VM, run commands directly.

## Inspect first

From the target checkout (normally `~/Work/sLincs`), confirm `game/project.godot`, `scripts/GODOT_VERSION`, the current branch and any uncommitted edits. Check for `game/addons/tactics_tools/squire_preview.gd` when the user wants Squires. Some branches only contain the battle prototype.

```bash
git status --short --branch
hyprctl -j clients | jq '[.[] | select(.class=="org.godotengine.Editor") | {pid,title,workspace:.workspace.id,mapped,hidden}]'
```

If the requested project is open, reuse it. Check the visible tab through the approved desktop controls when available. An open editor alone does not establish that animation is playing. Preserve unsaved work and avoid duplicate editor processes.

To show another commit, leave the user's checkout on its branch. Add a separate worktree such as `~/Work/sLincs-Party` and import it once with `"$engine" --headless --path game --import`. The VM has no GitHub login, so `git fetch` fails there. Instead, bundle the commits in the Cloud clone (`git bundle create main.bundle refs/remotes/origin/main ^<a commit the VM has>`) and copy the bundle with `room-cli mac push`. On the VM, run `git fetch <bundle> refs/remotes/origin/main`, then `git worktree add --detach <dir> FETCH_HEAD`.

## Launch when requested

The project ships `scripts/get-godot.sh`, which finds the pinned cached engine or downloads and verifies it. Check the version. An installed `tactics-studio dev` launcher also starts a terminal. For a direct Squires preview the editor takes `-- --squires`. Use `-- --map-editor=forest_road` for the Map Editor with a map selected by file stem. Check the log for `Tactics / Map Editor` and the requested map path. Omit the suffix for the ordinary editor.

On the Omarchy VM, native Wayland and OpenGL compatibility worked after the X11 connection failed. Run the following from the repository root on the VM. For a remote launch use `room-cli mac run --write`. Leave GPU software rendering as a fallback for a VM that needs it.

```bash
engine="$(./scripts/get-godot.sh)" || exit 1
"$engine" --version
unit="slincs-studio-$(date +%s)"
systemd-run --user --collect --unit="$unit" --slice=app-graphical.slice \
  --working-directory="$PWD/game" \
  "$engine" --editor --path "$PWD/game" --display-driver wayland \
  --single-window --rendering-method gl_compatibility --max-fps 30 -- --squires
```

If virtual graphics fail, first confirm the process exited. Add `--setenv=LIBGL_ALWAYS_SOFTWARE=1 --setenv=LP_NUM_THREADS=2` to that service invocation before the engine path. Keep renderer overrides local to this launch.

Game windows such as `res://scenes/party.tscn` or a battle abort on this VM within two seconds with "Wayland client error code 22" under the VMware OpenGL driver. Start them with those two `--setenv` flags from the outset. Drop `--editor`, `--single-window` and the `--` suffix, and put the scene path last. `llvmpipe` in the log confirms software rendering.

## Verify the actual result

Use the returned unit name with `journalctl --user -u "$unit" -n 40 --no-pager` and check Hyprland's mapped editor window again. For a fresh Squires launch, look for the project's “walk playing in the editor” message after the first cycle. Report the observed workspace. The editor layout can confirm which main screen is selected. If access allows, confirm a changing frame or facing. Keep the requested editor open.
