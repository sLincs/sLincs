---
name: new-godot-game
description: Start a new Godot game or prototype with the layout proven on sLincs. Covers the pinned engine version, a pure-rule core with headless tests, JSON content tables, editor tools, an AI smoke test, an agent guide and project skills. Use for a new game, a jam entry, a prototype spun out of an existing game, or adding this structure to an early project.
---
# New Godot game

Ask the owner for the working title, genre and one-sentence pitch, 2D or 3D, target platforms, and whether to reuse tooling from an existing project such as sLincs. Never scaffold over existing files. Create a fresh folder and repository.

## Layout

```text
<repo>/
  AGENTS.md          rules every agent reads; CLAUDE.md contains only "@AGENTS.md"
  README.md          pitch, quick start, everyday commands
  .agents/skills/    project skills named <game>-*; .claude/skills links to ../.agents/skills
  .gitattributes     Git LFS for source art and audio
  .gitignore         game/.godot/, build output
  scripts/           GODOT_VERSION, get-godot.sh, godot-env.sh, test.sh, play.sh
  game/              the Godot project root
    project.godot
    src/core/        pure rules: RefCounted or static, no nodes, deterministic
    src/<feature>/   scenes and presentation
    data/*.json      content tables with schema, defaults and validation
    tests/           run_tests.gd plus test_*.gd, all headless
    addons/<tools>/  editor tools once content editing gets repetitive
```

## Steps

1. Run `git init` and `git lfs install`. Add `.gitignore` and `.gitattributes` with LFS for `*.blend *.kra *.psd *.aseprite *.wav *.flac`.
2. Pin the engine with `scripts/GODOT_VERSION` and a downloader that verifies the official SHA512 sums. sLincs' `scripts/get-godot.sh` and `scripts/godot-env.sh` work as a base. Rename their cache folder.
3. Create the Godot project with the pinned version so `config/features` matches. Commit the `.uid` files.
4. Add the headless test runner pattern (`tests/run_tests.gd` plus a `TestCase` base class). Write one real rule test before the first scene.
5. Add `scripts/test.sh`. It runs the import, the unit tests, then an unattended run of the main loop that prints a parseable result line, such as AI vs AI with `--fixed-fps 60 --quit-after <frames>`.
6. Write `AGENTS.md`: pitch, layout, commands, rules and team roles. The rules: rules in core with tests, content in data, seeded randomness, typed GDScript, commit `.uid` files, never commit `.godot/`, original content only.
7. Copy the general game-dev skills from sLincs' `.agents/skills/` (every folder not prefixed `slincs-`) into the new repo's `.agents/skills/`, and link `.claude/skills` to it. Once real conventions exist, add one to three game-specific skills named `<game>-*`: orientation, plus the system touched most. Don't write skills for code that doesn't exist yet.
8. Run `scripts/test.sh` and commit. Create a remote repository only if the owner wants one.

## Reusing an existing game

Copy tooling and patterns: scripts, test runner, data-table schema and validation, editor-tool scaffolding. Don't copy content (characters, story, names, maps, art) unless the owner says so. Rename classes, IDs and cache folders that carry the old game's name.

## Prototypes

Set a timebox. Build one mechanic with grey boxes and no menus. Decide keep or kill with the owner, then fold it into the main project or archive it.
