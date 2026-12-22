// Eau opaque très lisse (fleuves, port, mer, miroir d'eau) : vagues procédurales + gouttes de pluie.
// Les reflets viennent du SSR de l'environnement.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float wetness;

uniform vec3 deep : source_color = vec3(0.17, 0.2, 0.16);
uniform float wave = 1.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	vec2 g = vec2(noise(p * 0.18 + vec2(t * 0.15, t * 0.05)) - noise(p * 0.18 - vec2(t * 0.1, t * 0.12)),
			noise(p * 0.5 + vec2(-t * 0.2, t * 0.17)) - noise(p * 0.5 + vec2(t * 0.13, -t * 0.21))) * wave;
	g += wetness * (vec2(noise(p * 6.0 + t * 3.0), noise(p * 6.0 - t * 2.7)) - 0.5) * 0.6;
	NORMAL_MAP = vec3(0.5 + g * 0.22, 1.0);
	ALBEDO = deep;
	ROUGHNESS = 0.07;
	SPECULAR = 0.35;
}
