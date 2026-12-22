// Peau, cheveux et yeux. Couleur de sommet — peau : R occlusion, G lèvres (0-0,45) puis sourcils (> 0,6),
// B barbe ; yeux : R 0 = pupille, G = iris.
shader_type spatial;

global uniform float wetness;

uniform sampler2D tex_c : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.72, 0.55, 0.42);
uniform vec3 hair : source_color = vec3(0.05, 0.035, 0.025);
uniform float beard = 0.0;
uniform int mode = 0; // 0 peau, 1 cheveux, 2 œil

void fragment() {
	vec2 uv = UV * vec2(4.0, -4.0);
	if (mode == 0) {
		vec4 n = texture(tex_n, uv);
		vec3 col = tint * texture(tex_c, uv).rgb;
		float brow = smoothstep(0.55, 0.75, COLOR.g);
		float lips = clamp(COLOR.g / 0.45, 0.0, 1.0) * (1.0 - brow);
		col = mix(col, tint * vec3(0.80, 0.50, 0.47), lips * 0.7);
		col = mix(col, hair * 0.8, brow * 0.8);
		float stubble = 0.6 + 0.8 * fract(sin(dot(floor(UV * 900.0), vec2(12.9, 78.2))) * 43758.5);
		col = mix(col, hair, COLOR.b * beard * 0.42 * stubble);
		ALBEDO = col;
		ROUGHNESS = mix(clamp(n.a + 0.14, 0.52, 1.0), 0.42, lips * 0.7) * mix(1.0, 0.6, wetness);
		NORMAL = normalize(NORMAL + vec3((n.rg * 2.0 - 1.0) * 0.25, 0.0));
		AO = COLOR.r;
		AO_LIGHT_AFFECT = 0.7;
		SPECULAR = 0.28;
		SSS_STRENGTH = 0.25;
	} else if (mode == 1) {
		float strand = fract(sin(floor(UV.x * 1400.0 + UV.y * 60.0)) * 43758.5);
		ALBEDO = tint * mix(0.6, 1.35, strand) * mix(0.45, 1.0, COLOR.r);
		ROUGHNESS = mix(0.62, 0.35, wetness);
		ANISOTROPY = 0.6;
		SPECULAR = 0.22;
	} else {
		vec3 iris = tint * mix(0.7, 1.4, fract(UV.x * 700.0));
		ALBEDO = mix(vec3(0.72, 0.69, 0.66), iris, step(0.5, COLOR.g)) * step(0.5, COLOR.r);
		ROUGHNESS = 0.06;
		SPECULAR = 0.7;
	}
}
