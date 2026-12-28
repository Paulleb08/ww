// Mur-rideau : panneaux de verre légèrement désaxés, nez de dalle, bureaux allumés la nuit.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float night;

uniform vec3 tint : source_color = vec3(0.2, 0.25, 0.3);
uniform vec2 cell = vec2(1.6, 3.6);
uniform float lit = 0.34;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 t = normalize(vec2(-wnorm.z, wnorm.x) + 1e-5);
	bool curved = dot(fwidth(wnorm), vec3(1.0)) > 1e-5;
	vec2 p = vec2(curved ? atan(wnorm.x, wnorm.z) * 14.0 : dot(wpos.xz, t), wpos.y) / cell;
	vec2 id = floor(p);
	vec2 f = fract(p);
	float w = fwidth(p.x) + fwidth(p.y);
	float bar = 1.0 - smoothstep(0.0, 0.03 + w, min(f.x, 1.0 - f.x)) * smoothstep(0.0, 0.05 + w, min(f.y, 1.0 - f.y));
	bar *= 1.0 - smoothstep(0.4, 1.2, w); // de loin, la trame se fond
	float h = hash(id);
	float room = hash(floor(vec2(id.x / 3.0, id.y)) + 7.0);
	ALBEDO = mix(tint * (0.34 + 0.22 * h), tint * 0.9, bar * 0.6);
	METALLIC = 0.55;
	ROUGHNESS = mix(0.05 + 0.05 * h, 0.45, bar);
	vec3 bend = vec3(t.x, 0.0, t.y) * (h - 0.5) * 0.02 + vec3(0.0, 1.0, 0.0) * (hash(id + 3.0) - 0.5) * 0.02;
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * bend * (1.0 - bar));
	vec3 glow = mix(vec3(1.0, 0.78, 0.5), vec3(0.78, 0.9, 1.0), step(0.6, hash(id.yy)));
	EMISSION = glow * step(1.0 - lit, room) * (0.45 + 0.55 * h) * (1.0 - bar) * night * 0.9 * step(abs(wnorm.y), 0.7);
}
