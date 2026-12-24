// Murs des villes : un quadrilatère par pan de mur réel, un seul matériau par quartier. Le style et la matière viennent
// des sommets ; les cotes doivent rester celles de CityGenerator.STYLES (le mobilier de façade se cale dessus).
shader_type spatial;
#include "res://src/world/shaders/common_noise.gdshaderinc"

global uniform float night;
global uniform float wetness;

uniform sampler2DArray walls_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray walls_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic;

// haussmann, faubourg, ancien, hall, cite, recent, pavillon, bureaux, monument
const float GROUND_H[] = { 4.4, 3.8, 3.8, 5.5, 0.4, 3.4, 0.25, 5.0, 6.0 };
const float FLOOR_H[] = { 3.1, 2.9, 3.0, 5.0, 2.8, 2.8, 2.7, 3.5, 7.0 };
const float BAY[] = { 2.7, 2.4, 2.3, 7.0, 3.0, 3.0, 2.9, 1.8, 6.0 };
const float WINDOW_W[] = { 0.42, 0.45, 0.45, 0.7, 0.5, 0.55, 0.42, 0.8, 0.26 };
const float WINDOW_H[] = { 0.70, 0.58, 0.60, 0.22, 0.5, 0.5, 0.45, 0.72, 0.62 };
const float LIT[] = { 0.4, 0.5, 0.35, 0.15, 0.5, 0.45, 0.4, 0.4, 0.1 };
const float RECESS[] = { 0.28, 0.22, 0.24, 0.1, 0.12, 0.14, 0.14, 0.06, 0.4 };
const float METRES[] = { 2.6, 3.6, 2.0, 4.0, 2.4, 3.0 }; // pierre, enduit, brique, béton, crépi, bardage

varying flat vec3 tint;
varying flat float seed;
varying flat vec4 kind; // style, matière, drapeaux
varying flat vec2 size;
varying flat vec3 wn;
varying vec3 wpos;

void vertex() {
	tint = pow(COLOR.rgb * 1.25, vec3(2.2)) * 0.72; // une façade blanche renvoie 70 % de la lumière, pas plus
	seed = COLOR.a;
	kind = CUSTOM0;
	size = UV2;
	wn = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

#define WALL_C(q) (texture(walls_c, vec3(q, matter)).rgb * 2.0)
#define WALL_N(q) texture(walls_n, vec3(q, matter))
#define SIGN_U(q) q
#include "res://src/world/shaders/facade_commun.gdshaderinc"

void fragment() {
	int style = int(kind.x + 0.5);
	float matter = floor(kind.y + 0.5);
	int flags = int(kind.z + 0.5);
	float floor_h = FLOOR_H[style];
	float ground_h = GROUND_H[style];
	float bay = BAY[style];
	float window_w = WINDOW_W[style];
	float window_h = WINDOW_H[style];
	float lit_ratio = LIT[style];
	float recess = RECESS[style];
	float metres = METRES[int(matter)];
	bool blind = (flags & 1) != 0;
	bool shopfronts = (flags & 2) != 0;
	vec3 col;
	float rough = 0.6;
	float ao = 1.0;
	float spec = 0.4;
	vec3 emit = vec3(0.0);
	vec3 wt = vec3(wn.z, 0.0, -wn.x);
	float u = UV.x;
	float y = UV.y;
	float width = size.x;
	float height = size.y;
	float face = floor(seed * 7.0 + wn.x * 3.0);
	#include "res://src/world/shaders/facade_corps.gdshaderinc"
	NORMAL = normalize(mat3(VIEW_MATRIX) * (wt * nrm.x + vec3(0.0, 1.0, 0.0) * nrm.y + wn * nrm.z));
	ALBEDO = col * (1.0 - 0.15 * wetness);
	ROUGHNESS = mix(rough, rough * 0.6, wetness);
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.6;
	EMISSION = emit;
}
