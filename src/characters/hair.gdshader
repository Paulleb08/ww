// Mèches, sourcils, cils : cartes découpées, reteintes vers `tint`.
shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;

uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 mean = vec3(0.2);
uniform vec3 tint : source_color = vec3(0.1, 0.07, 0.05);

uniform float cut = 0.35;

void fragment() {
	vec4 t = texture(tex_c, UV);
	const vec3 LUM = vec3(0.21, 0.72, 0.07);
	ALBEDO = tint * clamp(dot(t.rgb, LUM) / max(dot(mean, LUM), 0.01), 0.25, 2.2);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	ALPHA_ANTIALIASING_EDGE = 0.6;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(tex_c, 0));
	ROUGHNESS = 0.5;
	SPECULAR = 0.35;
	ANISOTROPY = 0.6;
}
