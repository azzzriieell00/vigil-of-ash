"""Tallow Hound -- procedural sculpt, retopology, bake and rig.

blender -b --factory-startup -P tools/blender/build_hound.py -- <out_dir> [texture_size] [preview]

A gaunt hound of melted grave-wax over charred bone: hyena-like sloping back (withers higher than
hips), deep narrow chest, tucked waist, heavy shoulders and haunches over thin bony shanks, a long
flat eyeless skull. Wax-covered rib ridges, dorsal spines piercing the wax, exposed skull plates,
separate lower jaw with a crowded grin, hooked claws, belly drips and spine candles (flames are
added in Godot at the sockets written to tallow_hound.json).

Pipeline: anatomical masses -> voxel fuse (one watertight sculpt) -> smooth -> large-form wax
lumps -> QuadriFlow retopology (all-quad game mesh, snapped to the sculpt) | high-poly: sculpt
+ subdivision + rib grooves, sockets, drips, sagging pockets, pores -> bake normal/AO/ID/curvature
high -> low -> composite albedo/ORM -> armature (bone names = gameplay joints) -> weights -> glTF.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
import vapipe as V  # noqa: E402
from mathutils import Vector  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "assets/models/creatures/tallow_hound"
SIZE = int(argv[1]) if len(argv) > 1 else 2048
PREVIEW = len(argv) > 2 and argv[2] == "preview"

# Same joints as scripts/characters/creature_rig.gd (Q_LAYOUT), absolute Godot positions.
REL = {
    "Hips": ("", (0, 0.82, 0.42)), "Spine": ("Hips", (0, 0.04, -0.42)), "Chest": ("Spine", (0, 0.04, -0.42)),
    "Neck": ("Chest", (0, 0.12, -0.24)), "Head": ("Neck", (0, 0.16, -0.24)), "Jaw": ("Head", (0, -0.06, -0.06)),
    "ShoulderR": ("Chest", (0.17, -0.06, -0.02)), "ElbowR": ("ShoulderR", (0, -0.4, 0)), "PawR": ("ElbowR", (0, -0.4, 0)),
    "ShoulderL": ("Chest", (-0.17, -0.06, -0.02)), "ElbowL": ("ShoulderL", (0, -0.4, 0)), "PawL": ("ElbowL", (0, -0.4, 0)),
    "ThighR": ("Hips", (0.15, -0.04, 0.04)), "HockR": ("ThighR", (0, -0.38, 0)), "FootR": ("HockR", (0, -0.4, 0)),
    "ThighL": ("Hips", (-0.15, -0.04, 0.04)), "HockL": ("ThighL", (0, -0.38, 0)), "FootL": ("HockL", (0, -0.4, 0)),
    "Tail1": ("Hips", (0, 0.06, 0.2)), "Tail2": ("Tail1", (0, 0, 0.32)), "Tail3": ("Tail2", (0, 0, 0.3)),
}
ORDER = list(REL.keys())
LAYOUT = {}
for j in ORDER:
    p, off = REL[j]
    base = LAYOUT[p][1] if p else (0, 0, 0)
    LAYOUT[j] = (p, tuple(base[i] + off[i] for i in range(3)))
TAILS = V.chain_tails(LAYOUT, ORDER, {
    "Head": (0, 1.14, -1.2), "Jaw": (0, 1.07, -1.17), "Chest": (0, 0.98, -0.66),
    "PawR": (0.17, 0.02, -0.55), "PawL": (-0.17, 0.02, -0.55),
    "FootR": (0.15, 0.02, 0.35), "FootL": (-0.15, 0.02, 0.35), "Tail3": (0, 0.88, 1.5)})

V.reset()
E = V.ellipsoid


def tube(name, pts, r, subdiv=1):
    rr = r if isinstance(r, list) else [r] * len(pts)
    return V.skin_mesh(name, pts, [(i, i + 1) for i in range(len(pts) - 1)], rr, subdiv=subdiv)


def at(ob, offset):
    return V.warp(ob, lambda p: p + Vector(offset))


# ------------------------------------------------------------------ anatomical masses
masses = [
    # spine core: pelvis -> loin -> back -> withers -> neck -> skull -> muzzle
    tube("core", [(0, 0.86, 0.56), (0, 0.85, 0.3), (0, 0.88, 0.02), (0, 0.93, -0.3), (0, 0.97, -0.5), (0, 1.0, -0.64),
                  (0, 1.07, -0.76), (0, 1.15, -0.88), (0, 1.17, -0.97), (0, 1.135, -1.07), (0, 1.115, -1.15), (0, 1.105, -1.21)],
         [0.1, 0.085, 0.095, 0.11, 0.11, 0.095, 0.08, 0.075, 0.07, 0.048, 0.034, 0.022], subdiv=2),
    E("ribcage", (0, 0.8, -0.34), (0.13, 0.195, 0.27)),          # deep, narrow chest
    E("withers", (0, 0.95, -0.47), (0.1, 0.09, 0.16)),
    E("loin", (0, 0.855, 0.08), (0.085, 0.088, 0.22)),
    E("croup", (0, 0.86, 0.45), (0.115, 0.11, 0.17)),
    E("neck_muscle", (0, 1.01, -0.7), (0.08, 0.095, 0.14), rot=(35, 0, 0)),
    E("skull", (0, 1.18, -0.93), (0.07, 0.072, 0.1)),
    E("tail_root", (0, 0.875, 0.62), (0.036, 0.04, 0.08)),
]
for sx in (1, -1):
    masses += [
        E("shoulder", (0.12 * sx, 0.8, -0.44), (0.055, 0.14, 0.085), rot=(10, 0, 8 * sx)),
        E("scapula", (0.105 * sx, 0.94, -0.44), (0.03, 0.08, 0.06)),
        E("ilium", (0.085 * sx, 0.93, 0.5), (0.035, 0.035, 0.07)),
        E("cheek", (0.048 * sx, 1.12, -0.96), (0.028, 0.042, 0.05)),
        # forelimb: upper arm, knobbed elbow, thin forearm, compact paw with toes
        tube("arm", [(0.15 * sx, 0.82, -0.44), (0.17 * sx, 0.64, -0.45), (0.17 * sx, 0.46, -0.445)], [0.064, 0.047, 0.03], 2),
        E("elbow", (0.17 * sx, 0.45, -0.435), (0.03, 0.035, 0.033)),
        tube("forearm", [(0.17 * sx, 0.44, -0.44), (0.17 * sx, 0.24, -0.44), (0.17 * sx, 0.08, -0.445), (0.17 * sx, 0.04, -0.47)], [0.026, 0.021, 0.023, 0.026], 2),
        E("paw", (0.17 * sx, 0.035, -0.485), (0.04, 0.03, 0.062)),
        # hind limb: thigh, hock with protruding heel, thin shank, foot
        tube("thigh", [(0.1 * sx, 0.84, 0.48), (0.135 * sx, 0.66, 0.47), (0.15 * sx, 0.46, 0.46), (0.15 * sx, 0.42, 0.46)], [0.07, 0.052, 0.032, 0.028], 2),
        E("hock", (0.15 * sx, 0.41, 0.475), (0.028, 0.034, 0.038)),
        tube("shank", [(0.15 * sx, 0.4, 0.47), (0.15 * sx, 0.22, 0.46), (0.15 * sx, 0.08, 0.455), (0.15 * sx, 0.04, 0.43)], [0.024, 0.02, 0.022, 0.025], 2),
        E("foot", (0.15 * sx, 0.035, 0.405), (0.038, 0.029, 0.064)),
    ]
    for (pz, px) in ((-0.5, 0.17), (0.39, 0.15)):  # four toes per foot, middle pair longest
        for t, ln in ((-1.5, 0.026), (-0.5, 0.036), (0.5, 0.036), (1.5, 0.026)):
            x = px * sx + t * 0.016
            z0 = pz - 0.035
            masses.append(tube("toe", [(x, 0.03, z0), (x + t * 0.004, 0.022, z0 - ln * 0.55), (x + t * 0.006, 0.014, z0 - ln)],
                               [0.012, 0.011, 0.009], 1))
masses.append(tube("tail", [(0, 0.875, 0.64), (0, 0.885, 0.94), (0, 0.885, 1.22), (0, 0.885, 1.48)], [0.032, 0.024, 0.018, 0.011], 2))

sculpt = V.voxel_fuse(masses, "wax_sculpt", 0.006)
V.smooth(sculpt, 0.5, 4)                                    # blend muscle junctions like soft wax
V.warp(sculpt, lambda p: Vector((p.x * (1 - 0.3 * V.smoothstep(-1.02, -1.22, p.z)), p.y, p.z)))  # narrow muzzle
V.displace(sculpt, 'CLOUDS', 0.2, 0.016, seed=1)            # large lumps: carried into the game mesh
V.shade_smooth(sculpt)
bpy.context.view_layer.update()
print(f"VAPIPE sculpt base: {len(sculpt.data.polygons)} faces")


def cast(x, y, z, d, ob=None):
    ok, loc, _n, _i = (ob or sculpt).ray_cast(V.G(x, y, z), V.G(*d))
    return V.to_godot(loc) if ok else None


def top(z, x=0.0):
    h = cast(x, 2.0, z, (0, -1, 0))
    return h.y if h else 0.9


def bottom(z, x=0.0):
    h = cast(x, 0.3 if z > -0.85 else 1.0, z, (0, 1, 0))
    return h.y if h else 0.7


def side(z, y):
    h = cast(0.6, y, z, (-1, 0, 0))
    return h.x if h else 0.12


low_parts, high_parts = [], []


def part(ob, kind, bone, high_detail=0):
    V.set_part(ob, kind)
    V.shade_smooth(ob)
    hi = V.duplicate(ob, ob.name + "_hi")
    if high_detail:
        V.subdivide(hi, high_detail)
        V.displace(hi, 'CLOUDS', 0.01, 0.0014, depth=1, seed=7)   # pitted bone
    if bone:
        V.rigid(ob, bone)
    low_parts.append(ob)
    high_parts.append(hi)
    return ob


# ------------------------------------------------------------------ bone breaking through the wax
RIB_Z = [-0.14 - k * 0.058 for k in range(8)]
RIB_SLANT = 0.05
for k, z in enumerate(RIB_Z):  # exposed rib arcs on the upper flanks (the rest stay under the wax)
    t, b = top(z), bottom(z)
    yc, hh = (t + b) * 0.5, (t - b) * 0.5
    hw = side(z, yc)
    for sx in (1, -1):
        if not (k in (1, 3, 4, 6) or (k == 5 and sx > 0)):
            continue
        pts = []
        for i in range(7):
            a = math.radians(32 + i * 14) * sx
            pts.append((hw * 0.975 * math.sin(a), yc + hh * 0.975 * math.cos(a), z + RIB_SLANT * (1 - math.cos(a))))
        part(tube(f"rib{k}", pts, [0.006, 0.0095, 0.01, 0.01, 0.0095, 0.008, 0.005]), "bone", "Chest" if z < -0.34 else "Spine", 1)
for k in range(16):  # dorsal spines piercing the wax along the back and neck
    z = 0.52 - k * 0.07
    if z < -0.62:
        break
    y = top(z)
    h = 0.03 + 0.012 * math.exp(-((z + 0.42) / 0.12) ** 2)
    sp = V.primitive("cone", f"spine{k}", (0, 0, 0), vertices=8, radius1=0.011, radius2=0.002, depth=h)
    V.warp(sp, lambda p, hh=h: Vector((p.x, p.y + hh * 0.5, p.z + (p.y + hh * 0.5) * 0.45)))   # lean back
    at(sp, (0, y - h * 0.45, z))
    part(sp, "bone", "Hips" if z > 0.22 else ("Spine" if z > -0.2 else "Chest"), 1)
# the face has melted away from the skull: cranium, crest, brow and nasal plates of charred bone
EYES = []
for sx in (1, -1):
    h = cast(0.4 * sx, 1.17, -1.03, (-sx, 0, 0))
    EYES.append((h.x, h.y, h.z))
    V.surface_dent(sculpt, (h.x, h.y, h.z), 0.03, 0.02)          # hollow sockets in the sculpt itself
bpy.context.view_layer.update()
part(V.plate("cranium", sculpt, (0, top(-0.93), -0.93), (0.042, 0.08), 0.005), "bone", "Head", 1)
part(V.plate("nasal", sculpt, (0, top(-1.11), -1.11), (0.017, 0.07), 0.004), "bone", "Head", 1)
part(tube("crest", [(0, top(-0.86) + 0.006, -0.86), (0, top(-0.92) + 0.008, -0.92), (0, top(-0.99) + 0.004, -0.99)],
          [0.003, 0.005, 0.002]), "bone", "Head", 1)
for sx in (1, -1):
    part(V.plate("brow", sculpt, (0.036 * sx, top(-0.99, 0.036 * sx), -0.99), (0.02, 0.032), 0.006), "bone", "Head", 1)
    ex, ey, ez = EYES[0 if sx > 0 else 1]
    c = Vector((ex, ey, ez)) + Vector((-sx, 0, 0)) * 0.026
    part(at(V.ellipsoid("socket", (0, 0, 0), (0.012, 0.014, 0.017), seg=16), tuple(c)), "socket", "Head")
    zy = []
    for zz, dy in ((-1.03, -0.024), (-0.98, -0.034), (-0.93, -0.046)):
        hz = cast(0.4 * sx, ey + dy, zz, (-sx, 0, 0))
        zy.append((hz.x + 0.002 * sx, hz.y, hz.z))
    part(tube("zygoma", zy, [0.006, 0.008, 0.007]), "bone", "Head", 1)   # cheekbone to the jaw hinge
# lower jaw: separate so it can open; crowded grin with a pair of long fangs
jaw_pts = [(0, bottom(-0.95 - i * 0.062) - 0.032 + i * 0.004, -0.95 - i * 0.062) for i in range(5)]
jaw = tube("jaw", jaw_pts, [0.029, 0.026, 0.022, 0.017, 0.012], subdiv=2)
V.warp(jaw, lambda p: Vector((p.x * 1.15, p.y, p.z)))
part(jaw, "bone", "Jaw", 1)


def jaw_top(z, x=0.0):
    h = cast(x, 2.0, z, (0, -1, 0), ob=jaw)
    return h.y if h else bottom(z) - 0.01


for i in range(10):
    t = i / 9.0
    z = -0.985 - t * 0.2
    for sx in (1, -1):
        x = sx * (0.033 - t * 0.016)
        fang = 1.8 if i == 7 else (1.25 if i in (2, 4) else 1.0)
        yb = bottom(z, x) + 0.006
        part(V.primitive("cone", "tooth_u", (x, yb - 0.012 * fang, z), rot=(180, 0, 0), vertices=6, radius1=0.0062,
                         radius2=0.0, depth=0.03 * fang), "teeth", "Head")
        yj = jaw_top(z + 0.012, x * 0.94) - 0.005
        part(V.primitive("cone", "tooth_l", (x * 0.94, yj + 0.011 * fang, z + 0.012), vertices=6, radius1=0.0054,
                         radius2=0.0, depth=0.022 * fang), "teeth", "Jaw")


def claw(pos, length=0.06, curl=0.55):
    """Hooked claw: base circle at pos, pointing forward (-Z) and curling down to the tip."""
    cl = V.primitive("cone", "claw", (0, 0, 0), vertices=8, radius1=0.0068, radius2=0.0, depth=length)

    def f(p):
        t = (p.y + length * 0.5) / length          # 0 at the base, 1 at the tip
        return Vector((p.x, p.z - curl * length * t * t, -t * length))
    V.warp(cl, f)
    return at(cl, pos)


for sx in (1, -1):
    for (pz, px, bone) in ((-0.5, 0.17, "Paw"), (0.39, 0.15, "Foot")):
        for t, ln in ((-1.5, 0.026), (-0.5, 0.036), (0.5, 0.036), (1.5, 0.026)):
            x = px * sx + t * 0.016 + t * 0.006
            tip_z = pz - 0.035 - ln
            part(claw((x, 0.016, tip_z + 0.008), length=0.04 + 0.01 * (ln > 0.03), curl=0.75), "claw", bone + ("R" if sx > 0 else "L"))
# wax hanging from the belly
for k in range(9):
    z = 0.3 - k * 0.09
    for sx in (1, -1):
        if (k + (sx > 0)) % 2:
            y = bottom(z, 0.04 * sx)
            ln = 0.045 + 0.03 * (k % 3)
            d = V.primitive("cone", "drip", (0, 0, 0), rot=(180, 0, 0), vertices=8, radius1=0.013, radius2=0.002, depth=ln)
            part(at(d, (0.04 * sx, y - ln * 0.38, z)), "wax", "Spine" if z < 0.2 else "Hips")
# candle stubs on the spine and the tail tip; wick sockets recorded for Godot flames
sockets = []
for z, bone, h, x in ((0.42, "Hips", 0.09, -0.03), (0.12, "Spine", 0.08, 0.032), (-0.2, "Spine", 0.065, -0.034), (-0.5, "Chest", 0.055, 0.03)):
    y = top(z, x) - 0.012
    part(V.primitive("cyl", "stub", (x, y + h * 0.5, z), vertices=16, radius=0.024, depth=h), "stub", bone, 1)
    for d in range(4):
        a = d * 1.7 + z * 7
        dd = V.primitive("cone", "stubdrip", (0, 0, 0), rot=(180, 0, 0), vertices=6, radius1=0.0075, radius2=0.0018,
                         depth=h * (0.55 + 0.12 * d))
        part(at(dd, (x + math.cos(a) * 0.023, y + h * (0.75 - 0.06 * d), z + math.sin(a) * 0.023)), "stub", bone)
    part(V.primitive("cyl", "wick", (x, y + h + 0.011, z), vertices=6, radius=0.0032, depth=0.024), "wick", bone)
    sockets.append({"joint": bone, "position": [x, y + h + 0.036, z]})
tz = 1.47
ty = top(tz)
part(V.primitive("cyl", "tailstub", (0, ty + 0.012, tz), vertices=12, radius=0.015, depth=0.04), "stub", "Tail3")
part(V.primitive("cyl", "tailwick", (0, ty + 0.04, tz), vertices=6, radius=0.0028, depth=0.016), "wick", "Tail3")
sockets.append({"joint": "Tail3", "position": [0, ty + 0.06, tz]})

# ------------------------------------------------------------------ game mesh (retopology) and high-poly sculpt
low_body = V.retopo(sculpt, 9000)
V.shade_smooth(low_body)
V.set_part(low_body, "wax")
body_hi = V.duplicate(sculpt, "wax_high")
V.set_part(body_hi, "wax")
V.subdivide(body_hi, 1)


def rib_grooves(p):
    """Wax sags between the ribs: periodic grooves following the slanted rib lines."""
    if not (-0.62 < p.z < -0.06):
        return p
    yc = 0.8
    a = math.atan2(abs(p.x), p.y - yc)
    phase = (p.z - RIB_SLANT * (1 - math.cos(a)) - RIB_Z[0]) / 0.058
    w = V.smoothstep(0.25, 0.7, a) * (1 - V.smoothstep(2.3, 2.8, a)) * V.smoothstep(-0.62, -0.5, p.z) * (1 - V.smoothstep(-0.14, -0.06, p.z))
    g = 0.5 - 0.5 * math.cos(2 * math.pi * phase)          # 0 on a rib, 1 between ribs
    n = Vector((p.x, p.y - yc, 0)).normalized()
    return p - n * 0.009 * g * w


V.warp(body_hi, rib_grooves)
V.displace(body_hi, 'CLOUDS', 0.05, 0.009, stretch=(1, 1, 5), seed=2)    # vertical drip ridges
V.displace(body_hi, 'VORONOI', 0.08, -0.007, stretch=(1, 1, 3), seed=3)  # sagging pockets
V.displace(body_hi, 'CLOUDS', 0.011, 0.0022, depth=1, seed=4)            # pores
high = V.join([body_hi] + high_parts, "hound_high")
low = V.join([low_body] + low_parts, "TallowHound")
V.shade_smooth(high)
V.shade_smooth(low)
print(f"VAPIPE high-poly sculpt: {len(high.data.vertices)} verts, {V.tris(high)} tris")
print(f"VAPIPE low-poly game mesh: {len(low.data.vertices)} verts, {V.tris(low)} tris")
V.smart_uv(low)

# ------------------------------------------------------------------ bakes (high -> low)
PALETTE = {  # linear base colour, roughness, metallic
    "wax": ((0.24, 0.185, 0.105), 0.52, 0.0),      # yellowed, smoke-stained grave tallow
    "bone": ((0.05, 0.038, 0.03), 0.78, 0.0),      # charred bone
    "teeth": ((0.28, 0.22, 0.12), 0.35, 0.0), "claw": ((0.018, 0.015, 0.013), 0.3, 0.0),
    "socket": ((0.002, 0.0015, 0.0012), 0.95, 0.0), "stub": ((0.52, 0.46, 0.33), 0.42, 0.0),
    "wick": ((0.01, 0.008, 0.008), 0.9, 0.0)}


def palette_color(nodes, links, color_in, part_name):
    color_in.default_value = (*PALETTE[part_name][0], 1.0)


def props(nodes, links, color_in, part_name):
    color_in.default_value = (PALETTE[part_name][1], PALETTE[part_name][2], 0.0, 1.0)


def curv_noise(nodes, links, color_in, part_name):
    geo = nodes.new("ShaderNodeNewGeometry")
    rng = nodes.new("ShaderNodeMapRange")
    rng.inputs["From Min"].default_value = 0.44
    rng.inputs["From Max"].default_value = 0.56
    links.new(geo.outputs["Pointiness"], rng.inputs["Value"])
    tc = nodes.new("ShaderNodeTexCoord")
    n1 = nodes.new("ShaderNodeTexNoise"); n1.inputs["Scale"].default_value = 4.0; n1.inputs["Detail"].default_value = 6
    n2 = nodes.new("ShaderNodeTexNoise"); n2.inputs["Scale"].default_value = 40.0
    links.new(tc.outputs["Object"], n1.inputs["Vector"]); links.new(tc.outputs["Object"], n2.inputs["Vector"])
    comb = nodes.new("ShaderNodeCombineColor")
    links.new(rng.outputs["Result"], comb.inputs["Red"])
    links.new(n1.outputs["Fac"], comb.inputs["Green"])
    links.new(n2.outputs["Fac"], comb.inputs["Blue"])
    links.new(comb.outputs["Color"], color_in)


def height_streaks(nodes, links, color_in, part_name):
    tc = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Object"], sep.inputs["Vector"])
    h = nodes.new("ShaderNodeMapRange")
    h.inputs["From Min"].default_value = 0.0
    h.inputs["From Max"].default_value = 1.3
    links.new(sep.outputs["Z"], h.inputs["Value"])
    mp = nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (26, 26, 2.2)
    links.new(tc.outputs["Object"], mp.inputs["Vector"])
    st = nodes.new("ShaderNodeTexNoise"); st.inputs["Detail"].default_value = 3
    links.new(mp.outputs["Vector"], st.inputs["Vector"])
    comb = nodes.new("ShaderNodeCombineColor")
    links.new(h.outputs["Result"], comb.inputs["Red"])
    links.new(st.outputs["Fac"], comb.inputs["Green"])
    links.new(comb.outputs["Color"], color_in)


low.data.materials.clear()
low.data.materials.append(bpy.data.materials.new("bake_low"))
img_n = V.image("TallowHound_normal", SIZE)
V.bake(high, low, img_n, 'NORMAL')
ao = V.bake(high, low, V.image("hound_ao", SIZE), 'AO', samples=32)[..., 0]
ids = V.bake_emit(high, low, V.image("hound_ids", SIZE), palette_color)[..., :3]
pr = V.bake_emit(high, low, V.image("hound_props", SIZE), props)
cv = V.bake_emit(high, low, V.image("hound_curv", SIZE), curv_noise)
hs = V.bake_emit(high, low, V.image("hound_height", SIZE), height_streaks)

curv, nl, nf, hgt, streak = cv[..., 0], cv[..., 1], cv[..., 2], hs[..., 0], hs[..., 1]
match = lambda k: (np.abs(ids - np.array(PALETTE[k][0])).sum(-1) < 0.03).astype(np.float32)  # noqa: E731
wax, bone, teeth = match("wax"), match("bone"), match("teeth")
edge = np.clip((curv - 0.5) * 2.0, 0, 1)                                  # convex ridges
alb = ids * (0.7 + 0.55 * nl[..., None]) * (0.88 + 0.24 * nf[..., None])
alb *= (1 + wax * (streak - 0.5) * 0.6)[..., None]                         # paler wax runs
soot = np.clip((0.44 - nl) * 3.0, 0, 0.8) * wax                             # smoke-blackened patches
soot = np.maximum(soot, np.clip((0.3 - hgt) * 4, 0, 0.85) * (wax + bone))  # grave dirt up the legs
alb = alb * (1 - soot[..., None]) + np.array([0.022, 0.017, 0.014]) * soot[..., None]
alb += (bone * edge * 0.6)[..., None] * np.array([0.16, 0.15, 0.14])         # ash-grey worn bone edges
alb *= (1 + teeth * (hgt * 0.0))[..., None]
alb *= (0.25 + 0.75 * ao)[..., None]                                        # grime in cavities
alb += ((curv - 0.5) * 0.08 * wax * (1 - soot))[..., None]                  # worn, paler wax ridges
rough = np.clip(pr[..., 0] + (1 - ao) * 0.15 + (nf - 0.5) * 0.14 + soot * 0.3 - wax * (streak - 0.5) * 0.25, 0.05, 1)
img_alb = V.image("TallowHound_albedo", SIZE, data=False)
img_orm = V.image("TallowHound_orm", SIZE)
V.put(img_alb, np.dstack([V.lin2srgb(alb), np.ones_like(ao)]))
V.put(img_orm, np.dstack([ao, rough, pr[..., 1], np.ones_like(ao)]))
V.final_material(low, "TallowHound", img_alb, img_n, img_orm)

# ------------------------------------------------------------------ rig and export
arm = V.make_armature("Armature", LAYOUT, ORDER, TAILS)
V.distance_weights(low, LAYOUT, TAILS, exclude=("Jaw",))
V.bind(low, arm)
V.export_gltf(os.path.join(OUT, "tallow_hound.gltf"), [low, arm], [img_alb, img_n, img_orm])
V.godot_texture_imports(OUT, {"TallowHound_normal.png"})
with open(os.path.join(OUT, "tallow_hound.json"), "w") as f:
    json.dump({"flames": sockets, "source": "tools/blender/build_hound.py", "texture_size": SIZE,
               "triangles": V.tris(low), "high_poly_triangles": V.tris(high)}, f, indent=1)

if PREVIEW:
    hi_view = V.duplicate(high, "hi_view")
    V.preview([low], "/tmp/hound_tex.png", size=480, samples=16, views=((-55, 12, 2.6), (-40, 8, 0.7, (0, 1.12, -1.02))),
              target=(0, 0.6, -0.1))
    import shutil
    for i in range(2):
        shutil.copy(f"/tmp/_pv_{i}.png", f"/tmp/_tex_{i}.png")
    V.preview([hi_view], "/tmp/hound_clay.png", size=480, samples=12, clay=True,
              views=((-55, 12, 2.6), (90, 8, 2.4), (-40, 8, 0.7, (0, 1.12, -1.02)), (-60, 25, 0.5, (0.17, 0.06, -0.52))),
              target=(0, 0.6, -0.1))
    print("VAPIPE clay done")
print("VAPIPE done")
