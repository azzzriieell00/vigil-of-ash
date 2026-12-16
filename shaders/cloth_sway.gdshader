shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Wind/inertia sway for capes, tabards and banners. UV.y = 0 at the pinned edge.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(0.4, 0.38, 0.36, 1.0);
uniform float strength = 1.0;
uniform float tatter = 0.35;

void vertex() {
	float pin = UV.y;
	float t = TIME * 1.7;
	float wave = sin(t + VERTEX.y * 3.1 + VERTEX.x * 2.0) * 0.5 + sin(t * 1.9 + VERTEX.x * 5.0) * 0.25;
	VERTEX.z += wave * 0.06 * pin * pin * strength;
	VERTEX.x += sin(t * 0.8 + VERTEX.y * 2.0) * 0.02 * pin * strength;
}

void fragment() {
	vec2 uv = UV * vec2(2.0, 3.0);
	vec3 a = texture(albedo_tex, uv).rgb;
	// tattered hem: discard ragged bottom edge
	float edge = 0.92 + sin(UV.x * 37.0) * 0.03 + sin(UV.x * 83.0) * 0.02;
	if (UV.y > edge - tatter * 0.04) {
		discard;
	}
	ALBEDO = a * tint.rgb;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
