// Peinture vernie à paillettes. L'atlas de détails (4 vues) donne : R joints de tôle, G saletés, B rayures.
shader_type spatial;

global uniform float wetness;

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

void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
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
}
