shader_type canvas_item;
// Мягкая постобработка тёмного low poly: виньетка, лёгкое обесцвечивание, чуть зерна.
// Висит на WorldView (SubViewportContainer). Постеризация с дизерингом выключена,
// включается флагом posterize для пиксельного вида.

uniform bool posterize = false;
uniform float color_levels : hint_range(2.0, 64.0) = 32.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.4;
uniform float grain_strength : hint_range(0.0, 0.5) = 0.03;
uniform float grain_fps : hint_range(1.0, 60.0) = 24.0;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.5;
uniform float vignette_radius : hint_range(0.1, 1.5) = 0.75;
uniform float contrast : hint_range(0.5, 2.0) = 1.05;
// Опорная яркость контраста: ниже 0.5, чтобы тёмные сцены не проваливались в чёрное.
uniform float contrast_pivot : hint_range(0.0, 1.0) = 0.2;
uniform float saturation : hint_range(0.0, 2.0) = 0.85;

// Матрица Байера 4×4 без динамической индексации массива.
int bayer2(ivec2 p) {
	return 2 * ((p.x ^ p.y) & 1) + (p.y & 1);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 pixel = floor(UV / TEXTURE_PIXEL_SIZE);
	vec3 c = texture(TEXTURE, (pixel + 0.5) * TEXTURE_PIXEL_SIZE).rgb;

	float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(luma), c, saturation);
	c = (c - contrast_pivot) * contrast + contrast_pivot;

	float frame = floor(TIME * grain_fps);
	c += (hash(pixel + frame * vec2(17.0, 31.0)) - 0.5) * grain_strength;

	float dist = length(UV - 0.5) * 1.41421;
	float vignette = 1.0 - smoothstep(vignette_radius * 0.4, vignette_radius, dist);
	c *= mix(1.0, vignette, vignette_strength);

	if (posterize) {
		float threshold = float(4 * bayer2(ivec2(pixel)) + bayer2(ivec2(pixel * 0.5)));
		float steps = color_levels - 1.0;
		c += ((threshold + 0.5) / 16.0 - 0.5) * dither_strength / steps;
		c = floor(c * steps + 0.5) / steps;
	}

	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
