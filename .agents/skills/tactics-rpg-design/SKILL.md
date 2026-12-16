---
name: tactics-rpg-design
description: Design or review grid tactics RPG systems. Covers turn order and initiative, movement and terrain, facing and height, jobs and ability trees, status effects, area attacks, hit and critical chance, enemy AI, encounter and map design, difficulty and progression. Use when proposing a mechanic, writing a design note, or judging whether a tactical change is fun and fair.
---
# Tactics RPG design

Genre mechanics are shared vocabulary. Another game's names, lore, terms, characters, maps and art are not. Build original systems and give them original names. When a request cites another game, extract the design goal, such as "fast units act more often", and design to that goal.

## Start from the decision

Every mechanic should create a decision the player can read and influence. For each proposal, write down:

- The decision it creates and the counterplay.
- What the player sees before committing: forecast, range, turn order.
- What it costs in UI, AI support, content and balance risk.
- The smallest map or scenario that shows it working.

Prefer one deep rule over three shallow ones. Cut mechanics the AI cannot use or the UI cannot show.

## Core systems and their levers

- **Turn order.** Team phases are simple to read. Individual initiative (charge time or a speed queue) rewards speed heavily. Bound speed growth and always show the upcoming order. Actions with a cast delay need the pending cast shown in the queue and a rule for a target that moves or falls.
- **Movement.** Move points, terrain costs, jump or climb limits, ally pass-through, and zones of control (entering a cell next to an enemy ends movement). Movement range is the single biggest balance lever. One point can swing a map.
- **Facing and height.** Flank and back bonuses reward positioning. Height bonuses reward map control. Cap both so position never erases stat differences. Let the player choose facing at the end of a turn.
- **Jobs.** Give each job a role verb: protect, burst, control, sustain or scout. Points earned per action keep the whole party active. Cross-job ability slots create builds. Limit them with slots or costs, and watch for one dominant build.
- **Abilities.** Minimum and maximum range, vertical reach, area shape (single, cross, line, cone, radius), friendly fire, cost and cooldown. Area attacks need exact previews and AI that respects allies.
- **Hit and critical chance.** Deterministic damage plus a visible hit chance is the most readable default. Avoid stacked hidden rolls. Seed the RNG so battles replay exactly.
- **Status effects.** Each one needs a visual, a duration, a cure and a reason to cure it rather than ignore it. Separate control (stun, slow, silence) from attrition (poison) and buffs. Cap stacking. Bosses usually need resistance rather than immunity.
- **Stakes.** A knocked-out unit with a visible countdown before permanent loss creates tension. State the rescue window and rules plainly.
- **Economy.** Gold, items and equipment tiers. Grinding should never be the optimal strategy.

## Enemy AI

- Score candidate (move cell, action, target) choices with a utility function: expected damage, kill bonus, threat removed, own safety next turn, healing need, objective progress and movement cost.
- Give archetypes different weights (reckless melee, cautious archer, healer, boss) instead of separate code paths.
- Keep the AI deterministic for a given seed and break ties in a stable order. Test with AI-vs-AI runs on every map.
- Raise difficulty through weights, coordination and stats. Never let the AI cheat in ways the player can see.

## Encounters and maps

- Name the tactical question: hold a choke point, take high ground, cross open ground under fire, protect someone, race to an objective.
- Give the player a meaningful first move. Avoid turn-one kills. Compare spawn distance with enemy move plus range.
- Offer two or three routes with different cost and exposure. Height steps must read clearly from the default camera.
- Mix objectives beyond defeating everyone: survive N turns, reach a cell, defeat a leader, rescue, escort.
- Start small, around 8×8 to 12×12 with four to six units a side. Large maps slow the pace.

## Difficulty and pacing

- Teach one mechanic per early battle, then combine them. Introduce each new enemy type somewhere safe first.
- Set a target battle length in turns and minutes. Measure it with simulations.
- Prefer optional challenges over one steep curve.

## Write it down

For a new system, write a short design note: goal, rules, numbers, UI, AI, test scenario and open questions. Get the owner's approval before building lots of content on it. Hand the numbers to `game-balance` and the rules to the project's own battle-rule skill or code.
