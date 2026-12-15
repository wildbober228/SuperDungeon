shader_type sky;

// Статичное звёздное небо. Направление луны совпадает с источником света.
float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float mist(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x),
		mix(hash(i + vec2(0,1)), hash(i + 1.0), f.x), f.y);
}

void sky() {
	vec3 d = EYEDIR;
	float horizon = pow(1.0 - abs(d.y), 4.0);
	vec3 night = mix(vec3(0.002,0.004,0.014), vec3(0.042,0.069,0.119), horizon);
	if (AT_CUBEMAP_PASS) {
		// Внутри замка сохраняем темноту и контраст с огнём.
		COLOR = mix(vec3(0.00055,0.0008,0.0016),vec3(0.002,0.0026,0.005),horizon);
	} else {
		vec2 uv = SKY_COORDS * vec2(560.0,280.0);
		float seed = hash(floor(uv));
		float star = max(0.0, 1.0 - 4.6 * length(fract(uv) - vec2(0.5)));
		night += vec3(0.65,0.78,1.0) * star * smoothstep(0.958,1.0,seed) * smoothstep(0.04,0.34,d.y);
		float r = length(d - LIGHT0_DIRECTION);
		vec3 moon = vec3(0.52,0.72,1.0);
		night += moon * (0.32*exp(-8.0*r) + 1.8*(1.0-smoothstep(0.053,0.057,r)));
		vec2 p = d.xz / (0.16 + max(d.y,0.0));
		float cloud = smoothstep(0.42,0.82,mist(p*3.0)*0.7 + mist(p*9.0)*0.3);
		night = mix(night, vec3(0.022,0.035,0.069) + moon*0.15*exp(-5.0*r),cloud*0.72);
		COLOR = mix(vec3(0.006,0.009,0.019),night,smoothstep(-0.15,0.04,d.y));
	}
}
