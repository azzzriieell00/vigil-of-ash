class_name EnvironmentBuilder
extends RefCounted
## Night sky, moonlight, volumetric fog and post-processing for the level.
## Quality toggles (SSAO/SSR/SSIL/volumetrics/glow) are driven by Settings presets.


static func build(world: Node3D) -> Dictionary:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.02, 0.025, 0.05)
	sky_mat.sky_horizon_color = Color(0.12, 0.12, 0.16)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.01, 0.01, 0.012)
	sky_mat.ground_horizon_color = Color(0.1, 0.1, 0.12)
	sky_mat.sun_angle_max = 3.0
	sky_mat.sun_curve = 0.05
	sky_mat.energy_multiplier = 1.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.15
	env.ambient_light_sky_contribution = 0.45
	env.ambient_light_color = Color(0.42, 0.46, 0.6)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.4
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.ssr_enabled = false
	env.ssr_max_steps = 48
	env.ssil_enabled = false
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(0.22, 0.24, 0.3)
	env.fog_light_energy = 0.6
	env.fog_density = 0.006
	env.fog_sky_affect = 0.35
	env.fog_height = 3.0
	env.fog_height_density = 0.05
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.022
	env.volumetric_fog_albedo = Color(0.55, 0.57, 0.62)
	env.volumetric_fog_emission = Color(0.02, 0.02, 0.03)
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_ambient_inject = 0.25
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.82
	env.adjustment_brightness = 1.0
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	world.add_child(we)

	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.62, 0.7, 0.9)
	moon.light_energy = 1.35
	moon.light_volumetric_fog_energy = 1.6
	moon.shadow_enabled = true
	moon.shadow_blur = 1.5
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	moon.directional_shadow_max_distance = 90.0
	moon.rotation_degrees = Vector3(-38, 155, 0)
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	world.add_child(moon)
	return {"environment": env, "sun": moon}


## Falling ash that follows a target (cheap: one emitter around the camera).
static func ash_fall(target: Node3D) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(18, 6, 18)
	pm.direction = Vector3(0.2, -1, 0.1)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 0.8
	pm.gravity = Vector3(0.15, -0.25, 0.05)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.8
	pm.turbulence_noise_scale = 4.0
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	pm.color_ramp = VFX._ramp(Color(0.8, 0.78, 0.74, 0.7), Color(0.7, 0.68, 0.65, 0.0))
	var p := VFX.make_particles(600, 9.0, VFX._billboard(Color(0.8, 0.78, 0.75), 0.0), 0.035, pm, false)
	p.name = "AshFall"
	p.visibility_aabb = AABB(Vector3(-20, -10, -20), Vector3(40, 20, 40))
	p.local_coords = false
	target.add_child(p)
	p.position = Vector3(0, 4, 0)
	p.emitting = true
	return p
