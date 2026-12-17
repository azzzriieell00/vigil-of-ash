class_name SkinnedModel
extends Node
## Drives an imported skinned mesh (glTF built by tools/blender) from a procedural rig's joints.
##
## The rig's Node3D joints stay the single animation target: AnimationTree clips, poses, the
## upper-body guard filter, sockets (grip, flames, hurtboxes) and every test keep working
## unchanged. Each frame, every skeleton bone is posed so that it follows its joint's motion
## away from the bind pose:  bone_pose = joint_now * joint_bind^-1 * bone_rest  (rig space).
## Bone names in the glTF equal the gameplay joint names (see tools/blender/vapipe.py).

var rig: Node3D
var model: Node3D
var skeleton: Skeleton3D
var meshes: Array[MeshInstance3D] = []
var order: Array[StringName] = []
var _joints: Dictionary = {}
var _parent: Dictionary = {}
var _bone: Dictionary = {}
var _offset: Dictionary = {}       # joint -> joint_bind^-1 * bone_rest (rig space)
var _skel_inv := Transform3D.IDENTITY
var _c: Dictionary = {}
var _p: Dictionary = {}


## layout: joint -> [parent joint or &"", offset from parent at bind]. Returns null (and the
## caller keeps its primitive body) if the model is missing or does not match the skeleton.
static func mount(owner_rig: Node3D, joints: Dictionary, layout: Dictionary, joint_order: Array[StringName], scene_path: String) -> SkinnedModel:
	if not ResourceLoader.exists(scene_path):
		return null
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_warning("SkinnedModel: %s did not load as a scene" % scene_path)
		return null
	var sm := SkinnedModel.new()
	sm.name = "SkinnedModel"
	sm.process_priority = 100   # after gameplay and secondary motion have moved the joints
	sm.rig = owner_rig
	sm.model = packed.instantiate() as Node3D
	sm.model.name = "Model"
	owner_rig.add_child(sm.model)
	owner_rig.add_child(sm)
	sm.skeleton = _find_skeleton(sm.model)
	if sm.skeleton == null or not sm._bind(joints, layout, joint_order):
		sm.model.queue_free()
		sm.queue_free()
		return null
	_collect(sm.model, sm.meshes)
	sm.sync()
	return sm


static func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := _find_skeleton(c)
		if s:
			return s
	return null


static func _collect(n: Node, out: Array[MeshInstance3D]) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			out.append(c)
		_collect(c, out)


func _bind(joints: Dictionary, layout: Dictionary, joint_order: Array[StringName]) -> bool:
	# skeleton space -> rig space
	var s := Transform3D.IDENTITY
	var n: Node = skeleton
	while n != rig:
		s = (n as Node3D).transform * s
		n = n.get_parent()
	_skel_inv = s.affine_inverse()
	var bind_abs := {}
	for j: StringName in joint_order:
		var spec: Array = layout[j]
		bind_abs[j] = (spec[1] as Vector3) + (Vector3.ZERO if spec[0] == &"" else bind_abs[spec[0]])
		var idx := skeleton.find_bone(String(j))
		if idx < 0:
			push_warning("SkinnedModel: bone '%s' missing from the model" % j)
			return false
		var rest: Transform3D = s * skeleton.get_bone_global_rest(idx)
		if rest.origin.distance_to(bind_abs[j]) > 0.02:
			push_warning("SkinnedModel: bone '%s' rest %s does not match joint bind %s" % [j, rest.origin, bind_abs[j]])
			return false
		var pidx := skeleton.get_bone_parent(idx)
		var pname: StringName = StringName(skeleton.get_bone_name(pidx)) if pidx >= 0 else &""
		if pname != spec[0]:
			push_warning("SkinnedModel: bone '%s' parent '%s' != joint parent '%s'" % [j, pname, spec[0]])
			return false
		_bone[j] = idx
		_parent[j] = spec[0]
		_joints[j] = joints[j]
		_offset[j] = Transform3D(Basis.IDENTITY, bind_abs[j]).affine_inverse() * rest
		order.append(j)
	return true


func _process(_delta: float) -> void:
	if skeleton and skeleton.is_visible_in_tree():
		sync()


## Copy the joints' current pose onto the skeleton (also call after posing joints directly).
func sync() -> void:
	for j: StringName in order:
		var local: Transform3D = (_joints[j] as Node3D).transform
		var par: StringName = _parent[j]
		var c: Transform3D = local if par == &"" else (_c[par] as Transform3D) * local
		_c[j] = c
		var p: Transform3D = _skel_inv * c * (_offset[j] as Transform3D)
		_p[j] = p
		var bone_local: Transform3D = p if par == &"" else (_p[par] as Transform3D).affine_inverse() * p
		var idx: int = _bone[j]
		skeleton.set_bone_pose_position(idx, bone_local.origin)
		skeleton.set_bone_pose_rotation(idx, bone_local.basis.get_rotation_quaternion())


## Material tuning applied after import (glTF carries PBR maps but not engine-specific shading).
## Single-material meshes (everything tools/blender exports) get a material_override, which also
## keeps the hit-flash overlay from walking per-surface materials.
func tune_materials(fn: Callable) -> void:
	for mi in meshes:
		var count := mi.mesh.get_surface_count()
		for s in count:
			var mat := mi.get_active_material(s)
			if mat is BaseMaterial3D:
				var m := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				fn.call(m)
				if count == 1:
					mi.material_override = m
				else:
					mi.set_surface_override_material(s, m)
