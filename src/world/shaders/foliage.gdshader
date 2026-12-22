// Feuillage : rameaux en cartes texturées, découpe alpha, lumière traversante, balancement au vent.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

global uniform float wetness;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
varying float shade;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = 0.6 + 0.4 * sin(TIME * 0.4 + w.x * 0.02);
	VERTEX.xz += vec2(sin(TIME * 1.7 + w.x * 0.9 + w.y), cos(TIME * 1.4 + w.z * 0.8)) * 0.035 * gust * smoothstep(3.0, 9.0, VERTEX.y);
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
	BACKLIGHT = c.rgb * vec3(0.75, 0.85, 0.35) * shade;
}
