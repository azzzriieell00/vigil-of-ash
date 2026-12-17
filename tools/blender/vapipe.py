"""Vigil of Ash asset pipeline for Blender 4.x (headless).

Procedural sculpt -> retopo-friendly base -> bake -> rig -> glTF. Shared helpers for build_*.py.
Coordinates in the build scripts are GODOT space (Y up, character faces -Z); G() converts to
Blender space (Z up) and the glTF exporter converts back, so positions match gameplay joints.

Honest scope: this is procedural sculpting (skin-modifier base meshes, anatomical warps, layered
displacement, modelled parts, baked detail), not an artist's hand sculpt.
See documentation/VISUAL_OVERHAUL_PLAN.md.
"""
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Vector


def G(x, y, z):
    """Godot (Y up, -Z forward) -> Blender (Z up)."""
    return Vector((x, -z, y))


def to_godot(v):
    return Vector((v.x, v.z, -v.y))


# ------------------------------------------------------------------ scene
def reset(samples=16):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = samples
    # This Blender build has no OpenImageDenoiser: with denoising on, every path-traced bake
    # silently returns black. Always off.
    sc.cycles.use_denoising = False
    sc.render.bake.margin = 8
    return sc


def link(ob):
    bpy.context.scene.collection.objects.link(ob)
    return ob


def activate(ob, extra=()):
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in extra:
        o.select_set(True)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def apply_all(ob):
    activate(ob)
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def join(objs, name):
    activate(objs[0], objs[1:])
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    return ob


def duplicate(ob, name):
    new = ob.copy()
    new.data = ob.data.copy()
    new.name = name
    link(new)
    return new


def set_part(ob, part):
    """Tag faces with a part id via a material named part_<name> (drives the ID bakes)."""
    mat = bpy.data.materials.get("part_" + part) or bpy.data.materials.new("part_" + part)
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    return ob


def rigid(ob, bone):
    """Bind a modelled part 100% to one bone (bone, teeth, claws and plates must not bend)."""
    vg = ob.vertex_groups.new(name=bone)
    vg.add(list(range(len(ob.data.vertices))), 1.0, 'REPLACE')
    return ob


# ------------------------------------------------------------------ shapes
def skin_mesh(name, verts, edges, radii, subdiv=2, root=0):
    """Organic tube network over a skeleton graph (skin modifier gives clean quad flow)."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([G(*v) for v in verts], edges, [])
    ob = link(bpy.data.objects.new(name, me))
    ob.modifiers.new("Skin", 'SKIN').branch_smoothing = 0.6
    for i, sv in enumerate(ob.data.skin_vertices[0].data):
        r = radii[i]
        sv.radius = (r, r) if isinstance(r, (int, float)) else r
        sv.use_root = i == root
    if subdiv:
        s = ob.modifiers.new("Sub", 'SUBSURF')
        s.levels = subdiv
        s.render_levels = subdiv
    apply_all(ob)
    return ob


def primitive(kind, name, loc, scale=(1, 1, 1), rot=(0, 0, 0), **kw):
    """Primitive placed in Godot space; rot in degrees about Blender X, Y, Z."""
    ops = {"sphere": bpy.ops.mesh.primitive_uv_sphere_add, "cone": bpy.ops.mesh.primitive_cone_add,
           "cyl": bpy.ops.mesh.primitive_cylinder_add, "cube": bpy.ops.mesh.primitive_cube_add,
           "torus": bpy.ops.mesh.primitive_torus_add, "ico": bpy.ops.mesh.primitive_ico_sphere_add}
    ops[kind](**kw)
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.location = G(*loc)
    ob.rotation_euler = (math.radians(rot[0]), math.radians(rot[1]), math.radians(rot[2]))
    ob.scale = scale
    activate(ob)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return ob


def bend(ob, angle_deg, axis='X'):
    m = ob.modifiers.new("Bend", 'SIMPLE_DEFORM')
    m.deform_method = 'BEND'
    m.angle = math.radians(angle_deg)
    m.deform_axis = axis
    apply_all(ob)
    return ob


def subdivide(ob, levels, simple=False):
    s = ob.modifiers.new("Sub", 'SUBSURF')
    s.levels = levels
    s.render_levels = levels
    if simple:
        s.subdivision_type = 'SIMPLE'
    apply_all(ob)
    return ob


def warp(ob, fn):
    """Sculpt move: fn(godot_pos) -> new godot_pos, applied to every vertex."""
    for v in ob.data.vertices:
        p = to_godot(v.co)
        q = fn(p)
        v.co = G(q.x, q.y, q.z)
    ob.data.update()
    return ob


def smoothstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


_empties = {}


def displace(ob, tex_type, size, strength, mid=0.5, stretch=None, vgroup=None, depth=2, seed=0):
    """Procedural sculpt layer along vertex normals. stretch=(sx,sy,sz) in BLENDER axes elongates
    the pattern (e.g. (1,1,5) = long vertical drips)."""
    tex = bpy.data.textures.new(f"{ob.name}_{tex_type}_{size}", tex_type)
    if hasattr(tex, "noise_scale"):
        tex.noise_scale = size
    if hasattr(tex, "noise_depth"):
        tex.noise_depth = depth
    if tex_type == 'VORONOI':
        tex.distance_metric = 'DISTANCE'
        tex.color_mode = 'INTENSITY'
    m = ob.modifiers.new("Disp", 'DISPLACE')
    m.texture = tex
    m.strength = strength
    m.mid_level = mid
    key = (stretch or (1, 1, 1), seed)
    if key not in _empties:
        e = link(bpy.data.objects.new(f"coords_{len(_empties)}", None))
        e.scale = key[0]
        e.location = (seed * 1.37, seed * 2.11, seed * 0.71)
        _empties[key] = e
    m.texture_coords = 'OBJECT'
    m.texture_coords_object = _empties[key]
    if vgroup:
        m.vertex_group = vgroup
    apply_all(ob)
    return ob


def ellipsoid(name, center, radii, rot=(0, 0, 0), seg=32):
    """Muscle / mass block: a scaled sphere in Godot space (radii along Godot x, y, z)."""
    return primitive("sphere", name, center, scale=(radii[0], radii[2], radii[1]), rot=rot, segments=seg, ring_count=seg // 2)


def voxel_fuse(objs, name, voxel):
    """Union of overlapping sculpt masses into one watertight surface (OpenVDB voxel remesh)."""
    ob = join(objs, name) if len(objs) > 1 else objs[0]
    ob.name = name
    ob.data.remesh_voxel_size = voxel
    ob.data.remesh_voxel_adaptivity = 0.0
    activate(ob)
    bpy.ops.object.voxel_remesh()
    return ob


def smooth(ob, factor=0.5, repeat=4, vgroup=None):
    m = ob.modifiers.new("Smooth", 'SMOOTH')
    m.factor = factor
    m.iterations = repeat
    if vgroup:
        m.vertex_group = vgroup
    apply_all(ob)
    return ob


def retopo(ob, target_faces, symmetric=True):
    """Auto-retopology to an all-quad game mesh (QuadriFlow), then snapped back onto the sculpt."""
    low = duplicate(ob, ob.name + "_retopo")
    low.data.use_mirror_x = symmetric
    activate(low)
    before = len(low.data.polygons)
    bpy.ops.object.quadriflow_remesh(target_faces=target_faces, use_mesh_symmetry=symmetric, seed=0,
                                     use_preserve_sharp=False, use_preserve_boundary=False, smooth_normals=False)
    if len(low.data.polygons) == before:
        raise RuntimeError("QuadriFlow did not run (mesh must be manifold)")
    sw = low.modifiers.new("Wrap", 'SHRINKWRAP')
    sw.target = ob
    sw.wrap_method = 'NEAREST_SURFACEPOINT'
    apply_all(low)
    return low


def sculpt_push(ob, center, radius, depth, toward=None):
    """Sculpt dent/bulge: moves vertices within radius along -normal (depth>0 dents)."""
    c = Vector(center)
    for v in ob.data.vertices:
        p = to_godot(v.co)
        d = (p - c).length
        if d < radius:
            f = 0.5 + 0.5 * math.cos(math.pi * d / radius)
            n = to_godot(v.normal)
            q = p - n * depth * f
            v.co = G(q.x, q.y, q.z)
    ob.data.update()


def plate(name, target, center, radii, thickness=0.004, offset=0.0012, res=16):
    """Exposed bone / armour plate that follows the surface under it: an elliptical sheet snapped
    onto `target` (shrinkwrap) and given thickness outward (solidify). center/radii in Godot x,z."""
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=res, y_subdivisions=res, size=2.0)
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.x * v.co.x + v.co.y * v.co.y > 1.0001], context='VERTS')
    bm.to_mesh(ob.data)
    bm.free()
    ob.scale = (radii[0], radii[1], 1.0)
    ob.location = G(center[0], center[1] + 0.06, center[2])
    activate(ob)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    sw = ob.modifiers.new("Wrap", 'SHRINKWRAP')
    sw.target = target
    sw.wrap_method = 'NEAREST_SURFACEPOINT'
    sw.offset = offset
    so = ob.modifiers.new("Thick", 'SOLIDIFY')
    so.thickness = thickness
    so.offset = 1.0
    so.use_even_offset = True
    apply_all(ob)
    return ob


def surface_dent(ob, center, radius, depth):
    """Carve a hollow (eye socket, wound) into a sculpt: pushes vertices toward the inside."""
    sculpt_push(ob, center, radius, depth)


def mask(ob, name, fn):
    """Vertex group with weight fn(godot_pos) in 0..1 (limits a sculpt layer to a region)."""
    vg = ob.vertex_groups.new(name=name)
    for v in ob.data.vertices:
        w = float(max(0.0, min(1.0, fn(to_godot(v.co)))))
        if w > 0.0:
            vg.add([v.index], w, 'REPLACE')
    return name


def clear_groups(ob):
    for g in list(ob.vertex_groups):
        ob.vertex_groups.remove(g)


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def decimate_to(ob, target_tris):
    r = min(1.0, target_tris / max(tris(ob), 1))
    if r < 1.0:
        m = ob.modifiers.new("Dec", 'DECIMATE')
        m.ratio = r
        apply_all(ob)
    return ob


def smart_uv(ob, margin=0.004):
    activate(ob)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=margin, area_weight=0.6)
    bpy.ops.object.mode_set(mode='OBJECT')


def shade_smooth(ob):
    for p in ob.data.polygons:
        p.use_smooth = True


# ------------------------------------------------------------------ armature and weights
def chain_tails(layout, order, tails=None):
    """Weight-segment end for every joint: explicit tail, else first child in order."""
    out = {}
    for j in order:
        if tails and j in tails:
            out[j] = tails[j]
            continue
        kids = [c for c in order if layout[c][0] == j]
        if kids:
            out[j] = layout[kids[0]][1]
        else:
            p = layout[layout[j][0]][1] if layout[j][0] else (0, 0, 0)
            h = layout[j][1]
            d = Vector(h) - Vector(p)
            out[j] = tuple(Vector(h) + d.normalized() * 0.1)
    return out


def make_armature(name, layout, order, tails):
    """Bone names == gameplay joint names; heads at joint positions; tails along the chain."""
    arm = bpy.data.armatures.new(name)
    ob = link(bpy.data.objects.new(name, arm))
    activate(ob)
    bpy.ops.object.mode_set(mode='EDIT')
    for j in order:
        eb = arm.edit_bones.new(j)
        eb.head = G(*layout[j][1])
        t = G(*tails[j])
        if (t - eb.head).length < 0.02:
            t = eb.head + Vector((0, 0, 0.06))
        eb.tail = t
    for j in order:
        if layout[j][0]:
            arm.edit_bones[j].parent = arm.edit_bones[layout[j][0]]
            arm.edit_bones[j].use_connect = False
    bpy.ops.object.mode_set(mode='OBJECT')
    return ob


def _seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.dot(ab), 1e-9)))
    return (p - (a + ab * t)).length


def distance_weights(ob, layout, tails, power=5.0, max_influences=3, exclude=(), side_x=0.03):
    """Smooth skin weights from distance to bone segments (head -> tail, Godot space).
    Side-aware: an R bone never influences a vertex on the left and vice versa.
    Vertices already in a group (rigid parts) are left untouched."""
    segs = {j: (Vector(layout[j][1]), Vector(tails[j])) for j in layout if j not in exclude}
    groups = {g.name: g for g in ob.vertex_groups}
    taken = {v.index for v in ob.data.vertices if any(g.weight > 0.0 for g in v.groups)}
    for j in layout:
        if j not in groups:
            groups[j] = ob.vertex_groups.new(name=j)
    for v in ob.data.vertices:
        if v.index in taken:
            continue
        p = to_godot(v.co)
        cands = []
        for j, (a, b) in segs.items():
            if j.endswith('R') and p.x < -side_x:
                continue
            if j.endswith('L') and p.x > side_x:
                continue
            cands.append((1.0 / (_seg_dist(p, a, b) ** power + 1e-9), j))
        cands.sort(reverse=True)
        cands = cands[:max_influences]
        tot = sum(c[0] for c in cands)
        for w, j in cands:
            if w / tot > 0.01:
                groups[j].add([v.index], w / tot, 'REPLACE')


def bind(ob, arm_ob):
    ob.parent = arm_ob
    m = ob.modifiers.new("Armature", 'ARMATURE')
    m.object = arm_ob


# ------------------------------------------------------------------ baking
def image(name, size, data=True):
    """Bake targets are Non-Color by default so pixel values are exactly what was emitted."""
    img = bpy.data.images.new(name, size, size, alpha=False, float_buffer=False)
    img.colorspace_settings.name = 'Non-Color' if data else 'sRGB'
    return img


def _target(low, img):
    for slot in low.material_slots:
        mat = slot.material
        mat.use_nodes = True
        nt = mat.node_tree
        node = nt.nodes.get("BAKE_TARGET") or nt.nodes.new("ShaderNodeTexImage")
        node.name = "BAKE_TARGET"
        node.image = img
        nt.nodes.active = node


def _emit_materials(high, fn):
    for slot in high.material_slots:
        mat = slot.material
        part = mat.name.replace("part_", "")
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        em = nt.nodes.new("ShaderNodeEmission")
        nt.links.new(em.outputs[0], out.inputs[0])
        fn(nt.nodes, nt.links, em.inputs["Color"], part)


def bake(high, low, img, kind, samples=1, cage=0.03, ray=0.08, ao_distance=0.3):
    sc = bpy.context.scene
    sc.cycles.samples = samples
    if sc.world is None:
        sc.world = bpy.data.worlds.new("bake_world")
    sc.world.light_settings.distance = ao_distance
    # The game mesh lies on the sculpt: it must not occlude or shadow the rays fired from it.
    for attr in ("visible_camera", "visible_diffuse", "visible_glossy", "visible_transmission",
                 "visible_volume_scatter", "visible_shadow"):
        setattr(low, attr, False)
    # Work-in-progress copies (the base sculpt, preview duplicates) sit on the same surface and
    # would occlude the AO rays: only the high and low meshes take part in a bake.
    for o in bpy.context.scene.objects:
        o.hide_render = o not in (high, low)
    _target(low, img)
    activate(low, [high])
    bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=cage,
                        max_ray_distance=ray, normal_space='TANGENT', margin=8)
    a = px(img)
    print(f"VAPIPE bake {kind:7s} {img.name:24s} mean={a[..., :3].mean():.3f} std={a[..., :3].std():.3f}")
    return a


def bake_emit(high, low, img, fn, **kw):
    _emit_materials(high, fn)
    return bake(high, low, img, 'EMIT', **kw)


def px(img):
    a = np.empty(img.size[0] * img.size[1] * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(img.size[1], img.size[0], 4)


def put(img, arr):
    img.pixels.foreach_set(np.ascontiguousarray(arr, dtype=np.float32).ravel())
    img.update()


def lin2srgb(x):
    x = np.clip(x, 0.0, 1.0)
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * np.power(x, 1 / 2.4) - 0.055)


def save_png(img, path):
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()


# ------------------------------------------------------------------ export
def final_material(low, name, albedo, normal, orm, emission=None, emission_strength=4.0):
    """Principled material wired to the baked maps (glTF exporter reads this graph)."""
    low.data.materials.clear()
    for p in low.data.polygons:
        p.material_index = 0
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs[0])
    t_alb = nt.nodes.new("ShaderNodeTexImage"); t_alb.image = albedo
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])
    t_n = nt.nodes.new("ShaderNodeTexImage"); t_n.image = normal
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(t_n.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    t_orm = nt.nodes.new("ShaderNodeTexImage"); t_orm.image = orm
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    grp = bpy.data.node_groups.get("glTF Material Output")
    if grp is None:
        grp = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        grp.interface.new_socket("Occlusion", in_out='INPUT', socket_type='NodeSocketFloat')
    gn = nt.nodes.new("ShaderNodeGroup")
    gn.node_tree = grp
    nt.links.new(sep.outputs["Red"], gn.inputs["Occlusion"])
    if emission is not None:
        t_e = nt.nodes.new("ShaderNodeTexImage"); t_e.image = emission
        nt.links.new(t_e.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    low.data.materials.append(mat)
    return mat


def export_gltf(path, objects, images):
    """glTF + .bin + PNG textures side by side (textures get their own Godot import settings)."""
    folder = os.path.dirname(path)
    os.makedirs(folder, exist_ok=True)
    for im in images:
        save_png(im, os.path.join(folder, im.name + ".png"))
        im.filepath = os.path.join(folder, im.name + ".png")
        im.source = 'FILE'
    for o in bpy.context.view_layer.objects:
        o.select_set(o in objects)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLTF_SEPARATE', use_selection=True,
                              export_skins=True, export_animations=False, export_yup=True,
                              export_apply=False, export_keep_originals=True, export_texture_dir="")
    print("VAPIPE exported", path, os.path.getsize(path), "bytes")


def godot_texture_imports(folder, normal_names):
    """Mipmapped, VRAM-compressed import settings; normal maps flagged (matches generate_textures.py)."""
    for f in sorted(os.listdir(folder)):
        if not f.endswith(".png"):
            continue
        rel = "res://" + os.path.relpath(os.path.join(folder, f), os.getcwd()).replace(os.sep, "/")
        nm = 1 if f in normal_names else 2
        with open(os.path.join(folder, f) + ".import", "w") as fh:
            fh.write(f'''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="{rel}"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map={nm}
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
process/fix_alpha_border=true
process/size_limit=0
detect_3d/compress_to=0
''')


# ------------------------------------------------------------------ previews
def preview(objs, path, size=512, samples=24, views=((35, 20, 3.2),), target=(0, 0.6, 0), clay=False):
    """Cycles turntable stills for reviewing a sculpt or bake (not game screenshots)."""
    sc = bpy.context.scene
    sc.cycles.samples = samples
    sc.render.resolution_x = size * len(views)
    sc.render.resolution_y = size
    sc.render.film_transparent = False
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.03, 0.03, 0.035, 1)
    sc.world = world
    for o in bpy.context.view_layer.objects:
        o.hide_render = o not in objs
    if clay:
        clay_mat = bpy.data.materials.new("clay")
        clay_mat.use_nodes = True
        clay_mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.5, 0.48, 0.45, 1)
        for o in objs:
            if o.type == 'MESH':
                o.data.materials.clear()
                o.data.materials.append(clay_mat)
    if "key" not in bpy.data.objects:
        key = bpy.data.objects.new("key", bpy.data.lights.new("key", 'AREA'))
        key.data.energy = 350
        key.data.size = 2.5
        key.location = G(2.2, 3.0, -2.4)
        link(key)
        rim = bpy.data.objects.new("rim", bpy.data.lights.new("rim", 'AREA'))
        rim.data.energy = 260
        rim.data.size = 2.0
        rim.data.color = (1.0, 0.75, 0.5)
        rim.location = G(-2.0, 2.2, 2.6)
        link(rim)
        cam = link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
        cam.data.lens = 50
    cam = bpy.data.objects["cam"]
    for o in bpy.data.objects:
        if o.type in ('LIGHT', 'CAMERA'):
            o.hide_render = False
    sc.camera = cam
    tiles = []
    for i, view in enumerate(views):
        yaw, pitch, dist = view[:3]
        t = Vector(view[3] if len(view) > 3 else target)
        y, p = math.radians(yaw), math.radians(pitch)
        eye = t + Vector((math.sin(y) * math.cos(p), math.sin(p), -math.cos(y) * math.cos(p))) * dist
        cam.location = G(*eye)
        d = G(*t) - cam.location
        cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
        sc.render.resolution_x = size
        tile = f"/tmp/_pv_{i}.png"
        sc.render.filepath = tile
        bpy.ops.render.render(write_still=True)
        tiles.append(tile)
    print("VAPIPE preview tiles", tiles)
    return tiles
