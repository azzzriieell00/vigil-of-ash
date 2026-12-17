"""Hollow Thrall -- procedural sculpt, garments, retopology, bake and rig (humanoid).

blender -b --factory-startup -P tools/blender/build_thrall.py -- <out_dir> [texture_size] [preview]

An undead soldier of the Vigil: emaciated, desiccated body (sunken belly, knobbed joints, bony
fists), a ragged hood and mantle over a void where the face was (ember eyes are added in Godot at
the sockets in hollow_thrall.json), a torn tunic exposing the ribs, a skirt of hanging rag strips,
a corroded breastplate and left pauldron, rusted greaves and knee cops, leather belt, pouch and
bracers, cloth-wrapped feet.

Garments and armour are shells lifted off the retopologised body (so they follow it when skinned);
surface detail -- cloth weave, rust pitting, leather grain, skin wrinkles -- is procedural bump on
the high-poly, baked into the normal map with the sculpted forms.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402
import vapipe as V  # noqa: E402
from mathutils import Vector  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "assets/models/characters/hollow_thrall"
SIZE = int(argv[1]) if len(argv) > 1 else 2048
PREVIEW = len(argv) > 2 and argv[2] == "preview"

# Same joints as scripts/characters/knight_rig.gd (JOINT_LAYOUT), absolute Godot positions.
REL = {
    "Hips": ("", (0, 0.98, 0)), "Spine": ("Hips", (0, 0.10, 0)), "Chest": ("Spine", (0, 0.24, 0)),
    "Neck": ("Chest", (0, 0.27, 0)), "Head": ("Neck", (0, 0.07, 0)),
    "ShoulderR": ("Chest", (0.235, 0.19, 0)), "ElbowR": ("ShoulderR", (0, -0.30, 0)), "HandR": ("ElbowR", (0, -0.27, 0)),
    "ShoulderL": ("Chest", (-0.235, 0.19, 0)), "ElbowL": ("ShoulderL", (0, -0.30, 0)), "HandL": ("ElbowL", (0, -0.27, 0)),
    "ThighR": ("Hips", (0.11, -0.05, 0)), "KneeR": ("ThighR", (0, -0.44, 0)), "FootR": ("KneeR", (0, -0.43, 0)),
    "ThighL": ("Hips", (-0.11, -0.05, 0)), "KneeL": ("ThighL", (0, -0.44, 0)), "FootL": ("KneeL", (0, -0.43, 0)),
}
ORDER = list(REL.keys())
LAYOUT = {}
for j in ORDER:
    p, off = REL[j]
    base = LAYOUT[p][1] if p else (0, 0, 0)
    LAYOUT[j] = (p, tuple(base[i] + off[i] for i in range(3)))
TAILS = V.chain_tails(LAYOUT, ORDER, {
    "Head": (0, 1.86, -0.01), "Chest": (0, 1.56, 0.0), "Hips": (0, 1.06, 0),
    "HandR": (0.235, 0.84, -0.01), "HandL": (-0.235, 0.84, -0.01),
    "FootR": (0.11, 0.03, -0.13), "FootL": (-0.11, 0.03, -0.13)})

V.reset()
E = V.ellipsoid


def tube(name, pts, r, subdiv=1):
    rr = r if isinstance(r, list) else [r] * len(pts)
    return V.skin_mesh(name, pts, [(i, i + 1) for i in range(len(pts) - 1)], rr, subdiv=subdiv)


def at(ob, offset):
    return V.warp(ob, lambda p: p + Vector(offset))


# ------------------------------------------------------------------ emaciated body: one continuous skin graph
verts = [(0, 0.93, 0.01), (0, 1.08, 0.016), (0, 1.24, 0.0), (0, 1.37, -0.005), (0, 1.46, 0.012),
         (0, 1.53, 0.018), (0, 1.62, 0.006), (0, 1.69, -0.012), (0, 1.77, -0.006), (0, 1.84, 0.0)]
radii = [0.13, 0.098, 0.128, 0.142, 0.128, 0.05, 0.044, 0.066, 0.082, 0.058]
edges = [(i, i + 1) for i in range(9)]


def limb(attach, pts, rs):
    start = len(verts)
    verts.extend(pts)
    radii.extend(rs)
    edges.append((attach, start))
    for i in range(len(pts) - 1):
        edges.append((start + i, start + i + 1))


for sx in (1, -1):
    limb(4, [(0.15 * sx, 1.48, 0.004), (0.222 * sx, 1.47, 0.002), (0.234 * sx, 1.34, 0.004), (0.235 * sx, 1.21, 0.008),
             (0.235 * sx, 1.09, -0.003), (0.235 * sx, 0.985, -0.008), (0.235 * sx, 0.905, -0.014), (0.235 * sx, 0.862, -0.022)],
         [0.058, 0.05, 0.037, 0.03, 0.029, 0.021, 0.033, 0.024])
    limb(0, [(0.098 * sx, 0.895, 0.0), (0.107 * sx, 0.72, -0.004), (0.11 * sx, 0.5, -0.006), (0.11 * sx, 0.3, 0.008),
             (0.11 * sx, 0.1, 0.012), (0.11 * sx, 0.045, -0.035), (0.11 * sx, 0.034, -0.115)],
         [0.082, 0.062, 0.045, 0.04, 0.028, 0.038, 0.028])
skin_body = V.skin_mesh("body_graph", verts, edges, radii, subdiv=2)
torso = lambda p: V.smoothstep(0.84, 0.92, p.y) * (1 - V.smoothstep(1.48, 1.54, p.y)) * (1 - V.smoothstep(0.17, 0.21, abs(p.x)))  # noqa: E731
V.warp(skin_body, lambda p: Vector((p.x, p.y, p.z * (1 - 0.3 * torso(p)))))     # torso wider than deep
masses = [skin_body,
          E("skull", (0, 1.775, 0.004), (0.074, 0.094, 0.09)),
          E("jaw", (0, 1.695, -0.038), (0.054, 0.042, 0.058))]
for sx in (1, -1):
    masses += [
        E("deltoid", (0.205 * sx, 1.465, 0.0), (0.048, 0.062, 0.054)),
        E("scapula", (0.085 * sx, 1.42, 0.075), (0.06, 0.07, 0.02)),
        E("glute", (0.075 * sx, 0.92, 0.07), (0.07, 0.075, 0.05)),
        E("calf", (0.11 * sx, 0.37, 0.024), (0.034, 0.08, 0.034)),
        tube("clavicle", [(0.02 * sx, 1.475, -0.07), (0.11 * sx, 1.49, -0.05), (0.19 * sx, 1.5, -0.02)], [0.011, 0.01, 0.013], 1),
        E("thumb", (0.214 * sx, 0.905, -0.04), (0.013, 0.028, 0.015), rot=(20, 0, 0)),
    ]
    for k in range(4):  # knuckles of the clenched fist
        masses.append(E("knuckle", (0.235 * sx + (k - 1.5) * 0.012 * sx, 0.872, -0.048), (0.01, 0.012, 0.011), seg=16))

sculpt = V.voxel_fuse(masses, "body_sculpt", 0.005)
V.smooth(sculpt, 0.6, 6)
V.displace(sculpt, 'CLOUDS', 0.12, 0.004, seed=11)          # uneven, shrunken flesh
V.shade_smooth(sculpt)
bpy.context.view_layer.update()
print(f"VAPIPE sculpt base: {len(sculpt.data.polygons)} faces")


def cast(x, y, z, d, ob=None):
    ok, loc, _n, _i = (ob or sculpt).ray_cast(V.G(x, y, z), V.G(*d))
    return V.to_godot(loc) if ok else None


low_body = V.retopo(sculpt, 7000, symmetric=False)
V.shade_smooth(low_body)
V.set_part(low_body, "skin")

low_parts, high_parts = [], []


def part(ob, kind, bone=None, high_detail=1, rough_noise=0.0):
    """Add a part to both meshes; bone = rigid binding (armour), None = follows the body weights."""
    V.set_part(ob, kind)
    V.shade_smooth(ob)
    hi = V.duplicate(ob, ob.name + "_hi")
    if high_detail:
        V.subdivide(hi, high_detail)
        if rough_noise:
            V.displace(hi, 'CLOUDS', 0.03, rough_noise, seed=len(high_parts))
    if bone:
        V.rigid(ob, bone)
    low_parts.append(ob)
    high_parts.append(hi)
    return ob


rag = V.rag
ss = V.smoothstep

# ------------------------------------------------------------------ garments and armour (shells off the game body)
# padded gambeson with sleeves to the elbow (ragged cuffs and hem), torn open over the left ribs
part(V.shell(low_body, "gambeson", lambda p: (0.8 + 0.05 * rag(p, 14) < p.y < 1.5 and abs(p.x) < 0.19
             or abs(p.x) >= 0.19 and p.y > 1.15 + 0.035 * rag(p, 16))
             and not (p.z < 0.0 and -0.15 < p.x < -0.015 and 1.25 < p.y < 1.43 and rag(p, 22) > -0.25), 0.02, 0.005, 2),
     "cloth", None, 1, 0.004)
# trousers, then wrappings bound from shin to foot
for ob_name in ("gambeson",):
    g = low_parts[-1]
    V.warp(g, lambda p: Vector((p.x + (0.012 * (1 if p.x > 0 else -1) * V.smoothstep(1.3, 1.17, p.y) if abs(p.x) > 0.19 else 0.0), p.y, p.z)))
part(V.shell(low_body, "trousers", lambda p: abs(p.x) > 0.012 and 0.12 < p.y < 0.95 and abs(p.x) < 0.2, 0.008, 0.004, 1),
     "cloth", None, 1, 0.003)
part(V.shell(low_body, "legwraps", lambda p: p.y < 0.31 + 0.03 * rag(p, 20) and abs(p.x) < 0.2, 0.017, 0.004, 1),
     "wrap", None, 1, 0.003)
# mantle over the shoulders (shell), and a deep cowl hood around the head with an oval face opening
part(V.shell(low_body, "mantle", lambda p: 1.36 + 0.05 * (rag(p, 12) + 1) < p.y < 1.6 and abs(p.x) < 0.33, 0.03, 0.005, 2),
     "hood", None, 1, 0.004)
hood = V.primitive("sphere", "hood", (0, 1.765, 0.012), scale=(0.122, 0.135, 0.142), segments=40, ring_count=24)
bm = bmesh.new()
bm.from_mesh(hood.data)
kill = []
for f in bm.faces:
    p = V.to_godot(f.calc_center_median())
    if p.y < 1.585 or (p.z < -0.02 and (p.x / 0.066) ** 2 + ((p.y - 1.725) / 0.098) ** 2 < 1.0):
        kill.append(f)
bmesh.ops.delete(bm, geom=kill, context='FACES')
bm.to_mesh(hood.data)
bm.free()
V.warp(hood, lambda p: Vector((p.x * (1 + 0.25 * V.smoothstep(1.7, 1.6, p.y)), p.y + 0.02 * V.smoothstep(1.86, 1.9, p.y),
                                p.z + 0.5 * max(0.0, p.y - 1.84) + 0.02 * V.smoothstep(1.65, 1.59, p.y))))   # flared base, peak swept back
V.displace(hood, 'CLOUDS', 0.06, 0.008, seed=21)
so = hood.modifiers.new("Thick", 'SOLIDIFY')
so.thickness = 0.006
so.offset = -1.0
V.apply_all(hood)
part(hood, "hood", None, 1, 0.004)
part(tube("liripipe", [(0, 1.86, 0.1), (0, 1.79, 0.16), (0, 1.64, 0.18), (0, 1.48, 0.17)], [0.026, 0.02, 0.015, 0.008], 2),
     "hood", None, 1, 0.003)
# skirt of hanging rag strips (a frustum around both legs, cut into strips)
rows, segs = 10, 56
sk_verts, sk_faces = [], []
for r in range(rows + 1):
    t = r / rows
    y = 0.98 - t * 0.44
    rad = 0.165 + t * 0.075
    for s_ in range(segs):
        a = 2 * math.pi * s_ / segs
        sk_verts.append(V.G(math.sin(a) * rad * 1.05, y, math.cos(a) * rad * 0.82))
for r in range(rows):
    for s_ in range(segs):
        a0, a1 = r * segs + s_, r * segs + (s_ + 1) % segs
        sk_faces.append((a0, a1, a1 + segs, a0 + segs))
me = bpy.data.meshes.new("skirt")
me.from_pydata(sk_verts, [], sk_faces)
skirt = V.link(bpy.data.objects.new("skirt", me))
bm = bmesh.new()
bm.from_mesh(me)
kill = []
for f in bm.faces:
    p = V.to_godot(f.calc_center_median())
    ang = math.atan2(p.x, p.z)
    strip = math.sin(ang * 9 + rag(p, 6) * 2.5)
    hem = 0.55 + 0.09 * (rag(p, 9) + 1)
    if p.y < hem or (strip < -0.45 and p.y < 0.86):
        kill.append(f)
bmesh.ops.delete(bm, geom=kill, context='FACES')
bm.to_mesh(me)
bm.free()
so = skirt.modifiers.new("Thick", 'SOLIDIFY')
so.thickness = 0.005
V.apply_all(skirt)
part(skirt, "cloth", None, 1, 0.004)
# corroded breastplate (rigid to the chest) and left pauldron with a lame
bp = V.primitive("sphere", "breastplate", (0, 1.33, 0.012), scale=(0.162, 0.118, 0.19), segments=40, ring_count=24)
bm = bmesh.new()
bm.from_mesh(bp.data)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if not (lambda q: q.z < 0.03 and 1.16 + 0.012 * abs(q.x) / 0.15 < q.y < 1.49)(V.to_godot(f.calc_center_median()))], context='FACES')
bm.to_mesh(bp.data)
bm.free()
V.warp(bp, lambda p: Vector((p.x, p.y, p.z - 0.014 * max(0.0, 1 - abs(p.x) / 0.07) * V.smoothstep(0.0, -0.06, p.z))))  # medial ridge
so = bp.modifiers.new("Thick", 'SOLIDIFY')
so.thickness = 0.008
so.offset = -1.0
V.apply_all(bp)
part(bp, "rust", "Chest", 1, 0.002)
part(V.shell(low_body, "pauldron", lambda p: p.x < -0.15 and p.y > 1.41 and abs(p.z) < 0.1, 0.046, 0.008, 4),
     "rust", "ShoulderL", 1, 0.002)
part(V.shell(low_body, "lame", lambda p: p.x < -0.185 and 1.33 < p.y < 1.42 and abs(p.z) < 0.085, 0.042, 0.007, 3),
     "rust", "ShoulderL", 1, 0.002)
# belt, buckle, pouch
part(V.shell(low_body, "belt", lambda p: 0.925 < p.y < 0.99 and abs(p.x) < 0.2, 0.028, 0.01, 2), "leather", "Hips", 1)
part(V.primitive("cube", "buckle", (0, 0.958, -0.13), scale=(0.028, 0.006, 0.03)), "rust", "Hips", 1)
part(V.ellipsoid("pouch", (0.125, 0.9, -0.085), (0.04, 0.05, 0.028), seg=20), "leather", "Hips", 1, 0.002)
# rusted greaves and knee cops; leather bracers; cloth foot wraps
for sx, side in ((1, "R"), (-1, "L")):
    cx = 0.11 * sx
    part(V.shell(low_body, "greave" + side, lambda p, cx=cx: 0.15 < p.y < 0.44 and p.z < 0.004 and abs(p.x - cx) < 0.062, 0.03, 0.006, 3),
         "rust", "Knee" + side, 1, 0.002)
    part(V.shell(low_body, "kneecop" + side, lambda p, cx=cx: 0.44 < p.y < 0.55 and p.z < -0.005 and abs(p.x - cx) < 0.05, 0.034, 0.007, 3),
         "rust", "Knee" + side, 1, 0.002)
    ax = 0.235 * sx
    part(V.shell(low_body, "bracer" + side, lambda p, ax=ax: 0.99 < p.y < 1.15 and abs(p.x - ax) < 0.05, 0.01, 0.005, 1),
         "leather", None, 1)

# ember-eye sockets for Godot (in the void under the hood)
eyes = []
for sx in (1, -1):
    h = cast(0.032 * sx, 1.758, -1.0, (0, 0, 1))
    eyes.append({"joint": "Head", "position": [h.x, h.y, h.z + 0.004]})

# ------------------------------------------------------------------ high-poly sculpt
body_hi = V.duplicate(sculpt, "body_high")
V.set_part(body_hi, "skin")


def ribs(p):
    """Ribs pressing through desiccated skin (visible through the torn tunic)."""
    if not (1.2 < p.y < 1.5):
        return p
    a = math.atan2(p.x, -p.z)
    ph = (p.y + 0.06 * (1 - math.cos(a)) - 1.22) / 0.042
    g = 0.5 - 0.5 * math.cos(2 * math.pi * ph)
    w = ss(1.2, 1.26, p.y) * (1 - ss(1.44, 1.5, p.y)) * ss(0.02, 0.06, abs(p.x)) * (1 - ss(0.13, 0.16, abs(p.x)))
    n = Vector((p.x, 0, p.z)).normalized()
    return p - n * 0.006 * g * w


V.warp(body_hi, ribs)
V.displace(body_hi, 'CLOUDS', 0.025, 0.0025, stretch=(1, 1, 4), seed=12)   # sinews and stretched skin
high = V.join([body_hi] + high_parts, "thrall_high")
low = V.join([low_body] + low_parts, "HollowThrall")
V.shade_smooth(high)
V.shade_smooth(low)
print(f"VAPIPE high-poly sculpt: {len(high.data.vertices)} verts, {V.tris(high)} tris")
print(f"VAPIPE low-poly game mesh: {len(low.data.vertices)} verts, {V.tris(low)} tris")
V.smart_uv(low)
VPARTS = V.vertex_parts(low)
ARMS = {"ShoulderR", "ElbowR", "HandR", "ShoulderL", "ElbowL", "HandL"}
LEGS = {"ThighR", "KneeR", "FootR", "ThighL", "KneeL", "FootL"}


def allow(j, p, part_name):
    """Garments follow only the bones they hang from."""
    if part_name in ("cloth", "wrap"):
        if p.y < 1.0:                 # skirt, trousers, wraps: hips and legs only
            return j not in ARMS and j not in ("Chest", "Neck", "Head")
        return not j.startswith("Hand") and j not in LEGS and not (j.startswith("Elbow") and p.y < 1.12)
    if part_name == "hood":
        return j in ("Head", "Neck", "Chest", "Spine", "ShoulderR", "ShoulderL")
    if part_name == "leather":        # bracers
        return j.startswith("Elbow") or j.startswith("Hand")
    return True

# ------------------------------------------------------------------ bakes and texture composite
PALETTE = {  # linear base colour, roughness, metallic (kept within a plausible PBR range: no pure blacks)
    "skin": ((0.17, 0.142, 0.115), 0.72, 0.0),      # desiccated grey-brown
    "cloth": ((0.1, 0.082, 0.062), 0.95, 0.0),      # filthy undyed rags
    "hood": ((0.062, 0.056, 0.05), 0.96, 0.0),      # soot-dark hood
    "leather": ((0.085, 0.052, 0.03), 0.62, 0.0),
    "wrap": ((0.15, 0.13, 0.1), 0.95, 0.0),         # grave-cloth bindings
    "rust": ((0.22, 0.095, 0.042), 0.82, 0.15),     # corroded iron
}
M = V.bake_set(high, low, SIZE, PALETTE, "HollowThrall",
               detail={"skin": "skin", "cloth": "weave", "hood": "weave", "wrap": "weave", "leather": "grain", "rust": "pits"})
ids, ao, curv, nl, nf, P = M["ids"], M["ao"], M["curv"], M["nl"], M["nf"], M["pos"]
skin = V.part_mask(ids, PALETTE, "skin")
cloth = V.part_mask(ids, PALETTE, "cloth") + V.part_mask(ids, PALETTE, "hood") + V.part_mask(ids, PALETTE, "wrap")
rust = V.part_mask(ids, PALETTE, "rust")
edge = np.clip((curv - 0.52) * 4, 0, 1)
alb = ids * (0.72 + 0.56 * nl[..., None]) * (0.88 + 0.24 * nf[..., None])
# bare iron where the rust is worn off (edges, scraped patches)
iron = np.clip(edge * 0.85 + np.clip((nl - 0.64) * 4, 0, 1) * 0.5, 0, 1) * rust
alb = alb * (1 - iron[..., None]) + np.array([0.09, 0.087, 0.084]) * iron[..., None]
# grave dirt soaking up from the ground, stains on the cloth
dirt = np.clip((0.6 - P[..., 1]) * 1.6, 0, 0.75) * (cloth + skin) + np.clip((0.4 - nl) * 2, 0, 0.5) * cloth
alb = alb * (1 - dirt[..., None]) + np.array([0.02, 0.016, 0.012]) * dirt[..., None]
# the face is a void under the hood
face = ((P[..., 1] > 1.58) & (P[..., 2] < 0.03)).astype(np.float32) * skin
alb *= (1 - 0.9 * face)[..., None]
alb *= (0.25 + 0.75 * ao)[..., None]
rough = M["rough"] - iron * 0.4 + (nf - 0.5) * 0.12 + (1 - ao) * 0.1
metal = M["metal"] + iron * 0.7
imgs = V.finish_maps(low, "HollowThrall", SIZE, alb, ao, rough, metal, M["normal"])

# ------------------------------------------------------------------ rig and export
arm = V.make_armature("Armature", LAYOUT, ORDER, TAILS)
V.distance_weights(low, LAYOUT, TAILS, power=4.0, allow=allow, vparts=VPARTS)
V.bind(low, arm)
V.export_gltf(os.path.join(OUT, "hollow_thrall.gltf"), [low, arm], list(imgs))
V.godot_texture_imports(OUT, {"HollowThrall_normal.png"})
with open(os.path.join(OUT, "hollow_thrall.json"), "w") as f:
    json.dump({"eyes": eyes, "source": "tools/blender/build_thrall.py", "texture_size": SIZE,
               "triangles": V.tris(low), "high_poly_triangles": V.tris(high)}, f, indent=1)

if PREVIEW:
    hi_view = V.duplicate(high, "hi_view")
    V.preview([hi_view], "/tmp/thrall_clay.png", size=480, samples=12, clay=True,
              views=((-30, 6, 2.6), (150, 6, 2.6), (-25, 4, 0.9, (0, 1.7, 0)), (-40, 10, 1.0, (0, 1.25, 0))),
              target=(0, 0.95, 0))
    print("VAPIPE clay done")
print("VAPIPE done")
