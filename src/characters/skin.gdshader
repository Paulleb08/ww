// Peau : photo et son relief, lumière qui déborde dans l'ombre, barbe et cheveux ras peints (couleur de sommet : R cuir chevelu, G barbe, B creux).
shader_type spatial;
render_mode diffuse_lambert_wrap;

global uniform float wetness;

uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 hair : source_color = vec3(0.05, 0.035, 0.025);
uniform vec3 tone : source_color = vec3(1.0); // carnation, relative à la photo
uniform float beard = 0.0;
uniform float shaved = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Poils courts : un trait par case, de place et de sens variables.
float stubble(vec2 p) {
	vec2 c = floor(p);
	vec2 f = p - c - 0.5 - 0.5 * (vec2(hash(c), hash(c + 7.1)) - 0.5);
	float a = 1.2 * (hash(c + 3.3) - 0.5);
	f = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * f;
	return (1.0 - smoothstep(0.08, 0.30, length(f * vec2(0.45, 1.0)))) * step(0.15, hash(c + 5.7));
}

void fragment() {
	vec3 col = texture(tex_c, UV).rgb;
	float lum = dot(col, vec3(0.3, 0.6, 0.1));
	col = max(mix(vec3(lum), col, 0.92), 0.0) * mix(1.35, 0.62, smoothstep(0.05, 0.4, lum)); // photos claires trop éclairées, foncées bouchées
	col *= tone;
	float far = clamp(fwidth(UV.x) * 700.0, 0.0, 1.0); // de loin, la moyenne du semis
	float dots = mix(max(stubble(UV * 1100.0), stubble(UV * 1100.0 * mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) + 31.0)), 0.45, far);
	float hairy = max(COLOR.g * beard, COLOR.r * shaved);
	col = mix(col, hair, clamp(hairy * (0.24 + 0.62 * dots), 0.0, 0.95));
	float ao = COLOR.b;
	col *= mix(vec3(0.38, 0.29, 0.25), vec3(1.0), ao); // la lumière qui sort des creux est rouge
	ALBEDO = col;
	NORMAL_MAP = texture(tex_n, UV).xyz;
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = mix(mix(mix(0.62, 0.50, smoothstep(0.5, 1.0, ao)), 0.8, hairy), 0.22, wetness * 0.6);
	SPECULAR = 0.36 * ao;
	AO = ao;
	AO_LIGHT_AFFECT = 0.45;
	BACKLIGHT = vec3(0.05, 0.015, 0.008) * (1.0 - hairy);
}
