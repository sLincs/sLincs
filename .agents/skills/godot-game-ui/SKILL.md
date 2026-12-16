---
name: godot-game-ui
description: Build game HUDs and menus in Godot 4. Covers turn order, action menus, damage and hit forecasts, unit panels, dialogue boxes, pause and settings screens, focus and gamepad navigation, themes, resolution scaling, readable text and accessibility. Use for any player-facing UI or input change in a Godot game.
---
# Godot game UI

## Principles

- Show before commit. Ranges, damage and healing, hit chance, turn order changes and KO previews appear before the player confirms. Forecasts call the same rule code the game uses.
- Every action works with mouse, keyboard and gamepad. Cancel always backs out exactly one step.
- The UI reads game state and sends intents (move, act, wait). It never changes rules or stats itself.
- Match the project's existing style. If its UI is built in code, keep building it in code.

## Layout and scaling

- Design at the project's base resolution. Lay out with containers (VBox, HBox, Grid, Margin) and anchors, not fixed positions. Test 16:9, 16:10, ultrawide and a small window.
- The `canvas_items` stretch mode with `expand` aspect keeps UI sharp. Check text legibility at 720p.
- Keep fonts, colors and styleboxes in one `Theme` resource or one theme-building function. Don't style controls one by one.

## Input and focus

- Use Input Map actions (`ui_accept`, `ui_cancel` and custom ones like `rotate_left`) instead of raw keys, and let players rebind them.
- Call `grab_focus()` when a menu opens and restore the previous focus when a submenu closes. Set `focus_neighbor_*` where the automatic order is wrong. A visible focus style is mandatory.
- Handle board input in `_unhandled_input` so clicks on menus don't reach the board. Set `mouse_filter` correctly on overlays.

## Readability and accessibility

- Body text around 18 px or larger at 1080p, on high-contrast panels.
- Never signal team, status or danger with color alone. Add shapes, icons or patterns, and check with a color-blindness simulator.
- Settings should offer text speed, animation speed or skip, screen shake on or off, and UI scale.
- Keep tooltips short. Put long rules text in a help panel.

## Tactics widgets

- A turn order strip showing the next several actors that updates while an action's cost is previewed.
- A unit panel with name, job, level, HP and MP bars with numbers, and status icons with turns left.
- An action menu that greys out unavailable abilities and says why: no MP, out of range or no targets.
- Tile info: terrain, height, move cost and effects.
- Damage numbers and status pop-ups that never cover the forecast.

## Board interaction

- Pick cells by ray-casting against tile tops, not flat ground, so tall columns and cliffs select the right cell.
- Keep the hovered cell and selection stable through camera rotation and zoom.
- When terrain hides a unit or cell, fade or cut away the blocking tiles, or outline the hidden unit.
- Show height plainly: an outlined column, a height number in tile info, or both.

## Verify

Drive UI logic headless where possible: instantiate the control, emit its signals, assert the state and free it. Then look at it. Capture frames at two resolutions (see `game-qa`) and play the whole flow with the keyboard only.
