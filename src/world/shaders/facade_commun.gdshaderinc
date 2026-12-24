// Commun aux murs et aux pièces de façade : cotes des styles, maçonnerie, pièce derrière la vitre, reflet de la rue.
// Attend walls_c et walls_n. Les cotes doivent rester celles de CityGenerator.STYLES et de tools/facades.py.
// haussmann, faubourg, ancien, hall, cité, récent, pavillon, bureaux, monument
const float GROUND_H[] = { 4.4, 3.8, 3.8, 5.5, 0.4, 3.4, 0.25, 5.0, 6.0 };
const float FLOOR_H[] = { 3.1, 2.9, 3.0, 5.0, 2.8, 2.8, 2.7, 3.5, 7.0 };
const float BAY[] = { 2.7, 2.4, 2.3, 7.0, 3.0, 3.0, 2.9, 1.8, 6.0 };
const float WIN_W[] = { 1.15, 1.05, 1.10, 4.9, 1.6, 1.4, 1.2, 1.66, 1.5 };
const float WIN_H[] = { 2.25, 1.75, 2.05, 1.1, 1.35, 2.1, 1.25, 2.7, 4.2 };
const float SILL[] = { 0.30, 0.75, 0.45, 3.2, 0.95, 0.15, 0.9, 0.6, 1.6 }; // appui au-dessus du plancher
const float SILL0[] = { 1.15, 1.2, 1.0, 3.2, 0.0, 0.9, 0.0, 0.8, 1.2 }; // et au rez-de-chaussée
const float DOOR_W[] = { 1.9, 1.3, 1.3 };
const float DOOR_H[] = { 3.3, 2.95, 2.95 };
const float LIT[] = { 0.4, 0.5, 0.35, 0.15, 0.5, 0.45, 0.4, 0.4, 0.1 };
const float METRES[] = { 3.4, 3.0, 1.9, 4.0, 2.4, 2.2 }; // pierre, enduit, brique, béton, crépi, bardage
const float SHOP_TOP = 0.95; // de la devanture au plafond du rez-de-chaussée

vec3 wall_tint(vec3 code) {
	vec3 c = pow(code * 1.25, vec3(2.2)) * 0.62;
	return mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.82);
} // une façade blanche renvoie 60 % de la lumière

// Maçonnerie en (mètres le long du mur, hauteur) : matière photo, et appareil de pierre de taille calculé, à joints fins
// ou à refends (rainures horizontales) au rez-de-chaussée des immeubles haussmanniens.
vec3 masonry(vec2 q, float matter, float seed, bool refends, bool joints, out vec2 bump, out float ao, out float rough) {
	vec2 uv = vec2(q.x + seed * 37.0, -q.y - floor(seed * 9.0)) / METRES[int(matter)];
	vec4 n = texture(walls_n, vec3(uv, matter));
	vec3 c = texture(walls_c, vec3(uv, matter)).rgb * 2.0;
	c = matter == 2.0 ? mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.4) * vec3(0.44, 0.25, 0.18) : mix(vec3(1.0), c, 0.65); // la photo donne le grain, pas la saleté ; la brique est rouge
	bump = (n.rg * 2.0 - 1.0) * vec2(1.0, -1.0);
	ao = n.b;
	rough = max(n.a, 0.6);
	float px = max(length(fwidth(q)), 0.0005);
	if (matter < 0.5 && joints) {
		vec2 block = refends ? vec2(1.15, 0.44) : vec2(0.82, 0.345);
		float row = floor(q.y / block.y);
		vec2 g = vec2(q.x / block.x + 0.5 * mod(row, 2.0) + 0.21 * hash(vec2(row, seed)), q.y / block.y);
		vec2 f = fract(g) - 0.5;
		vec2 e = (0.5 - abs(f)) * block;
		vec2 w = refends ? vec2(0.002, 0.016) : vec2(0.002);
		vec2 j = (1.0 - smoothstep(w, w + max(px, 0.002), e)) * clamp(w * 6.0 / px, 0.0, 1.0);
		c *= 0.93 + 0.14 * hash(floor(g) + floor(seed * 50.0));
		c *= 1.0 - max(j.x * 0.28, j.y * (refends ? 0.5 : 0.28));
		ao *= 1.0 - 0.6 * max(j.x, j.y);
		bump -= sign(f) * j * vec2(0.4, refends ? 1.1 : 0.4);
	} else if (matter == 3.0 && joints) { // panneaux de béton préfabriqués
		vec2 e = (0.5 - abs(fract(q / vec2(6.0, 2.8)) - 0.5)) * vec2(6.0, 2.8);
		c *= 1.0 - 0.4 * (1.0 - smoothstep(0.01, 0.01 + px, min(e.x, e.y))) * clamp(0.05 / px, 0.0, 1.0);
	}
	c *= 0.90 + 0.2 * noise(vec2(q.x * 0.13, q.y * 0.09) + seed * 17.0);
	c *= 1.0 - 0.14 * smoothstep(0.55, 0.9, noise(vec2(q.x * 2.3, q.y * 0.16) + seed * 5.0)); // coulures de pluie
	c *= mix(0.72, 1.0, smoothstep(0.0, 1.1, q.y + noise(vec2(q.x * 1.7, seed)) * 0.5)); // salissure au pied du mur
	return c;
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

// Ce que la vitre montre : intérieur, rideaux, lumière du soir, et le reflet de l'immeuble d'en face (sinon le ciel seul s'y
// refléterait). q : position dans la baie depuis son centre ; d : regard dans le repère de la façade (z vers l'intérieur).
void pane(vec2 q, vec3 d, vec2 h, vec2 half_room, float id, bool shop, float lit_ratio, vec3 wp, vec3 wt, vec3 wn, vec3 view, float night_k, inout vec3 nrm, out vec3 col, out vec3 emit, out float spec) {
	vec3 inside = room(vec3(q, 0.0), normalize(d), half_room, id * 57.0, shop);
	float open = 0.25 + 0.75 * fract(id * 31.0);
	vec2 cp = q + d.xy / d.z * 0.12;
	if (!shop && fract(id * 7.0) < 0.6 && abs(cp.x) > h.x * open * 0.9) { // voilages et rideaux
		inside = mix(vec3(0.72, 0.69, 0.63), vec3(0.45, 0.24, 0.18), step(0.85, fract(id * 17.0))) * (0.66 + 0.34 * sin(cp.x * 62.0 + 2.0 * sin(cp.x * 19.0)));
	}
	float lit = step(1.0 - (shop ? 0.72 : lit_ratio), fract(id * 3.0));
	vec3 bulb = shop ? mix(vec3(1.0, 0.78, 0.52), vec3(0.86, 0.94, 1.0), step(0.6, fract(id * 9.0))) : mix(vec3(1.0, 0.66, 0.34), vec3(1.0, 0.82, 0.60), fract(id * 11.0));
	col = inside * (shop ? 0.09 : 0.07); // de jour, l'intérieur reste sombre derrière les reflets
	emit = inside * bulb * lit * night_k * (shop ? 1.5 : 1.05) + inside * (1.0 - night_k) * (shop ? 0.05 : 0.012) * lit;
	nrm.xy += (vec2(noise(wp.xy * 0.9 + id * 40.0), noise(wp.zy * 0.9 + id * 40.0 + 9.0)) - 0.5) * 0.03; // verre jamais parfaitement plan
	vec3 r = reflect(view, normalize(wt * nrm.x + vec3(0.0, 1.0, 0.0) * nrm.y + wn * nrm.z));
	float t = 15.0 / max(dot(r, wn), 0.06);
	vec2 o = vec2(dot(wp + r * t, wt), wp.y + r.y * t);
	float roof = 12.0 + 6.0 * hash(vec2(floor(o.x / 13.0), 3.0));
	float hit = 1.0 - smoothstep(roof - 0.2, roof + 0.2, o.y);
	vec3 front = vec3(0.46, 0.43, 0.37) * (0.8 + 0.3 * hash(vec2(floor(o.x / 13.0), 8.0)));
	vec2 w = abs(fract(o / vec2(2.6, 3.1)) - vec2(0.5, 0.45));
	front = mix(front, vec3(0.05), step(w.x, 0.21) * step(w.y, 0.33));
	front = o.y < 0.0 ? vec3(0.16) : front;
	float fresnel = 0.10 + 0.9 * pow(1.0 - clamp(-dot(view, wn), 0.0, 1.0), 4.0);
	col += front * hit * fresnel * 0.8;
	spec = mix(1.0, 0.12, hit);
}
