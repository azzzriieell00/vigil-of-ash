shader_type spatial;
// Candle / wick flame: an upright, camera-facing teardrop with a hot core, flickering edge and
// a slow sway. Billboards around world Y so flames keep rising when the creature tilts.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.86, 0.55, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.38, 0.06, 1.0);
uniform float intensity = 3.0;
uniform float seed = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float t = TIME * 6.5 + seed * 17.0;
	float y = 1.0 - UV.y;                                   // 0 at the wick, 1 at the tip
	float x = UV.x * 2.0 - 1.0;
	float flick = 0.85 + 0.15 * sin(t * 1.9) * sin(t * 3.1 + 1.3);
	float sway = (sin(t + y * 5.0) * 0.5 + sin(t * 2.3 + seed) * 0.5) * 0.14 * y * y;
	float width = (0.62 * pow(1.0 - y, 0.9) * smoothstep(0.0, 0.18, y) + 0.04) * (0.9 + 0.1 * flick);
	float d = abs(x - sway) / width;
	float height_fade = 1.0 - smoothstep(0.55 * flick, 0.98 * flick, y);
	float body = (1.0 - smoothstep(0.35, 1.0, d)) * height_fade;
	float hot = (1.0 - smoothstep(0.0, 0.55, d)) * (1.0 - smoothstep(0.08, 0.5, y)) * smoothstep(0.0, 0.06, y);
	vec3 col = mix(edge_color.rgb, core_color.rgb, clamp(hot * 1.4 + (1.0 - d) * 0.25, 0.0, 1.0));
	ALBEDO = col * intensity * body;
	ALPHA = clamp(body, 0.0, 1.0);
}
