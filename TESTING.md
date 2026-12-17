# Testing

## How to run
```bash
./tools/run_tests.sh        # all tests, JUnit XML to test-results.xml, fails on runtime script errors
godot --headless --path . res://tests/test_runner.tscn -- --filter=combat --verbose   # subset
./tools/benchmark.sh        # CPU simulation cost
xvfb-run godot --path . --resolution 1280x720 res://tools/screenshot_tour.tscn -- /tmp/shots high
```

## Latest results (2026-12-17, v0.3.0 + visual overhaul, Godot 4.4.1, Linux, 2 vCPU, no GPU)

| Suite | Tests | Result |
|---|---|---|
| Unit: combat math, progression, scaling | 5 | pass |
| Unit: health, stamina, poise/posture, burn | 4 | pass |
| Unit: data integrity (resources, frame data, poses, assets, inputs, scenes) | 8 | pass |
| Unit: inventory, equipment, leveling, upgrades, flasks, remnants | 5 | pass |
| Unit: saves (round trip, backup, tamper, missing, validation, migration, future version) | 7 | pass |
| Integration: boot + nav connectivity, movement/momentum, **full critical-path walk**, shortcut walk, jump/fall damage | 5 | pass |
| Integration: blade hits with exact damage, combos/charged, enemy hit vs roll i-frames, guard, parry→riposte, backstab, flask, kill rewards, lock-on, greatsword moveset | 10 | pass |
| Integration: AI sight/engage, walls block sight, hearing, AI lands hits, attack tokens, boss phases + phase-2 moveset, boss rewards, intro cinematic + reset on death, death/respawn/remnant, lantern rest + level up, pickup + equip, save/continue in world | 12 | pass |
| Integration (v0.3): protagonist armour/appearance swaps, helmet toggle persistence, cloak secondary motion, charging glow + light | 5 | pass |
| Integration (v0.3): weathered tagged materials, crate debris + cleanup, illusory wall → walk into reliquary, blade recoil off walls, surface footsteps, equip-load rolls, rain/wetness/lightning/photosensitivity; every sound stopped before quit | 8 | pass |
| Integration (v0.3): hound rig + moveset hits, back weak point, ambush wake + hunt, noise wakes pack, bestiary tiers + save; only drawn blades leave trails | 6 | pass |
| Integration (visual overhaul): sculpted hound and thrall mount as skinned models; every bone stays on its gameplay joint across extreme poses; hound jaw opens downward; thrall keeps ember eyes and weapon grip | 2 | pass |
| **Total** | **77** (826 assertions) | **77 pass, 0 fail**; zero runtime script errors in the log (expected engine lines: one JSON parse error from the deliberate corrupt-save test, then recovery from backup; the runner's exit-time report, KI-008) |

**Performance (CPU, headless):** 1.25 ms per simulated frame (v0.3; was 0.83 ms in v0.2) over 2,400 frames with all enemies,
AI, AnimationTrees, physics and navigation running (budget 8 ms). Level build + startup ≈ 1.1 s.
**GPU/rendering performance is not measured**: only a software rasterizer (llvmpipe) was available.

**Visual verification:** 13 screenshots rendered through Forward+ (Vulkan via lavapipe) covering
the courtyard, graveyard, live combat, gatehouse, nave, chapel, Ash Veil, boss phases 1 and 2, and
the title screen. Findings fed BUG-011, -012, -016 and a prompt bug fixed in the arena.

**Exported build:** the Linux export was launched headless (title screen and the full level) with
no errors. The Windows `.exe` was exported but could not be launched here (no Windows machine).

## What automated tests cannot tell you
- Game feel (responsiveness, weight, camera comfort) needs human playtests.
- Audio was validated for existence and wiring, not listened to by a human.
- Animation quality is judged from screenshots, not motion.

## Methodology notes
- Integration tests load `game.tscn`, remove scripted enemies where isolation matters, and spawn
  actors at known positions (`tests/integration/world_test_case.gd`). Hit tests use the real animated
  rig and Area3D hitboxes; expected damage is computed with the same `DamageCalculator`.
- Hit-stop is disabled in tests (`GameWorld.hitstop_enabled`) so physics time stays deterministic.
- Godot 4.4 offers no in-engine hook for runtime script errors, so `run_tests.sh` scans the log.
