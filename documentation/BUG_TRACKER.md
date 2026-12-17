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
| BUG-024 | Pipeline | Every Cycles bake (AO, emit) came back pure black although `bake()` reported success: this Blender build has no OpenImageDenoiser and denoising is on by default. An early probe only checked that the bake *ran* | Pixel statistics on the baked maps | Denoising off in the pipeline; every bake now logs mean/std of its pixels |
| BUG-025 | Pipeline | ID/roughness maps baked into sRGB images came back gamma-encoded, so part masks never matched | Same | Data bakes use Non-Color images; albedo converted linear→sRGB once at the end |
| BUG-026 | Pipeline | AO blotched black over half the hound: the work-in-progress sculpt and the game mesh lie on the high-poly surface and occluded its AO rays | Baked map review | Only the high and low meshes take part in a bake; the low mesh is invisible to rays |
| BUG-027 | Pipeline | Skull plates and brow plates snapped onto the paws ("nearest surface" from a centre at ground height) | Clay preview close-up | Plates are seeded above the surface they belong to (ray-cast heights) |
| BUG-028 | Pipeline | Claws were flung away from the feet: the bend deformer pivots around the object origin, which was the world origin after applying transforms | Clay preview | Claws are curled analytically in local space, then placed |
| BUG-029 | Animation | Hound "open jaw" poses rotated the jaw *up* into the skull (+X swings a forward-pointing bone upward) — invisible on the primitive body, obvious on a real jaw | Pose render of the skinned model | Jaw angles negated; integration test asserts the bite opens downward |
| BUG-030 | Tests | Headless dummy renderer logged `material is null` when the hit-flash overlay was applied to a skinned mesh without a material override | Full suite log scan | Single-surface imported meshes get a `material_override` |
| BUG-031 | Pipeline | Rebuilt models with new skin weights were never re-imported: Godot fingerprints only the `.gltf` JSON, which is identical when just the `.bin` changes | Pose render unchanged after a rebuild; import timestamps | Exporter stamps a hash of the .bin and textures into the glTF; test runner imports twice (scenes after textures) |
| BUG-032 | Skinning | Thrall's rag skirt flared sideways with every arm swing: distance weighting bound it to the hands hanging beside it | Pose render | Part-aware weights: garments only follow the bones they hang from |
| BUG-033 | Pipeline | Dark seam/holes down the centre of garments: symmetric QuadriFlow output is two unwelded halves, which split when shells are pushed out | Clay preview | Weld after retopology; humanoid retopo without forced symmetry |
| BUG-034 | Pipeline | Long spikes shot out of shells at folded corners (Solidify "even thickness") | Clay preview | Even offset off, thickness clamp, dangling faces removed before thickening |
| BUG-035 | Visual | Thrall read as a black silhouette away from the player: near-black albedos under weak fill light | Acceptance captures | Albedos moved into a plausible PBR range; global fill/SSAO balance is part of the atmosphere pass (KI-015) |
| BUG-036 | VFX | Tallow Hound bites drew a phantom sword trail: `hound_jaws` has no blade mesh, yet every enemy attack started a 0.55 m ribbon ahead of the jaw (a pale wedge in front of the lunge) | Trailer capture review | Only weapons with a drawn mesh (`mesh_style` set) start a trail; regression test `test_only_drawn_blades_leave_trails` |
| BUG-037 | VFX | Sword trails read as flat white polygons up close: the ribbon was filled uniformly from hilt to tip | Trailer capture review | The trail is a swipe: transparent at the hilt edge, brightest along the tip's path, fading with age (11 samples, warmer, lower alpha) |
| BUG-038 | Audio | Quitting while ambience loops and music were playing left their playbacks registered with the AudioServer: "ObjectDB instances leaked" and "3 resources still in use" at every exit (earlier filed as engine noise, KI-008) | Release check with `--verbose` | `AudioManager.quit_game()` stops every player, blocks new sounds and lets the audio thread release them before quitting; Quit buttons and window close use it; test `test_silence_all_stops_every_player` |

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
| KI-009 | Medium | Protagonist, Warden and Calvaine are still primitive-built (Tallow Hound and Hollow Thrall are now sculpted, skinned models); with the helm off there is no face (cowl over shadow) |
| KI-013 | Low | Skinned models follow procedural joint animation (no IK foot planting, no muscle/jiggle bones yet); hind legs are modelled straight and bend at the hock |
| KI-015 | Medium | Level fill light is weak and SSAO strong: dark-clad characters away from the player's ember light read as silhouettes (atmosphere pass) |
| KI-014 | Info | Models are procedurally sculpted by script (tools/blender), not hand-sculpted by an artist — see VISUAL_OVERHAUL_PLAN.md for what a production art team or licensed scans would add |
| KI-010 | Low | Hound uses one hitbox at the jaw for all attacks (claw swipes lead with the head) |
| KI-011 | Low | Breakables and the illusory wall are not part of the baked navmesh (enemies may path into crates) |
| KI-012 | Low | No ladders, climbing, crouch or swimming yet (brief 28 D) |
| KI-008 | Info | Exit-time leak reports from headless *tools*: the game's own exits (Quit buttons, window close) release all sound first and exit clean (BUG-038, `tools/quit_check`). The test runner still reports, at its exit, the last test world's sound playback and SceneTreeTimers/Tweens pending at quit; runs ended with `--quit-after` bypass the game's quit path and report the running loops. Inspected with `--verbose` |
