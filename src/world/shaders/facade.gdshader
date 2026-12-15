// Façades procédurales : pierre de taille en assises, travées réparties sur la largeur réelle,
// rez-de-chaussée commerçant, balcons filants (Haussmann), corniches, fenêtres à la française
// (encadrement, meneau, ombre du linteau, rideaux), appuis et coulures, patine, fenêtres éclairées la nuit.
// Conçu pour une BoxMesh unité mise à l'échelle (MultiMesh ou MeshInstance) ;
// INSTANCE_CUSTOM = teinte (rgb) + graine (a) par bâtiment.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float night;
global uniform float wetness;

uniform vec3 stone : source_color = vec3(0.78, 0.72, 0.6);
uniform vec3 roof : source_color = vec3(0.32, 0.33, 0.36);
uniform vec3 glass : source_color = vec3(0.07, 0.09, 0.11);
uniform vec3 trim : source_color = vec3(0.08, 0.08, 0.09);
uniform float floor_h = 3.1;
uniform float ground_h = 4.2;
uniform float bay = 2.6;
uniform float window_w = 0.45;
uniform float window_h = 0.58;
uniform float lit_ratio = 0.35;
uniform bool balconies = false;
uniform bool shopfronts = true;

varying flat vec3 size; // flat : constantes par instance, sans bruit d'interpolation (amplifié par hash)
varying vec3 lpos;
varying vec3 lnorm;
varying flat vec3 tint;
varying flat float seed;

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lpos = (VERTEX + 0.5) * size;
	lnorm = NORMAL;
	tint = INSTANCE_CUSTOM.a > 0.0 ? INSTANCE_CUSTOM.rgb : vec3(1.0);
	seed = INSTANCE_CUSTOM.a;
}

void fragment() {
	vec3 col = stone * tint;
	float rough = 0.85;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
	float up = 0.6;
	if (lnorm.y > 0.5) {
		col = roof;
		rough = 0.6;
		up = 1.0;
	} else if (lnorm.y > -0.5) {
		bool side_x = abs(lnorm.x) > 0.5;
		float width = side_x ? size.z : size.x;
		float u = side_x ? lpos.z : lpos.x;
		float bw = width / max(floor(width / bay), 1.0);
		float cu = fract(u / bw);
		float ci = floor(u / bw) + (side_x ? 50.0 : 0.0) * sign(lnorm.x + lnorm.z);
		float y = lpos.y;
		col *= 0.93 + 0.07 * step(0.06, fract(y / 0.5));
		col *= 0.94 + 0.12 * noise(vec2(u, y) * 0.7 + seed * 40.0);
		col *= 0.82 + 0.18 * noise(vec2(u * 0.08, y * 0.05) + seed * 17.0); // patine à grande échelle
		col *= mix(0.72, 1.0, smoothstep(0.0, 1.4, y)); // salissure au pied du mur
		if (y < ground_h) {
			if (shopfronts && cu > 0.08 && cu < 0.92 && y > 0.3 && y < ground_h - 0.7) {
				col = glass;
				rough = 0.18;
				metal = 0.25;
				float shop = hash(vec2(ci, seed * 91.0));
				float depth = mix(0.55, 1.0, smoothstep(0.3, ground_h - 0.7, y)) * (0.85 + 0.15 * step(0.12, abs(cu - 0.5))); // plafonnier, montant central
				emit = mix(vec3(1.0, 0.72, 0.45), vec3(0.85, 0.9, 1.0), step(0.75, fract(shop * 9.0))) * step(0.35, shop) * night * (0.25 + 0.3 * fract(shop * 5.0)) * depth;
			} else {
				col *= 0.82;
			}
		} else {
			float fy = (y - ground_h) / floor_h;
			float fi = floor(fy);
			float cv = fract(fy);
			if (fi < floor((size.y - ground_h) / floor_h)) {
				vec2 wl = vec2((cu - 0.5) / (window_w * 0.5), (cv - 0.45) / (window_h * 0.5));
				float r = hash(vec2(ci + seed * 13.0, fi + seed * 7.0));
				if (abs(wl.x) < 1.0 && abs(wl.y) < 1.0) {
					bool frame = max(abs(wl.x), abs(wl.y)) > 0.9 || abs(wl.x) < 0.045 || abs(wl.y - 0.25) < 0.035;
					if (frame) {
						col = mix(vec3(0.82, 0.8, 0.74), trim * 2.0, step(0.7, hash(vec2(seed, 3.0)))); // menuiserie
						rough = 0.55;
					} else {
						float curtain = step(0.55, r) * step(wl.y, 1.0 - fract(r * 7.0) * 1.2);
						col = mix(glass, vec3(0.42, 0.36, 0.28) * (0.6 + 0.6 * fract(r * 13.0)), curtain * 0.8);
						col *= mix(0.45, 1.0, smoothstep(0.95, 0.45, wl.y)); // ombre du linteau
						rough = mix(0.06, 0.5, curtain);
						metal = 0.0;
						float lit = step(1.0 - lit_ratio, r);
						emit = vec3(1.0, 0.72, 0.42) * lit * night * mix(0.7, 0.45, curtain);
					}
				} else if (abs(wl.x) < 1.25 && wl.y < -1.0 && wl.y > -1.22) {
					col *= 1.15; // appui de fenêtre
				} else if (abs(wl.x) < 0.9 && wl.y < -1.22) {
					col *= 1.0 - 0.14 * smoothstep(-3.5, -1.22, wl.y) * noise(vec2(u * 9.0, y)); // coulures sous l'appui
				} else if (balconies && (fi == 1.0 || fi == 4.0) && cv < 0.12) {
					col = trim;
					metal = 0.4;
				} else if (cv > 0.94) {
					col *= 1.12;
				}
			}
		}
	}
	float w = wetness * up;
	ALBEDO = col * (1.0 - 0.3 * w);
	ROUGHNESS = mix(rough, rough * 0.4, w);
	METALLIC = metal;
	EMISSION = emit;
}
