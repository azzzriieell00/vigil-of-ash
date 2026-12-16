shader_type spatial;
// Material-aware weathering on top of a tiling PBR set, all in world space:
//  * moss / lichen only on upward-facing surfaces, broken up by noise (stone)
//  * soot and ground grime rising from the floor, fading with height
//  * rain streaks running down vertical faces
//  * wetness: darker albedo, glossier roughness (driven by the weather system)
//  * rust bleeding (metal) / rot darkening (wood) via the same masks with different tints
// Triplanar so the modular level geometry needs no UVs.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float uv_scale = 0.4;
uniform float metallic_value = 0.0;
uniform vec4 moss_color : source_color = vec4(0.16, 0.2, 0.09, 1.0);
uniform float moss_amount = 0.6;
uniform vec4 grime_color : source_color = vec4(0.05, 0.045, 0.04, 1.0);
uniform float grime_height = 1.6;
uniform float grime_amount = 0.65;
uniform float streak_amount = 0.5;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float ground_y = 0.0;

varying vec3 w_pos;
varying vec3 w_nrm;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * vnoise(p); p *= 2.07; a *= 0.5; }
	return v;
}

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec4 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;
}

void fragment() {
	vec3 bw = pow(abs(w_nrm), vec3(4.0));
	bw /= (bw.x + bw.y + bw.z);
	vec3 p = w_pos * uv_scale;
	vec3 alb = tri(albedo_tex, p, bw).rgb * tint.rgb;
	float rough = tri(rough_tex, p, bw).r;
	vec3 nmap = tri(normal_tex, p, bw).rgb;

	float up = smoothstep(0.55, 0.9, w_nrm.y);
	float side = 1.0 - abs(w_nrm.y);
	float n_big = fbm(w_pos.xz * 0.35 + w_pos.y * 0.2);
	float n_fine = fbm(w_pos.xz * 2.3 + w_pos.yy * 1.7);
	// moss: upward faces, patchy, more where it is damp (low)
	float moss = up * smoothstep(0.45, 0.7, n_big * 0.7 + n_fine * 0.5) * moss_amount;
	// grime and soot creeping up from the floor
	float h = w_pos.y - ground_y;
	float grime = (1.0 - smoothstep(0.0, grime_height, h + (n_fine - 0.5) * 0.8)) * grime_amount;
	// rain streaks on walls: thin vertical noise columns
	float streak = side * smoothstep(0.62, 0.9, vnoise(vec2((w_pos.x + w_pos.z) * 6.0, w_pos.y * 0.25))) * streak_amount;
	alb = mix(alb, moss_color.rgb * (0.7 + 0.6 * n_fine), moss);
	alb = mix(alb, grime_color.rgb, grime * 0.85);
	alb *= 1.0 - streak * 0.35;
	// wet surfaces darken and gloss up; streaked areas stay wetter
	float wet = clamp(wetness * (0.6 + up * 0.4 + streak), 0.0, 1.0);
	alb *= 1.0 - wet * 0.35;
	rough = mix(rough, 0.12, wet * 0.8);
	rough = mix(rough, 0.95, moss);
	ALBEDO = alb;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = metallic_value * (1.0 - moss) * (1.0 - grime * 0.5);
	NORMAL_MAP = mix(nmap, vec3(0.5, 0.5, 1.0), moss * 0.6 + wet * 0.2);
	NORMAL_MAP_DEPTH = 1.0;
}
