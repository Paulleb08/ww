// Vitrail vu du dehors : sombre et plombé le jour, éclairé de l'intérieur la nuit.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float night;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 p = vec2(dot(wpos.xz, normalize(vec2(-wnorm.z, wnorm.x) + 1e-5)), wpos.y) * 2.6;
	vec2 cell = floor(p);
	vec2 f = abs(fract(p) - 0.5);
	float lead = smoothstep(0.42, 0.46, max(f.x, f.y));
	float h = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 glass = mix(mix(vec3(0.05, 0.12, 0.42), vec3(0.45, 0.04, 0.05), step(0.55, h)), vec3(0.7, 0.45, 0.1), step(0.86, h));
	ALBEDO = mix(glass * 0.16, vec3(0.03), lead);
	ROUGHNESS = mix(0.12, 0.7, lead);
	EMISSION = glass * (1.0 - lead) * night * 0.75;
}
