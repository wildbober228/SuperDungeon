shader_type canvas_item;
// Пергаментная карта: подложка (вид сверху) рисуется чернилами по контурам и лёгкой заливкой
// тёмных мест, только там, где карта открыта (mask_tex: белое — открыто). Остальное — чистый пергамент.

uniform sampler2D mask_tex : filter_linear, hint_default_black;
uniform vec4 paper_light : source_color = vec4(0.84, 0.76, 0.6, 1.0);
uniform vec4 paper_dark : source_color = vec4(0.58, 0.47, 0.33, 1.0);
uniform vec4 ink_color : source_color = vec4(0.2, 0.13, 0.08, 1.0);
uniform float edge_strength = 3.8;
uniform float fill_strength = 0.28;
uniform vec2 texel = vec2(0.00125, 0.00089);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float lum(vec3 rgb) {
	return dot(rgb, vec3(0.3, 0.59, 0.11));
}

void fragment() {
	float n = noise(UV * 60.0) * 0.4 + noise(UV * 9.0) * 0.6;
	vec3 paper = mix(paper_dark.rgb, paper_light.rgb, 0.55 + 0.45 * n);
	vec2 d = abs(UV - 0.5) * 2.0;
	paper = mix(paper, paper_dark.rgb * 0.75, smoothstep(0.8, 1.02, max(d.x, d.y)) * 0.7);
	// Собель по яркости подложки: стены, столы, деревья — контуры.
	float tl = lum(texture(TEXTURE, UV + texel * vec2(-1.0, -1.0)).rgb);
	float t = lum(texture(TEXTURE, UV + texel * vec2(0.0, -1.0)).rgb);
	float tr = lum(texture(TEXTURE, UV + texel * vec2(1.0, -1.0)).rgb);
	float l = lum(texture(TEXTURE, UV + texel * vec2(-1.0, 0.0)).rgb);
	float r = lum(texture(TEXTURE, UV + texel * vec2(1.0, 0.0)).rgb);
	float bl = lum(texture(TEXTURE, UV + texel * vec2(-1.0, 1.0)).rgb);
	float b = lum(texture(TEXTURE, UV + texel * vec2(0.0, 1.0)).rgb);
	float br = lum(texture(TEXTURE, UV + texel * vec2(1.0, 1.0)).rgb);
	float gx = (tr + 2.0 * r + br) - (tl + 2.0 * l + bl);
	float gy = (bl + 2.0 * b + br) - (tl + 2.0 * t + tr);
	float edge = clamp(length(vec2(gx, gy)) * edge_strength, 0.0, 1.0);
	float fill = clamp(1.0 - lum(texture(TEXTURE, UV).rgb) * 1.6, 0.0, 1.0) * fill_strength;
	float ink = clamp(max(edge * 0.9, fill), 0.0, 0.95);
	float open = smoothstep(0.3, 0.7, texture(mask_tex, UV).r + (n - 0.5) * 0.35);
	COLOR = vec4(mix(paper, ink_color.rgb, ink * open), 1.0);
}
