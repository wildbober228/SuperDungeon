shader_type spatial;
// Вьюмодель (руки с мечом) поверх стен: глубина прижимается к ближней плоскости,
// освещение считается по настоящим позициям. Тени не принимает (как disable_receive_shadows).
render_mode cull_back, shadows_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.8;
// Доля настоящей глубины: 0 — всё на ближней плоскости, 1 — как обычно.
uniform float depth_scale : hint_range(0.0, 1.0) = 0.08;

void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Обратный Z (Godot 4.3+): z/w = 1 на ближней плоскости.
	POSITION.z = mix(POSITION.w, POSITION.z, depth_scale);
}

void fragment() {
	ALBEDO = albedo.rgb;
	METALLIC = metallic;
	ROUGHNESS = roughness;
}
