// Matière texturée projetée en coordonnées monde selon la face dominante : couleur, normale,
// occlusion et rugosité ; grandes taches pour casser la répétition ; pluie.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float wetness;
global uniform float night;

uniform sampler2D tex_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float metres = 4.0;
uniform float metal = 0.0;
uniform float relief = 1.0;
uniform float local_jitter = 0.0;
uniform float gloss = 0.5;
uniform float flood = 0.0; // mise en lumière nocturne des monuments, par projecteurs au sol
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
	vec3 m = dot(fwidth(wnorm), vec3(1.0)) > 1e-5 ? facet(normalize(wnorm)) : wnorm;
	vec3 a = abs(m);
	vec3 t = vec3(1.0, 0.0, 0.0);
	vec3 b = vec3(0.0, 0.0, 1.0);
	if (a.y <= 0.85) { // mur ou pente : u horizontal, v le long de la pente
		t = normalize(cross(vec3(0.0, 1.0, 0.0), m));
		b = -normalize(cross(m, t));
	}
	vec3 p = local_space && a.y <= 0.85 ? wpos - origin : wpos;
	vec2 q = vec2(dot(p, t), dot(p, b)) + fract(origin.xz * 0.37) * local_jitter * 3.0;
	vec2 uv = q / metres;
	vec3 px = mat3(INV_VIEW_MATRIX) * dFdx(VERTEX) / metres;
	vec3 py = mat3(INV_VIEW_MATRIX) * dFdy(VERTEX) / metres;
	vec2 dx = vec2(dot(px, t), dot(px, b));
	vec2 dy = vec2(dot(py, t), dot(py, b));
	vec4 n = textureGrad(tex_n, uv, dx, dy);
	vec3 col = textureGrad(tex_c, uv, dx, dy).rgb * tint;
	col *= 0.86 + 0.28 * noise(wpos.xz * 0.11 + wpos.y * 0.13);
	if (flood > 0.0) { // patine des monuments : coulures, suie sous les saillies, mousse sur les dessus, pied encrassé
		float run = smoothstep(0.42, 0.85, noise(vec2(q.x * 1.4, wpos.y * 0.06))) * (0.4 + 0.6 * noise(vec2(q.x * 6.0, wpos.y * 0.15)));
		float dirt = a.y < 0.6 ? run * 0.5 : (wnorm.y < 0.0 ? 0.5 : 0.28 + 0.2 * noise(wpos.xz * 1.7));
		dirt = max(dirt, 0.35 * exp(-max(wpos.y - origin.y, 0.0) * 0.55));
		col *= mix(vec3(1.0), vec3(0.42, 0.40, 0.36), dirt);
	}
	float w = wetness * (wnorm.y > 0.5 ? 1.0 : 0.45);
	float puddle = wnorm.y > 0.9 ? wetness * smoothstep(0.62, 0.74, noise(wpos.xz * 0.23) * 0.7 + noise(wpos.xz * 0.9) * 0.3 + wetness * 0.06 - (n.b - 0.8) * 0.3) : 0.0;
	ALBEDO = col * (1.0 - 0.42 * w) * (1.0 - 0.3 * puddle);
	ROUGHNESS = mix(mix(n.a, n.a * 0.42, w), 0.03, puddle);
	METALLIC = metal;
	SPECULAR = gloss;
	float beam = mix(0.35, 1.0, noise(vec2(dot(wpos.xz, vec2(0.23, 0.19)), 3.0))) * exp(-max(wpos.y - origin.y, 0.0) * 0.022);
	EMISSION = col * vec3(1.0, 0.66, 0.34) * (flood * night * beam * 0.42 * (wnorm.y > 0.7 ? 0.25 : 1.0));
	AO = n.b;
	AO_LIGHT_AFFECT = 0.35;
	vec2 d = (n.rg * 2.0 - 1.0) * relief * (1.0 - puddle);
	mat3 v = mat3(VIEW_MATRIX);
	NORMAL = normalize(NORMAL + v * t * d.x + v * b * d.y);
}
