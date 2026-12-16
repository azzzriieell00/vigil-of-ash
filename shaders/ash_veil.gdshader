shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
// The "Ash Veil": a drifting curtain of grey-gold ash sealing a boss arena.

uniform vec4 color_a : source_color = vec4(0.75, 0.7, 0.62, 1.0);
uniform vec4 color_b : source_color = vec4(1.0, 0.62, 0.3, 1.0);
uniform float density = 0.75;
uniform float dissolve = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}

void fragment() {
	vec2 uv = UV * vec2(3.0, 4.0);
	float t = TIME * 0.25;
	float n = fbm(uv + vec2(t * 0.4, -t * 1.2));
	float n2 = fbm(uv * 2.0 + vec2(-t, -t * 2.0));
	float streak = smoothstep(0.35, 0.95, n * 0.7 + n2 * 0.5);
	float edge = smoothstep(0.0, 0.15, UV.y) * smoothstep(1.0, 0.8, UV.y) * smoothstep(0.0, 0.1, UV.x) * smoothstep(1.0, 0.9, UV.x);
	float a = streak * edge * density * (1.0 - dissolve);
	// fade when the camera is pressed against the veil (e.g. fighting near the arena door)
	a *= smoothstep(0.6, 3.5, length(VERTEX));
	if (n2 < dissolve) { a = 0.0; }
	ALBEDO = mix(color_a.rgb, color_b.rgb, n2 * 0.6);
	ALPHA = clamp(a, 0.0, 0.9);
}
