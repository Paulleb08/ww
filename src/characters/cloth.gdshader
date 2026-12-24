// Vêtement : photo du tissu, reteinte par personnage (`dye`) en gardant plis et motifs.
shader_type spatial;
render_mode cull_disabled;

global uniform float wetness;

uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 mean = vec3(0.3); // couleur moyenne (linéaire) de la photo
uniform vec3 tint = vec3(0.3); // linéaire
uniform float dye = 0.0;
uniform float gloss = 0.0;

void fragment() {
	vec3 col = texture(tex_c, UV).rgb;
	const vec3 LUM = vec3(0.21, 0.72, 0.07);
	col = mix(col, tint * min((dot(col, LUM) + 0.015) / (dot(mean, LUM) + 0.015), 2.0), dye);
	ALBEDO = col * mix(1.0, 0.6, wetness);
	NORMAL_MAP = texture(tex_n, UV).xyz;
	ROUGHNESS = mix(mix(0.88, 0.45, gloss), 0.35, wetness * 0.7);
	SPECULAR = 0.3;
	RIM = 0.12 * (1.0 - gloss);
	RIM_TINT = 0.7;
}
