// Bordé de tilleul de l'éléphant : planches étroites chevillées, bois patiné. Repère du modèle.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float wetness;

varying vec3 lpos;
varying vec3 lnorm;

void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
}

void fragment() {
	vec2 p = abs(lnorm.x) > 0.6 ? lpos.zy : (abs(lnorm.y) > 0.75 ? lpos.zx : lpos.xy);
	float row = floor(p.y / 0.24);
	float shift = fract(sin(row * 91.7) * 4375.5);
	vec2 f = vec2(fract(p.x / 2.6 + shift), fract(p.y / 0.24));
	float id = fract(sin(row * 12.9 + floor(p.x / 2.6 + shift) * 78.2) * 43758.5);
	float gap = 1.0 - smoothstep(0.02, 0.09, min(f.y, 1.0 - f.y)) * smoothstep(0.0, 0.012, min(f.x, 1.0 - f.x));
	float grain = noise(vec2(p.x * 2.2 + id * 40.0, p.y * 34.0)) * 0.6 + noise(vec2(p.x * 7.0, p.y * 90.0)) * 0.4;
	float peg = 1.0 - smoothstep(0.010, 0.016, length(vec2((min(f.x, 1.0 - f.x) - 0.03) * 2.6, (f.y - 0.5) * 0.24)) / 1.6);
	vec3 wood = mix(vec3(0.24, 0.125, 0.06), vec3(0.46, 0.28, 0.15), grain * 0.7 + id * 0.4);
	ALBEDO = mix(wood, vec3(0.04, 0.025, 0.015), max(gap, peg * 0.8)) * (1.0 - 0.35 * wetness);
	ROUGHNESS = mix(0.55 + 0.2 * grain, 0.25, wetness * 0.7);
}
