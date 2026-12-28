// Fer puddlé brun Tour Eiffel : plus clair vers le haut, embrasement doré et scintillement la nuit.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float night;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float up = clamp(wpos.y / 300.0, 0.0, 1.0);
	vec3 paint = mix(vec3(0.20, 0.135, 0.085), vec3(0.27, 0.19, 0.125), up) * (0.85 + 0.3 * noise(wpos.xz * 0.6 + wpos.y * 0.4));
	ALBEDO = paint;
	METALLIC = 0.25;
	ROUGHNESS = 0.6;
	vec3 c = floor(wpos / 2.2);
	float spark = step(0.992, fract(sin(dot(c, vec3(12.9, 78.2, 37.7))) * 43758.5 + floor(TIME * 9.0) * 0.137)) * step(fract(TIME / 60.0), 0.2);
	EMISSION = night * (vec3(1.0, 0.5, 0.13) * (0.16 + 0.5 * pow(noise(vec2(wpos.y * 0.09, wpos.x * 0.2 + wpos.z * 0.2)), 2.0)) * (0.55 + 0.45 * abs(wnorm.y)) + vec3(1.0, 0.95, 0.85) * spark * 9.0);
}
