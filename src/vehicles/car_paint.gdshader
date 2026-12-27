// Peinture vernie à paillettes. L'atlas de détails (4 vues) donne : R joints de tôle, G saletés, B rayures.
shader_type spatial;

#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float wetness;
global uniform float night;

uniform vec3 paint : source_color = vec3(0.42, 0.44, 0.47);
uniform vec3 stripe : source_color = vec3(0.0);
uniform float stripe_on = 0.0; // bande latérale (police)
uniform sampler2D detail : filter_linear_mipmap_anisotropic;
uniform float dirt = 0.7;
uniform float metallic_paint = 0.35;
uniform bool instanced = false; // voitures garées : INSTANCE_CUSTOM = peinture + saleté
varying vec3 lpos;
varying flat vec4 body;
varying vec3 lnorm;
varying vec3 wpos;

void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	body = instanced ? INSTANCE_CUSTOM : vec4(paint, dirt);
}

void fragment() {
	vec4 d = texture(detail, UV);
	float seam = smoothstep(0.25, 0.75, d.r);
	float grime = clamp(d.g * body.a, 0.0, 1.0);
	float sparkle = fract(sin(dot(floor(lpos.xz * 700.0 + lpos.y * 900.0), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 col = body.rgb * (0.94 + 0.10 * sparkle);
	float side = stripe_on * step(0.7, abs(lnorm.x)) * step(0.70, lpos.y) * step(lpos.y, 0.86);
	col = mix(col, stripe, side);
	col = mix(col, vec3(0.20, 0.17, 0.13), grime * 0.55);
	col *= 1.0 - 0.94 * seam;
	ALBEDO = col;
	METALLIC = metallic_paint * (1.0 - grime) * (1.0 - side);
	ROUGHNESS = mix(mix(0.30, 0.38, d.b), 0.85, grime * 0.8) * mix(1.0, 0.7, wetness);
	CLEARCOAT = (1.0 - grime * 0.8) * (1.0 - seam);
	CLEARCOAT_ROUGHNESS = 0.04 + 0.10 * d.b * d.b;
	AO = 1.0 - 0.7 * seam;
	if (night > 0.0) { // la rue éclairée se reflète dans le vernis : lampes chaudes et enseignes froides à l'horizon
		vec3 r = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
		float az = atan(r.x, r.z);
		float lamps = smoothstep(0.45, 0.9, noise(vec2(az * 9.0 + wpos.x * 0.12, wpos.z * 0.12)));
		float band = exp(-pow((r.y - 0.10) * 5.5, 2.0)) * (0.05 + 1.5 * lamps);
		float fres = 0.07 + 0.90 * pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 4.0);
		EMISSION = mix(vec3(1.0, 0.62, 0.30), vec3(0.45, 0.65, 1.0), step(0.6, noise(vec2(az * 4.0, 7.0)))) * band * fres * night * CLEARCOAT * 0.9;
	}
	float near = wetness * clamp(1.5 - length(fwidth(lpos)) * 420.0, 0.0, 1.0);
	if (near > 0.0) { // gouttes de pluie perlées sur le vernis
		vec3 q = lpos * 62.0;
		vec3 cell = floor(q);
		float k = fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		vec3 off = fract(q) - 0.5 - 0.3 * (vec3(k, fract(k * 7.0), fract(k * 13.0)) - 0.5);
		float bead = step(0.45, k) * smoothstep(0.34, 0.16, length(off)) * near;
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * off * 2.2 * bead);
		CLEARCOAT_ROUGHNESS = mix(CLEARCOAT_ROUGHNESS, 0.02, bead);
		ROUGHNESS = mix(ROUGHNESS, 0.08, bead);
	}
}
