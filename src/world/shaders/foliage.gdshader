// Feuillage de platane : masses ajourées par bruit 3D (trous jusque dans les ombres), teinte variable.
shader_type spatial;
render_mode cull_disabled;

global uniform float wetness;

uniform vec3 leaf_dark : source_color = vec3(0.12, 0.2, 0.07);
uniform vec3 leaf_light : source_color = vec3(0.33, 0.4, 0.13);

varying vec3 wp;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = noise3(wp * 2.6) * 0.6 + noise3(wp * 7.0) * 0.4;
	ALPHA = smoothstep(0.4, 0.48, n);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float tone = noise3(wp * 0.35);
	vec3 base = mix(leaf_dark, leaf_light, clamp(tone * 1.2 - 0.1, 0.0, 1.0));
	ALBEDO = base * (0.55 + 0.7 * n);
	vec3 jitter = vec3(noise3(wp * 5.0), noise3(wp * 5.0 + 7.1), noise3(wp * 5.0 + 13.7)) - 0.5;
	NORMAL = normalize(NORMAL + jitter * 1.4);
	ROUGHNESS = mix(0.75, 0.35, wetness);
	SPECULAR = 0.35;
	BACKLIGHT = leaf_light * 0.45;
}
