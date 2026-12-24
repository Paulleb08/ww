// Peau : photo de peau, barbe et cheveux ras peints (couleur de sommet : R cuir chevelu, G barbe).
shader_type spatial;

global uniform float wetness;

uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 hair : source_color = vec3(0.05, 0.035, 0.025);
uniform float beard = 0.0;
uniform float shaved = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 col = texture(tex_c, UV).rgb;
	col = max(mix(vec3(dot(col, vec3(0.3, 0.6, 0.1))), col, 1.25), 0.0) * 0.72; // photo prise très éclairée
	float far = clamp(fwidth(UV.x) * 700.0, 0.0, 1.0); // de loin, la moyenne du semis
	float stubble = mix(smoothstep(0.25, 0.8, hash(floor(UV * 1400.0))), 0.5, far);
	float hairy = max(COLOR.g * beard, COLOR.r * shaved);
	col = mix(col, hair, clamp(hairy * (0.35 + 0.75 * stubble), 0.0, 0.94));
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.5, 0.8, hairy), 0.25, wetness * 0.6);
	SPECULAR = 0.35;
}
