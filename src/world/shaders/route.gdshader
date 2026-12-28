// Chaussées : enrobé photo à deux échelles, zones fissurées, reprises de tranchée, plaques d'égout, flaques.
// COLOR.r = 1 sur les marquages (petits rectangles posés 1 cm au-dessus). Autoroute : UV en mètres (travers, long), COLOR.g = 1.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

#include "res://src/world/shaders/crater.gdshaderinc"

global uniform float wetness;
global uniform float night;

uniform sampler2DArray road_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray road_n : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;
varying flat vec2 what;

void vertex() {
	what = COLOR.rg;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += what.x * distance(wpos, CAMERA_POSITION_WORLD) * 0.0004; // évite le scintillement au loin
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 u1 = p / 5.0;
	vec2 u2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 7.3;
	float m = smoothstep(0.4, 0.6, noise(p * 0.06));
	float old = smoothstep(0.62, 0.72, noise(p * 0.021 + 40.0)); // tronçons usés
	vec3 fresh = mix(texture(road_c, vec3(u1, 0.0)).rgb, texture(road_c, vec3(u2, 0.0)).rgb, m);
	vec4 n = mix(texture(road_n, vec3(u1, 0.0)), texture(road_n, vec3(u2, 0.0)), m);
	vec3 col = mix(fresh, texture(road_c, vec3(u1, 1.0)).rgb, old) * 2.0;
	n = mix(n, texture(road_n, vec3(u1, 1.0)), old);
	col *= vec3(0.118, 0.117, 0.115) * (0.72 + 0.4 * noise(p * 0.05) + 0.2 * noise(p * 0.7));
	float rough = max(n.a, 0.72);
	vec2 bump = (n.rg * 2.0 - 1.0) * 0.8;
	vec2 cell = floor(p / 27.0);
	float pick = hash(cell + 3.0);
	float turn = hash(cell + 11.0) * 3.14;
	vec2 lp = (fract(p / 27.0) - 0.5) * 27.0 + (vec2(hash(cell), hash(cell + 7.0)) - 0.5) * 16.0;
	lp = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * lp;
	if (what.x < 0.5 && pick > 0.5) { // reprise de tranchée : enrobé plus neuf, joint noir
		float edge = min(1.3 - abs(lp.x), 1.0 + pick * 1.6 - abs(lp.y));
		if (edge > 0.0) {
			col *= mix(0.3, 0.66, smoothstep(0.0, 0.05, edge));
		}
	} else if (what.x < 0.5 && pick > 0.22) { // plaque d'égout
		float r = length(lp);
		if (r < 0.40) {
			vec2 g = abs(fract(lp * 14.0) - 0.5);
			float stud = smoothstep(0.30, 0.22, max(g.x, g.y)) * step(r, 0.31);
			col = vec3(0.10, 0.095, 0.09) * (0.55 + 0.7 * stud) * (r > 0.33 && r < 0.35 ? 0.25 : 1.0);
			rough = 0.42;
		}
	}
	float paint = what.x;
	if (what.y > 0.5) { // autoroute : rives continues, voies en tirets
		float x = abs(UV.x);
		paint = max(step(abs(x - 8.0), 0.12), step(abs(x - 4.6), 0.08) * step(fract(UV.y / 13.0), 0.25));
	}
	float worn = smoothstep(0.25, 0.6, noise(p * 1.9) * 0.45 + noise(p * 11.0) * 0.45 + 0.22) * (0.65 + 0.35 * n.b);
	col = mix(col, vec3(0.60, 0.59, 0.55), paint * worn * 0.92);
	vec2 scar = crater(wpos);
	if (scar.x > 0.0) { // enrobé brûlé, arraché au centre
		col *= 1.0 - 0.94 * scar.x;
		float torn = smoothstep(0.35, 0.6, scar.y);
		col = mix(col, vec3(0.030, 0.026, 0.022) * (0.5 + noise(p * 7.0)), torn);
		bump += torn * vec2(noise(p * 5.0) - 0.5, noise(p * 5.0 + 9.0) - 0.5) * 1.6;
	}
	float wet = max(wetness, 0.75 * night); // la nuit, humidité et arroseuses : la chaussée renvoie les lumières
	float puddle = wet * smoothstep(0.68, 0.80, noise(p * 0.12) * 0.7 + noise(p * 0.5) * 0.3 + wet * 0.16 - 0.05 * paint);
	float mirror = max(puddle * 0.9, 0.16 * wet); // eau traitée comme un métal sombre : un vrai diélectrique ne reflète presque rien sous la caméra
	ALBEDO = mix(col * (1.0 - 0.55 * wet), vec3(0.24, 0.25, 0.27), mirror);
	EMISSION = vec3(0.010, 0.013, 0.024) * mirror * night; // ciel de ville, quand le reflet sort de l'écran
	METALLIC = 1.0 - (1.0 - mirror) * (1.0 - mirror);
	ROUGHNESS = mix(mix(rough, 0.14 + 0.12 * n.a, wet), 0.03, puddle);
	SPECULAR = mix(0.15, 1.0, max(wet * 0.8, puddle));
	AO = n.b;
	AO_LIGHT_AFFECT = 0.4;
	vec2 ripple = vec2(noise(p * 3.0 + TIME * 2.0), noise(p * 3.0 - TIME * 1.7)) - 0.5;
	bump = bump * mix(1.0, 0.35, wet) * (1.0 - puddle) + ripple * (0.010 + 0.018 * wetness) * puddle;
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(bump.x, 1.0, bump.y));
}
