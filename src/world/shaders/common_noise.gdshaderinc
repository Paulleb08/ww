// Bruit procédural partagé (aucune texture externe).
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Normale arrondie à 9° près : sur une surface courbe, la projection garde ainsi son échelle loin de l'origine.
vec3 facet(vec3 n) {
	float a = round(atan(n.x, n.z) / 0.15708) * 0.15708;
	float e = round(asin(clamp(n.y, -1.0, 1.0)) / 0.15708) * 0.15708;
	return vec3(sin(a) * cos(e), sin(e), cos(a) * cos(e));
}
