# Crystal Front

Original 3D low-poly RTS in Godot 4.8 (GDScript, standard build). One player against a computer opponent, two factions.
`README.md` has the play, bench and export commands. The design is in `docs/superpowers/specs/`, the milestone plans in `docs/superpowers/plans/`.

## Tests

```
godot --headless --path . --import                                  # once, after adding or changing assets
godot --headless --path . tests/test_runner.tscn                    # full suite, ~3 min
godot --headless --path . tests/test_runner.tscn -- --only=test_combat
python3 tools/test_reports.py                                       # reports viewer (tools/reports.py)
```

- Last line is `PASSED n` or `FAILED n: <names>`. Run the focused file while working, the full suite before a PR.
- Any engine error printed during a test fails that test, even when its asserts pass.
- A test is a `tests/test_*.gd` file extending `TestCase` with `test_*` methods; the runner finds it on its own. `tests/arena.tscn` is the small world for scene tests.
- Before calling a gameplay change done, also go through the relevant checks in `docs/PLAYTEST.md`.

## Where code goes

- `scripts/core/`: pure rules (`RefCounted`, no scene access): combat, placement, production queue, AI decisions, HUD rules. Put new game logic here first, so a plain unit test can cover it.
- `scripts/game/`: glue that applies the rules to the live match (`Orders`, AI controller, player input, match setup). The player and the AI spend money only through `Orders`, so new buy or cancel actions go there.
- `scripts/autoload/`: singletons `Game` (registry of sides and entities), `Effects`, `Sfx`, `DebugTools`.
- `scenes/`: nodes and their scripts (units, buildings, HUD, menus, map).
- `data/`: unit, building and faction stats as `.tres` resources, loaded through `data/defs.gd`.
- `tools/make_*.py`: generators for the unit and building scenes, icons, map and sound effects. To change a model, edit its generator and re-run it from the repo root (`python3 tools/make_units.py`), then re-import.
- Commit the `.uid` file next to every new script or resource.

## Workflow

- Each task starts on a new branch from an up-to-date `main`. When finished: push, open a PR on `EdibHamzaArslan/crystal-front-rts`, and leave the merge to the user.
- Write to the user in simple English, with concrete lists. They want a finished, working result, not options to finish themselves.
- All assets stay original (CC0). Credit anything new in `CREDITS.md`.

## Playtest reports

F9 in a match saves `reports/report_NNN.png` + `.txt` (game state; entities are numbered `#N`, and `*` marks the selected ones). The user browses them with `python3 tools/reports.py` (http://localhost:8765) and writes a note and a label into `report_NNN.json`.

When the user says "read the new reports": for each `report_NNN.json` with a non-empty note and either no `report_NNN.claude.md` or a `.json` newer than it (the user corrected the note), read the note, the txt and the png, check the code involved, and write `report_NNN.claude.md` in simple English:
- **You saw:** the problem or idea in your own words
- **The state shows:** the facts from the txt that matter (entity numbers, orders, distances)
- **Likely cause:** the code involved, as `file:line` (for an idea: where it would go)
- **Planned change:** what you would do, in 1 to 3 lines

Don't change any code until the user confirms the reading. Never edit their `.json`.

## Karpathy rules

These bias toward caution over speed. For trivial tasks, use judgment.

### 1. Think before coding

Don't assume. Don't hide confusion. Surface tradeoffs.

- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them; don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

### 2. Simplicity first

Minimum code that solves the problem. Nothing speculative.

- No features beyond what was asked.
- No abstractions for single-use code.
- No flexibility or configurability that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.

Ask: would a senior engineer say this is overcomplicated? If yes, simplify.

### 3. Surgical changes

Touch only what you must. Clean up only your own mess.

- Don't "improve" adjacent code, comments or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it; don't delete it.
- Remove imports, variables and functions that your own change made unused. Leave pre-existing dead code unless asked.

The test: every changed line traces directly to the user's request.

### 4. Goal-driven execution

Define success criteria. Loop until verified.

- "Add validation" → write tests for invalid inputs, then make them pass.
- "Fix the bug" → write a test that reproduces it, then make it pass.
- "Refactor X" → tests pass before and after.

For multi-step tasks, state a brief plan:

```
1. [Step] → verify: [check]
2. [Step] → verify: [check]
3. [Step] → verify: [check]
```
