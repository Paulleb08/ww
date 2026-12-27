// Massifs à l'horizon (altitudes IGN) : calcaire ou granit, forêts sur les replats, neige en altitude, ravines, voile
// d'atmosphère qui bleuit avec la distance et dore face au soleil.
shader_type spatial;
render_mode fog_disabled;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform vec4 haze; // linéaire ; a : épaisseur de l'air, par kilomètre
global uniform vec4 haze_sun;
global uniform vec3 sun_way;

uniform sampler2D height : filter_linear_mipmap, repeat_disable;
uniform vec2 span; // emprise au sol, en mètres
uniform float rise = 0.8; // échelle verticale
uniform float snow = 100000.0; // altitude de la neige
uniform vec3 rock : source_color = vec3(0.62, 0.60, 0.56);
uniform vec3 wood : source_color = vec3(0.16, 0.20, 0.10);

varying vec3 wpos;

void vertex() {
	VERTEX.y = textureLod(height, UV, 0.0).r * rise;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float ground(vec2 uv, float lod) {
	return textureLod(height, uv, lod).r * rise;
}

void fragment() {
	vec2 e = vec2(1.0 / 512.0);
	vec2 step_m = span * e * 2.0;
	vec2 g = vec2(ground(UV + vec2(e.x, 0.0), 0.0) - ground(UV - vec2(e.x, 0.0), 0.0), ground(UV + vec2(0.0, e.y), 0.0) - ground(UV - vec2(0.0, e.y), 0.0)) / step_m;
	float h = ground(UV, 0.0);
	float steep = length(g);
	vec2 across = steep > 0.01 ? vec2(-g.y, g.x) / steep : vec2(1.0, 0.0);
	float fine = 1.0 - smoothstep(3000.0, 9000.0, length(VERTEX));
	float gully = 0.0; // érosion : ravines dans le sens de la pente, d'autant plus creusées qu'elle est raide
	float a = 0.5;
	float f = 0.012;
	for (int i = 0; i < 4; i++) {
		gully += a * (abs(noise(vec2(dot(wpos.xz, across) * f, h * f * 0.35 + float(i) * 7.0)) - 0.5) * 2.0);
		a *= 0.55;
		f *= 2.3;
	}
	g += across * (gully - 0.45) * steep * 2.2 * fine;
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	float hollow = clamp(0.5 + (h - ground(UV, 4.0)) / 90.0, 0.0, 1.0);
	float patchy = noise(wpos.xz * 0.012) * 0.6 + noise(wpos.xz * 0.05) * 0.4;
	float strata = 0.85 + 0.3 * noise(vec2(h * 0.09, patchy * 3.0));
	vec3 col = rock * strata * (0.65 + 0.7 * gully);
	float trees = smoothstep(0.75, 0.42, steep + (patchy - 0.5) * 0.7) * smoothstep(snow * 0.95, snow * 0.6, h);
	col = mix(col, wood * (0.6 + 0.8 * noise(wpos.xz * 0.11)), trees);
	col = mix(col, vec3(0.60, 0.64, 0.72), smoothstep(snow, snow * 1.25, h + (patchy - 0.5) * snow * 0.35) * smoothstep(1.5, 0.75, steep));
	float air = 1.0 - exp(-length(VERTEX) * haze.a * 0.001);
	float toward = pow(max(dot(normalize(wpos - CAMERA_POSITION_WORLD), sun_way), 0.0), 6.0);
	ALBEDO = col * (1.0 - air);
	EMISSION = mix(haze.rgb, haze_sun.rgb, toward * 0.7) * air;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1 * (1.0 - air);
	AO = mix(0.25, 1.0, hollow) * (1.0 - air);
	AO_LIGHT_AFFECT = 0.7;
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
}
