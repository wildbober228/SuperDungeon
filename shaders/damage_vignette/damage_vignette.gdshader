shader_type canvas_item;
// Красная виньетка: вспышка при уроне и пульс при малом здоровье.

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.5, 0.0, 0.0, 1.0);

void fragment() {
	vec2 uv = (UV - 0.5) * vec2(1.0, 0.8);
	float edge = smoothstep(0.3, 0.85, length(uv) * 1.5);
	COLOR = vec4(tint.rgb, edge * intensity * tint.a);
}
