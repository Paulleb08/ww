// Campagne : parcelles agricoles en patchwork, sillons ; falaises calcaires sur les faces verticales.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float wetness;

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = wpos.xz;
	vec3 col;
	if (wnormal.y < 0.5) {
		col = vec3(0.8, 0.78, 0.72) * (0.8 + 0.3 * noise(vec2(p.x + p.y, wpos.y) * 0.3));
	} else {
		vec2 cell = floor(p / 140.0 + noise(p * 0.01) * 0.8);
		float h = hash(cell);
		col = h < 0.3 ? vec3(0.4, 0.45, 0.26) : (h < 0.55 ? vec3(0.56, 0.5, 0.31) : (h < 0.8 ? vec3(0.29, 0.36, 0.21) : vec3(0.42, 0.34, 0.24)));
		col *= 0.9 + 0.1 * sin(dot(p, h > 0.5 ? vec2(1.3, 0.4) : vec2(0.4, 1.3)) * 2.0);
		col *= 0.85 + 0.3 * noise(p * 0.2);
	}
	ALBEDO = col * (1.0 - 0.25 * wetness);
	ROUGHNESS = 0.95 - 0.3 * wetness;
}
