# Development Roadmap

## Done — v0.2.0 "Stilled Belfry" vertical slice
Phases 1–3 complete, 4–7 partial: preproduction docs, project architecture, player controller and
camera, data-driven combat, two enemy archetypes with perception AI, two-phase boss with intro
cinematic, interconnected level with a shortcut, lanterns, inventory/equipment/progression, saves,
settings presets, procedural textures/audio, HUD and menus, automated tests and CI.

## Next — v0.3 "First playtest"
- [ ] Human playtest pass on real hardware (Windows + Linux, mid-range GPU); tune timings from data
- [ ] GPU profiling per preset; occluders per room; LOD via `visibility_range`
- [ ] Key rebinding UI and controller button glyphs
- [ ] Hit-direction reactions (front/back/left/right) and death variants
- [ ] Foot IK and head look-at

## v0.4 "Arsenal"
- [ ] Greatsword, spear, axe, hammer movesets (data types already exist)
- [ ] Bow (projectile system shares `AreaHazard`) and one ember sorcery
- [ ] Visible armour sets; armour weight → roll speed tiers
- [ ] Shield (guard + parry variant)

## v0.5 "Voices"
- [ ] NPC + dialogue system (branching, item-gated), first NPC: a surviving Penitent
- [ ] Quest log and one side quest; world-state flags already persist
- [ ] Recorded voice for Calvaine and barks (licensed/original only)

## v0.6 "Below"
- [ ] Underground crypt area under the nave, second lantern, second boss
- [ ] Map screen; level streaming between areas
- [ ] Rain/thunder weather variant over the courtyard

## v1.0 content target
Full kingdom of Oremund (6–8 areas), 6 bosses, 3 endings, production art and score.

## Art production (parallel track)
See documentation/ASSET_PIPELINE.md: characters → animation → environment kit → audio.
