// Campagne : parcelles en damier décalé (mêmes constantes que World._hedges), prés, blés, labours, colza, vignes ; matières photo.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float wetness;

uniform sampler2DArray ground_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground_n : filter_linear_mipmap_anisotropic, repeat_enable;

const float GRASS = 3.0;
const float SOIL = 4.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 q = vec2(p.x * 0.9553 + p.y * 0.2955, -p.x * 0.2955 + p.y * 0.9553); // tourné de 0,3 rad
	float row = floor(q.y / 130.0);
	vec2 f = vec2(q.x + row * 71.0, q.y) / vec2(190.0, 130.0);
	vec2 id = floor(f);
	f = (0.5 - abs(fract(f) - 0.5)) * vec2(190.0, 130.0); // distance au bord de la parcelle
	float edge = min(f.x, f.y) + (noise(p * 0.4) - 0.5) * 2.0;
	float h = hash(id);
	vec2 u1 = p / 2.8;
	vec2 u2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 9.1;
	float m = smoothstep(0.35, 0.65, noise(p * 0.13));
	vec3 grass = mix(texture(ground_c, vec3(u1, GRASS)).rgb, texture(ground_c, vec3(u2, GRASS)).rgb, m) * 2.0;
	vec3 soil = mix(texture(ground_c, vec3(u1, SOIL)).rgb, texture(ground_c, vec3(u2, SOIL)).rgb, m) * 2.0;
	vec4 n = mix(texture(ground_n, vec3(u1, h > 0.5 && h < 0.72 ? SOIL : GRASS)), texture(ground_n, vec3(u2, GRASS)), m * 0.5);
	vec3 meadow = grass * vec3(0.085, 0.125, 0.03) * (0.75 + 0.5 * noise(p * 0.045));
	float gap = h > 0.86 ? 1.9 : 0.55; // rangs de vigne ou lignes de semis
	float c = (hash(id + 5.0) > 0.5 ? q.x : q.y) / gap;
	float line = smoothstep(0.18, 0.5, abs(fract(c) - 0.5)) ;
	line = mix(line, 0.55, smoothstep(0.25, 0.8, fwidth(c))); // au loin les rangs se fondent, sans moiré
	vec3 earth = soil * vec3(0.17, 0.11, 0.065);
	vec3 col = meadow;
	if (h > 0.34) {
		vec3 crop = h < 0.5 ? vec3(0.42, 0.29, 0.095) : (h < 0.72 ? earth * 1.25 : (h < 0.8 ? vec3(0.46, 0.38, 0.02) : (h < 0.86 ? vec3(0.09, 0.15, 0.035) : vec3(0.075, 0.12, 0.03))));
		crop *= h < 0.5 || h >= 0.72 ? 0.6 + 0.4 * grass : vec3(1.0);
		col = mix(earth, crop, line) * (0.82 + 0.36 * noise(p * 0.03 + h * 20.0));
		float tracks = abs(fract(q.y / 24.0) - 0.5) * 24.0; // passages du tracteur
		col *= 1.0 - 0.3 * smoothstep(0.5, 0.2, abs(tracks - 1.0)) * (1.0 - smoothstep(0.3, 1.5, fwidth(q.y)));
		col = mix(meadow, col, smoothstep(2.5, 4.0, edge));
	}
	col *= mix(0.7, 1.0, smoothstep(0.0, 3.0, edge));
	ALBEDO = col * (1.0 - 0.3 * wetness);
	ROUGHNESS = 0.92 - 0.3 * wetness;
	SPECULAR = 0.2;
	AO = n.b;
	vec2 d = (n.rg * 2.0 - 1.0) * (1.0 - smoothstep(60.0, 300.0, length(VERTEX)));
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(d.x, 1.0, d.y));
}
