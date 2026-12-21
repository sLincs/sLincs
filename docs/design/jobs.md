# Jobs and Job Assignment

On the **Units** tab, open a member and choose **Change Job** to enter Job Assignment. Open it straight away with `scripts/play.sh jobs`. Winning battles earns Job Points (JP) in the job a member fought as. JP raise that job's level, and job levels unlock new jobs.

![Job Assignment](../screenshots/jobs.png)

Files: tree rules in `game/src/core/jobs.gd` (`Jobs`), each member's levels, JP and job changes in `game/src/core/party.gd`, the page in `game/src/party/job_screen.gd`, the tree in `game/data/jobs.json`. Tests: `game/tests/test_jobs.gd` (tree), `test_party.gd` (changes, JP, saves) and `test_job_screen.gd` (page, keys, dev tools).

## The tree

Everyone starts as a Squire. A job's `requirements` in `jobs.json` list the job levels it takes (`{"job_id": job_level}`). Only jobs marked `assignable` are in the tree. An assignable job with no requirements is a starting job. Monster jobs (Goblin, Beast) stay out.

| Job | Requires | Weapons · armor |
| --- | --- | --- |
| Squire | Starting job | dagger, long sword (great sword once learned) · heavy |
| Chemist | Starting job | pistol (off hand empty) or rifle, no shield · heavy |
| Priest | Starting job | scepter, no shield · light |
| Thief | Squire Lv 3 | dagger · light |
| Wizard | Squire Lv 3, Chemist Lv 3 | staff, or wand + off-hand book, no shield · light |
| White Mage | Priest Lv 3 | staff, or wand + off-hand book, no shield · light |
| Time Caster | Priest Lv 3, Chemist Lv 3 | staff, no shield · light |
| Fletcher | Chemist Lv 3 | short bow · heavy |
| Brawler | Squire Lv 4, Priest Lv 2 | dagger · heavy |
| Knight | Squire Lv 5, Chemist Lv 5 | long sword, great sword, shield · heavy |
| Monk | White Mage Lv 3, Squire Lv 3, Brawler Lv 6 | fists only · light |
| White Knight | Priest Lv 6, Knight Lv 6, Chemist Lv 5, Squire Lv 5 | long sword, shield · medium |
| Black Knight | Knight Lv 6, Wizard Lv 6, Chemist Lv 5, Squire Lv 5 | long sword, great sword, shield · heavy |
| Warden | White Knight Lv 5, Black Knight Lv 5 | great-axe, great sword · extra heavy |
| Ninja | Thief Lv 7, Chemist Lv 7, Squire Lv 7 | dagger (Dual Wield at Job Lv 5) · light |
| Archer | Fletcher Lv 8 | short bow, long bow · heavy |
| Ranger | Knight Lv 7, Archer Lv 10 | short bow, long bow, crossbow + shield · heavy |
| Lancer | Knight Lv 10, Brawler Lv 10 | polearm, shield · medium |
| Saint | Knight Lv 10, White Mage Lv 10 | tome (two-handed) · medium |
| Warlock | Time Caster Lv 10, Wizard Lv 10 | staff · light |
| Samurai | Ninja Lv 10, Knight Lv 10 | long sword, dual wield, no shield · light |
| Assassin | Ninja Lv 10, Chemist Lv 10 | dagger, dual wield · light |
| Gunslinger | Chemist Lv 10, Assassin Lv 10 | pistol or rifle · light |

Requirements for White Mage, Time Caster and Black Knight are first picks, not the owner's yet.

## Archery

Archery runs in four tiers. Each tier's weapon gives its Attack (an item's `attack`), so range comes from what the unit holds:

- **Chemist** (tier 1, starting job): a one-handed pistol with the off hand left empty, or a two-handed rifle; no shield. Gun Shot hits up to 5 tiles away (Tinker's Pistol; one is in the opening stash). The Longbarrel Rifle (Lv 8) shoots 7.
- **Fletcher** (tier 2, Chemist Lv 3): short bows only. Quick Shot reaches 4 tiles (Ash Bow).
- **Archer** (tier 3, Fletcher Lv 8): short and long bows, no shield. A long bow's Aimed Shot reaches 6 tiles but not an adjacent foe (Yew Long Bow).
- **Ranger** (tier 4, Knight Lv 7 and Archer Lv 10): short bows, long bows, or a crossbow with a shield (Bolt Shot, 5 tiles; Iron Crossbow). Learns Item (Job Lv 3) and Throw Item (Job Lv 6) like a Chemist: the support archer.

Abilities, stats, strengths and weaknesses are placeholders to tune. Guns, crossbows and long bows still draw as stand-ins in battle.

## Roles

- **Priest:** protection. Protect (physical damage −1/3), Shell (magical −1/3), Ward (no harmful status). Elemental resistances come with elements.
- **Tier 2 magic, one choice each:** Wizard (Ember, Frost Lance, Spark: fire, ice, lightning), White Mage (Mend, Renewal, Raise, Sanctum area heal), Time Caster (Quicken = Haste, Drag = Slow, Lull = Sleep, Stillness = Stop).
- **Tier 3 magic, light or dark:** Warlock (the Wizard's spells plus Drag, Rift and Gravity Well, which bend space and time) or Saint (Mend, Protect, Raise, Benediction area heal, Holy and Judgment).
- **Knight paths:** White Knight (holy strikes at short-bow range, 4 tiles, two hitting a small area, two healing the knight for part of the damage), Black Knight (reach 3, blasts within 2 tiles, stronger strikes, more DEF, life steal on three skills), or Lancer (Jump and Dragon Dive over any height; took over the Skyreaver's jumps).
- **Thief chain:** Thief (Steal: the only job that can; Backstab), Ninja (Twin Cut, Shuriken, Dual Wield), then Samurai (Spirit Edge, Wind Slash and Blade Storm sword magic, all needing a free hand, so they fail while dual wielding; Jump) or Assassin (Sleep Dart, Hidden Shot, Beguile = Charm, Nightfall Cut).
- **Guns:** pistols (one hand, the other kept empty) and rifles (two hands). Chemist and Gunslinger wield both: Tinker's Pistol (Gun Shot, 5 tiles) and the Longbarrel Rifle (7 tiles: one past the Ranger's best long bow). The Gunslinger adds Quick Draw, Deadeye and Knockout Round. No other job wields a gun.
- **Monk** fights with empty hands. Mending Palm (Job Lv 1, 3 MP) has an 80% chance to heal about one MAG worth of HP. Rekindle (Job Lv 4, 6 MP) has a 65% chance to revive with 15% of max HP. Each technique affects one ally exactly one step north, south, east or west. Both follow the usual rule for undead.
- **Warden** has 14 base DEF, the highest of any job, and moves four tiles. Only Wardens wear extra heavy armor. Great-Axe, Great-Sword and Warden Plate each have a 3% chance on the Forest Road Bonus roll. Wardens can also use the existing great swords.

### Taunt

Choose an enemy up to three tiles away. Taunt costs 3 MP and challenges that foe alone. Taunt II (Job Lv 4, 5 MP) adds enemies within one tile of the target. Taunt III (Job Lv 8, 7 MP) expands the radius to two tiles. Earlier ranks stay available to conserve MP. Each foe rolls an independent 80% chance. Ward blocks the effect.

For two of the affected unit’s turns it may move, wait or attack the caster. Even area attacks and thrown items can only hit that Warden. The AI closes the distance if it cannot attack. Damage does not break Taunt. It expires at the end of the second turn or if the caster falls, leaves or stops being an enemy. A new successful Taunt replaces the previous one.

Numbers, abilities and levels are placeholders to tune. Squire, Chemist, Priest, Wizard, Knight, Fletcher, Brawler, White Mage and Time Caster have their own uniforms. The other fourteen jobs wear the plain battle tunic with their weapons until they get designs. Battle models and the Job Assignment photos hold what the job holds: a raised wand, a scepter with the Priest's sun, a rifle stood upright, a pistol, and the off-hand book in the left hand.

![Weapon hands per job](../screenshots/weapon-hands.png)

Tests in `test_jobs.gd` hold the design rules: requirements, who wields guns, the Gunslinger's reach, and the White and Black Knight trade-offs.

Each job on the dais is a photo of the member's 3D battle model in that job, wearing the gear they would keep (`FigureBooth`, `game/src/party/figure_booth.gd`). The nine shared jobs show their blue allied uniforms, with the member's own face and hair. Lincs stays bareheaded, as in battle. The booth renders one photo per frame, front of the dais first, and keeps each look while the page is open.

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
- `BattleState.end_battle` reports the JP and `Party.award_jp` applies it. World map victories carry JP back to the roster.

## Changing jobs

- The page shows, before anything changes: stats now → as the new job, the job's level and JP, its requirements (Met, or the current level in red), the abilities learned in it so far and the level of the next one, any gear the new job can't use, and the stash gear it will put on.
- Assigning takes effect at once. Gear the new job can't use goes back to the stash with the reason (a Glory piece needs a Squire; Squires can't wield shields). General gear stays on. Then every empty slot takes the best stash item the new job can wear (`Party.best_gear`: the top wearable entry in the Equip list, so higher level, then rarer), weapon first so a two-handed weapon or a pistol leaves the off hand empty and a book only joins a wand. The note lists both: "Back to the stash: Practice Sword. Equipped: Tinker's Pistol, Leather Cap."
- Abilities come from the current job's level in it. Switching back restores that job's level and skills.
- Guests (Odran) are story-locked: their Change Job is greyed out.
- Since version 4, each member stores `jobs: {"job_id": {"level", "jp"}}`. Version 5 adds GP and Quest Points (QP) for the whole party. Party version 6 converts Stormcaller progress to Wizard and Starseer progress to White Mage. Levels count as their JP cost, added to any existing progress up to the level cap. Incompatible gear returns to the stash. Versions 1 to 3 still load.

## Controls

Left and right (or up and down) turn the stone turntable to bring the next job to the front. The job tiles ignore mouse movement and clicks. Enter, Space or gamepad A assigns the selected job. Esc, gamepad B or right-click goes back. Q/E, PageUp/PageDown or LB/RB switch members, skipping guests. Debug builds add F2 and − / =.

## Open

1. **Owner review:** requirements picked here for White Mage (Priest 3), Time Caster (Priest 3, Chemist 3) and Black Knight (Knight 6, Wizard 6, Chemist 5, Squire 5); Lancer polearms are one-handed (shield allowed); Samurai wears light armor.
2. **Not built yet:** elements (fire, ice, lightning, holy) and the Priest's elemental resistances; smaller dual-wield crossbows; art for every new job and weapon.
3. **JP numbers** (100 per win, n × 100 per level) and whether battles should award different amounts.
4. **Edge cases of the visibility rule:** requirements met in any order count, and single-requirement jobs skip the greyed-out state.
