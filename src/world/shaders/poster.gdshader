// Affiche tirée dans la planche 4 × 4, choisie selon la position ; rétroéclairée la nuit.
shader_type spatial;

global uniform float night;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
varying flat float pick;

void vertex() {
	pick = fract(sin(dot(floor(MODEL_MATRIX[3].xz), vec2(12.9898, 78.233))) * 43758.5453) * 16.0;
}

void fragment() {
	float i = mod(floor(pick) + floor(UV.x + 0.001) * 5.0, 16.0);
	vec2 uv = vec2(fract(UV.x), UV.y) * 0.985 + 0.0075;
	vec3 c = textureGrad(tex, (vec2(mod(i, 4.0), floor(i / 4.0)) + uv) * 0.25, dFdx(UV) * 0.25, dFdy(UV) * 0.25).rgb;
	ALBEDO = c;
	ROUGHNESS = 0.25;
	EMISSION = c * night * 0.9;
}
