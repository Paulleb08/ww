// Eau opaque très lisse (fleuves, port, mer, miroir d'eau) : vagues procédurales + gouttes de pluie.
// En mer : houle, crêtes turquoise et moutons d'écume.
// Les reflets viennent du SSR de l'environnement.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float wetness;

uniform vec3 deep : source_color = vec3(0.075, 0.1, 0.085);
uniform float wave = 1.0;
uniform float open_sea = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Pente d'une houle de bruit : différence de deux échantillons voisins.
vec2 slope(vec2 p) {
	float h = noise(p);
	return vec2(noise(p + vec2(0.35, 0.0)) - h, noise(p + vec2(0.0, 0.35)) - h);
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	float far = length(VERTEX);
	vec3 water = deep;
	vec2 g = slope(p * vec2(0.09, 0.14) + t * vec2(0.09, 0.05)) * 0.10;
	g += slope(p * vec2(0.45, 0.7) - t * vec2(0.22, 0.31)) * 0.16 * (1.0 - smoothstep(150.0, 700.0, far));
	g += slope(p * vec2(1.7, 2.4) + t * vec2(0.5, -0.7)) * 0.20 * (1.0 - smoothstep(30.0, 160.0, far));
	g += slope(p * 6.5 + t * vec2(-1.1, 0.9)) * 0.14 * (1.0 - smoothstep(8.0, 45.0, far));
	g *= wave * (0.55 + 0.9 * noise(p * 0.012 + t * 0.01)); // risées et plaques calmes
	float foam = 0.0;
	if (open_sea > 0.0) { // trois trains de houle à crêtes pincées
		float crest = 0.0;
		for (int i = 0; i < 3; i++) {
			float k = float(i);
			vec2 dir = vec2(cos(0.5 + k * 0.7), sin(0.5 + k * 0.7));
			float q = 0.16 * pow(1.9, k);
			float a = dot(p, dir) * q + t * sqrt(9.8 * q) + 3.0 * noise(p * q * 0.35);
			float s = pow(0.5 + 0.5 * sin(a), 3.0);
			g += dir * cos(a) * s * 0.20 * (1.0 - smoothstep(60.0 / q, 220.0 / q, far));
			crest += s * (0.5 - 0.1 * k);
		}
		foam = smoothstep(0.70, 1.05, crest + noise(p * 0.03 + t * 0.05) * 0.35 - 0.12) * smoothstep(0.30, 0.90, noise(p * 2.3 + t * 0.4) * 0.6 + noise(p * 7.0) * 0.4) * (1.0 - smoothstep(300.0, 900.0, far)) * open_sea;
		water = mix(deep, vec3(0.012, 0.12, 0.125), clamp(crest * 0.8, 0.0, 1.0));
	}
	g += wetness * (vec2(noise(p * 6.0 + t * 3.0), noise(p * 6.0 - t * 2.7)) - 0.5) * 0.12;
	NORMAL_MAP = vec3(0.5 + g, 1.0);
	ALBEDO = mix(water, vec3(0.75), foam);
	ROUGHNESS = mix(0.05, 0.22, smoothstep(40.0, 600.0, far) * wave) + 0.6 * foam; // au loin, les rides non dessinées étalent le reflet
	SPECULAR = 0.35;
}
