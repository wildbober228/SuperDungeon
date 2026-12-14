shader_type spatial;
// Блеск лута в мире: по краям модели изредка вспыхивает тёплая искра, чтобы предмет
// находился в темноте. Накладывается поверх материалов (material_overlay).
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec3 glint_color : source_color = vec3(1.0, 0.82, 0.5);
uniform float strength = 0.6;
// Период вспышки, с; у каждого предмета своя фаза (от положения в мире).
uniform float period = 2.6;
uniform float sharpness = 10.0;
uniform float rim_power = 2.5;

varying vec3 world_origin;

void vertex() {
	world_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
	float phase = fract(sin(dot(world_origin.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float wave = 0.5 + 0.5 * sin((TIME / period + phase) * 6.2832);
	float pulse = pow(wave, sharpness);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	ALBEDO = glint_color * strength * pulse * (0.25 + rim);
}
