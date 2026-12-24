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

