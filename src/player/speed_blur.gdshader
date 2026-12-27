// Flou de vitesse : traînées radiales, nettes au centre (la voiture), qui s'étirent vers les bords.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float strength = 0.0;

void fragment() {
	vec2 d = SCREEN_UV - vec2(0.5, 0.48);
	float r = smoothstep(0.16, 0.75, length(d * vec2(1.0, 0.8)));
	vec2 pace = d * r * strength / 10.0;
	vec2 at = SCREEN_UV - pace * fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453); // décalage par pixel : pas de bandes
	vec3 c = vec3(0.0);
	for (int i = 0; i < 10; i++) {
		c += texture(screen, at - pace * float(i)).rgb;
	}
	COLOR = vec4(c / 10.0, 1.0);
}
