// Façades : matière texturée (pierre, enduit, brique, béton) avec relief, baies creusées par calcul de
// rayon (tableaux, menuiseries, pièce visible derrière la vitre), boutiques et enseignes au rez-de-chaussée.
// Monuments : conçu pour une BoxMesh unité mise à l'échelle ; INSTANCE_CUSTOM = teinte (rgb) + graine (a) par bâtiment.
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float night;
global uniform float wetness;

uniform sampler2D wall_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic;
uniform float metres = 4.0;
uniform vec3 stone : source_color = vec3(1.0);
uniform vec3 roof : source_color = vec3(0.32, 0.33, 0.36);
uniform float floor_h = 3.1;
uniform float ground_h = 4.2;
uniform float bay = 2.6;
uniform float window_w = 0.45;
uniform float window_h = 0.58;
uniform float lit_ratio = 0.35;
uniform float recess = 0.24;
uniform bool shopfronts = true;

varying flat vec3 size;
varying vec3 lpos;
varying vec3 lnorm;
varying flat vec3 tint;
varying flat float seed;
varying vec3 wpos;

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lpos = (VERTEX + 0.5) * size;
	lnorm = NORMAL;
	tint = INSTANCE_CUSTOM.a > 0.0 ? INSTANCE_CUSTOM.rgb : vec3(1.0);
	seed = INSTANCE_CUSTOM.a;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

#define WALL_C(q) (texture(wall_c, q).rgb * stone)
#define WALL_N(q) texture(wall_n, q)
#define SIGN_U(q) ((side_x == (lnorm.x + lnorm.z > 0.0)) ? 1.0 - q : q)
#include "res://src/world/shaders/facade_commun.gdshaderinc"

void fragment() {
	vec3 col;
	float rough = 0.6;
	float ao = 1.0;
	float spec = 0.4;
	vec3 emit = vec3(0.0);
	float up = 0.5;
	vec3 mx = normalize(MODEL_MATRIX[0].xyz);
	vec3 mz = normalize(MODEL_MATRIX[2].xyz);
	bool side_x = abs(lnorm.x) > 0.5;
	vec3 wt = side_x ? mz : mx;
	vec3 wn = side_x ? mx * sign(lnorm.x) : mz * sign(lnorm.z);
	mat3 view = mat3(VIEW_MATRIX);
	if (abs(lnorm.y) > 0.5) {
		vec4 n = texture(wall_n, lpos.xz / metres);
		col = roof * (0.7 + 0.6 * noise(lpos.xz * 0.6 + seed * 9.0)) * (0.8 + 0.4 * noise(lpos.xz * 5.0));
		rough = 0.85;
		up = 1.0;
	} else {
		float width = side_x ? size.z : size.x;
		float u = side_x ? lpos.z : lpos.x;
		float y = lpos.y;
		float height = size.y;
		float face = side_x ? lnorm.x * 2.0 : lnorm.z;
		bool blind = false;
		#include "res://src/world/shaders/facade_corps.gdshaderinc"
		NORMAL = normalize(view * (wt * nrm.x + vec3(0.0, 1.0, 0.0) * nrm.y + wn * nrm.z));
	}
	float w = wetness * up;
	ALBEDO = col * (1.0 - 0.3 * w);
	ROUGHNESS = mix(rough, rough * 0.45, w);
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.6;
	EMISSION = emit;
}
