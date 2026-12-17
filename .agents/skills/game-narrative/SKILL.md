---
name: game-narrative
description: Plan and write game story, quests, character voice and dialogue, and build data-driven dialogue or cutscene systems with story flags and localization keys. Use for writing scenes, battle barks and item text, keeping lore consistent, or designing dialogue tooling.
---
# Game narrative and dialogue

## Canon belongs to the owner

- The creative director owns canon: story, characters, world and names. Read the project's story documents first, such as `docs/story/`, a world bible or character sheets. If none exist, propose a structure and ask before inventing lasting canon.
- For new canon (names, factions, plot turns), offer two or three options with a one-line rationale each. Don't decide silently.
- Write original content only: no names, lines, plots or lore from existing games, books or films. Genre tropes are fine. Copied specifics are not.
- Keep a canon file of characters, places, timeline and terms. Update it whenever a scene establishes a fact.

## Writing for a tactics RPG

- Keep scenes short, about 6 to 20 lines before control returns. Open on the hook.
- Give each character a voice signature: vocabulary, sentence length and what they would never say. Keep a sample line per character in the canon file and reread it before writing them.
- Before a battle, state the stakes and the objective in-world. During it, use short barks on triggers such as first blood, low HP, an ally down or a boss phase. After it, show the consequence and pull a thread forward.
- Show themes through choices, not speeches. When the system allows, let battle facts (who fought, who fell) feed the dialogue.
- Fit the dialogue box: measure characters per line at the real font size and split long speeches into beats.
- For items, abilities and jobs, the first sentence says what it does. An optional second sentence adds flavor.

## Data-driven dialogue

- Store dialogue as data, one file per scene or chapter, with stable line IDs. For example: `{"id": "ch1_gate_003", "speaker": "lincs", "mood": "worry", "text": "...", "next": "ch1_gate_004", "if": "met_imani", "set": ["gate_open"]}`.
- Refer to speakers by character-table ID. Resolve display names and portraits at runtime.
- Keep story flags in one dictionary owned by the save system. Name flags after facts (`met_imani`, `bridge_destroyed`), not scenes.
- Branch only where the choice matters, and converge quickly. A headless validator should check that every `next` resolves, every flag that is read is also set somewhere, and no line is unreachable. Add it to the test suite.
- For localization, look text up by key (Godot's `tr()` with CSV or PO files) so translators never touch logic. Build sentences with placeholders, not concatenation.
- Run cutscenes as a list of commands (`move`, `face`, `say`, `wait`, `camera`) interpreted by one player. Keep them skippable and deterministic.

## Review

Read scenes aloud for voice and length. Check continuity against the canon file. Run the dialogue validator. Show the owner any new canon before merging.
