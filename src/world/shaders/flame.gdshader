// Feu et fumée d'une explosion : bouffée tournée vers la caméra, rongée par un bruit qui monte.
// COLOR.r = chaleur (braise → flamme), COLOR.a = opacité. INSTANCE_CUSTOM : x angle, y âge (CPUParticles3D).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

global uniform float night;
uniform sampler2D turbulence : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying flat float age;
varying flat float seed;
varying flat float size;

void vertex() {
	size = length(MODEL_MATRIX[0].xyz);
	seed = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	age = INSTANCE_CUSTOM.y;
	float a = INSTANCE_CUSTOM.x;
	vec3 v = vec3(VERTEX.x * cos(a) - VERTEX.y * sin(a), VERTEX.x * sin(a) + VERTEX.y * cos(a), 0.0) * size;
	vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	POSITION = PROJECTION_MATRIX * (centre + vec4(v, 0.0));
	VERTEX = v; // pour l'éclairage de la fumée : le haut est clair
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV - 0.5;
	vec2 q = UV * 0.55 + vec2(seed * 7.0, seed * 3.0 - age * 0.25);
	float n = texture(turbulence, q).r * 0.65 + texture(turbulence, q * 2.7 + age * 0.2).r * 0.35;
	float body = 1.0 - 2.0 * length(p);
	float density = smoothstep(0.0, 0.38, body + (n - 0.5) * 1.3 - age * 0.18);
	float heat = COLOR.r * clamp(0.25 + body * 0.9 + (n - 0.5) * 2.2, 0.0, 1.3);
	vec3 fire = vec3(5.5, 1.9, 0.42) * heat * heat + vec3(2.5, 2.2, 1.4) * pow(heat, 5.0);
	vec3 smoke = vec3(0.13, 0.125, 0.12) * (0.55 + 0.9 * n) * (0.8 + 0.5 * smoothstep(-1.0, 1.0, VERTEX.y / max(size, 0.01))) * mix(1.0, 0.16, night);
	ALBEDO = smoke + fire;
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	vec4 here = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, FRAGCOORD.z, 1.0);
	ALPHA = density * COLOR.a * smoothstep(0.0, 0.7, here.z / here.w - back.z / back.w); // pas d'arête nette contre le sol
}
