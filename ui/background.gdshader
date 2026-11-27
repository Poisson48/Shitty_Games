shader_type canvas_item;
// Fond animé de Shitty Games : dégradé vertical + ondulation lente.
// Aucune texture, aucun asset : juste un peu de "juice" visuel.

uniform vec4 color_top : source_color = vec4(0.105, 0.062, 0.208, 1.0);
uniform vec4 color_bottom : source_color = vec4(0.031, 0.020, 0.063, 1.0);
uniform float wobble : hint_range(0.0, 0.2) = 0.05;

void fragment() {
	vec2 uv = UV;
	float n = sin(uv.x * 3.2 + TIME * 0.18) * cos(uv.y * 2.4 - TIME * 0.12);
	float gradient = clamp(uv.y + n * wobble, 0.0, 1.0);
	vec3 color = mix(color_top.rgb, color_bottom.rgb, gradient);
	float vignette = smoothstep(0.85, 0.25, distance(uv, vec2(0.5)));
	color *= mix(1.0, 0.82, vignette);
	COLOR = vec4(color, 1.0);
}
