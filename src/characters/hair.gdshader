// Mèches : cartes découpées, reteintes vers `tint`, reflet étiré le long du cheveu, racines sombres.
shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;

uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 mean = vec3(0.2);
uniform vec3 tint : source_color = vec3(0.1, 0.07, 0.05);
uniform float cut = 0.35;

void fragment() {
	vec4 t = texture(tex_c, UV);
	const vec3 LUM = vec3(0.21, 0.72, 0.07);
	float strand = clamp(dot(t.rgb, LUM) / max(dot(mean, LUM), 0.01), 0.3, 2.2);
	float ao = COLOR.b;
	ALBEDO = tint * mix(strand, 1.0, 0.25) * mix(0.35, 1.0, ao);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	ALPHA_ANTIALIASING_EDGE = 0.6;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(tex_c, 0));
	NORMAL = normalize(NORMAL + 0.2 * TANGENT * (min(strand, 1.5) - 1.0)); // chaque mèche accroche la lumière à sa façon
	ROUGHNESS = 0.58;
	SPECULAR = 0.22 * ao;
	ANISOTROPY = 0.7;
	AO = ao;
	AO_LIGHT_AFFECT = 0.5;
	BACKLIGHT = tint * 0.35;
}
