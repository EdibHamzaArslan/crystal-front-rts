# Crystal Front

A small, original real-time strategy game made with Godot 4 (3D low-poly):
build a base, harvest crystal ore, train an army and destroy the enemy base.

Work in progress. See `docs/superpowers/specs/` for the design.

## Run the tests

Needs Godot 4.8 (`godot` on your PATH).

```
godot --headless --path . --import          # first time only
godot --headless --path . tests/test_runner.tscn
godot --headless --path . tests/test_runner.tscn -- --only=test_combat
```

The last line is `PASSED n` (exit code 0) or `FAILED n: <names>` (exit code 1).
