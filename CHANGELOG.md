# Changelog

Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versioning: SemVer (0.x = pre-release).

## [Unreleased] — visual overhaul (brief 30)
### Added
- **Asset pipeline (tools/blender):** headless Blender pipeline — anatomical masses fused by voxel
  remesh, smoothing, sculpt layers (lumps, drip ridges, sagging pockets, pores, rib grooves, carved
  sockets), QuadriFlow quad retopology for the game mesh, conforming bone/armour plates, high→low bakes
  (normal, AO, part IDs, curvature, height) composited into albedo + ORM, armature whose bones are the
  gameplay joints, distance-based skin weights with rigid parts, glTF export with Godot import settings.
- **Tallow Hound rebuilt** as a sculpted, skinned, PBR-baked creature (≈28k-triangle game mesh from a
  ≈730k-triangle sculpt, 2048² maps): sloping hyena back, deep narrow chest, tucked waist, rib ridges,
  dorsal spines, charred skull plates, hollow sockets, separate jaw with a crowded grin, jointed toes
  with hooked claws, belly drips and spine candles.
- **Hollow Thrall rebuilt** as a sculpted, skinned humanoid (≈56k-triangle game mesh, 2048² maps): emaciated
  body, deep cowl over a void face with ember eyes, mantle, torn gambeson exposing the ribs, rag-strip
  skirt, trousers and grave-cloth wraps, corroded cuirass with a medial ridge, left pauldron and lame,
  greaves and knee cops, leather belt, pouch and bracers. Garments are shells lifted off the body;
  cloth weave, rust pitting, leather grain and skin wrinkles are baked procedural detail.
- `SkinnedModel`: drives imported skeletons from the existing procedural joints, so animation, poses,
  sockets and AI are unchanged; primitive body kept as an automatic fallback.
- Flame shader for wicks (upright billboard, hot core, flicker); subsurface wax shading.
- Visual acceptance tool `tools/creature_shots` (close / gameplay / far, ash / storm / interior,
  animation frames, combat) and `tools/model_check.gd` (bones, skin, maps); 2 new integration tests (75).
- **Trailer tools:** `tools/trailer_capture` films scripted shots of real gameplay with Godot's Movie
  Maker (frame-exact, HUD hidden); `tools/trailer_edit.py` cuts them to an edit list with grading,
  2.35:1 letterbox, grain, punch-ins, chromatic aberration, flash cuts and ember title cards;
  `tools/trailer_score.py` synthesises an original score (drones, choir pads, ostinato, braams, taiko,
  risers, the bell) mixed with the game's own sound and mastered to −14 LUFS behind a peak limiter.
  First trailer: 68 s, 1280×720, 30 fps.
- Lantern flames use the flame shader (upright billboard) instead of an emissive sphere.
- 2 new integration tests (77).
### Fixed
- BUG-024 … BUG-035 (bake pipeline, re-import of rebuilt models, garment weights, retopo seams,
  solidify spikes, hound jaw direction, headless material error, near-black albedos).
- BUG-036 hound bites drew a phantom blade trail; BUG-037 sword trails read as flat white sheets.
- BUG-038 quitting with sound playing reported leaked audio playbacks; Quit and window close now
  release all sound first (`AudioManager.quit_game()`, check: `tools/quit_check`).

## [0.3.0] — 2026-12-17
### Added
- **Protagonist (brief 25):** original "Ashen Vigil" armour on an engraved blacksteel PBR set (gold
  filigree, emissive oath-runes), layered spiked pauldrons, pointed visor with ember eyes and swept
  horns, cowl, curved three-segment royal cloak on spring-damper bones; equipment-driven appearance
  (two armour sets, two helms, hooded bare head), helmet toggle (H); inscriptions breathe, gather while
  charging and flare on criticals/perfect parries, lighting nearby surfaces.
- **Creature (brief 26):** the Tallow Hound — original quadruped with its own skeleton, trot/run gaits,
  bite / lunge / rear-claw / pounce, dormant ambush state, pack howl, back weak point, fire weakness,
  synthesized voice; bestiary with knowledge tiers.
- **VFX & weapon physics (brief 28):** blade rune channel and blade light, charge-gathering embers,
  wall recoil (blades never pass through walls), material-aware impacts (stone/wood/metal/earth),
  surface footsteps, equip-load roll tiers, ash/rain/storm weather with lightning, wet surfaces,
  photosensitivity option.
- **Architecture (brief 29):** weathering shader (moss on up-faces, grime from the floor, rain
  streaks), pointed arches, ribbed vaults, twin spired towers, rose window, gargoyles, stained-glass
  light shafts, bookshelves, sarcophagi, weapon rack, breakable crates/barrels, illusory wall and a
  hidden reliquary with a new lore item.
- 17 new integration tests (73 total).
### Fixed
- 7 further defects; see documentation/BUG_TRACKER.md (BUG-017 … BUG-023).

## [0.2.0-slice] — 2026-12-17
### Added
- Godot 4.4 project (Forward+, OpenGL fallback), autoload architecture, physics layers, input map
  (keyboard/mouse + gamepad).
- Third-person controller: momentum, sprint, roll/backstep with i-frames, jump, fall damage,
  guard, parry/perfect parry, flask, hit reactions, death; lock-on camera with target switching,
  spring-arm collision, shake.
- Data-driven combat: `AttackData` frame data, light combos, heavy and charged heavy, ripostes,
  backstabs, poise, posture, burn status, deterministic damage formula; longsword and dagger.
- Procedural knight rig with AnimationTree (locomotion blend space, upper-body guard layer,
  time-scale) and attack clips generated from frame data.
- Hollow Thrall and Thrall Vanguard: vision/hearing perception, 10-state AI, reactive defence,
  attack tokens, leash/return.
- Boss: Calvaine, the Bell-Warden — two phases, invulnerable telegraphed transition, shockwaves,
  leap slam, fire waves, intro cinematic, rewards, encounter reset.
- Level "The Stilled Belfry": courtyard, gatehouse, nave, side chapel, corridor shortcut, stair
  ascent, open-air belfry arena; navmesh baked at load.
- Lanterns (rest, level up, temper), pickups, inscriptions, ember remnants, shortcut gate.
- Inventory/equipment with item details and comparison; six-attribute progression.
- Versioned, checksummed, backup-rotated saves with migration and validation.
- Settings: Low/Medium/High/Ultra presets, audio buses, sensitivity, invert Y, camera shake,
  subtitles, FPS counter.
- HUD, title screen with live 3D scene, pause, settings, lantern and inventory menus.
- Procedural texture and audio generators; synthesized SFX, ambience and three music layers.
- 55 automated tests (unit + integration on the real level), log scan for runtime errors,
  CPU benchmark, screenshot tour, GitHub Actions workflow, export presets.
### Fixed
- 16 defects found by the test suite and screenshot review — see documentation/BUG_TRACKER.md.
