# Bug Tracker

Real defects found while building and testing the slice. "Found by" says what caught it.

## Fixed

| ID | Area | Bug | Found by | Fix |
|---|---|---|---|---|
| BUG-001 | Save | Checksum would fail after every load: JSON round-trips turn ints into floats, changing the text | Design review before first run | Payload stored as an exact JSON string; checksum over those bytes |
| BUG-002 | Combat | Burn status dealt one extra tick (float error left `time_left` at ~1e-16 > 0) | Unit test `test_burn_status` | Clamp each tick to remaining time |
| BUG-003 | Save | When main save and backup both failed, the error reported was the backup's ("missing"), hiding the real cause (tampering) | Unit test `test_tamper_detected` | Report primary reason + backup reason |
| BUG-004 | Tests | Runner hung forever when a test file had a parse error (Godot returns a non-null broken script) | Full-suite run | Check `can_instantiate()`; report as failure |
| BUG-005 | Level | Player wedged on pews in the nave: aisle only 1.6 m, narrowed further by tilted "broken" pews | Integration test walking the critical path | Shorter pews, 3.6 m aisle |
| BUG-006 | Design | A non-perfect parry only staggered enemies — breaks genre expectation that parry ⇒ riposte | Integration test `test_parry_opens_riposte` | Any parry opens a riposte; perfect parry lasts longer and refunds stamina |
| BUG-007 | Combat | Perfect-parry stamina refund via negative `spend()` could overfill stamina | Code review of BUG-006 fix | `StaminaComponent.restore()` with clamp |
| BUG-008 | Boss | Phase-2 weapon ignition silently aborted: `local_coords` set on ParticleProcessMaterial (wrong class) — fire never appeared | Runtime `SCRIPT ERROR` in boss test log | Property set on the emitter only; `run_tests.sh` now fails on any runtime script error |
| BUG-009 | Engine use | 16 "Lambda capture was freed" errors: HUD/camera/world connected lambdas to the global EventBus; lambdas aren't auto-disconnected when their owner frees | Log scan in `run_tests.sh` | Bound methods everywhere on the global bus; one-shot particles free via their own `finished` signal |
| BUG-010 | Tests | Frame-budget test used Performance monitors that include idle time in headless mode (reported 12–34 ms; real cost 0.84 ms) | Contradiction with process CPU time | Replaced with `tools/benchmark.sh` (unthrottled `--fixed-fps` timing) |
| BUG-011 | Visual | Scenes far too dark; characters were silhouettes; combat windups unreadable | Screenshot tour | Exposure/ambient/moon pass, moon shafts in the nave, chapel fill light, faint sigil light on the player |
| BUG-012 | Camera | Fighting near the arena door, the spring arm stopped on the Ash Veil and the veil filled the screen | Screenshot tour (phase 2 shot) | Veil fades out near the camera |
| BUG-013 | Boss | Walking through the veil teleported the player inside its collider; depenetration would push them back | Code review | Veil collision disabled during the traversal tween |
| BUG-014 | Level | Altar dais (0.4 m) and stair ascent were unclimbable: CharacterBody3D has no step-up | Code review | Hidden collision ramps under visual steps |
| BUG-015 | Boss | Calvaine spawned facing away from the entrance | Code review | Spawn yaw 180° |
| BUG-016 | Visual | Cobblestones read ~0.6 m wide, bricks oversized | Screenshot tour | Texture scale pass |

| BUG-017 | Visual | Whole protagonist armour glowed orange: StandardMaterial3D's emission operator defaults to *Add*, so the rune mask was added to a flat colour | Pose render | `EMISSION_OP_MULTIPLY` |
| BUG-018 | Visual | Cloak read as three flat boards | Pose render | Curved cloth bands wrapping the shoulders |
| BUG-019 | Physics | Wall recoil never triggered: a scripted edit targeted `if` but the code said `elif`, so the hook was silently not inserted | Integration test `test_blade_recoils_off_walls` | Inserted correctly; edits now assert their anchor exists |
| BUG-020 | Physics | Blade ray started inside the wall when the keeper stood against it, and rays from inside colliders report nothing | Same test | Cast from the chest, `hit_from_inside = true` |
| BUG-021 | Combat | Weaknesses impossible: absorption was clamped at 0, so negative absorption (fire weakness) did nothing | Code review while adding the hound | Clamp to −1…0.95 |
| BUG-022 | Build | Level material fields typed `StandardMaterial3D` rejected the new weathered ShaderMaterials (whole level failed to compile) | Smoke run | Typed as `Material` |
| BUG-023 | Tests | Two outdated test assumptions (unarmoured start; linear weak-point damage) | Full suite | Tests now compute expectations from the real data and formula |

## Known issues (open)

| ID | Severity | Issue |
|---|---|---|
| KI-001 | Medium | Procedural characters are stylised, not realistic (see ASSET_PIPELINE.md) |
| KI-002 | Low | Foot sliding in locomotion; strafes are simplistic |
| KI-003 | Low | Two-handed weapons: left hand is posed, not IK-locked to the haft |
| KI-004 | Low | Equipped armour changes stats but not the character's look |
| KI-005 | Low | Cape can clip through legs during rolls |
| KI-006 | Info | Rendering performance on real GPUs is unmeasured (only software rendering available while building) |
| KI-007 | Info | Game feel has been verified by automated simulation and screenshots, not yet by a human playtest |
| KI-009 | Medium | Protagonist and hound are still primitive-built: no sculpted anatomy, skin, hair, facial rig or muscle deformation; with the helm off there is no face (cowl over shadow) |
| KI-010 | Low | Hound uses one hitbox at the jaw for all attacks (claw swipes lead with the head) |
| KI-011 | Low | Breakables and the illusory wall are not part of the baked navmesh (enemies may path into crates) |
| KI-012 | Low | No ladders, climbing, crouch or swimming yet (brief 28 D) |
| KI-008 | Info | Exit-time leak reports in headless runs: inspected with `--verbose`, they are audio playbacks held by the dummy audio driver and pending timers at quit (static caches are now cleared on exit) |
