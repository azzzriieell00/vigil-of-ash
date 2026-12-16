# Asset Pipeline and Replacement Requirements

The slice deliberately uses runtime-built stand-ins so every system could be finished and tested
without art. This document is the contract for replacing them.

## Characters (highest priority)

**Current:** `KnightRig` — 17 `Node3D` joints with primitive meshes; animated by rotation tracks.

**Replacement requirements**
- Blender → glTF 2.0 (`.glb`), Git LFS. Real-world scale (1 unit = 1 m), +Y up, facing −Z.
- Skeleton bone names **must include** the joint names in `RigPoses.JOINTS`
  (`Hips, Spine, Chest, Neck, Head, ShoulderR/L, ElbowR/L, HandR/L, ThighR/L, KneeR/L, FootR/L`)
  so existing tooling and filters map 1:1. Add a `Grip` bone/attachment under `HandR`
  oriented with the blade along −Z, rotated −40° about X relative to the hand.
- Budgets: player 25–40k tris, LOD1 50%, LOD2 20%; 4K→2K texture sets (BaseColor, Normal OpenGL,
  ORM). Boss 60k tris max.
- Cloth (cape, tabard, robes): separate meshes; SoftBody3D only on Medium+ presets, otherwise the
  existing `cloth_sway` shader.
- Facial detail: player wears a closed helm (by design); boss face is hidden behind the bell helm.

**Swap procedure**
1. Instance the `.glb` under `Model`, replace `KnightRig.build()` with a loader that maps
   `joints[name]` → `Skeleton3D` bones (use `BoneAttachment3D` for `Grip`).
2. Keep `AnimationTree` structure (`sm`, `guard_blend`, `ts`); replace generated clips with imported
   ones **of identical duration** to the AttackData frame data (the data-integrity test will be
   extended to assert this).
3. Enable root motion only for clips without gameplay-driven lunges.

## Animation

**Current:** procedurally keyed poses; gait cycles from sine functions; attacks built from
`AttackData`. **Known gaps:** foot sliding, no foot IK, no two-hand IK on the Clapper, simple strafes.
**Replacement:** mocap or keyed clips per the list in GAME_DESIGN_DOCUMENT §4; author attacks to the
frame data; add `SkeletonIK3D`/`LookAtModifier3D` for feet and head.

## Environment

**Current:** `LevelBuilder` boxes, cylinders and arches with triplanar PBR materials, collision on
every structural piece (navmesh bakes from colliders).
**Replacement:** a modular kit (walls 4 m grid, arches, pillars, stairs, roof pieces) in Blender with
trim sheets and vertex-painted grime; keep the same footprints so the tested navigation and
critical-path walk stay valid. Use `OccluderInstance3D` per room and `VisibilityRange` LODs.

## Audio

**Current:** synthesized WAVs. **Replacement:** recorded/licensed Foley (armour, footsteps per
surface, sword impacts per material), a composed score with stems matching the three layers
(explore, boss P1, boss P2), and voice recordings for Calvaine's three lines + barks.
Delivery: 48 kHz, OGG Vorbis for loops/music (LFS), WAV for short SFX. Keep file keys identical
(`assets/audio/sfx/<key>.wav`) so no code changes are needed.

## Textures

`tools/generate_textures.py` sets are 512² and tile. Replacements: same folder/file names
(`albedo.png`, `normal.png` OpenGL, `roughness.png`) keep every material working.
