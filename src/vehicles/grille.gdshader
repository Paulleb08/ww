// Calandre et prise d'air : nid d'abeille noir à liseré chromé.
shader_type spatial;

void fragment() {
	vec2 g = UV * vec2(34.0, 7.0);
	g.x += step(1.0, mod(floor(g.y), 2.0)) * 0.5;
	vec2 f = abs(fract(g) - 0.5);
	float bar = smoothstep(0.34, 0.42, max(f.x, f.y));
	float rim = step(0.47, max(abs(UV.x - 0.5) * 1.02, abs(UV.y - 0.5) * 1.12));
	ALBEDO = mix(mix(vec3(0.004), vec3(0.05), bar), vec3(0.6), rim);
	METALLIC = rim;
	ROUGHNESS = mix(0.5, 0.15, rim);
}
