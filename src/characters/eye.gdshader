// Œil : blanc cassé, ombre des paupières et reflet de la cornée.
shader_type spatial;

uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic;

void fragment() {
	vec3 col = texture(tex_c, UV).rgb;
	float lum = dot(col, vec3(0.3, 0.6, 0.1));
	col = mix(vec3(lum), col, 0.7) * mix(vec3(1.15), vec3(0.72, 0.67, 0.63), smoothstep(0.25, 0.6, lum));
	float ao = COLOR.b;
	ALBEDO = col * mix(vec3(0.16, 0.10, 0.08), vec3(1.0), smoothstep(0.05, 0.55, ao));
	ROUGHNESS = 0.08;
	SPECULAR = 0.55 * ao;
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
}
