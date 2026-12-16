---
name: game-balance
description: Tune game numbers with formulas and seeded simulations. Covers damage, hits-to-KO, effective HP, speed and turn share, ability costs, level curves, item tiers, economy and difficulty. Use for balance passes, "this feels too strong" reports and before-and-after comparisons of a rule or data change.
---
# Game balance

Balance is a measurement problem. Write down what "balanced" means for this change before touching any number.

## 1. Define the target

- State the role and power budget, for example: "an archer defeats a same-level squire in 4–5 hits from the front and 3–4 from behind".
- Pick two to four metrics: hits-to-KO, damage per turn, turn share (the fraction of all turns a unit gets), battle length in turns, AI-vs-AI win rate, gold per battle.
- Keep a fixed reference roster as the benchmark: one unit of each role at a few levels.

## 2. Model first

- Use closed forms where possible. Hits-to-KO = ceil(target HP ÷ damage per hit). In a speed queue, turn share is roughly speed ÷ total speed, adjusted for action costs.
- Build a matrix of attackers × defenders × situations (front, side, back, height steps). Flag one-shots and stalemates.
- Watch thresholds rather than averages. One point that turns 4 hits into 3 matters more than +10% that crosses nothing.
- Check the extremes: maximum level, best gear, worst matchup, stacked buffs and the minimum-damage rule.

## 3. Simulate

- Drive simulations through the game's own rule code, never a copy, so results match play.
- If the game has no randomness yet, one run per configuration is the whole answer. Vary maps, rosters, levels and starting positions instead of repeating runs.
- Otherwise run many seeded battles per configuration, for example 100 to 500. Report the mean, the spread and the win rate with the seed range. Use the same seeds before and after.
- AI-vs-AI results measure the AI as much as the numbers. Note AI weaknesses next to the results.
- Keep simulation scripts headless and fast.

## 4. Change one thing

- Change the fewest numbers that move the metric. Fix the outlier rather than buffing everything else, which only creates power creep.
- Re-run the identical benchmark. Report before → after for each metric and anything else that moved.
- Record why a number changed in the commit message or a balance log, so the next pass knows.

## Curves and economy

- Choose linear, percentage or stepped growth on purpose. Percentage growth compounds, so compare hits-to-KO at level 1 and at the cap.
- Price items and abilities from their effect (damage, healing, turns saved) and their availability. Each tier should be a clear but optional upgrade, often 15–30% better.
- Estimate income per battle × battles per chapter against what the player should afford by then.

## Report

For each metric give before, after, target, runs and seeds, and notes. Finish with risks (untested matchups, AI caveats) and what to playtest by hand.
