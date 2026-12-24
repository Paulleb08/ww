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
uniform vec2 block = vec2(0.0); // pierre de taille : longueur et hauteur des blocs (0 = sans joints)
uniform sampler3D shelter : filter_linear, repeat_disable; // monuments : encombrement du voisinage (tools/monuments.py)
uniform vec3 shelter_from = vec3(0.0);
uniform vec3 shelter_size = vec3(0.0);
uniform float shelter_step = 1.0;
uniform bool local_space = false; // toits : la tuile suit la pente et non l'axe du monde

varying vec3 wpos;
varying vec3 wnorm;
varying vec3 lpos;
varying flat vec3 origin;
varying vec3 model_pos;
varying vec3 model_normal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	origin = MODEL_MATRIX[3].xyz;
	model_pos = VERTEX;
	model_normal = NORMAL;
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
	vec2 d = (n.rg * 2.0 - 1.0) * relief;
	float ao = n.b;
	if (block.y > 0.0 && a.y < 0.6) { // appareil de pierre de taille : joints fins, blocs de nuances différentes
		vec2 s = vec2(q.x, wpos.y);
		float px = max(length(fwidth(s)), 0.0005);
		float row = floor(s.y / block.y);
		vec2 g = vec2(s.x / block.x + 0.5 * mod(row, 2.0) + 0.23 * hash(vec2(row, 4.0)), s.y / block.y);
		vec2 f = fract(g) - 0.5;
		vec2 j = (1.0 - smoothstep(vec2(0.003), vec2(0.003 + max(px, 0.003)), (0.5 - abs(f)) * block)) * clamp(0.03 / px, 0.0, 1.0);
		float mortar = max(j.x, j.y);
		col *= (0.90 + 0.2 * hash(floor(g))) * (1.0 - 0.24 * mortar);
		ao *= 1.0 - 0.5 * mortar;
		d -= sign(f) * j * 0.5;
	}
	float open = 1.0;
	if (shelter_size.x > 0.0) { // creux et arêtes du monument
		float near = texture(shelter, (model_pos + normalize(model_normal) * shelter_step * 2.0 - shelter_from) / shelter_size).r * 0.5;
		open = 1.0 - smoothstep(0.09, 0.30, near);
		ao *= mix(0.45, 1.0, open);
	}
	if (flood > 0.0) { // patine : pierre lavée aux endroits exposés, croûte noire à l'abri de la pluie, coulures, pied encrassé
		float grime = smoothstep(0.35, 0.75, noise(vec2(q.x * 1.1, wpos.y * 0.35)) * 0.6 + noise(vec2(q.x * 5.0, wpos.y * 1.3)) * 0.4);
		float run = smoothstep(0.45, 0.9, noise(vec2(q.x * 1.4, wpos.y * 0.06))) * (0.4 + 0.6 * noise(vec2(q.x * 6.0, wpos.y * 0.15)));
		float dirt = (1.0 - open) * (0.35 + 0.5 * grime) + (a.y < 0.6 ? run * 0.28 : (wnorm.y < 0.0 ? 0.35 : 0.2 + 0.2 * noise(wpos.xz * 1.7)));
		dirt = max(dirt, 0.3 * exp(-max(wpos.y - origin.y, 0.0) * 0.55));
		col *= mix(vec3(0.94), vec3(0.36, 0.34, 0.31), clamp(dirt, 0.0, 0.85));
	}
	float w = wetness * (wnorm.y > 0.5 ? 1.0 : 0.45);
	float puddle = wnorm.y > 0.9 ? wetness * smoothstep(0.62, 0.74, noise(wpos.xz * 0.23) * 0.7 + noise(wpos.xz * 0.9) * 0.3 + wetness * 0.06 - (n.b - 0.8) * 0.3) : 0.0;
	ALBEDO = col * (1.0 - 0.42 * w) * (1.0 - 0.3 * puddle);
	ROUGHNESS = mix(mix(n.a, n.a * 0.42, w), 0.03, puddle);
	METALLIC = metal;
	SPECULAR = gloss;
	float beam = mix(0.35, 1.0, noise(vec2(dot(wpos.xz, vec2(0.23, 0.19)), 3.0))) * exp(-max(wpos.y - origin.y, 0.0) * 0.022);
	EMISSION = col * vec3(1.0, 0.66, 0.34) * (flood * night * beam * 0.42 * (wnorm.y > 0.7 ? 0.25 : 1.0));
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	d *= 1.0 - puddle;
	mat3 v = mat3(VIEW_MATRIX);
	NORMAL = normalize(NORMAL + v * t * d.x + v * b * d.y);
}
