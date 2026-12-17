class_name SwordTrail
extends MeshInstance3D
## Ribbon trail sampled from two points on the blade each frame (ImmediateMesh).

@export var max_points := 11
@export var base_offset := Vector3(0, 0, -0.25)
@export var tip_offset := Vector3(0, 0, -1.2)
@export var color := Color(1.0, 0.72, 0.42, 0.42)

var _points: Array = []
var _emitting := false
var _imesh := ImmediateMesh.new()


func _ready() -> void:
	top_level = true
	mesh = _imesh
	global_transform = Transform3D.IDENTITY
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func start() -> void:
	_emitting = true
	_points.clear()


func stop() -> void:
	_emitting = false


func _process(_delta: float) -> void:
	var parent := get_parent() as Node3D
	if parent == null:
		return
	global_transform = Transform3D.IDENTITY
	if _emitting:
		_points.push_front([parent.global_transform * base_offset, parent.global_transform * tip_offset])
		if _points.size() > max_points:
			_points.pop_back()
	elif not _points.is_empty():
		_points.pop_back()
	_imesh.clear_surfaces()
	if _points.size() < 2:
		return
	# A swipe, not a sheet: brightest along the edge the blade tip traced, fading to nothing toward
	# the hilt and with age (a uniformly filled ribbon reads as a flat white polygon up close).
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var clear := Color(color, 0.0)
	for i in _points.size():
		var a := 1.0 - float(i) / float(_points.size() - 1)
		_imesh.surface_set_color(clear)
		_imesh.surface_add_vertex(_points[i][0])
		_imesh.surface_set_color(Color(color, color.a * a * a * a))
		_imesh.surface_add_vertex(_points[i][1])
	_imesh.surface_end()
