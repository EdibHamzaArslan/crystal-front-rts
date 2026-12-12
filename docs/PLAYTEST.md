# Playtest checklist

Run `godot --path .` (or the exported build). Tick each box. Note anything odd under "Issues" at the bottom.

## Match flow
- [ ] Main menu shows two factions. Pick Azure, press Start. The match loads with your HQ in view.
- [ ] Play a full match as Azure and win. The Victory screen shows match time, units built and lost.
- [ ] Play a full match as Crimson and lose on purpose (do nothing, let the AI win). The Defeat screen shows.
- [ ] From the end screen, Play Again starts a fresh match (money, units, buildings all reset).
- [ ] From the end screen, Main Menu returns to the menu.
- [ ] No crash and no stuck state in either match.

## Economy
- [ ] Build a Refinery. A harvester appears and starts carrying crystal. Money goes up.
- [ ] Destroy your Refinery while a harvester works. The harvester goes to another refinery, or waits if none.
- [ ] Build a second Refinery and check the harvesters use it.
- [ ] Money cannot go below zero and you cannot start something you cannot afford.

## Production
- [ ] Build every building: Power Plant, Barracks, Refinery, War Factory. Locked ones unlock after their requirement.
- [ ] Train every unit: Soldier, Rocket Soldier, Tank, Harvester. Each appears at its factory.
- [ ] Place a building: the green/red ghost matches whether it is allowed. Esc cancels placing.
- [ ] Cancel a queued item: the money comes back in full.
- [ ] Cancel a building under construction: the money comes back.
- [ ] Destroy a factory with items in its queue: the queued money is refunded.
- [ ] Low power: destroy the Power Plant and see production get visibly slower (and the power bar goes red).

## Combat
- [ ] Select with a click, box drag, and Shift to add. Right-click moves and attacks. X stops.
- [ ] Counter triangle: in small equal-cost fights, Soldier beats Rocket Soldier, Rocket Soldier beats Tank, Tank beats Soldier.
- [ ] Units shoot with visible effects and sounds; explosions on death.
- [ ] Units walk around buildings and rocks and do not get stuck in a crowd.

## AI
- [ ] The computer builds a base, harvests and sends attack waves.
- [ ] It defends its base when you attack it.
- [ ] It does not cheat in an obvious way (no instant units, no army from nowhere).

## UI and audio
- [ ] Minimap shows buildings and units. Clicking on it moves the camera.
- [ ] Camera: WASD, arrows, screen edge, middle-drag and wheel zoom all work.
- [ ] Esc pauses the game. The volume slider changes sound loudness. Resume continues the game.
- [ ] Restart from the pause menu works.
- [ ] Messages show for events (under attack, production ready, low power).

## Performance
- [ ] A big fight (about 50 units each side) stays smooth, no stutter.
- [ ] `godot --path . -- --bench` prints `BENCH avg_fps=...` with avg_fps of 60 or more.

## Issues
(write them here)
