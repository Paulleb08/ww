// Vêtement : photo du tissu, reteinte par personnage (`dye`) en gardant plis et motifs ; plis dans la carte de relief, trame de près.
shader_type spatial;
render_mode cull_disabled;

global uniform float wetness;

uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 mean = vec3(0.3); // couleur moyenne (linéaire) de la photo
uniform vec3 tint = vec3(0.3); // linéaire
uniform float dye = 0.0;
uniform float gloss = 0.0;
uniform float metres = 1.0; // taille réelle d'une unité d'uv

void fragment() {
	vec3 col = texture(tex_c, UV).rgb;
	const vec3 LUM = vec3(0.21, 0.72, 0.07);
	col = mix(col, tint * min((dot(col, LUM) + 0.015) / (dot(mean, LUM) + 0.015), 2.0), dye);
	vec2 w = UV * metres / 0.0011; // trame sergée au millimètre
	float near = clamp(1.6 - max(fwidth(w.x), fwidth(w.y)) * 1.6, 0.0, 1.0) * (1.0 - gloss);
	float weave = sin((w.x + w.y) * 3.1416) * sin(w.x * 6.2832);
	float ao = COLOR.b;
	ALBEDO = col * (1.0 + 0.16 * weave * near) * mix(1.0, 0.6, wetness) * mix(0.45, 1.0, ao);
	NORMAL_MAP = texture(tex_n, UV).xyz;
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = mix(mix(0.9, 0.42, gloss), 0.35, wetness * 0.7);
	SPECULAR = 0.25 * ao;
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	RIM = 0.10 * (1.0 - gloss);
	RIM_TINT = 0.7;
}
