// Corps commun des façades, inclus dans fragment() : matière du mur, baies creusées par calcul de rayon, devantures.
// Attend : u, y, width, height, face, seed, tint, blind, shopfronts, wt, wn, cotes du style (floor_h, bay...) et les
// macros WALL_C, WALL_N (matière) et SIGN_U (sens de lecture de l'enseigne). Remplit : col, nrm, rough, ao, spec, emit.
float bw = width / max(floor(width / bay), 1.0);
float ci = floor(u / bw);
vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
vec3 d = vec3(dot(v, wt), v.y, max(-dot(v, wn), 0.02)); // z > 0 : vers l'intérieur
vec2 uv = vec2(u + seed * 37.0, -y - floor(seed * 9.0)) / metres;
vec4 wn_t = WALL_N(uv);
vec3 wall = WALL_C(uv) * tint;
wall *= 0.84 + 0.30 * noise(vec2(u * 0.13, y * 0.09) + seed * 17.0);
wall *= mix(0.62, 1.0, smoothstep(0.0, 1.6, y + noise(vec2(u * 1.7, seed)) * 0.7)); // salissure au pied du mur
wall *= mix(0.78, 1.0, smoothstep(0.0, 1.2, height - y));
col = wall;
rough = wn_t.a;
ao = wn_t.b;
vec3 nrm = vec3((wn_t.rg * 2.0 - 1.0) * vec2(1.0, -1.0), 1.0);
// Baie courante : centre et demi-dimensions en mètres.
float fi = floor((y - ground_h) / floor_h);
bool rez = y < ground_h;
bool shop_row = rez && shopfronts;
bool has = !blind && (rez ? ground_h > 2.0 : fi < floor((height - ground_h) / floor_h));
vec2 c = shop_row ? vec2((ci + 0.5) * bw, (0.35 + ground_h - 0.95) * 0.5) : vec2((ci + 0.5) * bw, ground_h + (fi + 0.45) * floor_h);
vec2 h = shop_row ? vec2(bw * 0.43, (ground_h - 1.30) * 0.5) : vec2(bw * window_w * 0.5, floor_h * window_h * 0.5);
if (rez && !shop_row) { // rez-de-chaussée habité
	c.y = ground_h * 0.54;
	h.y = ground_h * 0.24;
}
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
		col = (shop_row ? vec3(0.05) : WALL_C((tt.x < tt.y ? vec2(hit.z + u * 0.0 + seed, -y - d.y * t) : vec2(hit.x + u - p.x, hit.z)) / metres) * tint);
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
} else if (shop_row && !blind) {
	// Devanture : bandeau d'enseigne et piliers peints.
	float shop = floor(hash(vec2(seed * 91.0, face)) * 32.0);
	vec2 cell = vec2(mod(shop, 4.0), floor(shop / 4.0));
	float band = (y - (ground_h - 0.88)) / 0.62;
	float su = (u - width * 0.5) / 2.48 + 0.5;
	vec2 suv = (cell + vec2(clamp(su, 0.004, 0.996), 1.0 - clamp(band, 0.02, 0.98))) * vec2(0.25, 0.125);
	vec3 sign_col = textureLod(signs, suv, su > 0.0 && su < 1.0 ? max(0.0, log2(length(fwidth(vec2(u, y))) * 412.0)) : 3.0).rgb;
	if (band > 0.0 && band < 1.0) {
		vec2 dir = vec2(face < 0.0 ? 1.0 : -1.0, 1.0);
		float su2 = SIGN_U(su);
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
// Au loin, une baie fait moins d'un pixel : on passe à la couleur moyenne plutôt que de scintiller.
float blur = smoothstep(0.25, 0.9, max(fwidth(u), fwidth(y)));
if (blur > 0.0 && !blind) {
	col = mix(col, mix(wall, vec3(0.10, 0.11, 0.12), window_w * window_h * 0.8), blur);
	emit = mix(emit, vec3(1.0, 0.72, 0.42) * window_w * window_h * lit_ratio * night * 0.35, blur);
	nrm = normalize(mix(nrm, vec3(0.0, 0.0, 1.0), blur));
	rough = mix(rough, 0.7, blur);
	spec = mix(spec, 0.4, blur);
}
