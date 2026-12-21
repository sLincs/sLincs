# World map

Lincs is the son of the King of Valdenhien. His father and three uncles rule one kingdom each on a single continent. The journey starts on its far west coast.

## Playing

The game opens on the title screen (`scripts/play.sh`). **New Game** departs from Westhaven, **Continue** loads the most recent save and **Load Game** lists the five slots. Run `scripts/play.sh world` to skip the title. The standalone opening battle (`scripts/play.sh opening_ambush`) also offers **World map** on victory. All paths lead to the same journey. In a debug build, `scripts/play.sh world --atlas` previews the full network with a fresh party, skipping the story. Add `--seed=N` to reproduce a run. The default seed is 1.

- Choose a blue marker or its label with the mouse. Arrows or the D-pad select by direction. Q/E or LB/RB cycle through all visible places, including towns without an open road. Escape, B or right-click returns the selection to the party.
- Crowns mark capitals. A gold pennant marks the next story event. Selecting a reachable destination highlights the shortest route and shows the intermediate settlements, number of battle spots and chance per crossing. Press **Travel**, Enter or A to go.
- Lincs walks through each bend and green marker. Each green battle spot starts a fight on 40% of crossings, in either direction, so walking back and forth between towns is a way to grind. Winning a fight and choosing **Continue journey** resumes at that spot. On defeat or draw, retry the same fight or return to the last settlement with the pre-fight party. Passing through a story location never triggers its scene. Stop there and confirm the scene to open the next roads.
- **Party**, Tab or RT opens the party menu between trips after the opening fight: Units, Inventory and Options (settings). Equipment, jobs, inventory, JP and permanent losses carry through victories.

## Towns and saving

Select the settlement the party stands in (Escape, B or right-click selects it) and choose **Enter town**. The town menu offers:

- **Save game**, only in large towns: the four capitals, crowned on the map. In other towns it stays greyed out with the reason. Pick one of five slots. Overwriting a slot asks first.
- **Load game** in any town. Loading asks first, because progress since the last save is lost.
- **Party** opens the party menu over the town and returns to it.
- **Quit** asks first, because progress since the last save is lost. Choose **Cancel**, **Quit to Title Screen** or **Exit to Desktop**. The battle pause menu keeps its own **Return to title** and **Quit to desktop**.

A save keeps the story position, the current town, road wins, the journey's encounter rolls, play time and the whole party (`WorldTravel.to_dict`). Saving happens only between trips, so a walk or pending battle is never saved. Each slot is `user://saves/slot_N.json`. A save is written to a temporary file and read back before it replaces the slot. The previous good save stays as `slot_N.json.bak`, and loading falls back to it if the main file is damaged. `SaveGame` in `game/src/core/save_game.gd` owns the files and their `VERSION`. Bump it, with a migration, whenever a change would stop older saves from loading.

## Draft geography and story

Valdenhien, the family relationship, the west-coast start and the four kingdoms come from the owner. The placement, other names, brief scenes and progression below are proposals. The kings have no assigned personal names.

1. **Valdenhien** in the southwest. Leave Westhaven and win Opening Ambush to open the Salt Road to Barleyford. The ford keeper reveals a fork toward Highmere, the capital, and Larkmill. The king's seal opens the northern border.
2. **Orrenwald** in the northwest. Travel through Briarwick to the court at Alderspire, with a detour to Hartsbay. The court opens the route to Flintgate. The watch opens Brothers’ Pass at the midpoint.
3. **Threnmark** in the northeast. Cross the central mountains to Snowmelt. Travel directly to Veyrcourt or take the high route through Bellscar and Rimeport. The royal writ opens the southern crossing.
4. **Serevain** in the southeast. Copperwash opens the clay roads to Marrowick, Sunstep and Ochreford. The fourth king reveals the shortcut back to Valdenhien. Travel and encounters remain available.

![All four kingdoms](../screenshots/world.png)

## Editing the map

Use **Tactics → Game Data** or edit the following tables in `game/data/`. Coordinates are pixels on the [1672 × 941 chart](../../game/art/world/continent.png), measured from the top left. Keep positions aligned with the terrain, the quarter boundaries in `game/src/world/chart.gdshader` and the chapter views in `world_chart.gd`.

- `kingdoms.json` sets each label position, quarter and the event that reveals it. An empty `after` reveals Valdenhien from the start.
- `settlements.json` sets every blue marker's kingdom, coordinates and capital status. A revealed kingdom shows all its towns at once.
- `world_story.json` orders the scenes. The first event at Westhaven requires the existing scripted battle. The remaining events are short text scenes at the specified places. Event IDs are the gates used by kingdoms and roads.
- `roads.json` defines two-way edges, the event in `after`, the road battles in `battles` and the interior vertices. Each fight picks one of a road's battles at random. Valdenhien's four roads pick from the four Area 1 small and medium maps. The other roads use the two original small maps until their own areas have maps. Each `[x, y]` bends the road. Each `[x, y, percent]` adds a battle spot. Every spot uses 40% for now. The endpoints come from the settlements. The renderer draws new roads first, then the green spots. The shortest route minimizes total distance along the lines, including bends. Each crossing consumes a fresh roll from the journey RNG, independent of combat and loot.
- `road_battles.json` pairs existing terrain with smaller enemy patrols, a chest and reward tables. Use small and medium maps for these random battles. Large and extra large maps are kept for special encounters and boss fights. Enemy IDs fill the map's enemy positions in order. The traveling roster fills player spawns in roster order. The draft balance gives normal JP and loot on victory and one character level every three road wins, capped at 99. Only the opening has a scripted battle so far.

Run `scripts/format-data.sh` and `scripts/test.sh --only=world` after editing. The tests walk the event chain and check that every settlement becomes reachable. Renaming or removing a settlement, item, job or unit can stop existing saves from loading. Run `scripts/test.sh --only=save_game` as well.
