// Matière texturée projetée en coordonnées monde selon la face dominante : couleur, normale,
// occlusion et rugosité ; grandes taches pour casser la répétition ; pluie.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float wetness;

uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float metres = 4.0;
uniform float metal = 0.0;
uniform float relief = 1.0;
uniform float local_jitter = 0.0;
uniform bool local_space = false; // toits : la tuile suit la pente et non l'axe du monde

varying vec3 wpos;
varying vec3 wnorm;
varying vec3 lpos;
varying flat vec3 origin;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	origin = MODEL_MATRIX[3].xyz;
	lpos = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}

void fragment() {
	vec3 a = abs(wnorm);
	vec3 t;
	vec3 b;
	vec2 q;
	if (a.y > 0.85) {
		q = wpos.xz;
		t = vec3(1.0, 0.0, 0.0);
		b = vec3(0.0, 0.0, 1.0);
	} else { // mur ou pente : u horizontal, v le long de la pente
		t = normalize(cross(vec3(0.0, 1.0, 0.0), wnorm));
		b = -normalize(cross(wnorm, t));
		vec3 p = local_space ? wpos - origin : wpos;
		t = a.x > a.z ? t : t;
		q = vec2(dot(p, t), dot(p, b));
	}
	q += fract(origin.xz * 0.37) * local_jitter * 3.0;
	vec2 uv = q / metres;
	vec4 n = texture(tex_n, uv);
	vec3 col = texture(tex_c, uv).rgb * tint;
	col *= 0.86 + 0.28 * noise(wpos.xz * 0.11 + wpos.y * 0.13);
	float w = wetness * (wnorm.y > 0.5 ? 1.0 : 0.45);
	float puddle = wnorm.y > 0.9 ? wetness * smoothstep(0.62, 0.74, noise(wpos.xz * 0.23) * 0.7 + noise(wpos.xz * 0.9) * 0.3 + wetness * 0.06 - (n.b - 0.8) * 0.3) : 0.0;
	ALBEDO = col * (1.0 - 0.42 * w) * (1.0 - 0.3 * puddle);
	ROUGHNESS = mix(mix(n.a, n.a * 0.42, w), 0.03, puddle);
	METALLIC = metal;
	AO = n.b;
	AO_LIGHT_AFFECT = 0.35;
	vec2 d = (n.rg * 2.0 - 1.0) * relief * (1.0 - puddle);
	mat3 v = mat3(VIEW_MATRIX);
	NORMAL = normalize(NORMAL + v * t * d.x + v * b * d.y);
}
