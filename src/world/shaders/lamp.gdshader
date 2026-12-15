// Tête de lampadaire : s'allume avec la nuit (paramètre global).
shader_type spatial;

global uniform float night;

uniform vec3 color : source_color = vec3(1.0, 0.74, 0.45);
uniform float energy = 6.0;

void fragment() {
	ALBEDO = vec3(0.15);
	ROUGHNESS = 0.4;
	EMISSION = color * energy * smoothstep(0.35, 0.6, night);
}
