// Tissu ou cuir : trame et relief posés en position de repos (UV = xz, UV2 = yz du modèle), teinte par
// personnage, coutures et ourlets (couleur de sommet : R occlusion, G couture, B ourlet).
shader_type spatial;

global uniform float wetness;

uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.1);
uniform float sheen = 0.25;

void fragment() {
	// Projection la moins étirée des deux (face ou profil), fondue pour éviter une couture.
	float a1 = abs(dFdx(UV.x) * dFdy(UV.y) - dFdx(UV.y) * dFdy(UV.x));
	float a2 = abs(dFdx(UV2.x) * dFdy(UV2.y) - dFdx(UV2.y) * dFdy(UV2.x));
	float w = smoothstep(0.3, 0.7, a2 / max(a1 + a2, 1e-12));
	vec2 u1 = UV * vec2(2.0, -2.0);
	vec2 u2 = UV2 * vec2(2.0, -2.0);
	vec4 n = mix(texture(tex_n, u1), texture(tex_n, u2), w);
	vec3 c = mix(texture(tex_c, u1).rgb, texture(tex_c, u2).rgb, w);
	vec3 col = mix(vec3(dot(tint, vec3(0.3, 0.6, 0.1))), tint, 0.72) * c * 1.25 * mix(0.75, 1.25, texture(tex_c, u1 * 0.17).r);
	col = mix(col, tint * 0.35, COLOR.g * 0.55);
	col *= mix(1.0, 0.82, COLOR.b * 0.6);
	ALBEDO = col * mix(1.0, 0.65, wetness);
	ROUGHNESS = clamp(n.a, 0.05, 1.0) * mix(1.0, 0.6, wetness);
	vec2 uv = mix(u1, u2, step(0.5, w));
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	vec3 t = px * uy.y - py * ux.y;
	vec3 b = py * ux.x - px * uy.x;
	float inv = inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-20)) * sign(ux.x * uy.y - uy.x * ux.y);
	vec2 d = n.rg * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + (t * d.x + b * d.y) * inv * 0.8);
	AO = COLOR.r * n.b;
	AO_LIGHT_AFFECT = 0.5;
	RIM = sheen * 0.4;
	RIM_TINT = 0.6;
	SPECULAR = 0.35;
}
