// Tête de lampadaire : s'allume avec la nuit (paramètre global).
shader_type spatial;

global uniform float night;

uniform vec3 color : source_color = vec3(1.0, 0.74, 0.45);
uniform float energy = 6.0;
uniform float day = 0.0; // enseignes : couleur visible en plein jour

void fragment() {
	ALBEDO = mix(vec3(0.15), color, day);
	ROUGHNESS = 0.4;
	EMISSION = color * energy * smoothstep(0.35, 0.6, night);
}
