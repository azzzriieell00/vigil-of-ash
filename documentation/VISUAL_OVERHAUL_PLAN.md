# Visual Overhaul Plan (brief 30)

## 1. Inspection findings (v0.3.0)

| Area | Current state | Verdict against brief 30 |
|---|---|---|
| Creatures (Tallow Hound) | Runtime primitives (spheres, cylinders, boxes) on Node3D joints | **Reject**: reads as a geometric animal |
| Humanoids (player, thralls, boss) | Runtime primitives; armour = scaled spheres/cylinders | **Reject**: mannequin-like, flat armour |
| Animation | Procedural pose library + gait builder; timing tied to frame data; rigid parts, no skin deformation | Keep the *system* (it is what makes combat timing exact); replace rigid parts with skinned meshes |
| Architecture | Boxes/cylinders with weathering shader, pointed arches as box chains | **Reject** for hero spaces (nave, gatehouse, belfry) |
| Materials | Procedural tiling PBR + weathering shader | Usable for world surfaces; characters need unique baked maps |
| Lighting/atmosphere | Volumetric fog, moon, fire, stained-glass shafts, weather | Mostly fine; retune after assets change |

Gameplay systems (combat, AI, saves, tests) are sound and must not regress: every visual change
ships only with the full test suite green.

## 2. What this workspace can and cannot do

**Can:** run Blender 4.0 headless (Python), Cycles baking on CPU, Godot 4.4 import/export,
software-rendered screenshots for review.
**Cannot:** hand-sculpt (no artist, no tablet, no interactive viewport), motion capture, reach CC0
asset hosts (Poly Haven / ambientCG are blocked by this workspace's network settings).

So the pipeline below is **procedural sculpting**: Blender builds organic base meshes from
skeleton graphs (skin modifier), adds form and surface detail with layered displacement and
modelled parts, bakes that detail onto an optimised mesh, and rigs it with a real skeleton. This
is a genuine step up from primitives: continuous skinned surfaces that deform, baked normal/AO
detail, modelled armour components with thickness. It is **not** equal to an artist's ZBrush
sculpt. Assets made this way are labelled "procedural production" in ASSET_CREDITS.md, never AAA.

## 3. Pipeline (per asset)

1. Skeleton graph from the gameplay joint layout (`KnightRig.JOINT_LAYOUT`, `CreatureRig.Q_LAYOUT`)
2. Base mesh: Blender skin modifier over the graph, subdivided
3. Procedural sculpt: layered displacement (form, skin/wax/rust, fine pores), modelled parts
   (ribs, teeth, claws, armour plates with solidify + bevel, rivets, straps)
4. High-poly (~300-600k tris) → optimised low-poly (decimate, ~8-25k tris) + automatic LODs in Godot
5. UV unwrap (smart project), bake from high-poly: normal, AO, curvature
6. PBR maps: base colour, roughness, metallic built from part IDs + AO + curvature (edge wear,
   cavity grime), 1024²–2048² (mid-range GPU budget: 8 GB laptop)
7. Armature with bone names = gameplay joint names; weights from distance-to-bone falloff,
   rigid parts (teeth, claws, plates) bound 100 % to one bone so metal stays rigid
8. Export glTF binary → Godot import (LODs, shadow meshes on)
9. `SkinnedModel` mounts the skeleton into the existing rig API: the pose library, gait and attack
   builders now drive Skeleton3D bones (rest-pose conversion), so combat timing and every test stay valid
10. Acceptance: screenshot at close-up / gameplay / long distance, two lighting setups, in motion
    and in combat; reject anything that still reads as a placeholder

## 4. Priority order

1. **Monsters** — Tallow Hound rebuilt as a sculpted, skinned creature; a new heavy enemy class
   (Fallen Knight) to replace the primitive thralls
2. **Characters & armour** — player "Ashen Vigil" as modelled plate (lames, rivets, straps,
   engraved normal detail), cloth cloak on spring bones; corroded armour variant for enemies
3. **Architecture** — Gothic kit: clustered piers, moulded pointed arches, tracery windows,
   ribbed vault, buttress, wall modules with individual stones and chipped edges
4. **Boss** — Calvaine rebuilt on the humanoid pipeline with a unique silhouette
5. **Atmosphere** — relight for the new assets (darkness must not hide detail)

## 5. What true AAA would additionally require (to be sourced legally)

| Need | Legal options |
|---|---|
| Hand-sculpted hero characters/creatures | Commission a character artist (ZBrush/Blender); or licensed packs (Fab, Unity/other stores — check each pack's engine/redistribution terms before committing to a public repo) |
| Animation quality (mocap) | Licensed mocap libraries; Mixamo (Adobe, free, check redistribution terms for public repos) for humanoid locomotion |
| Photoscanned materials | Poly Haven, ambientCG (both CC0) — allow `dl.polyhaven.org` / `ambientcg.com` in Claude's capability settings and they can be pulled in directly |
| Score and voice | Composer/voice actor contracts, or licensed libraries |
