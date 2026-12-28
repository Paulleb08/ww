// Sols et toits des villes : une couche de matière photo par nature de sol, projetée en coordonnées monde
// (sur les toits, la matière suit la pente). COLOR.rgb = teinte / 1.25, COLOR.a = couche / 255.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

#include "res://src/world/shaders/crater.gdshaderinc"

global uniform float wetness;
global uniform float night;

uniform sampler2DArray ground_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground_n : filter_linear_mipmap_anisotropic, repeat_enable;

// trottoir, granit, pavés, herbe, terre, moellons, ballast, parking, ardoise, tuile, gravier, dalles, zinc
const float METRES[] = { 2.6, 2.4, 2.6, 2.8, 2.2, 2.6, 1.8, 4.5, 2.4, 2.4, 1.6, 3.2, 3.0 };
const float ZINC = 12.0;

varying flat vec3 tint;
varying flat float layer;
varying vec3 wpos;

void vertex() {
	tint = pow(COLOR.rgb * 1.25, vec3(2.2));
	layer = floor(COLOR.a * 255.0 + 0.5);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX))); // facettes : les sommets sont partagés entre pans
	n = mat3(INV_VIEW_MATRIX) * (dot(n, VERTEX) > 0.0 ? -n : n); // repère caméra : loin de l'origine, wpos manque de précision
	vec3 t = vec3(1.0, 0.0, 0.0);
	vec3 b = vec3(0.0, 0.0, 1.0);
	bool roof = layer >= 8.0 && layer <= 9.0 || layer == ZINC;
	if (abs(n.y) < 0.97 && (roof || abs(n.y) < 0.5)) { // u horizontal, v le long de la pente
		t = normalize(cross(vec3(0.0, 1.0, 0.0), n));
		b = -normalize(cross(n, t));
	}
	vec2 q = vec2(dot(wpos, t), dot(wpos, b));
	float metres = METRES[int(layer)];
	float slot = min(layer, 11.0);
	if (layer == ZINC) {
		slot = 1.0;
	}
	vec2 uv = q / metres;
	vec4 nt = texture(ground_n, vec3(uv, slot));
	vec3 col = texture(ground_c, vec3(uv, slot)).rgb * 2.0;
	bool loose = layer == 0.0 || layer == 3.0 || layer == 4.0 || layer == 7.0 || layer == 10.0; // sans joints : deuxième échelle tournée, la tuile ne se répète plus
	if (loose) {
		vec2 uv2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * q / (metres * 2.7);
		float m = smoothstep(0.35, 0.65, noise(q * 0.13));
		col = mix(col, texture(ground_c, vec3(uv2, slot)).rgb * 2.0, m);
		nt = mix(nt, texture(ground_n, vec3(uv2, slot)), m);
	}
	col *= tint * (0.80 + 0.40 * noise(wpos.xz * 0.09 + wpos.y * 0.13)) * (0.9 + 0.2 * noise(wpos.xz * 0.9));
	float rough = max(nt.a, 0.82); // sol sec : mat, même à contre-jour
	vec2 d = nt.rg * 2.0 - 1.0;
	float metal = 0.0;
	if (layer == ZINC) { // feuilles de zinc à joint debout, tous les 65 cm
		float s = abs(fract(q.x / 0.65) - 0.5) * 0.65;
		float seam = smoothstep(0.022, 0.008, s) * (1.0 - smoothstep(0.02, 0.2, fwidth(q.x)));
		float sheet = hash(vec2(floor(q.x / 0.65), floor(q.y / 2.0)));
		col = mix(col, vec3(dot(col, vec3(0.333))), 0.7) * (0.85 + 0.3 * sheet) * (1.0 - 0.35 * seam);
		d = d * 0.2 + vec2(sign(fract(q.x / 0.65) - 0.5) * seam * 0.8, 0.0);
		rough = 0.42 + 0.2 * sheet;
		metal = 0.35;
	} else if (layer == 3.0) { // herbe : touffes plus ou moins sèches
		col = mix(col, col * vec3(1.45, 1.2, 0.7), smoothstep(0.5, 0.8, noise(q * 0.21)) * 0.6);
		rough = 1.0;
	} else if (layer == 0.0) { // trottoir : taches, chewing-gums
		vec2 g = floor(q * 3.0);
		float spot = smoothstep(0.05, 0.035, length(fract(q * 3.0) - 0.5 - (vec2(hash(g), hash(g + 5.0)) - 0.5) * 0.7));
		col *= 1.0 - 0.35 * spot * step(0.72, hash(g + 9.0));
	}
	float up = smoothstep(0.3, 0.9, n.y);
	float wet = max(wetness, 0.6 * night);
	float w = wet * mix(0.4, 1.0, up) * (layer == 3.0 ? 0.4 : 1.0);
	float puddle = n.y > 0.97 && !roof && layer != 3.0 ? wet * smoothstep(0.58, 0.72, noise(wpos.xz * 0.23) * 0.7 + noise(wpos.xz * 0.9) * 0.3 + wet * 0.08 - (nt.b - 0.8) * 0.3) : 0.0;
	vec2 scar = crater(wpos);
	col *= 1.0 - 0.94 * scar.x;
	puddle *= 1.0 - scar.x;
	ALBEDO = col * (1.0 - 0.42 * w) * (1.0 - 0.3 * puddle);
	ROUGHNESS = mix(mix(rough, rough * 0.34, w), 0.03, puddle);
	METALLIC = metal;
	SPECULAR = layer == 3.0 ? 0.02 : mix(0.15, 1.0, max(w * 0.6, puddle));
	AO = nt.b;
	AO_LIGHT_AFFECT = 0.4;
	d *= 1.0 - puddle;
	NORMAL = normalize(mat3(VIEW_MATRIX) * (n + t * d.x + b * d.y));
}
