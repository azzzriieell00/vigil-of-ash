# Contributing

## Branches
- `main` — releasable, tagged (`v0.2.0-slice`, ...)
- `develop` — integration branch; PRs target this
- `feature/<topic>` — one feature or fix per branch

## Before you open a PR
```bash
./tools/run_tests.sh          # must pass, and must log zero runtime script errors
./tools/benchmark.sh          # simulation must stay under 8 ms/frame
```
Add or update a test for every gameplay change. Integration tests load the real level
(`tests/integration/world_test_case.gd` has helpers for placing actors).

## Code style
- Typed GDScript everywhere (`var x: float`, typed returns). Tabs for indentation.
- `snake_case` files/functions, `PascalCase` classes, `UPPER_CASE` constants.
- One responsibility per script; talk across systems with `EventBus`.
- Connect to `EventBus` with **bound methods, never lambdas** (lambdas are not auto-disconnected).
- Frame data and balance live in `resources/*.tres`, not in code.
- Never reference a file that doesn't exist; `test_data_integrity` checks assets and poses.

## Commits
Imperative subject (`Add charged heavy attack`), body explains *why*. Keep commits focused.

## Assets
Read ASSET_CREDITS.md first. No unlicensed assets, ever. Large binaries go through Git LFS.
