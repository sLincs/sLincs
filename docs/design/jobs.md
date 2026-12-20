# Jobs and Job Assignment

On the **Units** tab, open a member and choose **Change Job** to enter Job Assignment. Open it straight away with `scripts/play.sh jobs`. Winning battles earns Job Points (JP) in the job a member fought as. JP raise that job's level, and job levels unlock new jobs.

![Job Assignment](../screenshots/jobs.png)

Files: tree rules in `game/src/core/jobs.gd` (`Jobs`), each member's levels, JP and job changes in `game/src/core/party.gd`, the page in `game/src/party/job_screen.gd`, the tree in `game/data/jobs.json`. Tests: `game/tests/test_jobs.gd` (tree), `test_party.gd` (changes, JP, saves) and `test_job_screen.gd` (page, keys, dev tools).

## The tree

Everyone starts as a Squire. A job's `requirements` in `jobs.json` list the job levels it takes (`{"job_id": job_level}`). Only jobs marked `assignable` are in the tree. An assignable job with no requirements is a starting job. Monster and prototype jobs (Goblin, Beast, Vanguard...) stay out.

| Job | Requires |
| --- | --- |
| Squire | Starting job |
| Chemist | Starting job |
| Priest | Starting job |
| Wizard | Squire Lv 3, Chemist Lv 3 |
| Knight | Squire Lv 5, Chemist Lv 5 |
| White Knight | Priest Lv 6, Knight Lv 6, Chemist Lv 5, Squire Lv 5 |
| Fletcher | Chemist Lv 3 |
| Archer | Fletcher Lv 8 |
| Ranger | Knight Lv 7, Archer Lv 10 |
| Shade | Squire Lv 3, Fletcher Lv 2 |
| Brawler | Squire Lv 4, Priest Lv 2 |
| Herbalist | Chemist Lv 4, Priest Lv 3 |
| Stormcaller | Wizard Lv 5 |
| Warden | Knight Lv 4, Priest Lv 3 |
| Skyreaver | Knight Lv 3, Fletcher Lv 3 |
| Runeblade | Knight Lv 5, Wizard Lv 4 |
| Starseer | Priest Lv 5, Wizard Lv 3 |
| Bladedancer | Shade Lv 4, Brawler Lv 3 |

## Archery

Archery runs in four tiers. Each tier's weapon gives its Attack (an item's `attack`), so range comes from what the unit holds:

- **Chemist** (tier 1, starting job): guns only. Gun Shot hits up to 5 tiles away (Tinker's Pistol; one is in the opening stash).
- **Fletcher** (tier 2, Chemist Lv 3): short bows only. Quick Shot reaches 4 tiles (Ash Bow).
- **Archer** (tier 3, Fletcher Lv 8): short and long bows, no shield. A long bow's Aimed Shot reaches 6 tiles but not an adjacent foe (Yew Long Bow).
- **Ranger** (tier 4, Knight Lv 7 and Archer Lv 10): short bows, long bows, or a crossbow with a shield (Bolt Shot, 5 tiles; Iron Crossbow). Learns Item (Job Lv 3) and Throw Item (Job Lv 6) like a Chemist: the support archer.

Abilities, stats, strengths and weaknesses are placeholders to tune. Guns, crossbows and long bows still draw as stand-ins in battle.

## Draft jobs

The jobs from Fletcher down are first drafts: each has its own abilities (learned at Job Lv 1, then about Lv 3 to 5 and Lv 6 to 8), weapon classes and stats. They use only what battles support today (single-target attacks, spells, heals, revives and guards), so none has area attacks or status effects yet. None has art yet either.

When more than ten jobs stand on the dais (dev view), only the chosen one shows its name; the plate and details always name it.

More high-level jobs are still to come. Add each one to `jobs.json` with `assignable: true` and its `requirements`. Validation refuses unknown jobs, a job requiring itself or looping back to itself, requirements on jobs outside the tree, and levels outside 2 to 10 (Lv 1 is always met).

## What players see

Each member sees each job in one of three states:

- **Unlocked:** every requirement met. Listed and assignable. The current job is always listed and marked CURRENT.
- **Locked:** exactly one requirement left. Listed, greyed out and marked Locked. Focusing it shows what's missing ("Requires Knight Job Lv 6.").
- **Hidden:** two or more requirements left. Not listed.

So a new Squire sees only Squire, Chemist and Priest. Squire Lv 3 shows the Wizard greyed out; Chemist Lv 3 unlocks it. White Knight appears greyed out once three of its four jobs are high enough. The rule counts jobs, not order: Chemist Lv 3 first would also show the Wizard greyed out. A job with a single requirement stays hidden until it unlocks.

Unlocks are per member. Every job starts at Job Lv 1 and stops at Job Lv 10 for now (`Jobs.MAX_LEVEL`; character levels still run to 99). Each job keeps its own level and JP when the member moves on. Saves from before the cap load with higher job levels lowered to 10, and ability `unlock_level`s must fit in 1 to 10.

## Developer view

Debug builds (the editor and debug exports) open in **dev view**: every job is listed, hidden and locked ones carry an orange HIDDEN or LOCKED badge for how players see them, and any job can be assigned. **F2** or the header switch flips to **player view**, exactly what players get. **−** and **=** lower or raise the chosen job's level, to walk the tree. Release exports have none of this, so the tree always decides.

## Job Points

- A won battle gives every party member still on the field (standing, or knocked out and recovered) **100 JP** in the job they fought as. Perished members and AI-controlled guests get none. The result screen lists it: "JP +100 · Squire: Lincs, Imani, Pip, Lys".
- Job Lv n to n + 1 costs n × 100 JP: 100 for Lv 2, then 200, 300... Lv 3 takes 300 JP in total, Lv 5 1,000, Lv 6 1,500. Both numbers are placeholders (`Jobs.JP_PER_VICTORY`, `Jobs.JP_PER_LEVEL`).
- `BattleState.end_battle` reports the JP and `Party.award_jp` applies it. Battles don't field the party yet, so JP won in battle doesn't reach the roster until that bridge exists.

## Changing jobs

- The page shows, before anything changes: stats now → as the new job, the job's level and JP, its requirements (Met, or the current level in red), the abilities learned in it so far and the level of the next one, any gear the new job can't use, and the stash gear it will put on.
- Assigning takes effect at once. Gear the new job can't use goes back to the stash with the reason (a Glory piece needs a Squire; Squires can't wield shields). General gear stays on. Then every empty slot takes the best stash item the new job can wear (`Party.best_gear`: the top wearable entry in the Equip list, so higher level, then rarer), weapon first so a two-handed weapon leaves the off hand empty. The note lists both: "Back to the stash: Practice Sword. Equipped: Tinker's Pistol, Bronze Square Shield."
- Abilities come from the current job's level in it. Switching back restores that job's level and skills.
- Guests (Odran) are story-locked: their Change Job is greyed out.
- Since version 4, each member stores `jobs: {"job_id": {"level", "jp"}}`. Version 5 adds GP and Quest Points (QP) for the whole party. Versions 1 to 3 still load.

## Controls

Left and right (or up and down) turn the stone turntable to bring the next job to the front. Enter, Space or gamepad A assigns it. Esc, gamepad B or right-click goes back. Q/E, PageUp/PageDown or LB/RB switch members, skipping guests. Debug builds add F2 and − / =.

## Open

1. **High-level jobs** and their requirements, from the owner. The ten draft jobs need the owner's review: names, roles, numbers and art.
2. **Knight, Priest and Wizard are placeholders:** stats borrowed from the prototype jobs, existing abilities (Shield Bash and Bulwark, Mend, Ember and Frost Lance), and no weapon limits. They have no art yet, so members keep their Squire look.
3. **JP numbers** (100 per win, n × 100 per level) and whether battles should award different amounts.
4. **Edge cases of the visibility rule:** requirements met in any order count, and single-requirement jobs skip the greyed-out state.
