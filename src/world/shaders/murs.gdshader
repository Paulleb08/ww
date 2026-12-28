// Murs des villes : un quadrilatère par pan de mur réel, un seul matériau. Le style et la matière viennent des sommets.
// De près, les baies sont trouées et de vraies fenêtres (tools/facades.py, posées par CityGenerator._details) prennent place dans les trous.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

#include "res://src/world/shaders/crater.gdshaderinc"

global uniform float night;
global uniform float wetness;

uniform sampler2DArray walls_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray walls_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic;

const float NEAR = 60.0; // en deçà : vraies fenêtres (leur distance d'affichage est plus grande)

#include "res://src/world/shaders/facade_commun.gdshaderinc"

varying flat vec3 tint;
varying flat float seed;
varying flat vec4 kind; // style, matière, drapeaux
varying flat vec2 size;
varying flat vec3 wn;
varying vec3 wpos;

void vertex() {
	tint = wall_tint(COLOR.rgb);
	seed = COLOR.a;
	kind = CUSTOM0;
	size = UV2;
	wn = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 scar = crater(wpos);
	int style = int(kind.x + 0.5);
	float matter = floor(kind.y + 0.5);
	int flags = int(kind.z + 0.5);
	bool street = (flags & 4) != 0;
	bool old = style <= 2;
	float floor_h = FLOOR_H[style];
	float ground_h = GROUND_H[style];
	vec3 wt = vec3(wn.z, 0.0, -wn.x);
	float u = UV.x;
	float y = UV.y;
	float width = size.x;
	float height = size.y;
	float px = max(fwidth(u), fwidth(y));
	float face = floor(seed * 7.0 + wn.x * 3.0);
	float bays = max(floor(width / BAY[style]), 1.0);
	float bw = width / bays;
	bool blind = (flags & 1) != 0 || bw < WIN_W[style] + 0.35;
	bool shopfronts = (flags & 2) != 0 && !blind;
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 d = vec3(dot(v, wt), v.y, max(-dot(v, wn), 0.02)); // z > 0 : vers l'intérieur
	vec2 bump;
	float ao;
	float rough;
	vec3 wall = masonry(vec2(dot(wpos, wt), y), matter, seed, style == 0 && y < ground_h, true, bump, ao, rough) * tint;
	wall *= mix(0.82, 1.0, smoothstep(0.0, 0.9, height - y));
	vec3 col = wall;
	vec3 nrm = vec3(bump, 1.0);
	float spec = 0.3;
	vec3 emit = vec3(0.0);
	// Baie courante : centre et demi-dimensions en mètres.
	float ci = floor(u / bw);
	float fi = floor((y - ground_h) / floor_h);
	bool rez = y < ground_h;
	bool door = old && street && rez && width > 4.0 && ci == 0.0;
	bool shop_row = rez && shopfronts && !door;
	bool has = !blind && (rez ? ground_h > 2.0 : fi < floor((height - ground_h) / floor_h));
	vec2 h = vec2(WIN_W[style], WIN_H[style]) * 0.5;
	vec2 c = vec2((ci + 0.5) * bw, h.y + (rez ? SILL0[style] : ground_h + fi * floor_h + SILL[style]));
	if (door) {
		h = vec2(DOOR_W[style], DOOR_H[style]) * 0.5;
		c.y = h.y;
	} else if (shop_row) {
		h = vec2(bw * 0.5 - 0.01, (ground_h - SHOP_TOP) * 0.5);
		c.y = h.y;
	}
	vec2 p = vec2(u, y) - c;
	float id = hash(vec2(ci + seed * 131.0 + face * 7.0, (rez ? -1.0 : fi) + seed * 71.0));
	bool modelled = (street && (old || style == 5)) || style == 4 || style == 6 || style == 8;
	if (has && abs(p.x) < h.x && abs(p.y) < h.y) {
		if (modelled && distance(wpos, CAMERA_POSITION_WORLD) < NEAR && scar.y < -0.6) { // marge : pièces et mur ne sont pas dans le même plan
			discard;
		}
		vec2 e = h - abs(p);
		nrm = vec3(0.0, 0.0, 1.0);
		ao = 1.0;
		rough = 0.45;
		if (door) {
			col = vec3(0.02, 0.035, 0.03);
		} else if (min(e.x, e.y) < (shop_row ? 0.12 : 0.07) || (!shop_row && abs(p.x) < 0.045) || (shop_row && p.y < -h.y + 0.5)) {
			col = shop_row ? vec3(0.05) : (hash(vec2(seed, 3.0)) > 0.75 ? vec3(0.09, 0.10, 0.10) : vec3(0.58, 0.56, 0.51));
		} else {
			pane(p, d, h, shop_row ? vec2(bw * 0.5, ground_h * 0.42) : vec2(bw * 0.5, floor_h * 0.5), id, shop_row, LIT[style], wpos, wt, wn, v, night, nrm, col, emit, spec);
			rough = 0.04;
			float shade = smoothstep(0.0, 0.3, min(e.x, h.y - p.y)); // ombre du linteau et du tableau
			col *= mix(0.4, 1.0, shade);
		}
	} else if (shop_row) {
		// Devanture : bandeau d'enseigne.
		float shop = floor(hash(vec2(seed * 91.0, face)) * 32.0);
		vec2 cell = vec2(mod(shop, 4.0), floor(shop / 4.0));
		float band = (y - (ground_h - 0.88)) / 0.62;
		if (band > 0.0 && band < 1.0) {
			float su = (u - (width + (old && street && width > 4.0 ? bw : 0.0)) * 0.5) / 2.48 + 0.5;
			vec2 suv = (cell + vec2(clamp(su, 0.004, 0.996), 1.0 - band)) * vec2(0.25, 0.125);
			col = su < 0.0 || su > 1.0 ? textureLod(signs, (cell + vec2(0.006, 0.5)) * vec2(0.25, 0.125), 0.0).rgb : textureLod(signs, suv, max(0.0, log2(px * 412.0))).rgb;
			rough = 0.45;
			ao = 1.0;
			nrm = vec3(0.0, 0.0, 1.0);
			emit = col * night * 1.2 / (0.7 + 1.6 * dot(col, vec3(0.3, 0.6, 0.1))); // un fond blanc n'écrase pas son texte
			float hue = hash(vec2(seed * 57.0, face)); // tubes au néon en haut et en bas du bandeau
			vec3 neon = hue < 0.3 ? vec3(1.0, 0.10, 0.22) : (hue < 0.55 ? vec3(0.08, 0.65, 1.0) : (hue < 0.75 ? vec3(0.1, 1.0, 0.45) : vec3(1.0, 0.42, 0.08)));
			float tube = smoothstep(0.38, 0.41, abs(band - 0.5)) * (1.0 - smoothstep(0.43, 0.46, abs(band - 0.5)));
			emit = mix(emit, neon * night * 6.0, tube * step(0.25, fract(hue * 9.0)));
		}
	} else if (has && old && abs(p.x) < h.x + 0.14 && p.y > -h.y - 0.14 && p.y < h.y + 0.16) { // encadrement de pierre, vu de loin
		col = mix(wall, vec3(0.52, 0.49, 0.42), matter > 0.5 ? 0.7 : 0.1) * 1.04;
	}
	// Au loin, une baie fait moins d'un pixel : on passe à la couleur moyenne plutôt que de scintiller.
	float blur = smoothstep(0.25, 0.9, px);
	if (blur > 0.0 && !blind) {
		float part = 4.0 * h.x * h.y / (bw * floor_h);
		col = mix(col, mix(wall, vec3(0.13, 0.14, 0.15), part * 0.8), blur);
		emit = mix(emit, vec3(1.0, 0.72, 0.42) * part * LIT[style] * night * 0.35, blur);
		nrm = normalize(mix(nrm, vec3(0.0, 0.0, 1.0), blur));
		rough = mix(rough, 0.7, blur);
		spec = mix(spec, 0.3, blur);
	}
	if (scar.x > 0.0) { // suie, puis brèche : maçonnerie arrachée au bord, pièce noire et éventrée au fond
		col *= 1.0 - 0.88 * scar.x;
		emit *= 1.0 - scar.x;
		rough = mix(rough, 1.0, scar.x);
		if (scar.y > 0.0) {
			vec3 deep = wpos + v * (0.35 / d.z);
			bool room = crater(deep + wn * 0.35).y > 0.0;
			vec2 brick = vec2(dot(wpos, wt) * 4.2 + 0.5 * mod(floor(y * 13.0), 2.0), y * 13.0);
			float joint = step(0.12, fract(brick.x)) * step(0.16, fract(brick.y));
			vec3 clay = mix(vec3(0.20, 0.18, 0.16), vec3(0.24, 0.085, 0.045) * (0.6 + 0.8 * hash(floor(brick))), joint);
			col = room ? vec3(0.012, 0.011, 0.010) * (0.6 + noise(deep.xy * 2.0 + deep.z)) : clay * 0.55;
			emit = vec3(0.0);
			spec = 0.0;
			nrm = normalize(vec3(noise(brick * 0.8) - 0.5, noise(brick * 0.8 + 9.0) - 0.5, 0.8));
		}
	}
	NORMAL = normalize(mat3(VIEW_MATRIX) * (wt * nrm.x + vec3(0.0, 1.0, 0.0) * nrm.y + wn * nrm.z));
	ALBEDO = col * (1.0 - 0.15 * wetness);
	ROUGHNESS = mix(rough, rough * 0.6, wetness);
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	EMISSION = emit;
}
