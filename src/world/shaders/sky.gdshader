// Ciel procédural : dégradé zénith/horizon, disque et halo du soleil (ou de la lune), nuages en
// fbm qui dérivent et se densifient avec la couverture nuageuse, étoiles la nuit.
shader_type sky;
#include "res://src/world/shaders/common_noise.gdshaderinc"

uniform vec3 top_color : source_color = vec3(0.33, 0.43, 0.58);
uniform vec3 horizon_color : source_color = vec3(0.68, 0.68, 0.66);
uniform vec3 ground_color : source_color = vec3(0.3, 0.28, 0.25);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.95, 0.86);
uniform vec3 cloud_shadow : source_color = vec3(0.45, 0.45, 0.48);
uniform float coverage = 0.45;
uniform float night = 0.0;
uniform float time = 0.0;

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(13.1, 7.7);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.55));
	if (h < 0.0) {
		col = mix(horizon_color, ground_color, clamp(-h * 4.0, 0.0, 1.0));
	}
	// Soleil / lune : halo de diffusion et disque, teinte de la lumière directionnelle.
	if (LIGHT0_ENABLED) {
		float sd = dot(d, LIGHT0_DIRECTION);
		vec3 lc = LIGHT0_COLOR * LIGHT0_ENERGY;
		col += lc * pow(max(sd, 0.0), 8.0) * 0.25 * (1.0 - coverage * 0.7);
		col += lc * smoothstep(0.9993, 0.9997, sd) * (night > 0.5 ? 1.5 : 12.0) * (1.0 - coverage);
	}
	// Étoiles
	if (h > 0.0 && night > 0.05) {
		vec2 sp = d.xz / (d.y + 0.3) * 600.0;
		float star = step(0.997, hash(floor(sp))) * smoothstep(0.35, 0.05, length(fract(sp) - 0.5)) * smoothstep(0.0, 0.3, h);
		col += vec3(star) * night * (1.0 - coverage) * 0.9;
	}
	// Nuages projetés sur un plafond plat
	if (h > 0.01) {
		vec2 uv = d.xz / (h + 0.08) * 1.6 + vec2(time * 0.004, time * 0.0015);
		float n = fbm(uv);
		float c = smoothstep(1.0 - coverage - 0.15, 1.0 - coverage + 0.35, n);
		float shade = clamp((fbm(uv + vec2(0.06, 0.04)) - n) * 4.0 + 0.6, 0.0, 1.0);
		vec3 cc = mix(cloud_shadow, cloud_light, shade);
		if (LIGHT0_ENABLED) {
			cc += LIGHT0_COLOR * pow(max(dot(d, LIGHT0_DIRECTION), 0.0), 6.0) * 0.5 * (1.0 - night);
		}
		cc *= mix(1.0, 0.08, night);
		col = mix(col, cc, c * smoothstep(0.01, 0.15, h) * 0.95);
	}
	COLOR = col;
}
