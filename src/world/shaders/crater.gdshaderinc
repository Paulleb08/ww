// Traces des huit dernières explosions (World.explode) : xyz = centre dans le monde, w = rayon arraché.
global uniform mat4 crater_a;
global uniform mat4 crater_b;

// x : suie (0 à 1), y : distance au bord de la brèche en mètres (positive à l'intérieur).
vec2 crater(vec3 p) {
	vec2 r = vec2(0.0, -9.0);
	for (int i = 0; i < 8; i++) {
		vec4 c = i < 4 ? crater_a[i] : crater_b[i - 4];
		float d = distance(p, c.xyz);
		if (c.w <= 0.0 || d > c.w * 3.0) {
			continue;
		}
		vec2 q = vec2(p.x + p.z, p.y + (p.x - p.z) * 0.3);
		float ragged = c.w * (0.62 + 0.5 * noise(q * 1.1) + 0.22 * noise(q * 3.7) + 0.08 * noise(q * 13.0));
		r.x = max(r.x, (1.0 - smoothstep(c.w * 0.7, c.w * 2.7, d)) * (0.75 + 0.25 * noise(q * 1.9)));
		r.y = max(r.y, ragged - d);
	}
	return r;
}
