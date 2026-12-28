// Pièces de façade (tools/facades.py) : UV.x donne la matière, la donnée d'instance donne l'immeuble (teinte, style et matière
// du mur, graine, baie). Mêmes calculs que murs.gdshader : pierre et enduit se raccordent sans couture.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

#include "res://src/world/shaders/crater.gdshaderinc"

global uniform float night;
global uniform float wetness;

uniform sampler2DArray walls_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray walls_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic;

// Ordre de PARTS dans tools/facades.py.
const int MUR = 0;
const int PIERRE = 1;
const int MENUISERIE = 2;
const int VITRE = 3;
const int VOLET = 5;
const int ACCENT = 7;
const int PORTE = 8;
const int TERRE = 9;
const int BOUTIQUE = 14;
const int VITRINE = 15;
const int BETON = 18;
// mur, pierre, menuiserie, vitre, fer, volet, zinc, accent, porte, terre, alu, noir, ardoise, laiton, boutique, vitrine, feuille, fleur, béton, blanc
const vec3 COLORS[] = { vec3(0.0), vec3(0.52, 0.49, 0.42), vec3(0.56, 0.54, 0.49), vec3(0.0), vec3(0.018, 0.02, 0.022), vec3(0.0), vec3(0.27, 0.29, 0.31), vec3(0.0), vec3(0.0), vec3(0.40, 0.17, 0.09), vec3(0.09, 0.095, 0.10),
	vec3(0.015), vec3(0.075, 0.082, 0.098), vec3(0.62, 0.42, 0.16), vec3(0.0), vec3(0.0), vec3(0.05, 0.11, 0.025), vec3(0.55, 0.06, 0.05), vec3(0.40, 0.39, 0.36), vec3(0.62, 0.61, 0.58) };
const float ROUGH[] = { 0.8, 0.8, 0.45, 0.04, 0.5, 0.6, 0.45, 0.55, 0.4, 0.8, 0.35, 0.6, 0.6, 0.3, 0.4, 0.04, 0.7, 0.7, 0.85, 0.4 };
const vec3 SHUTTERS[] = { vec3(0.50, 0.50, 0.47), vec3(0.17, 0.20, 0.20), vec3(0.035, 0.07, 0.08), vec3(0.07, 0.145, 0.105), vec3(0.09, 0.034, 0.016), vec3(0.17, 0.25, 0.33), vec3(0.30, 0.36, 0.30) };
const vec3 DOORS[] = { vec3(0.012, 0.03, 0.022), vec3(0.015, 0.022, 0.05), vec3(0.055, 0.024, 0.012), vec3(0.09, 0.012, 0.012), vec3(0.02) };
const vec3 ACCENTS[] = { vec3(0.34, 0.07, 0.022), vec3(0.022, 0.095, 0.18), vec3(0.47, 0.26, 0.035), vec3(0.07, 0.145, 0.064), vec3(0.26, 0.23, 0.20), vec3(0.17, 0.017, 0.015) };

#include "res://src/world/shaders/facade_commun.gdshaderinc"

varying flat vec4 inst;
varying flat vec3 wn;
varying flat vec3 wt;
varying vec3 wpos;
varying vec3 lpos;
varying vec3 wnorm;

void vertex() {
	inst = INSTANCE_CUSTOM;
	wn = normalize(MODEL_MATRIX[2].xyz);
	wt = normalize(MODEL_MATRIX[0].xyz);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX;
	wnorm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 scar = crater(wpos);
	if (scar.y > 0.0) {
		discard; // soufflé avec le mur
	}
	int part = int(UV.x + 0.5);
	float code = floor(inst.x + 0.5);
	vec3 tint = wall_tint(floor(vec3(mod(code, 256.0), mod(code / 256.0, 256.0), code / 65536.0)) / 125.0);
	int style = int(inst.y + 0.5) >> 4;
	float matter = float(int(inst.y + 0.5) & 15);
	float seed = floor(inst.z * 255.0 + 0.5) / 255.0; // COLOR.a des murs est sur 8 bits
	float ci = mod(floor(inst.w + 0.5), 1024.0);
	float fi = floor((inst.w + 0.5) / 1024.0) - 1.0;
	float face = floor(seed * 7.0 + wn.x * 3.0);
	vec3 n = normalize(wnorm) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 a = abs(vec3(dot(n, wt), n.y, dot(n, wn)));
	vec3 q = vec3(dot(wpos, wt), wpos.y - 0.15, dot(wpos, wn));
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 col = COLORS[part];
	float rough = ROUGH[part];
	float ao = 1.0;
	float spec = 0.4;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
	if (part == MUR || part == PIERRE || part == BETON || part == TERRE) {
		vec3 t = a.x > a.y && a.x > a.z ? wn : wt;
		vec3 b = a.y > a.x && a.y > a.z ? wn : vec3(0.0, 1.0, 0.0);
		vec2 s = vec2(t == wn ? q.z : q.x, b == wn ? q.z : q.y);
		vec2 bump;
		float m = part == MUR ? matter : (part == PIERRE ? 0.0 : 3.0);
		vec3 grain = masonry(s, m, seed, style == 0 && q.y < GROUND_H[0], part == MUR, bump, ao, rough);
		if (b == wn) {
			grain *= n.y > 0.0 ? 0.86 : 0.8; // dessus poussiéreux, dessous encrassé
		}
		col = grain * (part == MUR || (part == PIERRE && matter < 0.5) ? tint : (part == PIERRE ? mix(tint, col, 0.8) : col));
		n = normalize(n + (t * bump.x + b * bump.y) * (part == MUR ? 1.0 : 0.6));
		spec = 0.3;
	} else if (part == VITRE || part == VITRINE) {
		bool shop = part == VITRINE;
		vec3 d = vec3(dot(v, wt), v.y, max(-dot(v, wn), 0.02));
		vec3 nl = vec3(0.0, 0.0, 1.0);
		vec2 h = vec2(WIN_W[style], WIN_H[style]) * 0.5;
		float id = hash(vec2(ci + seed * 131.0 + face * 7.0, fi + seed * 71.0));
		pane(lpos.xy - vec2(0.0, shop ? 1.6 : h.y), d, h, shop ? vec2(1.3, 1.7) : vec2(1.4, 1.5), id, shop, LIT[style], wpos, wt, wn, v, night, nl, col, emit, spec);
		n = normalize(wt * nl.x + vec3(0.0, 1.0, 0.0) * nl.y + wn * nl.z);
	} else {
		if (part == MENUISERIE && hash(vec2(seed, 3.0)) > 0.75) {
			col = vec3(0.09, 0.10, 0.10);
		} else if (part == VOLET) {
			col = SHUTTERS[int(fract(seed * 9.7) * 7.0)];
		} else if (part == ACCENT) {
			col = ACCENTS[int(fract(seed * 13.3) * 6.0)];
		} else if (part == PORTE) {
			col = DOORS[int(fract(seed * 23.1) * 5.0)];
		} else if (part == BOUTIQUE) {
			float shop = floor(hash(vec2(seed * 91.0, face)) * 32.0);
			col = textureLod(signs, (vec2(mod(shop, 4.0), floor(shop / 4.0)) + vec2(0.006, 0.5)) * vec2(0.25, 0.125), 0.0).rgb * 0.8;
		}
		metal = part == 6 ? 0.4 : (part == 13 ? 0.9 : 0.0);
		col *= 0.88 + 0.24 * noise(q.xy * vec2(9.0, 2.0) + seed * 40.0); // peinture légèrement passée
	}
	col *= 1.0 - 0.88 * scar.x;
	emit *= 1.0 - scar.x;
	ALBEDO = col * (1.0 - 0.15 * wetness);
	ROUGHNESS = mix(rough, rough * 0.6, wetness);
	METALLIC = metal;
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	EMISSION = emit;
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
}
