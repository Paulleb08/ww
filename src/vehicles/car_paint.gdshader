// Carrosserie : peinture vernie (clearcoat) un peu encrassée vers le bas, vitres sombres très
// réfléchissantes, plastiques noirs (pare-chocs, bas de caisse). Masques dans la couleur de sommet :
// R = vitre, G = plastique.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float wetness;

uniform vec3 paint : source_color = vec3(0.42, 0.44, 0.47);

varying vec3 lpos;
varying vec3 lnorm;

void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
}

void fragment() {
	float glass = COLOR.r;
	float trim = COLOR.g;
	float grime = smoothstep(0.1, -0.35, lpos.y) * (0.5 + 0.5 * noise(lpos.xz * 3.0 + lpos.y * 5.0));
	vec3 col = paint * (1.0 - 0.45 * grime);
	float rough = mix(0.28, 0.7, grime);
	float metal = 0.5;
	// Joints de portières et de capot (repères en z du véhicule, carrosserie centrée à y = 0.62).
	float seam = 0.0;
	if (abs(lnorm.x) > 0.6 && lpos.y > -0.24 && lpos.y < 0.3) {
		for (int i = 0; i < 3; i++) {
			float z = i == 0 ? 1.07 : (i == 1 ? -0.05 : -1.12);
			seam = max(seam, 1.0 - smoothstep(0.004, 0.012, abs(lpos.z - z)));
		}
	}
	if (lnorm.y > 0.6 && abs(lpos.z - 1.24) < 0.01) {
		seam = 1.0; // ligne du capot
	}
	col *= 1.0 - 0.75 * seam;
	if (trim > 0.5) {
		col = vec3(0.035);
		rough = 0.65;
		metal = 0.0;
	}
	if (glass > 0.5) {
		col = vec3(0.015, 0.02, 0.025);
		rough = 0.04;
		metal = 0.0;
		SPECULAR = 0.9;
	}
	ALBEDO = col;
	ROUGHNESS = mix(rough, rough * 0.35, wetness);
	METALLIC = metal;
	CLEARCOAT = (glass > 0.5 || trim > 0.5) ? 0.0 : 1.0;
	CLEARCOAT_ROUGHNESS = 0.08;
}
