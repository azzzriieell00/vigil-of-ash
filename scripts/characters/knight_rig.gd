class_name KnightRig
extends Node3D
## Procedural humanoid: joint hierarchy + armour meshes + AnimationTree.
##
## TEMPORARY ASSET: the body is assembled from PBR-textured primitives so every
## gameplay system can be built and tested now. It is designed to be swapped for a
## skinned Blender model with the same joint names (see documentation/ASSET_PIPELINE.md).
##
## AnimationTree layout:
##   BlendTree: sm (StateMachine) -> guard_blend (Blend2, upper-body filter) -> ts (TimeScale) -> output
##   sm states: loco (BlendSpace2D) + one AnimationNodeAnimation per one-shot clip.

const JOINT_LAYOUT := {
	&"Hips": [&"", Vector3(0, 0.98, 0)],
	&"Spine": [&"Hips", Vector3(0, 0.10, 0)],
	&"Chest": [&"Spine", Vector3(0, 0.24, 0)],
	&"Neck": [&"Chest", Vector3(0, 0.27, 0)],
	&"Head": [&"Neck", Vector3(0, 0.07, 0)],
	&"ShoulderR": [&"Chest", Vector3(0.235, 0.19, 0)],
	&"ElbowR": [&"ShoulderR", Vector3(0, -0.30, 0)],
	&"HandR": [&"ElbowR", Vector3(0, -0.27, 0)],
	&"ShoulderL": [&"Chest", Vector3(-0.235, 0.19, 0)],
	&"ElbowL": [&"ShoulderL", Vector3(0, -0.30, 0)],
	&"HandL": [&"ElbowL", Vector3(0, -0.27, 0)],
	&"ThighR": [&"Hips", Vector3(0.11, -0.05, 0)],
	&"KneeR": [&"ThighR", Vector3(0, -0.44, 0)],
	&"FootR": [&"KneeR", Vector3(0, -0.43, 0)],
	&"ThighL": [&"Hips", Vector3(-0.11, -0.05, 0)],
	&"KneeL": [&"ThighL", Vector3(0, -0.44, 0)],
	&"FootL": [&"KneeL", Vector3(0, -0.43, 0)],
}
const UPPER_BODY: Array[StringName] = [&"Spine", &"Chest", &"Neck", &"Head", &"ShoulderR", &"ElbowR", &"HandR", &"ShoulderL", &"ElbowL", &"HandL"]
const XFADE := 0.12
## Sculpted, skinned models built by tools/blender (bones named after JOINT_LAYOUT). Styles without
## an entry, or whose model is missing, use the primitive body below.
const MODELS := {&"thrall": "res://assets/models/characters/hollow_thrall/hollow_thrall.gltf"}

var style: StringName = &"knight"
var joints: Dictionary = {}
var paths: Dictionary = {}
var grip: Node3D
var weapon_model: Node3D
var anim_tree: AnimationTree
var library: AnimationLibrary
var sm: AnimationNodeStateMachine
var states: Array[StringName] = []
var meshes: Array[MeshInstance3D] = []
var ember_parts: Array[MeshInstance3D] = []
var _flash_mat: StandardMaterial3D
var _flash_left := 0.0
## Appearance slots (equipment-driven visibility). Parts built while current_slot is set get tagged.
var current_slot: StringName = &""
var slot_parts: Dictionary = {}
var cloak_segments: Array[SecondaryMotion] = []
var inscription_mat: StandardMaterial3D
var skinned: SkinnedModel


func build(rig_style: StringName, weapon_style: StringName) -> void:
	style = rig_style
	name = "Rig"
	for j: StringName in RigPoses.JOINTS:
		var spec: Array = JOINT_LAYOUT[j]
		var n := Node3D.new()
		n.name = String(j)
		n.position = spec[1]
		var parent: Node3D = self if spec[0] == &"" else joints[spec[0]]
		parent.add_child(n)
		joints[j] = n
	for j: StringName in joints:
		paths[j] = NodePath(String(get_path_to(joints[j])))
	grip = Node3D.new()
	grip.name = "Grip"
	grip.position = Vector3(0, -0.075, -0.01)
	grip.rotation_degrees = Vector3(-40, 0, 0)
	joints[&"HandR"].add_child(grip)
	match style:
		&"ashen_lord":
			_build_knight(false)
			ProtagonistBuilder.build(self)
			set_appearance(&"set_ashen", &"helm_visor")
		&"thrall":
			if not _mount_model():
				_build_thrall()
		&"warden":
			_build_warden()
		&"statue":
			_build_knight(true)
		_:
			_build_knight(false)
	if weapon_style != &"":
		weapon_model = WeaponVisual.build(weapon_style)
		grip.add_child(weapon_model)
	_collect_meshes(self)
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.albedo_color = Color(1, 0.9, 0.8, 0.0)
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD


## Mount the style's skinned model; ember eyes go on the sockets the Blender build recorded.
func _mount_model() -> bool:
	var path: String = MODELS.get(style, "")
	if path == "":
		return false
	skinned = SkinnedModel.mount(self, joints, JOINT_LAYOUT, RigPoses.JOINTS, path)
	if skinned == null:
		return false
	var info_path := path.get_basename() + ".json"
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(info_path)) if FileAccess.file_exists(info_path) else {}
	var bind := {}
	for j: StringName in RigPoses.JOINTS:
		var spec: Array = JOINT_LAYOUT[j]
		bind[j] = (spec[1] as Vector3) + (Vector3.ZERO if spec[0] == &"" else bind[spec[0]])
	var ember := MaterialLib.emissive(Color(1.0, 0.45, 0.1), 6.0)
	for e: Dictionary in info.get("eyes", []):
		var j := StringName(e["joint"])
		var pos := Vector3(e["position"][0], e["position"][1], e["position"][2]) - (bind[j] as Vector3)
		ember_parts.append(_p(j, _sph(0.0105), ember, pos))
	return true


func _collect_meshes(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			meshes.append(c)
		_collect_meshes(c)


# ------------------------------------------------------------------ meshes
func _p(joint: StringName, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	(joints[joint] as Node3D).add_child(mi)
	if current_slot != &"":
		tag(mi)
	return mi


func tag(mi: MeshInstance3D) -> void:
	if not slot_parts.has(current_slot):
		slot_parts[current_slot] = []
	slot_parts[current_slot].append(mi)


## body_set: set_ashen | set_vigil ; head: helm_visor | helm_greathelm | hood
func set_appearance(body_set: StringName, head: StringName) -> void:
	for slot: StringName in slot_parts:
		var on := slot == body_set or slot == head or (slot == &"cloak" and body_set == &"set_ashen")
		for mi: MeshInstance3D in slot_parts[slot]:
			if is_instance_valid(mi):
				mi.visible = on


func visible_slots() -> Array[StringName]:
	var out: Array[StringName] = []
	for slot: StringName in slot_parts:
		if not slot_parts[slot].is_empty() and (slot_parts[slot][0] as MeshInstance3D).visible:
			out.append(slot)
	return out


## The protagonist's signature: engraved runes glowing ember-orange.
func set_inscription_glow(energy: float) -> void:
	if inscription_mat:
		inscription_mat.emission_energy_multiplier = energy


static func _cyl(top: float, bottom: float, h: float, segs := 18) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c


static func _sph(r: float, hemi := false, h := -1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = (r * 2.0 if h < 0.0 else h) * (0.5 if hemi else 1.0)
	s.is_hemisphere = hemi
	s.radial_segments = 20
	s.rings = 10
	return s


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


## Cloth band wrapped around the back (+Z), centred on the local Y axis, hanging down from y=0.
## UV.y runs v0..v1 so stacked bands read as one cloak in the sway shader.
static func curved_panel(arc_deg: float, r_top: float, r_bottom: float, h: float, v0: float, v1: float, cols := 12, rows := 4) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arc := deg_to_rad(arc_deg)
	for r in rows:
		for c in cols:
			var quad := []
			for corner in [[c, r], [c + 1, r], [c + 1, r + 1], [c, r + 1]]:
				var u := float(corner[0]) / cols
				var t := float(corner[1]) / rows
				var ang := PI * 0.5 - arc * 0.5 + arc * u
				var rad := lerpf(r_top, r_bottom, t)
				var p := Vector3(cos(ang) * rad, -h * t, sin(ang) * rad)
				quad.append([p, Vector2(u, lerpf(v0, v1, t)), Vector3(cos(ang), 0, sin(ang))])
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_uv(quad[idx][1])
				st.set_normal(quad[idx][2])
				st.add_vertex(quad[idx][0])
	st.generate_tangents()  # the cloth shader uses a normal map: without tangents lighting is garbage
	return st.commit()


static func _cloth_panel(w: float, h: float) -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = Vector2(w, h)
	p.orientation = PlaneMesh.FACE_Z
	p.subdivide_depth = 8
	p.subdivide_width = 3
	return p


func _limbs(plate: Material, under: Material, dark: Material, heavy: bool) -> void:
	for side in [&"R", &"L"]:
		var sx := 1.0 if side == &"R" else -1.0
		var sh := StringName("Shoulder" + side)
		var el := StringName("Elbow" + side)
		var ha := StringName("Hand" + side)
		var th := StringName("Thigh" + side)
		var kn := StringName("Knee" + side)
		var ft := StringName("Foot" + side)
		var pr := 0.15 if heavy else 0.125
		_p(sh, _sph(pr, true), plate, Vector3(sx * 0.035, 0.0, 0), Vector3(0, 0, -sx * 24), Vector3(1.15, 0.95, 1.05))
		_p(sh, _cyl(pr * 0.86, pr * 0.95, 0.05), plate, Vector3(sx * 0.03, -0.05, 0), Vector3(0, 0, -sx * 18), Vector3(1, 1, 0.95))
		_p(sh, _cyl(pr * 0.78, pr * 0.86, 0.05), plate, Vector3(sx * 0.025, -0.095, 0), Vector3(0, 0, -sx * 14), Vector3(1, 1, 0.95))
		_p(sh, _cyl(0.058, 0.052, 0.3), under, Vector3(0, -0.15, 0))
		_p(el, _sph(0.062), plate, Vector3(0, 0, 0.01))
		_p(el, _sph(0.045, false, 0.04), plate, Vector3(sx * 0.05, 0, 0.0), Vector3.ZERO, Vector3(0.6, 1.6, 1.4))
		_p(el, _cyl(0.06, 0.05, 0.24), plate, Vector3(0, -0.135, 0))
		_p(ha, _box(Vector3(0.085, 0.11, 0.095)), dark, Vector3(0, -0.045, 0))
		_p(ha, _cyl(0.064, 0.058, 0.06), plate, Vector3(0, 0.01, 0))
		_p(ha, _box(Vector3(0.03, 0.06, 0.05)), dark, Vector3(-sx * 0.05, -0.03, -0.03), Vector3(0, 0, sx * 20))
		_p(th, _cyl(0.092, 0.074, 0.42), plate, Vector3(0, -0.2, 0), Vector3.ZERO, Vector3(1, 1, 1.05))
		_p(kn, _sph(0.072), plate, Vector3(0, 0, -0.025), Vector3.ZERO, Vector3(1, 1, 0.9))
		_p(kn, _sph(0.04, false, 0.04), plate, Vector3(sx * 0.06, -0.01, -0.02), Vector3.ZERO, Vector3(0.5, 1.6, 1.5))
		_p(kn, _cyl(0.07, 0.052, 0.4), plate, Vector3(0, -0.21, 0))
		_p(ft, _box(Vector3(0.105, 0.08, 0.27)), plate, Vector3(0, -0.015, -0.06))
		_p(ft, _box(Vector3(0.1, 0.04, 0.08)), dark, Vector3(0, -0.035, 0.06))


func _build_knight(statue: bool) -> void:
	var steel := MaterialLib.armor("steel", Color(0.72, 0.72, 0.76), 0.02)
	var dark := MaterialLib.armor("steel", Color(0.25, 0.24, 0.25), 0.2)
	var trim := MaterialLib.armor("blackened_bronze", Color(0.85, 0.68, 0.42), -0.05)
	var mail := MaterialLib.textured("steel", Color(0.32, 0.32, 0.34), 9.0, 0.85, false, 0.15)
	var cloth_col := Color(0.16, 0.17, 0.2)
	var tagged := style == &"ashen_lord"
	if tagged:
		current_slot = &"set_vigil"
	if statue:
		var stone := MaterialLib.textured("cathedral_stone", Color(0.78, 0.76, 0.72), 1.6, 0.0, false)
		steel = stone
		dark = stone
		trim = stone
		mail = stone
	# pelvis, faulds, belt
	_p(&"Hips", _box(Vector3(0.32, 0.15, 0.22)), mail, Vector3(0, 0.0, 0))
	_p(&"Hips", _cyl(0.205, 0.26, 0.2), steel, Vector3(0, -0.07, 0), Vector3.ZERO, Vector3(1, 1, 0.78))
	_p(&"Hips", _cyl(0.2, 0.2, 0.05), dark, Vector3(0, 0.06, 0), Vector3.ZERO, Vector3(1, 1, 0.8))
	_p(&"Hips", _box(Vector3(0.06, 0.06, 0.02)), trim, Vector3(0, 0.06, -0.165))
	# torso
	_p(&"Spine", _cyl(0.17, 0.165, 0.22), mail, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1, 1, 0.8))
	_p(&"Chest", _sph(0.225), steel, Vector3(0, 0.11, -0.005), Vector3.ZERO, Vector3(1.0, 1.08, 0.74))
	_p(&"Chest", _box(Vector3(0.028, 0.3, 0.03)), trim, Vector3(0, 0.1, -0.162), Vector3(-6, 0, 0))
	_p(&"Chest", _cyl(0.2, 0.17, 0.08), steel, Vector3(0, -0.04, 0), Vector3.ZERO, Vector3(1, 1, 0.78))
	_p(&"Chest", _cyl(0.1, 0.16, 0.11), steel, Vector3(0, 0.26, 0), Vector3.ZERO, Vector3(1, 1, 0.9))
	_p(&"Neck", _cyl(0.065, 0.07, 0.1), mail, Vector3(0, 0.03, 0))
	# great helm with visor slit and breaths
	if tagged:
		current_slot = &"helm_greathelm"
	_p(&"Head", _cyl(0.128, 0.122, 0.25), steel, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1, 1, 1.05))
	_p(&"Head", _sph(0.128, true), steel, Vector3(0, 0.225, 0), Vector3.ZERO, Vector3(1, 0.7, 1.05))
	_p(&"Head", _box(Vector3(0.19, 0.02, 0.03)), MaterialLib.flat(Color(0.01, 0.01, 0.01), 1.0), Vector3(0, 0.135, -0.122))
	_p(&"Head", _box(Vector3(0.022, 0.24, 0.03)), trim, Vector3(0, 0.1, -0.13))
	for i in 4:
		_p(&"Head", _box(Vector3(0.012, 0.012, 0.02)), MaterialLib.flat(Color(0.02, 0.02, 0.02)), Vector3(0.05 + 0.014 * (i % 2), 0.06 - 0.02 * (i / 2), -0.126))
	_p(&"Head", _box(Vector3(0.018, 0.07, 0.26)), trim, Vector3(0, 0.31, 0.0))
	if tagged:
		current_slot = &"set_vigil"
	_limbs(steel, mail, dark, false)
	if statue:
		return
	# tabard and cape (cloth sway shader)
	var tabard := MaterialLib.cloth_sway(cloth_col, 0.6)
	_p(&"Hips", _cloth_panel(0.26, 0.6), tabard, Vector3(0, -0.29, -0.15), Vector3(0, 0, 0))
	_p(&"Hips", _cloth_panel(0.26, 0.6), tabard, Vector3(0, -0.29, 0.15), Vector3(0, 180, 0))
	_p(&"Chest", _cloth_panel(0.6, 1.1), MaterialLib.cloth_sway(Color(0.12, 0.11, 0.12), 1.0), Vector3(0, -0.3, 0.19), Vector3(6, 180, 0))
	# ember sigil on the chest
	_p(&"Chest", _sph(0.03), MaterialLib.emissive(Color(1.0, 0.5, 0.15), 1.6), Vector3(0, 0.16, -0.168), Vector3.ZERO, Vector3(1, 1.4, 0.3))
	current_slot = &""


func _build_thrall() -> void:
	var rust := MaterialLib.armor("blackened_bronze", Color(0.5, 0.38, 0.3), 0.25)
	var leather := MaterialLib.textured("old_wood", Color(0.3, 0.22, 0.16), 5.0, 0.0, false)
	var rag := Color(0.24, 0.2, 0.16)
	_p(&"Hips", _box(Vector3(0.3, 0.14, 0.2)), leather, Vector3.ZERO)
	_p(&"Hips", _cyl(0.19, 0.25, 0.22), MaterialLib.cloth(rag), Vector3(0, -0.08, 0), Vector3.ZERO, Vector3(1, 1, 0.8))
	_p(&"Spine", _cyl(0.16, 0.155, 0.22), leather, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1, 1, 0.78))
	_p(&"Chest", _sph(0.21), rust, Vector3(0, 0.1, 0.0), Vector3(8, 0, 0), Vector3(1.0, 1.05, 0.72))
	_p(&"Chest", _cyl(0.1, 0.15, 0.1), MaterialLib.cloth(rag), Vector3(0, 0.25, 0))
	_p(&"Neck", _cyl(0.06, 0.065, 0.1), leather, Vector3(0, 0.03, 0))
	# hood with two ember eyes in the dark
	_p(&"Head", _sph(0.12), MaterialLib.flat(Color(0.03, 0.025, 0.02), 1.0), Vector3(0, 0.1, 0))
	_p(&"Head", _sph(0.15, false, 0.34), MaterialLib.cloth(rag), Vector3(0, 0.12, 0.03), Vector3(-10, 0, 0), Vector3(1, 1, 1.05))
	_p(&"Head", _cyl(0.0, 0.07, 0.16), MaterialLib.cloth(rag), Vector3(0, 0.27, 0.1), Vector3(-45, 0, 0))
	_p(&"Head", _box(Vector3(0.26, 0.26, 0.04)), MaterialLib.flat(Color(0.01, 0.01, 0.01), 1.0), Vector3(0, 0.08, -0.13), Vector3.ZERO, Vector3(0.55, 0.6, 1))
	for sx in [-1.0, 1.0]:
		_p(&"Head", _sph(0.014), MaterialLib.emissive(Color(1.0, 0.45, 0.1), 6.0), Vector3(sx * 0.038, 0.1, -0.145))
	_limbs(rust, leather, MaterialLib.armor("steel", Color(0.2, 0.19, 0.18), 0.3), false)
	_p(&"Hips", _cloth_panel(0.24, 0.55), MaterialLib.cloth_sway(rag, 0.8), Vector3(0, -0.27, -0.14))


func _build_warden() -> void:
	var bronze := MaterialLib.armor("blackened_bronze", Color(0.55, 0.43, 0.32), 0.0)
	var dark := MaterialLib.armor("steel", Color(0.16, 0.15, 0.15), 0.1)
	var robe := MaterialLib.cloth(Color(0.32, 0.06, 0.06))
	var robe_sway := MaterialLib.cloth_sway(Color(0.3, 0.05, 0.05), 0.5)
	_p(&"Hips", _cyl(0.22, 0.24, 0.2), dark, Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1, 1, 0.8))
	_p(&"Hips", _cyl(0.24, 0.42, 0.75), robe, Vector3(0, -0.42, 0.0), Vector3.ZERO, Vector3(1, 1, 0.85))
	for i in 6:
		var a := TAU * i / 6.0
		_p(&"Hips", _cloth_panel(0.22, 0.85), robe_sway, Vector3(sin(a) * 0.3, -0.48, cos(a) * 0.26), Vector3(-8, rad_to_deg(a) + 180, 0))
	# chains with little bells at the belt
	for sx in [-1.0, 1.0]:
		for k in 4:
			_p(&"Hips", _sph(0.022), dark, Vector3(sx * 0.2, -0.05 - k * 0.06, -0.12 + k * 0.01))
		_p(&"Hips", _cyl(0.02, 0.05, 0.07), bronze, Vector3(sx * 0.2, -0.3, -0.11))
	_p(&"Spine", _cyl(0.19, 0.2, 0.24), dark, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1, 1, 0.8))
	_p(&"Chest", _sph(0.25), bronze, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1.05, 1.1, 0.78))
	_p(&"Chest", _box(Vector3(0.36, 0.05, 0.04)), dark, Vector3(0, 0.02, -0.19))
	_p(&"Chest", _cyl(0.13, 0.19, 0.12), bronze, Vector3(0, 0.27, 0))
	# shoulder candles: wax, flame
	for sx in [-1.0, 1.0]:
		_p(&"Chest", _cyl(0.018, 0.02, 0.12), MaterialLib.flat(Color(0.85, 0.8, 0.7), 0.6), Vector3(sx * 0.3, 0.38, 0.05))
		var flame := _p(&"Chest", _sph(0.018, false, 0.05), MaterialLib.emissive(Color(1.0, 0.6, 0.2), 4.0), Vector3(sx * 0.3, 0.46, 0.05))
		ember_parts.append(flame)
	_p(&"Neck", _cyl(0.07, 0.08, 0.1), dark, Vector3(0, 0.03, 0))
	# the bell helm: a small bronze bell worn as a helmet, face hidden behind a dark slot
	_p(&"Head", _cyl(0.09, 0.17, 0.27), bronze, Vector3(0, 0.12, 0))
	_p(&"Head", _sph(0.09, true), bronze, Vector3(0, 0.255, 0))
	var lip := TorusMesh.new()
	lip.inner_radius = 0.15
	lip.outer_radius = 0.19
	_p(&"Head", lip, bronze, Vector3(0, -0.01, 0))
	_p(&"Head", _box(Vector3(0.05, 0.18, 0.04)), MaterialLib.flat(Color(0.0, 0.0, 0.0), 1.0), Vector3(0, 0.08, -0.15), Vector3(-15, 0, 0))
	var eye := _p(&"Head", _box(Vector3(0.03, 0.03, 0.02)), MaterialLib.emissive(Color(1.0, 0.35, 0.08), 3.0), Vector3(0, 0.1, -0.158), Vector3(-15, 0, 0))
	ember_parts.append(eye)
	_p(&"Head", _cyl(0.015, 0.015, 0.08), dark, Vector3(0, 0.33, 0))
	_p(&"Head", TorusMesh.new(), dark, Vector3(0, 0.38, 0), Vector3(90, 0, 0), Vector3(0.06, 0.06, 0.06))
	_limbs(bronze, dark, dark, true)
	_p(&"Chest", _cloth_panel(0.75, 1.4), MaterialLib.cloth_sway(Color(0.22, 0.04, 0.04), 0.8), Vector3(0, -0.45, 0.22), Vector3(8, 180, 0))


# ------------------------------------------------------------------ animation
func setup_animations(attacks: Array[AttackData]) -> void:
	library = AnimationLibrary.new()
	var idle := RigPoses.get_pose(&"idle")
	var guard := RigPoses.get_pose(&"guard")
	var heavy := style == &"warden"
	library.add_animation(&"idle", _idle_breath(idle))
	library.add_animation(&"walk_f", RigAnimations.gait(paths, 1.05, 24, 34, -4, 14, 0.02, 1.0, 0.0, idle))
	library.add_animation(&"run_f", RigAnimations.gait(paths, 0.72, 38, 62, -12, 26, 0.04, 1.0, 0.0, idle))
	library.add_animation(&"sprint_f", RigAnimations.gait(paths, 0.58, 50, 90, -22, 42, 0.06, 1.0, 0.0, idle))
	library.add_animation(&"walk_b", RigAnimations.gait(paths, 1.0, 20, 30, 2, 8, 0.02, -1.0, 0.0, guard if not heavy else idle))
	library.add_animation(&"strafe_r", RigAnimations.gait(paths, 0.9, 6, 30, -4, 4, 0.02, 0.0, 1.0, guard if not heavy else idle))
	library.add_animation(&"strafe_l", RigAnimations.gait(paths, 0.9, 6, 30, -4, 4, 0.02, 0.0, -1.0, guard if not heavy else idle))
	library.add_animation(&"guard", RigAnimations.static_pose(&"guard", paths))
	library.add_animation(&"roll", RigAnimations.roll(paths, 0.66))
	library.add_animation(&"backstep", RigAnimations.backstep(paths, 0.45))
	library.add_animation(&"hit", RigAnimations.reaction(paths, &"hit", 0.42, 0.2))
	library.add_animation(&"stagger", RigAnimations.reaction(paths, &"stagger", 1.1, 0.45))
	library.add_animation(&"parry", RigAnimations.reaction(paths, &"parry", 0.5, 0.35))
	library.add_animation(&"guard_hit", RigAnimations.reaction(paths, &"guard", 0.3, 0.5))
	library.add_animation(&"death", RigAnimations.death(paths, 1.6))
	library.add_animation(&"drink", RigAnimations.drink(paths, 1.1))
	library.add_animation(&"fall", RigAnimations.static_pose(&"fall", paths, 0.6))
	library.add_animation(&"land", RigAnimations.reaction(paths, &"land", 0.45, 0.2))
	library.add_animation(&"kneel", RigAnimations.static_pose(&"kneel", paths, 2.0))
	library.add_animation(&"charge", _charge_tremble())
	library.add_animation(&"roar", RigAnimations.reaction(paths, &"roar", 2.4, 0.6))
	for a in attacks:
		if a and not library.has_animation(a.anim_name()):
			library.add_animation(a.anim_name(), RigAnimations.attack(paths, a))
	_build_tree()


func _idle_breath(idle: Dictionary) -> Animation:
	var inhale := idle.duplicate()
	inhale[&"Chest"] = (idle.get(&"Chest", Vector3.ZERO) as Vector3) + Vector3(3, 0, 0)
	inhale[&"ShoulderR"] = (idle.get(&"ShoulderR", Vector3.ZERO) as Vector3) + Vector3(2, 0, 2)
	inhale[&"ShoulderL"] = (idle.get(&"ShoulderL", Vector3.ZERO) as Vector3) + Vector3(2, 0, -2)
	inhale[&"HipsPos"] = Vector3(0, -0.035, 0)
	return RigAnimations.build([[0.0, idle], [1.4, inhale], [2.8, idle]], 2.8, true, paths)


func _charge_tremble() -> Animation:
	var p := RigPoses.get_pose(&"charge_hold")
	var keys: Array = []
	for i in 7:
		var q := p.duplicate()
		q[&"ShoulderR"] = (p[&"ShoulderR"] as Vector3) + Vector3(sin(i * 2.1) * 2.0, 0, 0)
		keys.append([i * 0.1, q])
	return RigAnimations.build(keys, 0.6, true, paths)


func _build_tree() -> void:
	anim_tree = AnimationTree.new()
	anim_tree.name = "AnimationTree"
	add_child(anim_tree)
	anim_tree.add_animation_library(&"", library)
	anim_tree.root_node = NodePath("..")
	anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	var bt := AnimationNodeBlendTree.new()
	sm = AnimationNodeStateMachine.new()
	var loco := AnimationNodeBlendSpace2D.new()
	loco.min_space = Vector2(-1, -1)
	loco.max_space = Vector2(1, 2)
	for pt: Array in [[&"idle", Vector2(0, 0)], [&"walk_f", Vector2(0, 0.5)], [&"run_f", Vector2(0, 1)],
			[&"sprint_f", Vector2(0, 1.7)], [&"walk_b", Vector2(0, -0.6)], [&"strafe_r", Vector2(0.6, 0)], [&"strafe_l", Vector2(-0.6, 0)]]:
		var an := AnimationNodeAnimation.new()
		an.animation = pt[0]
		loco.add_blend_point(an, pt[1])
	sm.add_node(&"loco", loco, Vector2(0, 0))
	states.append(&"loco")
	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(&"Start", &"loco", start_tr)
	for anim_name in library.get_animation_list():
		if anim_name in [&"idle", &"walk_f", &"run_f", &"sprint_f", &"walk_b", &"strafe_r", &"strafe_l", &"guard"]:
			continue
		_add_state(anim_name)
	bt.add_node(&"sm", sm, Vector2(0, 0))
	var guard_anim := AnimationNodeAnimation.new()
	guard_anim.animation = &"guard"
	bt.add_node(&"guard", guard_anim, Vector2(0, 200))
	var b2 := AnimationNodeBlend2.new()
	b2.filter_enabled = true
	for j in UPPER_BODY:
		if paths.has(j):
			b2.set_filter_path(paths[j], true)
	bt.add_node(&"guard_blend", b2, Vector2(300, 0))
	var ts := AnimationNodeTimeScale.new()
	bt.add_node(&"ts", ts, Vector2(500, 0))
	bt.connect_node(&"guard_blend", 0, &"sm")
	bt.connect_node(&"guard_blend", 1, &"guard")
	bt.connect_node(&"ts", 0, &"guard_blend")
	bt.connect_node(&"output", 0, &"ts")
	anim_tree.tree_root = bt
	anim_tree.active = true
	anim_tree.set("parameters/ts/scale", 1.0)
	anim_tree.set("parameters/guard_blend/blend_amount", 0.0)


func _add_state(state: StringName) -> void:
	var n := AnimationNodeAnimation.new()
	n.animation = state
	sm.add_node(state, n, Vector2(200 + states.size() * 40, 100))
	for other in states:
		var a := AnimationNodeStateMachineTransition.new()
		a.xfade_time = XFADE
		sm.add_transition(other, state, a)
		var b := AnimationNodeStateMachineTransition.new()
		b.xfade_time = XFADE
		sm.add_transition(state, other, b)
	states.append(state)


func ensure_attack(a: AttackData) -> void:
	if library.has_animation(a.anim_name()):
		return
	library.add_animation(a.anim_name(), RigAnimations.attack(paths, a))
	_add_state(a.anim_name())


func playback() -> AnimationNodeStateMachinePlayback:
	return anim_tree.get("parameters/sm/playback")


func play(state: StringName, restart := false) -> void:
	if not states.has(state):
		push_warning("KnightRig: no animation state '%s'" % state)
		return
	var pb := playback()
	if pb == null:
		return
	var cur := pb.get_current_node()
	if cur == state:
		if restart:
			pb.start(state, true)
	elif cur == &"":
		pb.start(state, true)
	else:
		pb.travel(state)


func current_state() -> StringName:
	var pb := playback()
	return pb.get_current_node() if pb else &""


func set_locomotion(v: Vector2) -> void:
	anim_tree.set("parameters/sm/loco/blend_position", v)


func set_guard(amount: float) -> void:
	anim_tree.set("parameters/guard_blend/blend_amount", clampf(amount, 0.0, 1.0))


func set_time_scale(s: float) -> void:
	anim_tree.set("parameters/ts/scale", s)


## Directly pose joints (statues, previews) without an AnimationTree.
func apply_pose(pose_name: StringName) -> void:
	var p := RigPoses.get_pose(pose_name)
	for j: StringName in joints:
		(joints[j] as Node3D).rotation = (p.get(j, Vector3.ZERO) as Vector3) * RigAnimations.DEG
	(joints[&"Hips"] as Node3D).position = RigAnimations.HIP_REST + (p.get(&"HipsPos", Vector3.ZERO) as Vector3)
	if skinned:
		skinned.sync()


func flash(duration := 0.08) -> void:
	_flash_left = duration
	_flash_mat.albedo_color.a = 0.45
	for m in meshes:
		if is_instance_valid(m):
			m.material_overlay = _flash_mat


func set_fade(amount: float) -> void:
	for m in meshes:
		if is_instance_valid(m):
			m.transparency = clampf(amount, 0.0, 1.0)


func set_ember_glow(energy: float) -> void:
	for m in ember_parts:
		if m.material_override is ShaderMaterial:   # shader flames scale their own intensity
			var sm := (m.material_override as ShaderMaterial).duplicate() as ShaderMaterial
			sm.set_shader_parameter("intensity", energy * 0.5)
			m.material_override = sm
			continue
		var mat := (m.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		mat.emission_energy_multiplier = energy
		m.material_override = mat


func _process(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			for m in meshes:
				if is_instance_valid(m):
					m.material_overlay = null
