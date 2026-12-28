// Ciel : diffusion atmosphérique (dégradé, bande dorée côté soleil, halo), disque du soleil ou de la lune, étoiles, et
// nuages volumétriques parcourus par pas dans une couche de 1,3 à 2,6 km, éclairés par le soleil, au quart de la résolution.
shader_type sky;
render_mode use_quarter_res_pass, disable_fog; // la brume du moteur teinterait aussi la passe des nuages
#include "res://src/world/shaders/common_noise.gdshaderinc"

uniform vec3 top_color : source_color = vec3(0.33, 0.43, 0.58);
uniform vec3 horizon_color : source_color = vec3(0.68, 0.68, 0.66);
uniform vec3 ground_color : source_color = vec3(0.3, 0.28, 0.25);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.95, 0.86);
uniform vec3 cloud_shadow : source_color = vec3(0.45, 0.45, 0.48);
uniform float coverage = 0.45;
uniform float night = 0.0;
uniform float dusk = 0.0;
uniform float time = 0.0;
uniform float mist = 0.0; // pluie : le bas du ciel se fond dans la brume

const float LOW = 1.3; // km
const float HIGH = 2.6;
const int STEPS = 20;

float noise3(vec3 p) {
	float z = floor(p.z);
	return mix(noise(p.xy + z * vec2(37.0, 17.0)), noise(p.xy + (z + 1.0) * vec2(37.0, 17.0)), smoothstep(0.0, 1.0, p.z - z));
}

float density(vec3 p, bool fine) {
	float k = (p.y - LOW) / (HIGH - LOW);
	if (k < 0.0 || k > 1.0) {
		return 0.0;
	}
	vec3 q = p.xzy * vec3(0.55, 0.55, 0.8) + vec3(time * 0.004, time * 0.0015, 0.0);
	float n = noise3(q) * 0.55 + noise3(q * 2.3 + 5.0) * 0.27;
	n += fine ? noise3(q * 5.1 + 9.0) * 0.12 + noise3(q * 11.7 + 3.0) * 0.06 : 0.09;
	float shape = smoothstep(0.0, 0.12, k) * smoothstep(1.0, 0.35, k); // base plate, sommet bourgeonnant
	return max(n * mix(0.75, 1.0, shape) * shape - mix(0.66, 0.20, coverage), 0.0) * 17.0;
}

// Couleur (prémultipliée) et opacité des nuages dans la direction d.
vec4 clouds(vec3 d, vec3 sun, vec3 sun_color, float jitter) {
	float from = LOW / d.y;
	float len = min((HIGH - LOW) / d.y, 7.0);
	float dt = len / float(STEPS);
	float through = 1.0;
	vec3 sum = vec3(0.0);
	float c = dot(d, sun);
	float phase = 0.55 + 0.9 * pow(max(c, 0.0), 3.0) + 2.6 * pow(max(c, 0.0), 24.0); // liseré lumineux à contre-jour
	for (int i = 0; i < STEPS && through > 0.03; i++) {
		vec3 p = d * (from + (float(i) + jitter) * dt);
		float rho = density(p, true);
		if (rho > 0.0) {
			float shade = density(p + sun * 0.12, false) * 0.12 + density(p + sun * 0.36, false) * 0.24 + density(p + sun * 0.8, false) * 0.4;
			float k = (p.y - LOW) / (HIGH - LOW);
			vec3 lit = sun_color * phase * (exp(-shade * 1.5) * 1.05 + exp(-shade * 0.3) * 0.15) + cloud_shadow * mix(0.42, 0.95, k);
			float cut = exp(-rho * dt * 2.6);
			sum += through * (1.0 - cut) * lit;
			through *= cut;
		}
	}
	float near = exp(-from * 0.07); // les plus lointains se perdent dans la brume
	return vec4(sum, 1.0 - through) * near * smoothstep(0.02, 0.09, d.y);
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	if (AT_QUARTER_RES_PASS) {
		vec4 c = h > 0.02 ? clouds(d, sun, cloud_light * mix(1.0, 0.07, night), hash(FRAGCOORD.xy)) : vec4(0.0);
		COLOR = c.rgb;
		ALPHA = c.a;
	} else {
		float sd = dot(d, sun);
		vec3 col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.48));
		if (h < 0.0) {
			col = mix(horizon_color, ground_color, clamp(-h * 4.0, 0.0, 1.0));
		}
		if (LIGHT0_ENABLED) {
			vec3 lc = LIGHT0_COLOR * LIGHT0_ENERGY;
			float clear = 1.0 - coverage * 0.7;
			float low = exp(-max(h, 0.0) * 5.0); // air épais au ras de l'horizon
			float side = 0.5 + 0.5 * sd;
			col = mix(col, vec3(1.0, 0.36, 0.10) * 1.1, dusk * low * side * side * side * 0.75);
			col = mix(col, vec3(0.62, 0.34, 0.42), dusk * low * (1.0 - side) * 0.35); // ceinture rose à l'opposé
			col += lc * pow(max(sd, 0.0), 8.0) * 0.16 * clear;
			col += lc * pow(max(sd, 0.0), 90.0) * 0.5 * clear;
			col += lc * smoothstep(0.9993, 0.9997, sd) * (night > 0.5 ? 1.5 : 12.0) * (1.0 - coverage);
		}
		if (h > 0.0 && night > 0.05) {
			vec2 sp = d.xz / (d.y + 0.3) * 600.0;
			float star = step(0.997, hash(floor(sp))) * smoothstep(0.35, 0.05, length(fract(sp) - 0.5)) * smoothstep(0.0, 0.3, h);
			col += vec3(star) * night * (1.0 - coverage) * 0.9;
		}
		vec4 c = QUARTER_RES_COLOR;
		if (c.a > 0.0 && h > 0.0) { // bords effilochés en pleine résolution
			vec2 uv = d.xz / (h + 0.05) * 5.0 + vec2(time * 0.012, time * 0.004);
			float wisp = noise(uv) * 0.5 + noise(uv * 2.7 + 3.0) * 0.3 + noise(uv * 6.9 + 8.0) * 0.2;
			float keep = smoothstep(wisp * 0.75, wisp * 0.75 + 0.35, c.a);
			c = vec4(c.rgb * (0.86 + 0.28 * wisp), c.a) * mix(1.0, keep, smoothstep(0.03, 0.15, h));
		}
		COLOR = mix(col * (1.0 - c.a) + c.rgb, horizon_color, mist * exp(-max(h, 0.0) * 5.0));
		COLOR += vec3(1.0, 0.66, 0.38) * night * (0.02 + 0.20 * mist) * exp(-max(h, 0.0) * 5.5); // halo de la ville, fort dans l'air humide
	}
}
