extends Node
## Player settings (graphics presets, audio, controls, accessibility) persisted to
## user://settings.cfg and applied to the viewport, the active WorldEnvironment and
## the RenderingServer.

signal changed

const PATH := "user://settings.cfg"
const PRESETS := {
	"low": {"shadow_size": 1024, "soft_shadows": 0, "ssao": false, "ssr": false, "ssil": false, "volumetric_fog": false,
		"glow": true, "msaa": 0, "fxaa": true, "render_scale": 0.77, "particles": 0.4, "view_distance": 90.0, "fog_volume": 48},
	"medium": {"shadow_size": 2048, "soft_shadows": 1, "ssao": true, "ssr": false, "ssil": false, "volumetric_fog": true,
		"glow": true, "msaa": 0, "fxaa": true, "render_scale": 1.0, "particles": 0.7, "view_distance": 140.0, "fog_volume": 64},
	"high": {"shadow_size": 4096, "soft_shadows": 2, "ssao": true, "ssr": true, "ssil": false, "volumetric_fog": true,
		"glow": true, "msaa": 1, "fxaa": false, "render_scale": 1.0, "particles": 1.0, "view_distance": 220.0, "fog_volume": 96},
	"ultra": {"shadow_size": 4096, "soft_shadows": 3, "ssao": true, "ssr": true, "ssil": true, "volumetric_fog": true,
		"glow": true, "msaa": 2, "fxaa": false, "render_scale": 1.0, "particles": 1.25, "view_distance": 320.0, "fog_volume": 128},
}
const PRESET_ORDER := ["low", "medium", "high", "ultra"]

var values := {
	"graphics_preset": "medium",
	"fullscreen": false,
	"vsync": true,
	"max_fps": 0,
	"master_volume": 0.9,
	"music_volume": 0.7,
	"sfx_volume": 0.9,
	"ambience_volume": 0.8,
	"mouse_sensitivity": 0.25,
	"controller_sensitivity": 3.0,
	"invert_y": false,
	"camera_shake": true,
	"subtitles": true,
	"show_fps": false,
	"flash_effects": true,
}

var _env: Environment
var _sun: DirectionalLight3D


func _ready() -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		values["graphics_preset"] = "low"
	load_settings()
	apply()


func preset() -> Dictionary:
	return PRESETS.get(values["graphics_preset"], PRESETS["medium"])


func set_value(key: String, v: Variant) -> void:
	values[key] = v
	apply()
	save_settings()


func register_world(env: Environment, sun: DirectionalLight3D) -> void:
	_env = env
	_sun = sun
	apply()


func apply() -> void:
	var p := preset()
	var vp := get_viewport()
	if vp:
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][int(p["msaa"])]
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if p["fxaa"] else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if float(p["render_scale"]) < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = float(p["render_scale"])
	RenderingServer.directional_shadow_atlas_set_size(int(p["shadow_size"]), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(p["soft_shadows"]) as RenderingServer.ShadowQuality)
	RenderingServer.positional_soft_shadow_filter_set_quality(int(p["soft_shadows"]) as RenderingServer.ShadowQuality)
	RenderingServer.environment_set_volumetric_fog_volume_size(int(p["fog_volume"]), int(p["fog_volume"]))
	MaterialLib.particle_quality = float(p["particles"])
	if _env:
		_env.ssao_enabled = p["ssao"]
		_env.ssr_enabled = p["ssr"]
		_env.ssil_enabled = p["ssil"]
		_env.volumetric_fog_enabled = p["volumetric_fog"]
		_env.glow_enabled = p["glow"]
		# depth fog compensates when volumetrics are off
		_env.fog_density = 0.006 if p["volumetric_fog"] else 0.018
	if _sun:
		_sun.directional_shadow_max_distance = minf(float(p["view_distance"]), 120.0)
	if not DisplayServer.get_name() == "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if values["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values["vsync"] else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(values["max_fps"])
	for bus in ["Master", "Music", "SFX", "Ambience"]:
		var idx := AudioServer.get_bus_index(bus)
		if idx >= 0:
			var v := float(values[bus.to_lower() + "_volume"])
			AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
			AudioServer.set_bus_mute(idx, v <= 0.001)
	changed.emit()


func save_settings() -> void:
	var cf := ConfigFile.new()
	for k in values:
		cf.set_value("settings", k, values[k])
	cf.save(PATH)


func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	for k in values:
		var v: Variant = cf.get_value("settings", k, values[k])
		if typeof(v) == typeof(values[k]) or (typeof(values[k]) == TYPE_FLOAT and typeof(v) == TYPE_INT):
			values[k] = v
	if not PRESETS.has(values["graphics_preset"]):
		values["graphics_preset"] = "medium"
