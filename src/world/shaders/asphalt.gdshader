// Bitume texturé (granulats, fissures, reprises, plaques d'égout), marquages usés (grille urbaine ou bande d'autoroute), flaques et rides de pluie.
// Les faces verticales (bords de quai) sont rendues en moellons.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float wetness;

uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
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
	vec2 bump = vec2(0.0);
	float ao = 1.0;
	if (wnormal.y < 0.5) {
		vec2 q = vec2(p.x + p.y, -wpos.y) / 4.0;
		ALBEDO = texture(wall_c, q).rgb * wall_color * 1.3 * mix(0.45, 1.0, smoothstep(-2.2, 0.0, wpos.y)) * (1.0 - 0.3 * wetness);
		ROUGHNESS = mix(0.9, 0.5, wetness);
	} else {
		// Deux échelles tournées l'une par rapport à l'autre : la tuile de 6 m ne se répète pas à l'œil.
		vec2 u1 = p / 6.0;
		vec2 u2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 17.0;
		vec4 n1 = texture(tex_n, u1);
		vec4 n2 = texture(tex_n, u2);
		float m = smoothstep(0.35, 0.65, noise(p * 0.05));
		vec3 col = mix(texture(tex_c, u1).rgb, texture(tex_c, u2 * 2.6).rgb, m) * (0.62 + 0.55 * noise(p * 0.07) + 0.25 * noise(p * 0.6)) * 1.9;
		vec4 n = mix(n1, texture(tex_n, u2 * 2.6), m);
		bump = (n.rg * 2.0 - 1.0) * 0.4;
		ao = n.b;
		float rough = n.a;
		float paint = 0.0;
		float wheel = 0.0;
		vec2 cell = floor(p / 23.0);
		vec2 lp = (fract(p / 23.0) - 0.5) * 23.0 + (vec2(hash(cell), hash(cell + 7.0)) - 0.5) * 14.0;
		if (hash(cell + 3.0) > 0.45 && abs(lp.x) < 1.6 && abs(lp.y) < 1.1 + hash(cell) * 2.0) { // reprise de tranchée
			col *= 0.62;
			float edge = min(1.6 - abs(lp.x), 1.1 + hash(cell) * 2.0 - abs(lp.y));
			col *= mix(0.35, 1.0, smoothstep(0.0, 0.05, edge));
		}
		if (grid_markings && p.x > grid_rect.x && p.y > grid_rect.y && p.x < grid_rect.z && p.y < grid_rect.w) {
			vec2 c = mod(p - grid_rect.xy, pitch);
			bool along_x = c.y < street;
			bool along_z = c.x < street;
			if (along_x && !along_z) {
				paint = dashed(p.x, c.y - street * 0.5, 0.08, 6.0, 0.5);
				if ((c.x > street + 0.5 && c.x < street + 3.5) || (c.x > pitch - 3.5 && c.x < pitch - 0.5)) {
					paint = max(paint, zebra(c.y, street));
				}
				wheel = abs(abs(c.y - street * 0.5) - street * 0.25);
				paint = max(paint, step(abs(min(c.y, street - c.y) - 2.15), 0.05) * step(street, 100.0) * step(11.9, street) * step(0.4, fract(p.x / 1.2)));
			} else if (along_z && !along_x) {
				paint = dashed(p.y, c.x - street * 0.5, 0.08, 6.0, 0.5);
				if ((c.y > street + 0.5 && c.y < street + 3.5) || (c.y > pitch - 3.5 && c.y < pitch - 0.5)) {
					paint = max(paint, zebra(c.x, street));
				}
				wheel = abs(abs(c.x - street * 0.5) - street * 0.25);
				paint = max(paint, step(abs(min(c.x, street - c.x) - 2.15), 0.05) * step(11.9, street) * step(0.4, fract(p.y / 1.2)));
			} else {
				wheel = 9.0;
			}
			float gutter = min(min(c.x, street - c.x) + (along_x ? 99.0 : 0.0), min(c.y, street - c.y) + (along_z ? 99.0 : 0.0));
			col *= mix(0.55, 1.0, smoothstep(0.0, 0.55, abs(gutter))); // caniveau encrassé
			// Plaque d'égout : une par tronçon.
			vec2 mc = (along_x ? vec2(c.x - pitch * 0.55, c.y - street * 0.36) : vec2(c.x - street * 0.62, c.y - pitch * 0.47));
			float r = length(mc);
			if (r < 0.40) {
				vec2 g = abs(fract(mc * 14.0) - 0.5);
				float stud = smoothstep(0.30, 0.22, max(g.x, g.y)) * step(r, 0.31);
				col = vec3(0.10, 0.095, 0.09) * (0.55 + 0.7 * stud) * (r > 0.33 && r < 0.35 ? 0.25 : 1.0);
				rough = 0.45;
				paint = 0.0;
			}
		} else {
			wheel = 9.0;
		}
		if (strip_markings) {
			float along = UV.y * strip_length;
			float across = (UV.x - 0.5) * strip_width;
			float edge = strip_width * 0.5 - 1.0;
			paint = step(abs(abs(across) - edge), 0.12);
			paint = max(paint, dashed(along, abs(across) - edge * 0.5, 0.08, 13.0, 0.25));
			wheel = abs(abs(abs(across) - edge * 0.5) - 1.9);
		}
		float track = smoothstep(0.35, 0.0, abs(wheel - 0.75)); // bandes de roulement polies
		col *= 1.0 - 0.22 * track;
		rough -= 0.10 * track;
		float worn = smoothstep(0.28, 0.62, noise(p * 1.9) * 0.5 + noise(p * 9.0) * 0.5 + 0.12 - 0.25 * track) * (0.6 + 0.4 * ao);
		puddle = wetness * smoothstep(0.6, 0.72, noise(p * 0.12) * 0.7 + noise(p * 0.5) * 0.3 + wetness * 0.12);
		col = mix(col, vec3(0.66, 0.65, 0.61), paint * worn * 0.9);
		ALBEDO = col * (1.0 - 0.5 * wetness);
		ROUGHNESS = mix(mix(rough, 0.30, wetness), 0.02, puddle);
	}
	SPECULAR = mix(0.28, 0.5, puddle);
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	vec2 ripple = vec2(noise(p * 3.0 + TIME * 2.0), noise(p * 3.0 - TIME * 1.7)) - 0.5;
	bump = bump * (1.0 - puddle) + ripple * 0.12 * puddle;
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(bump.x, 0.0, bump.y));
}
