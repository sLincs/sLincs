---
name: ai-team-handoff
description: Coordinate game work across AI agents in Cloudroom, such as Claude, GPT (Codex) and a local Qwen. Use to get a second opinion from another model, hand a scoped task to a smaller or local model, run parallel feature threads, or cross-review a change before merging.
---
# AI team handoff

Read the "Team" section of the project's `AGENTS.md` first. It overrides these defaults.

## Default roles

- Claude: architecture, core systems, hard bugs and reviews.
- GPT through Codex: features, UI and UX, editor tools and content pipelines. A strong second reviewer.
- Local Qwen: small, fully specified tasks. One file or function, data entry, a balance pass, tests for existing code, docs.
- The owner makes creative decisions and has the final say. Agents propose. The owner approves canon, art direction and releases.

## Second opinion

Ask another model when a decision is expensive to reverse (architecture, save format, a core formula), when a bug survives two fix attempts, or before merging a large change.

- From a Cloudroom thread: `room-cli thread spawn --provider codex --model astra --title "Review: <topic>" --prompt "<brief>"`. Add `--shared-sandbox` for a read-only look at your live files. A child in its own sandbox gets a copy of your files as they are now, uncommitted changes included, but none of your later edits. Push first only for `--top-level` threads, which clone from GitHub. Cloudroom wakes you when the child finishes. Read the result with `room-cli thread output <id>`.
- The brief must stand alone: goal, branch or commit, files to read, the exact question, constraints from `AGENTS.md` and the output format. For example: "List findings by severity with file:line. Make no edits."
- Treat the answer as evidence, not authority. Verify each finding in the code before acting, and tell the owner where the models disagreed.

## Handing a task to a smaller or local model

- One task, one file or function, about 200 lines of context at most.
- Name the exact file and function, the current and desired behavior, the constraints (typed GDScript, tabs, no new files unless named) and the exact check to run, for example `scripts/test.sh --only=<filter>`.
- Review the diff yourself before merging. Small models drift from conventions.

## Parallel work

- One feature per thread and branch, named after the feature.
- Never let two agents edit the same data table or scene at once. Split the work by file or run it in sequence.
- Merge core rules first, then data, then UI and tools, then content. Run the full suite after each merge.

## Handoff note

End every turn on shared work with: files changed, how they were checked (commands and results), what's left and open questions for the owner. Commit messages say why, not just what.
