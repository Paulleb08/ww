// Optique de voiture : glace striée, réflecteurs, ampoules ; allumée la nuit, feux stop par véhicule.
shader_type spatial;

global uniform float night;

uniform bool front = true;
instance uniform float brake = 0.0;
uniform bool always_off = false; // voiture garée

void fragment() {
	vec2 uv = UV;
	vec3 v = normalize(VIEW);
	float glow = always_off ? 0.0 : night;
	if (front) {
		vec2 a = (uv - vec2(0.30, 0.5)) * vec2(2.6, 1.15);
		vec2 b = (uv - vec2(0.70, 0.5)) * vec2(2.9, 1.25);
		float ra = length(a);
		float rb = length(b);
		float bowl = min(ra, rb);
		vec3 chrome = vec3(0.62, 0.64, 0.66) * (0.35 + 0.65 * smoothstep(0.1, 0.5, bowl)) * (0.8 + 0.2 * sin(uv.x * 160.0));
		chrome = mix(chrome, vec3(0.04), smoothstep(0.47, 0.5, bowl) * 0.8);
		chrome = mix(chrome, vec3(0.9, 0.42, 0.08), step(0.90, uv.x) * 0.7);
		ALBEDO = chrome;
		METALLIC = 0.5;
		ROUGHNESS = 0.10;
		EMISSION = vec3(1.0, 0.93, 0.80) * glow * (9.0 * exp(-ra * ra * 34.0) + 5.0 * exp(-rb * rb * 40.0) + 0.5 * smoothstep(0.5, 0.2, bowl));
	} else {
		float cell = 0.82 + 0.18 * sin(uv.x * 110.0) * sin(uv.y * 90.0);
		bool white = uv.y > 0.40 && uv.y < 0.56;
		bool amber = uv.y >= 0.56 && uv.y < 0.72;
		vec3 c = white ? vec3(0.62, 0.60, 0.58) : (amber ? vec3(0.65, 0.22, 0.02) : vec3(0.42, 0.012, 0.012));
		ALBEDO = c * cell;
		ROUGHNESS = 0.12;
		float lit = (white || amber) ? 0.0 : glow * 3.5 + brake * 9.0;
		EMISSION = vec3(1.0, 0.03, 0.02) * lit * cell;
	}
	SPECULAR = 0.7;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.03;
}
