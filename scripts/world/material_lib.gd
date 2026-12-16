class_name MaterialLib
extends RefCounted
## Central, cached PBR material factory. All textures are the original procedural
## sets produced by tools/generate_textures.py.

static var _cache: Dictionary = {}
static var particle_quality: float = 1.0


static func textured(set_name: String, tint: Color = Color.WHITE, uv_scale: float = 0.5,
		metallic: float = 0.0, world_space: bool = true, rough_bias: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s|%s" % [set_name, tint.to_html(), uv_scale, metallic, world_space, rough_bias]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	var base := "res://assets/textures/%s/" % set_name
	m.albedo_texture = _tex(base + "albedo.png")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = _tex(base + "normal.png")
	m.normal_scale = 1.0
	m.roughness_texture = _tex(base + "roughness.png")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	m.roughness = clampf(1.0 + rough_bias, 0.0, 1.0)
	m.metallic = metallic
	m.metallic_specular = 0.5
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world_space
	m.uv1_scale = Vector3.ONE * uv_scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m


## Weathered world material (see shaders/weathered.gdshader). kind: stone | wood | metal.
## All weathered materials share a global wetness driven by the weather system.
static var weathered_materials: Array[ShaderMaterial] = []


static func weathered(set_name: String, tint: Color, uv_scale: float, kind: StringName = &"stone", ground_y := 0.0) -> ShaderMaterial:
	var key := "wth|%s|%s|%s|%s|%s" % [set_name, tint.to_html(), uv_scale, kind, ground_y]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/weathered.gdshader")
	var base := "res://assets/textures/%s/" % set_name
	m.set_shader_parameter("albedo_tex", _tex(base + "albedo.png"))
	m.set_shader_parameter("normal_tex", _tex(base + "normal.png"))
	m.set_shader_parameter("rough_tex", _tex(base + "roughness.png"))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("uv_scale", uv_scale)
	m.set_shader_parameter("ground_y", ground_y)
	match kind:
		&"wood":
			m.set_shader_parameter("moss_amount", 0.25)
			m.set_shader_parameter("moss_color", Color(0.12, 0.13, 0.07))
			m.set_shader_parameter("grime_color", Color(0.06, 0.045, 0.03))
			m.set_shader_parameter("streak_amount", 0.2)
		&"metal":
			m.set_shader_parameter("metallic_value", 0.85)
			m.set_shader_parameter("moss_amount", 0.0)
			m.set_shader_parameter("grime_color", Color(0.3, 0.13, 0.05))
			m.set_shader_parameter("grime_amount", 0.8)
			m.set_shader_parameter("streak_amount", 0.7)
		&"floor":
			m.set_shader_parameter("moss_amount", 0.35)
			m.set_shader_parameter("grime_amount", 0.0)
			m.set_shader_parameter("streak_amount", 0.0)
	m.set_meta(&"surface", kind)
	weathered_materials.append(m)
	_cache[key] = m
	return m


static func set_wetness(w: float) -> void:
	for m in weathered_materials:
		m.set_shader_parameter("wetness", clampf(w, 0.0, 1.0))


static func armor(set_name: String, tint: Color, rough_bias: float = 0.0) -> StandardMaterial3D:
	return textured(set_name, tint, 2.5, 0.92, false, rough_bias)


static func cloth(tint: Color) -> StandardMaterial3D:
	var m := textured("cloth", tint, 3.0, 0.0, false)
	return m


static func flat(color: Color, roughness: float = 0.8, metallic: float = 0.0) -> StandardMaterial3D:
	var key := "flat|%s|%s|%s" % [color.to_html(), roughness, metallic]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	_cache[key] = m
	return m


static func emissive(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var key := "emis|%s|%s" % [color.to_html(), energy]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cache[key] = m
	return m


static func cloth_sway(tint: Color, strength: float = 1.0) -> ShaderMaterial:
	var key := "sway|%s|%s" % [tint.to_html(), strength]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cloth_sway.gdshader")
	m.set_shader_parameter("albedo_tex", _tex("res://assets/textures/cloth/albedo.png"))
	m.set_shader_parameter("normal_tex", _tex("res://assets/textures/cloth/normal.png"))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("strength", strength)
	_cache[key] = m
	return m


static func _tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	push_warning("MaterialLib: missing texture %s" % path)
	return null
