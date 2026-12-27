// Guirlandes de Noël dans les arbres de certaines avenues, la nuit.
// Feuillage : rameaux en cartes texturées, découpe alpha, lumière traversante, balancement au vent.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float wetness;
global uniform float night;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
varying float shade;
varying vec3 lpos;
varying flat float festive;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = 0.6 + 0.4 * sin(TIME * 0.4 + w.x * 0.02);
	VERTEX.xz += vec2(sin(TIME * 1.7 + w.x * 0.9 + w.y), cos(TIME * 1.4 + w.z * 0.8)) * 0.035 * gust * smoothstep(3.0, 9.0, VERTEX.y);
	lpos = VERTEX;
	festive = night * step(0.42, noise(MODEL_MATRIX[3].xz * 0.006));
	shade = mix(0.72, 1.18, fract(sin(dot(floor(MODEL_MATRIX[3].xz), vec2(3.1, 7.7))) * 917.0)) * mix(0.6, 1.1, smoothstep(3.5, 9.0, VERTEX.y));
}

void fragment() {
	vec4 c = texture(tex, vec2(UV.x, UV.y));
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	c.rgb = mix(vec3(dot(c.rgb, vec3(0.3, 0.6, 0.1))), c.rgb, 0.68);
	ALBEDO = c.rgb * shade * 0.85;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL; // normales sphériques posées par le générateur, identiques des deux côtés
	}
	ROUGHNESS = mix(0.62, 0.3, wetness);
	SPECULAR = 0.08;
	if (festive > 0.0) {
		vec3 q = lpos / 0.30;
		vec3 cell = floor(q);
		float k = hash(cell.xz + cell.y * 17.0);
		float r = length(fract(q) - 0.3 - 0.4 * vec3(k, fract(k * 7.0), fract(k * 13.0)));
		float far = clamp(length(fwidth(q)) * 1.2, 0.0, 1.0); // de loin, la lueur moyenne des ampoules
		float bulb = mix(smoothstep(0.17, 0.07, r) * 14.0, 0.42, far);
		EMISSION = vec3(1.0, 0.52, 0.15) * festive * (bulb * (0.7 + 0.3 * sin(TIME * 1.5 + k * 40.0)) + 0.025);
	}
	BACKLIGHT = c.rgb * vec3(0.75, 0.85, 0.35) * shade;
}
