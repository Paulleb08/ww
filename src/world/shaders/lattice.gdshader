// Treillis métallique ajouré (tour Eiffel, grues Titan) : barres + croisillons, le reste est découpé.
// glow > 0 : illumination dorée la nuit.
shader_type spatial;
render_mode cull_disabled;

global uniform float night;

uniform vec3 color : source_color = vec3(0.36, 0.28, 0.22);
uniform float cell = 2.0;
uniform float bar = 0.12;
uniform float glow = 0.0;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(wnorm);
	vec2 q = n.y > 0.7 ? wpos.xz : (n.x > n.z ? wpos.zy : wpos.xy);
	vec2 f = abs(fract(q / cell) - 0.5);
	float d1 = abs(fract((q.x + q.y) / cell) - 0.5);
	float d2 = abs(fract((q.x - q.y) / cell) - 0.5);
	if (max(f.x, f.y) < 0.5 - bar && max(d1, d2) < 0.5 - bar * 0.7) {
		discard;
	}
	ALBEDO = color;
	ROUGHNESS = 0.55;
	METALLIC = 0.5;
	EMISSION = vec3(1.0, 0.62, 0.25) * glow * night;
}
