// Façades : matière texturée (pierre, enduit, brique, béton) avec relief, baies creusées par calcul de
// rayon (tableaux, menuiseries, pièce visible derrière la vitre), boutiques et enseignes au rez-de-chaussée.
// Conçu pour une BoxMesh unité mise à l'échelle ; INSTANCE_CUSTOM = teinte (rgb) + graine (a) par bâtiment.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float night;
global uniform float wetness;

uniform sampler2D wall_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic;
uniform float metres = 4.0;
uniform vec3 stone : source_color = vec3(1.0);
uniform vec3 roof : source_color = vec3(0.32, 0.33, 0.36);
uniform float floor_h = 3.1;
uniform float ground_h = 4.2;
uniform float bay = 2.6;
uniform float window_w = 0.45;
uniform float window_h = 0.58;
uniform float lit_ratio = 0.35;
uniform float recess = 0.24;
uniform bool balconies = false; // gardé pour le générateur : les balcons sont des modèles
uniform bool shopfronts = true;

varying flat vec3 size;
varying vec3 lpos;
varying vec3 lnorm;
varying flat vec3 tint;
varying flat float seed;
varying vec3 wpos;

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lpos = (VERTEX + 0.5) * size;
	lnorm = NORMAL;
	tint = INSTANCE_CUSTOM.a > 0.0 ? INSTANCE_CUSTOM.rgb : vec3(1.0);
	seed = INSTANCE_CUSTOM.a;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Pièce derrière la vitre : boîte de 4 m de fond ; renvoie la couleur du mur, du sol ou du plafond touché.
vec3 room(vec3 p, vec3 d, vec2 half_room, float id, bool shop) {
	vec3 inv = 1.0 / (abs(d) + 1e-4);
	vec3 far = (vec3(half_room, 0.0) - vec3(p.xy, 0.0) * sign(d)) * inv;
	float depth = shop ? 5.0 : 4.0;
	float tz = depth * inv.z;
	float t = min(min(far.x, far.y), tz);
	vec3 h = p + d * t;
	vec3 wall = mix(vec3(0.62, 0.55, 0.44), vec3(0.46, 0.52, 0.55), hash(vec2(id, 1.7)));
	vec3 c = wall * 0.8;
	if (t == far.y) {
		c = d.y > 0.0 ? vec3(0.78) : vec3(0.26, 0.18, 0.12);
	} else if (shop) { // rayonnages
		float along = t == tz ? h.x : h.z;
		float row = floor(h.y * 2.6);
		vec2 g = vec2(along * (6.0 + 9.0 * hash(vec2(row, id))), h.y * 2.6);
		float tall = 0.35 + 0.5 * hash(floor(g) + id);
		float item = step(0.14, fract(g.y)) * step(fract(g.y), 0.14 + tall) * step(0.14, fract(g.x)) * step(0.18, hash(floor(g) + id + 2.0));
		vec3 family = 0.35 + 0.3 * cos(6.283 * (hash(vec2(row, id + 4.0)) + vec3(0.0, 0.33, 0.67)));
		vec3 goods = mix(family, vec3(0.42, 0.36, 0.28), 0.55) * (0.45 + 0.8 * hash(floor(g) + id + 5.7));
		c = mix(mix(wall * 0.45, vec3(0.20, 0.14, 0.09), step(fract(g.y), 0.14)), goods, item);
		if (h.y > half_room.y * 0.45) {
			c = wall * 0.7;
		}
	} else if (t == tz) { // tableau, meuble
		c = mix(c, vec3(0.18, 0.12, 0.08), step(abs(h.x - 0.3), 0.55) * step(h.y, -half_room.y + 1.0));
		c = mix(c, vec3(hash(vec2(id, 9.0)), 0.3, 0.25) * 0.6, step(abs(h.x + 0.5), 0.28) * step(abs(h.y - 0.15), 0.22));
	}
	return c * mix(1.0, 0.5, clamp(h.z / depth, 0.0, 1.0));
}

void fragment() {
	vec3 col;
	float rough = 0.6;
	float ao = 1.0;
	float spec = 0.4;
	vec3 emit = vec3(0.0);
	float up = 0.5;
	vec3 mx = normalize(MODEL_MATRIX[0].xyz);
	vec3 mz = normalize(MODEL_MATRIX[2].xyz);
	bool side_x = abs(lnorm.x) > 0.5;
	vec3 wt = side_x ? mz : mx;
	vec3 wn = side_x ? mx * sign(lnorm.x) : mz * sign(lnorm.z);
	mat3 view = mat3(VIEW_MATRIX);
	if (abs(lnorm.y) > 0.5) {
		vec4 n = texture(wall_n, lpos.xz / metres);
		col = roof * (0.7 + 0.6 * noise(lpos.xz * 0.6 + seed * 9.0)) * (0.8 + 0.4 * noise(lpos.xz * 5.0));
		rough = 0.85;
		up = 1.0;
	} else {
		float width = side_x ? size.z : size.x;
		float u = side_x ? lpos.z : lpos.x;
		float y = lpos.y;
		float bw = width / max(floor(width / bay), 1.0);
		float ci = floor(u / bw);
		float face = side_x ? lnorm.x * 2.0 : lnorm.z;
		vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
		vec3 d = vec3(dot(v, wt), v.y, max(-dot(v, wn), 0.02)); // z > 0 : vers l'intérieur
		vec2 uv = vec2(u + seed * 37.0, -y - floor(seed * 9.0)) / metres;
		vec4 wn_t = texture(wall_n, uv);
		vec3 wall = texture(wall_c, uv).rgb * stone * tint;
		wall *= 0.84 + 0.30 * noise(vec2(u * 0.13, y * 0.09) + seed * 17.0);
		wall *= mix(0.62, 1.0, smoothstep(0.0, 1.6, y + noise(vec2(u * 1.7, seed)) * 0.7)); // salissure au pied du mur
		wall *= mix(0.78, 1.0, smoothstep(0.0, 1.2, size.y - y));
		col = wall;
		rough = wn_t.a;
		ao = wn_t.b;
		vec3 nrm = vec3((wn_t.rg * 2.0 - 1.0) * vec2(1.0, -1.0), 1.0);
		// Baie courante : centre et demi-dimensions en mètres.
		float fi = floor((y - ground_h) / floor_h);
		bool shop_row = y < ground_h;
		bool has = shop_row ? shopfronts : fi < floor((size.y - ground_h) / floor_h);
		vec2 c = shop_row ? vec2((ci + 0.5) * bw, (0.35 + ground_h - 0.95) * 0.5) : vec2((ci + 0.5) * bw, ground_h + (fi + 0.45) * floor_h);
		vec2 h = shop_row ? vec2(bw * 0.43, (ground_h - 1.30) * 0.5) : vec2(bw * window_w * 0.5, floor_h * window_h * 0.5);
		vec2 p = vec2(u, y) - c;
		float id = hash(vec2(ci + seed * 131.0 + face * 7.0, fi + seed * 71.0));
		if (has && abs(p.x) < h.x && abs(p.y) < h.y) {
			float deep = shop_row ? 0.18 : recess;
			vec2 q = p + d.xy / d.z * deep;
			nrm = vec3(0.0, 0.0, 1.0);
			if (abs(q.x) > h.x || abs(q.y) > h.y) { // tableau : on voit l'épaisseur du mur
				vec2 tt = (h - p * sign(d.xy)) / (abs(d.xy) + 1e-4);
				float t = min(tt.x, tt.y);
				float z = clamp(t * d.z / deep, 0.0, 1.0);
				vec3 hit = vec3(p + d.xy * t, z * deep);
				col = (shop_row ? vec3(0.05) : texture(wall_c, (tt.x < tt.y ? vec2(hit.z + u * 0.0 + seed, -y - d.y * t) : vec2(hit.x + u - p.x, hit.z)) / metres).rgb * stone * tint);
				nrm = tt.x < tt.y ? vec3(-sign(d.x), 0.0, 0.25) : vec3(0.0, -sign(d.y), 0.25);
				ao = mix(0.75, 0.35, z);
				rough = 0.85;
			} else {
				vec2 e = h - abs(q);
				float jamb = shop_row ? 0.05 : 0.055;
				bool frame = min(e.x, e.y) < jamb;
				if (shop_row) {
					frame = frame || abs(q.x) < 0.02 || q.y < -h.y + 0.32;
				} else {
					frame = frame || abs(q.x) < 0.035 || abs(q.y - h.y * 0.42) < 0.02 || abs(q.y + h.y * 0.22) < 0.014;
				}
				float corner = smoothstep(0.0, 0.22, min(e.x, h.y - q.y)); // ombre portée du linteau et du tableau
				if (frame) {
					float paint = hash(vec2(seed, 3.0));
					col = shop_row ? mix(vec3(0.03, 0.05, 0.045), vec3(0.16, 0.025, 0.02), step(0.6, paint)) : (paint > 0.75 ? vec3(0.09, 0.10, 0.10) : vec3(0.58, 0.56, 0.51));
					rough = 0.45;
					ao = mix(0.45, 1.0, corner);
				} else {
					vec3 g = vec3(q, 0.0);
					vec3 dg = normalize(d);
					bool curtain_on = !shop_row && fract(id * 7.0) < 0.55;
					float open = 0.25 + 0.75 * fract(id * 31.0);
					vec2 cp = q + d.xy / d.z * 0.12;
					bool curtain = curtain_on && abs(cp.x) > h.x * open * 0.9;
					vec3 inside = room(g, dg, shop_row ? vec2(bw * 0.5, ground_h * 0.42) : vec2(bw * 0.5, floor_h * 0.5), id * 57.0, shop_row);
					if (curtain) {
						inside = mix(vec3(0.66, 0.62, 0.55), vec3(0.45, 0.22, 0.16), step(0.8, fract(id * 17.0))) * (0.62 + 0.38 * sin(cp.x * 70.0));
					}
					float lit = step(1.0 - (shop_row ? 0.72 : lit_ratio), fract(id * 3.0));
					vec3 bulb = shop_row ? mix(vec3(1.0, 0.78, 0.52), vec3(0.86, 0.94, 1.0), step(0.6, fract(id * 9.0))) : mix(vec3(1.0, 0.66, 0.34), vec3(1.0, 0.82, 0.60), fract(id * 11.0));
					col = inside * (shop_row ? 0.07 : 0.05); // de jour, l'intérieur reste sombre derrière les reflets
					emit = inside * bulb * lit * night * (shop_row ? 1.5 : 1.05) + inside * (1.0 - night) * (shop_row ? 0.045 : 0.01) * lit;
					rough = 0.035;
					spec = 1.0;
					ao = 1.0;
					nrm.xy += (vec2(noise(vec2(u, y) * 0.8 + id * 40.0), noise(vec2(u, y) * 0.8 + id * 40.0 + 9.0)) - 0.5) * 0.035; // verre jamais parfaitement plan
				}
			}
		} else if (shop_row && shopfronts) {
			// Devanture : bandeau d'enseigne et piliers peints.
			float shop = floor(hash(vec2(seed * 91.0, face)) * 32.0);
			vec2 cell = vec2(mod(shop, 4.0), floor(shop / 4.0));
			float band = (y - (ground_h - 0.88)) / 0.62;
			float su = (u - width * 0.5) / 2.48 + 0.5;
			vec2 suv = (cell + vec2(clamp(su, 0.004, 0.996), 1.0 - clamp(band, 0.02, 0.98))) * vec2(0.25, 0.125);
			vec3 sign_col = textureLod(signs, suv, su > 0.0 && su < 1.0 ? max(0.0, log2(length(fwidth(vec2(u, y))) * 412.0)) : 3.0).rgb;
			if (band > 0.0 && band < 1.0) {
				vec2 dir = vec2(face < 0.0 ? 1.0 : -1.0, 1.0);
				float su2 = (side_x == (lnorm.x + lnorm.z > 0.0)) ? 1.0 - su : su; // texte dans le bon sens sur les 4 faces
				suv = (cell + vec2(clamp(su2, 0.004, 0.996), 1.0 - band)) * vec2(0.25, 0.125);
				sign_col = textureLod(signs, suv, max(0.0, log2(length(fwidth(vec2(u, y))) * 412.0))).rgb;
				if (su < 0.0 || su > 1.0) {
					sign_col = textureLod(signs, (cell + vec2(0.006, 0.5)) * vec2(0.25, 0.125), 0.0).rgb;
				}
				col = sign_col;
				rough = 0.45;
				ao = 1.0;
				nrm = vec3(0.0, 0.0, 1.0);
				emit = sign_col * night * 0.55;
			} else if (y < ground_h - 0.88 && y > 0.12) {
				col = textureLod(signs, (cell + vec2(0.006, 0.5)) * vec2(0.25, 0.125), 0.0).rgb * 0.8;
				rough = 0.5;
				nrm = vec3(0.0, 0.0, 1.0);
			}
		} else if (!shop_row && abs(p.x) < h.x * 1.05 && p.y < -h.y) {
			col *= 1.0 - 0.30 * smoothstep(-h.y - 1.3, -h.y, p.y) * noise(vec2(u * 11.0, y * 0.6)); // coulures sous l'appui
		}
		NORMAL = normalize(view * (wt * nrm.x + vec3(0.0, 1.0, 0.0) * nrm.y + wn * nrm.z));
	}
	float w = wetness * up;
	ALBEDO = col * (1.0 - 0.3 * w);
	ROUGHNESS = mix(rough, rough * 0.45, w);
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.6;
	EMISSION = emit;
}
