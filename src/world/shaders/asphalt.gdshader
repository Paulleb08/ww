// Bitume PBR : grain, marquages (grille urbaine ou bande d'autoroute), flaques et rides de pluie.
// Les faces verticales (bords de quai) sont rendues en moellons.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float wetness;

uniform vec3 base_color : source_color = vec3(0.13, 0.13, 0.135);
uniform vec3 wall_color : source_color = vec3(0.47, 0.45, 0.41);
uniform bool grid_markings = false;
uniform vec4 grid_rect = vec4(0.0); // xmin, zmin, xmax, zmax en coordonnées monde
uniform float pitch = 70.0;
uniform float street = 12.0;
uniform bool strip_markings = false; // autoroute : UV.x en travers, UV.y le long
uniform float strip_length = 100.0;
uniform float strip_width = 18.0;

varying vec3 wpos;
varying vec3 wnormal;

float dashed(float along, float across, float half_w, float period, float duty) {
	return step(abs(across), half_w) * step(fract(along / period), duty);
}

float zebra(float across, float street_w) {
	return step(0.5, fract(across)) * step(1.0, across) * step(across, street_w - 1.0);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = wpos.xz;
	float puddle = 0.0;
	if (wnormal.y < 0.5) {
		float course = step(0.06, fract(wpos.y / 0.6));
		ALBEDO = wall_color * (0.85 + 0.15 * noise(p * 0.5 + wpos.y)) * (0.88 + 0.12 * course) * (1.0 - 0.3 * wetness);
		ROUGHNESS = mix(0.9, 0.5, wetness);
	} else {
		float n = noise(p * 0.35) * 0.6 + noise(p * 2.7) * 0.4;
		vec3 col = base_color * (0.8 + 0.4 * n);
		float paint = 0.0;
		if (grid_markings && p.x > grid_rect.x && p.y > grid_rect.y && p.x < grid_rect.z && p.y < grid_rect.w) {
			vec2 c = mod(p - grid_rect.xy, pitch);
			bool along_x = c.y < street;
			bool along_z = c.x < street;
			if (along_x && !along_z) {
				paint = dashed(p.x, c.y - street * 0.5, 0.08, 6.0, 0.5);
				if ((c.x > street + 0.5 && c.x < street + 3.5) || (c.x > pitch - 3.5 && c.x < pitch - 0.5)) {
					paint = max(paint, zebra(c.y, street));
				}
			} else if (along_z && !along_x) {
				paint = dashed(p.y, c.x - street * 0.5, 0.08, 6.0, 0.5);
				if ((c.y > street + 0.5 && c.y < street + 3.5) || (c.y > pitch - 3.5 && c.y < pitch - 0.5)) {
					paint = max(paint, zebra(c.x, street));
				}
			}
		}
		if (strip_markings) {
			float along = UV.y * strip_length;
			float across = (UV.x - 0.5) * strip_width;
			float edge = strip_width * 0.5 - 1.0;
			paint = step(abs(abs(across) - edge), 0.12);
			paint = max(paint, dashed(along, abs(across) - edge * 0.5, 0.08, 13.0, 0.25));
		}
		puddle = wetness * smoothstep(0.6, 0.72, noise(p * 0.12) * 0.7 + noise(p * 0.5) * 0.3 + wetness * 0.12);
		col = mix(col, vec3(0.9, 0.9, 0.86), paint * 0.85);
		ALBEDO = col * (1.0 - 0.45 * wetness);
		ROUGHNESS = mix(mix(0.92, 0.32, wetness), 0.02, puddle);
	}
	SPECULAR = 0.5;
	vec2 ripple = vec2(noise(p * 3.0 + TIME * 2.0), noise(p * 3.0 - TIME * 1.7)) - 0.5;
	NORMAL_MAP = vec3(0.5 + ripple * 0.35 * puddle, 1.0);
}
