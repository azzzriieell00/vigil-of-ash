# Changelog

Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versioning: SemVer (0.x = pre-release).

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
