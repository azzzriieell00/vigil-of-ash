class_name CreatureRig
extends KnightRig
## Quadruped rig for the Tallow Hound (original creature): a gaunt hound of melted grave-wax
## over charred bone, eyeless, with a spine of still-burning candle wicks.
## Same API as KnightRig (play/locomotion/time-scale/flash/fade/grip) so the shared Enemy body
## and AI drive it unchanged; its own skeleton, gait and poses.
## Body: skinned, sculpted model from tools/blender/build_hound.py (SkinnedModel follows these joints).
## If the model is missing, a primitive stand-in body is built instead (TEMPORARY fallback).

const Q_JOINTS: Array[StringName] = [&"Hips", &"Spine", &"Chest", &"Neck", &"Head", &"Jaw",
	&"ShoulderR", &"ElbowR", &"PawR", &"ShoulderL", &"ElbowL", &"PawL",
	&"ThighR", &"HockR", &"FootR", &"ThighL", &"HockL", &"FootL", &"Tail1", &"Tail2", &"Tail3"]
const Q_LAYOUT := {
	&"Hips": [&"", Vector3(0, 0.82, 0.42)], &"Spine": [&"Hips", Vector3(0, 0.04, -0.42)],
	&"Chest": [&"Spine", Vector3(0, 0.04, -0.42)], &"Neck": [&"Chest", Vector3(0, 0.12, -0.24)],
	&"Head": [&"Neck", Vector3(0, 0.16, -0.24)], &"Jaw": [&"Head", Vector3(0, -0.06, -0.06)],
	&"ShoulderR": [&"Chest", Vector3(0.17, -0.06, -0.02)], &"ElbowR": [&"ShoulderR", Vector3(0, -0.4, 0)], &"PawR": [&"ElbowR", Vector3(0, -0.4, 0)],
	&"ShoulderL": [&"Chest", Vector3(-0.17, -0.06, -0.02)], &"ElbowL": [&"ShoulderL", Vector3(0, -0.4, 0)], &"PawL": [&"ElbowL", Vector3(0, -0.4, 0)],
	&"ThighR": [&"Hips", Vector3(0.15, -0.04, 0.04)], &"HockR": [&"ThighR", Vector3(0, -0.38, 0)], &"FootR": [&"HockR", Vector3(0, -0.4, 0)],
	&"ThighL": [&"Hips", Vector3(-0.15, -0.04, 0.04)], &"HockL": [&"ThighL", Vector3(0, -0.38, 0)], &"FootL": [&"HockL", Vector3(0, -0.4, 0)],
	&"Tail1": [&"Hips", Vector3(0, 0.06, 0.2)], &"Tail2": [&"Tail1", Vector3(0, 0, 0.32)], &"Tail3": [&"Tail2", Vector3(0, 0, 0.3)],
}
const ROOT_REST := Vector3(0, 0.82, 0.42)
## Base stance: hind legs zig-zag (thigh forward, hock back), forelegs nearly straight.
const STANCE := {&"ThighR": Vector3(18, 0, 0), &"HockR": Vector3(-38, 0, 0), &"FootR": Vector3(20, 0, 0),
	&"ThighL": Vector3(18, 0, 0), &"HockL": Vector3(-38, 0, 0), &"FootL": Vector3(20, 0, 0),
	&"ShoulderR": Vector3(-4, 0, 0), &"ElbowR": Vector3(6, 0, 0), &"ShoulderL": Vector3(-4, 0, 0), &"ElbowL": Vector3(6, 0, 0),
	&"Neck": Vector3(-12, 0, 0), &"Head": Vector3(-8, 0, 0), &"Chest": Vector3(-4, 0, 0), &"Tail1": Vector3(-25, 0, 0), &"Tail2": Vector3(-15, 0, 0), &"Tail3": Vector3(-10, 0, 0)}
const POSES := {
	&"crouch": {&"Hips": Vector3(0, 0, 0), &"Chest": Vector3(-6, 0, 0), &"Neck": Vector3(10, 0, 0), &"Head": Vector3(-12, 0, 0),
		&"ThighR": Vector3(45, 0, 0), &"HockR": Vector3(-80, 0, 0), &"ThighL": Vector3(45, 0, 0), &"HockL": Vector3(-80, 0, 0),
		&"ShoulderR": Vector3(-20, 0, 0), &"ElbowR": Vector3(40, 0, 0), &"ShoulderL": Vector3(-20, 0, 0), &"ElbowL": Vector3(40, 0, 0), &"RootPos": Vector3(0, -0.22, 0.08)},
	&"bite_wind": {&"Chest": Vector3(8, 0, 0), &"Neck": Vector3(55, 0, 0), &"Head": Vector3(-40, 0, 0), &"Jaw": Vector3(8, 0, 0),
		&"ThighR": Vector3(40, 0, 0), &"HockR": Vector3(-70, 0, 0), &"ThighL": Vector3(40, 0, 0), &"HockL": Vector3(-70, 0, 0), &"RootPos": Vector3(0, -0.12, 0.18)},
	&"bite": {&"Chest": Vector3(-8, 0, 0), &"Neck": Vector3(5, 0, 0), &"Head": Vector3(-4, 0, 0), &"Jaw": Vector3(-40, 0, 0),
		&"ShoulderR": Vector3(35, 0, 0), &"ShoulderL": Vector3(25, 0, 0), &"ThighR": Vector3(-20, 0, 0), &"ThighL": Vector3(-10, 0, 0), &"RootPos": Vector3(0, -0.05, -0.25)},
	&"bite_follow": {&"Chest": Vector3(-6, 0, 0), &"Neck": Vector3(10, 0, 0), &"Head": Vector3(-14, 0, 0), &"Jaw": Vector3(0, 0, 0), &"RootPos": Vector3(0, -0.06, -0.2)},
	&"rear": {&"Spine": Vector3(28, 0, 0), &"Chest": Vector3(14, 0, 0), &"Neck": Vector3(30, 0, 0), &"Head": Vector3(-20, 0, 0), &"Jaw": Vector3(-30, 0, 0),
		&"ShoulderR": Vector3(95, 0, 10), &"ElbowR": Vector3(-60, 0, 0), &"ShoulderL": Vector3(85, 0, -10), &"ElbowL": Vector3(-50, 0, 0),
		&"ThighR": Vector3(55, 0, 0), &"HockR": Vector3(-75, 0, 0), &"ThighL": Vector3(55, 0, 0), &"HockL": Vector3(-75, 0, 0), &"RootPos": Vector3(0, -0.1, 0.12)},
	&"claw": {&"Spine": Vector3(-12, 0, 0), &"Chest": Vector3(-10, 0, 0), &"Neck": Vector3(15, 0, 0), &"Head": Vector3(-10, 0, 0), &"Jaw": Vector3(-25, 0, 0),
		&"ShoulderR": Vector3(55, 0, 0), &"ElbowR": Vector3(-10, 0, 0), &"ShoulderL": Vector3(60, 0, 0), &"ElbowL": Vector3(-5, 0, 0), &"RootPos": Vector3(0, -0.1, -0.2)},
	&"air": {&"Spine": Vector3(6, 0, 0), &"Neck": Vector3(15, 0, 0), &"Head": Vector3(-10, 0, 0), &"Jaw": Vector3(-35, 0, 0),
		&"ShoulderR": Vector3(75, 0, 0), &"ShoulderL": Vector3(70, 0, 0), &"ThighR": Vector3(-60, 0, 0), &"HockR": Vector3(-10, 0, 0), &"ThighL": Vector3(-55, 0, 0), &"HockL": Vector3(-10, 0, 0),
		&"Tail1": Vector3(5, 0, 0), &"RootPos": Vector3(0, 0.1, 0)},
	&"hit": {&"Neck": Vector3(45, 22, 0), &"Head": Vector3(-20, 20, 15), &"Spine": Vector3(0, -10, 6), &"RootPos": Vector3(0, -0.05, 0.12)},
	&"stagger": {&"Neck": Vector3(60, -25, 0), &"Head": Vector3(-35, -25, -20), &"Spine": Vector3(-8, 14, -10), &"Jaw": Vector3(-30, 0, 0),
		&"ThighR": Vector3(40, 0, 0), &"HockR": Vector3(-80, 0, 0), &"RootPos": Vector3(0, -0.2, 0.2)},
	&"dead": {&"Hips": Vector3(0, 0, 82), &"Neck": Vector3(-10, 0, 0), &"Head": Vector3(0, 0, -20), &"Jaw": Vector3(-30, 0, 0),
		&"ShoulderR": Vector3(30, 0, 0), &"ShoulderL": Vector3(-20, 0, 0), &"ThighR": Vector3(30, 0, 0), &"ThighL": Vector3(-25, 0, 0), &"RootPos": Vector3(0, -0.6, 0)},
	&"dormant": {&"Spine": Vector3(-5, 28, 0), &"Chest": Vector3(-5, 28, 0), &"Neck": Vector3(-10, 30, 0), &"Head": Vector3(-25, 20, 0),
		&"ShoulderR": Vector3(80, 0, 0), &"ElbowR": Vector3(-150, 0, 0), &"ShoulderL": Vector3(80, 0, 0), &"ElbowL": Vector3(-150, 0, 0),
		&"ThighR": Vector3(95, 0, 0), &"HockR": Vector3(-140, 0, 0), &"ThighL": Vector3(95, 0, 0), &"HockL": Vector3(-140, 0, 0),
		&"Tail1": Vector3(0, 70, 0), &"Tail2": Vector3(0, 50, 0), &"Tail3": Vector3(0, 40, 0), &"RootPos": Vector3(0, -0.6, 0)},
	&"howl": {&"Spine": Vector3(10, 0, 0), &"Neck": Vector3(75, 0, 0), &"Head": Vector3(15, 0, 0), &"Jaw": Vector3(-35, 0, 0), &"RootPos": Vector3(0, -0.05, 0.05)},
}

const MODELS := {&"hound": "res://assets/models/creatures/tallow_hound/tallow_hound.gltf"}
const FLAME_SHADER := preload("res://shaders/flame.gdshader")

var wick_lights: Array[Node3D] = []
var skinned: SkinnedModel


func build(rig_style: StringName, _weapon_style: StringName) -> void:
	style = rig_style
	name = "Rig"
	for j: StringName in Q_JOINTS:
		var spec: Array = Q_LAYOUT[j]
		var n := Node3D.new()
		n.name = String(j)
		n.position = spec[1]
		(self if spec[0] == &"" else joints[spec[0]] as Node3D).add_child(n)
		joints[j] = n
	for j: StringName in joints:
		paths[j] = NodePath(String(get_path_to(joints[j])))
	# the jaw is the "weapon": bites are measured from the mouth forward
	grip = Node3D.new()
	grip.name = "Grip"
	grip.position = Vector3(0, -0.02, -0.12)
	joints[&"Jaw"].add_child(grip)
	var model_path: String = MODELS.get(style, "")
	skinned = SkinnedModel.mount(self, joints, Q_LAYOUT, Q_JOINTS, model_path) if model_path != "" else null
	if skinned:
		_build_flames(model_path.get_basename() + ".json")
		skinned.tune_materials(_wax_shading)
	else:
		_build_body()
	_collect_meshes(self)
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.albedo_color = Color(1, 0.9, 0.8, 0.0)
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_apply(STANCE)


## Candle flames on the sockets the Blender build recorded (wick tips on the spine and tail).
func _build_flames(info_path: String) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.045, 0.1)
	quad.center_offset = Vector3(0, 0.045, 0)
	var info: Dictionary = {}
	if FileAccess.file_exists(info_path):
		info = JSON.parse_string(FileAccess.get_file_as_string(info_path))
	var bind := {}
	for j: StringName in Q_JOINTS:
		var spec: Array = Q_LAYOUT[j]
		bind[j] = (spec[1] as Vector3) + (Vector3.ZERO if spec[0] == &"" else bind[spec[0]])
	for sock: Dictionary in info.get("flames", []):
		var j := StringName(sock["joint"])
		var pos := Vector3(sock["position"][0], sock["position"][1], sock["position"][2]) - (bind[j] as Vector3)
		var flame := ShaderMaterial.new()
		flame.shader = FLAME_SHADER
		flame.set_shader_parameter("seed", float(wick_lights.size()) * 0.37)
		var f := _p(j, quad, flame, pos - Vector3(0, 0.006, 0))
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wick_lights.append(f)
		ember_parts.append(f)
	var spine_light := OmniLight3D.new()
	spine_light.light_color = Color(1.0, 0.6, 0.25)
	spine_light.light_energy = 1.1
	spine_light.omni_range = 3.0
	spine_light.position = Vector3(0, 0.3, 0.0)
	joints[&"Spine"].add_child(spine_light)


## Grave-wax: light scatters under the surface and catches a soft rim.
static func _wax_shading(m: BaseMaterial3D) -> void:
	m.subsurf_scatter_enabled = true
	m.subsurf_scatter_strength = 0.2
	m.rim_enabled = true
	m.rim = 0.08
	m.rim_tint = 0.8


func _build_body() -> void:
	var wax := StandardMaterial3D.new()  # waxy subsurface look: pale, soft, slightly translucent-feeling
	wax.albedo_texture = load("res://assets/textures/cloth/albedo.png")  # mottled grime breaks up the wax
	wax.albedo_color = Color(0.5, 0.45, 0.36)
	wax.roughness = 0.55
	wax.normal_enabled = true
	wax.normal_texture = load("res://assets/textures/bark/normal.png")
	wax.normal_scale = 0.6
	wax.uv1_triplanar = true
	wax.uv1_scale = Vector3.ONE * 3.0
	wax.rim_enabled = true
	wax.rim = 0.15
	wax.rim_tint = 0.8
	var bone := MaterialLib.textured("bark", Color(0.16, 0.12, 0.1), 4.0, 0.0, false)
	var teeth := MaterialLib.flat(Color(0.06, 0.05, 0.04), 0.4)
	var flame := MaterialLib.emissive(Color(1.0, 0.62, 0.22), 6.0)
	# torso: a ribcage of charred bone under sagging wax
	_p(&"Hips", _sph(0.2), wax, Vector3(0, 0, 0), Vector3.ZERO, Vector3(1.1, 0.9, 1.3))
	_p(&"Spine", _cyl(0.17, 0.2, 0.46), wax, Vector3(0, 0, 0.2), Vector3(90, 0, 0), Vector3(1.0, 1, 0.85))
	_p(&"Chest", _sph(0.24), wax, Vector3(0, -0.02, 0.0), Vector3.ZERO, Vector3(1.0, 1.05, 1.25))
	for k in 5:  # exposed ribs
		var rib := TorusMesh.new()
		rib.inner_radius = 0.2
		rib.outer_radius = 0.23
		_p(&"Spine", rib, bone, Vector3(0, -0.03, 0.05 + k * 0.08), Vector3(90, 0, 0), Vector3(1.0, 1.0, 0.95 - k * 0.05))
	# wax drips hanging from the belly
	for k in 6:
		_p(&"Spine", _cyl(0.0, 0.03, 0.12 + (k % 3) * 0.05, 6), wax, Vector3((k % 2) * 0.1 - 0.05, -0.2 - (k % 3) * 0.03, -0.05 + k * 0.08), Vector3(180, 0, 0))
	# the burning wick spine (weak point)
	for k in 5:
		var parent: StringName = &"Chest" if k < 2 else (&"Spine" if k < 4 else &"Hips")
		var z: float = [-0.06, 0.12, -0.0, 0.2, 0.0][k]
		_p(parent, _cyl(0.012, 0.016, 0.16, 6), bone, Vector3(0, 0.25, z))
		var f := _p(parent, _sph(0.035, false, 0.1), flame, Vector3(0, 0.36, z))
		wick_lights.append(f)
		ember_parts.append(f)
	var spine_light := OmniLight3D.new()
	spine_light.light_color = Color(1.0, 0.6, 0.25)
	spine_light.light_energy = 1.2
	spine_light.omni_range = 3.0
	spine_light.position = Vector3(0, 0.45, 0.1)
	joints[&"Spine"].add_child(spine_light)
	# neck and the long eyeless skull
	_p(&"Neck", _cyl(0.08, 0.12, 0.34), wax, Vector3(0, 0.05, -0.1), Vector3(-60, 0, 0))
	_p(&"Head", _sph(0.12), bone, Vector3(0, 0.02, 0.02), Vector3.ZERO, Vector3(0.95, 0.85, 1.1))
	_p(&"Head", _cyl(0.05, 0.1, 0.3, 10), bone, Vector3(0, -0.01, -0.17), Vector3(-90, 0, 0), Vector3(1, 1, 0.75))
	_p(&"Head", _sph(0.11), wax, Vector3(0, 0.07, 0.05), Vector3.ZERO, Vector3(0.9, 0.6, 1.0))
	for sx in [-1.0, 1.0]:  # hollow sockets where eyes should be
		_p(&"Head", _sph(0.03), MaterialLib.flat(Color(0.01, 0.005, 0.0), 1.0), Vector3(sx * 0.06, 0.04, -0.08))
	_p(&"Jaw", _cyl(0.035, 0.08, 0.28, 8), bone, Vector3(0, -0.02, -0.12), Vector3(-90, 0, 0), Vector3(1, 1, 0.5))
	for k in 7:  # teeth, upper and lower
		var x := -0.05 + k * 0.017
		_p(&"Head", _cyl(0.0, 0.01, 0.05, 4), teeth, Vector3(x, -0.06, -0.24 + absf(x) * 0.8), Vector3(180, 0, 0))
		_p(&"Jaw", _cyl(0.0, 0.009, 0.045, 4), teeth, Vector3(x, 0.01, -0.21 + absf(x) * 0.8))
	# legs: long, thin, wax over bone, with hooked claws
	for side in [&"R", &"L"]:
		_p(StringName("Shoulder" + side), _cyl(0.07, 0.05, 0.4, 10), wax, Vector3(0, -0.2, 0))
		_p(StringName("Elbow" + side), _cyl(0.045, 0.03, 0.4, 8), bone, Vector3(0, -0.2, 0))
		_p(StringName("Paw" + side), _box(Vector3(0.09, 0.05, 0.13)), bone, Vector3(0, -0.01, -0.03))
		_p(StringName("Thigh" + side), _cyl(0.085, 0.055, 0.38, 10), wax, Vector3(0, -0.19, 0))
		_p(StringName("Hock" + side), _cyl(0.045, 0.03, 0.4, 8), bone, Vector3(0, -0.2, 0))
		_p(StringName("Foot" + side), _box(Vector3(0.08, 0.05, 0.14)), bone, Vector3(0, -0.01, -0.04))
		for c in 3:
			_p(StringName("Paw" + side), _cyl(0.0, 0.012, 0.07, 4), teeth, Vector3(-0.03 + c * 0.03, -0.02, -0.11), Vector3(-100, 0, 0))
	for t in [&"Tail1", &"Tail2", &"Tail3"]:
		_p(t, _cyl(0.035, 0.05, 0.32, 8), wax, Vector3(0, 0, 0.16), Vector3(90, 0, 0))
	var tip := _p(&"Tail3", _sph(0.03, false, 0.09), flame, Vector3(0, 0.04, 0.32))
	ember_parts.append(tip)


func _pose(extra: Dictionary) -> Dictionary:
	var p := STANCE.duplicate()
	for k in extra:
		p[k] = extra[k]
	return p


func _apply(p: Dictionary) -> void:
	for j: StringName in joints:
		(joints[j] as Node3D).rotation = (p.get(j, Vector3.ZERO) as Vector3) * RigAnimations.DEG
	(joints[&"Hips"] as Node3D).position = ROOT_REST + (p.get(&"RootPos", Vector3.ZERO) as Vector3)
	if skinned:
		skinned.sync()


func _anim(keys: Array, length: float, loop: bool, cubic := true) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var interp := Animation.INTERPOLATION_CUBIC if cubic else Animation.INTERPOLATION_LINEAR
	for j: StringName in Q_JOINTS:
		var ti := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(ti, paths[j])
		anim.track_set_interpolation_type(ti, interp)
		for k: Array in keys:
			anim.rotation_track_insert_key(ti, float(k[0]), Quaternion.from_euler(((k[1] as Dictionary).get(j, Vector3.ZERO) as Vector3) * RigAnimations.DEG))
	var pti := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(pti, paths[&"Hips"])
	anim.track_set_interpolation_type(pti, interp)
	for k: Array in keys:
		anim.position_track_insert_key(pti, float(k[0]), ROOT_REST + ((k[1] as Dictionary).get(&"RootPos", Vector3.ZERO) as Vector3))
	return anim


## Trot: diagonal pairs move together (front-right with back-left). dir: +1 fwd, -1 back, 0 sideways.
func _gait(cycle: float, stride: float, flex: float, bob: float, dir: float, side: float) -> Animation:
	var keys: Array = []
	for i in 9:
		var ph := float(i) / 8.0
		var a := sin(TAU * ph)
		var b := sin(TAU * ph + PI)
		var p := _pose({})
		var fr := a * dir
		var fl := b * dir
		p[&"ShoulderR"] = Vector3(-4 + stride * fr, 0, side * 10.0 * maxf(a, 0.0))
		p[&"ShoulderL"] = Vector3(-4 + stride * fl, 0, side * 10.0 * maxf(b, 0.0))
		p[&"ElbowR"] = Vector3(6 + flex * maxf(cos(TAU * ph) * dir, 0.0), 0, 0)
		p[&"ElbowL"] = Vector3(6 + flex * maxf(-cos(TAU * ph) * dir, 0.0), 0, 0)
		p[&"ThighR"] = Vector3(18 + stride * fl, 0, 0)
		p[&"ThighL"] = Vector3(18 + stride * fr, 0, 0)
		p[&"HockR"] = Vector3(-38 - flex * maxf(-cos(TAU * ph) * dir, 0.0), 0, 0)
		p[&"HockL"] = Vector3(-38 - flex * maxf(cos(TAU * ph) * dir, 0.0), 0, 0)
		p[&"Spine"] = Vector3(sin(TAU * ph * 2.0) * 3.0, sin(TAU * ph) * 4.0, 0)
		p[&"Head"] = Vector3(-8 + sin(TAU * ph * 2.0) * 4.0, 0, 0)
		p[&"Tail1"] = Vector3(-25, sin(TAU * ph) * 18.0, 0)
		p[&"Tail2"] = Vector3(-15, sin(TAU * ph - 0.8) * 22.0, 0)
		p[&"RootPos"] = Vector3(0, -absf(sin(TAU * ph)) * bob, 0)
		keys.append([ph * cycle, p])
	return _anim(keys, cycle, true)


func _react(pose_name: StringName, length: float, hold: float) -> Animation:
	var p := _pose(POSES[pose_name])
	return _anim([[0.0, _pose({})], [length * 0.15, p], [length * (0.15 + hold), p], [length, _pose({})]], length, false)


func setup_animations(attacks: Array[AttackData]) -> void:
	library = AnimationLibrary.new()
	var idle := _pose({})
	var breathe := _pose({&"Chest": Vector3(3, 0, 0), &"Jaw": Vector3(-6, 0, 0), &"Tail1": Vector3(-20, 10, 0), &"RootPos": Vector3(0, -0.015, 0)})
	library.add_animation(&"idle", _anim([[0.0, idle], [1.1, breathe], [2.2, idle]], 2.2, true))
	library.add_animation(&"walk_f", _gait(0.9, 22, 40, 0.02, 1.0, 0.0))
	library.add_animation(&"run_f", _gait(0.5, 40, 70, 0.06, 1.0, 0.0))
	library.add_animation(&"sprint_f", _gait(0.4, 50, 85, 0.09, 1.0, 0.0))
	library.add_animation(&"walk_b", _gait(0.9, 18, 30, 0.02, -1.0, 0.0))
	library.add_animation(&"strafe_r", _gait(0.7, 10, 35, 0.02, 0.4, 1.0))
	library.add_animation(&"strafe_l", _gait(0.7, 10, 35, 0.02, 0.4, -1.0))
	library.add_animation(&"guard", _anim([[0.0, _pose(POSES[&"crouch"])], [1.0, _pose(POSES[&"crouch"])]], 1.0, true))
	library.add_animation(&"backstep", _anim([[0.0, idle], [0.15, _pose(POSES[&"crouch"])], [0.3, _pose(POSES[&"air"])], [0.5, idle]], 0.5, false))
	library.add_animation(&"hit", _react(&"hit", 0.4, 0.2))
	library.add_animation(&"stagger", _react(&"stagger", 1.0, 0.45))
	library.add_animation(&"howl", _react(&"howl", 1.6, 0.5))
	library.add_animation(&"dormant", _anim([[0.0, _pose(POSES[&"dormant"])], [2.0, _pose(POSES[&"dormant"])]], 2.0, true))
	library.add_animation(&"death", _anim([[0.0, _pose(POSES[&"stagger"])], [0.5, _pose(POSES[&"crouch"])], [1.1, _pose(POSES[&"dead"])], [1.6, _pose(POSES[&"dead"])]], 1.6, false))
	for a in attacks:
		if a and not library.has_animation(a.anim_name()):
			library.add_animation(a.anim_name(), _attack_anim(a))
	_build_tree()


func _attack_anim(a: AttackData) -> Animation:
	var wind := _pose(POSES.get(a.windup_pose, {}))
	var strike := _pose(POSES.get(a.strike_pose, {}))
	var follow := _pose(POSES.get(a.follow_pose, {}))
	var rest := _pose({})
	var keys: Array = [[0.0, rest], [maxf((a.startup - a.delay_hold) * 0.82, 0.05), wind], [a.startup * 0.97, wind],
		[a.startup + a.active * 0.55, strike], [a.startup + a.active, follow], [a.total_time(), rest]]
	return _anim(keys, a.total_time(), false, false)


func ensure_attack(a: AttackData) -> void:
	if library.has_animation(a.anim_name()):
		return
	library.add_animation(a.anim_name(), _attack_anim(a))
	_add_state(a.anim_name())


func apply_pose(pose_name: StringName) -> void:
	_apply(_pose(POSES.get(pose_name, {})))
