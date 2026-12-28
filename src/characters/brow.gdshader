// Sourcils et cils : trop fins pour une découpe franche, donc fondus.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.1, 0.07, 0.05);

void fragment() {
	ALBEDO = tint * 0.8;
	ALPHA = smoothstep(0.03, 0.75, texture(tex_c, UV).a) * 0.88;
	ROUGHNESS = 0.8;
	SPECULAR = 0.1;
}
