// Maçonnerie / dallage générique : blocs en appareil décalé projetés selon la normale monde,
// variation par bloc, joints, assombrissement et brillance sous la pluie.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float wetness;

uniform vec3 color : source_color = vec3(0.6);
uniform vec2 block = vec2(0.9, 0.45);
uniform float joints = 1.0;
uniform float variation = 0.12;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(wnorm);
	vec2 q = n.y > 0.5 ? wpos.xz : (n.x > n.z ? wpos.zy : wpos.xy);
	vec2 b = q / block;
	b.x += step(1.0, mod(floor(b.y), 2.0)) * 0.5;
	vec2 f = fract(b);
	float joint = joints * (1.0 - step(0.04, f.x) * step(0.06, f.y));
	vec3 col = color * (1.0 - variation + 2.0 * variation * hash(floor(b))) * (0.92 + 0.08 * noise(q * 3.0));
	col *= 1.0 - 0.35 * joint;
	float w = wetness * (n.y > 0.5 ? 1.0 : 0.5);
	ALBEDO = col * (1.0 - 0.35 * w);
	ROUGHNESS = mix(0.85, 0.3, w) + joint * 0.1;
}
