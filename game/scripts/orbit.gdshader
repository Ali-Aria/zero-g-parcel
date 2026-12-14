shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D weather : filter_linear_mipmap, repeat_enable;

float field(vec2 p) {
	return texture(weather, p).r;
}

// Scatter points in ray space. This also keeps the zenith free of polar seams.
vec3 stars(vec3 p) {
	vec3 q = fract(floor(p) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	vec3 h = fract((q.xxy + q.yxx) * q.zyx);
	float r = length(fract(p) - (0.15 + h * 0.70));
	float brightness = (1.0 - smoothstep(0.0, 0.142, r)) * step(0.82, h.z);
	return mix(vec3(0.46, 0.68, 1.0), vec3(1.0, 0.84, 0.69), h.x) * brightness;
}

// Coarse advection is deliberately low-pass. Only the cloud tops carry fine detail.
vec2 drift(vec2 p, float lod) {
	return vec2(textureLod(weather, p, lod).r, textureLod(weather, p + 0.463, lod).r) - 0.5;
}

vec3 weather_system(vec2 p, vec3 ground, float sunlight) {
	vec2 eye = p - vec2(0.385, -0.175) + vec2(TIME * 0.00014, 0.0);
	float r = length(eye);
	float turn = 6.9 * exp(-17.0 * r);
	float c = cos(turn);
	float s = sin(turn);
	vec2 wind = mat2(vec2(c, s), vec2(-s, c)) * eye;
	wind.y += 0.033 * sin(11.0 * wind.x + 5.0 * wind.y);
	wind += 0.056 * drift(wind * 0.91, 4.2) + 0.008 * drift(wind * 3.8, 2.5);
	vec2 front = wind * vec2(1.22, 2.84);
	float layer = field(front);
	float strands = field(wind * vec2(3.2, 16.3));
	float vapor = layer * 0.41 + field(front * 2.9) * 0.25 + strands * 0.19 + field(p * 17.8) * 0.15;
	// Two broad rain bands wind into the low. Leave the eye and ocean exposed.
	float spiral = sin(atan(eye.y, eye.x) * 2.0 + 5.6 * log(r + 0.006));
	vapor += (0.123 + 0.111 * spiral) * exp(-r * 16.5);
	float cover = smoothstep(0.46, 0.738, vapor) * smoothstep(0.004, 0.012, r);
	float cirrus = smoothstep(0.51, 0.73, strands) * smoothstep(0.39, 0.68, field(wind * 1.9));
	float leeward = field(front + vec2(0.004, 0.008));
	float relief = clamp(0.95 + (layer - leeward) * 1.34, 0.72, 1.15);
	vec3 cloud = mix(vec3(0.25, 0.40, 0.62), vec3(0.94, 0.94, 0.94), sunlight) * relief;
	ground *= 1.0 - 0.22 * smoothstep(0.48, 0.7, leeward);
	return mix(ground, cloud, clamp(cover + 0.28 * cirrus, 0.0, 1.0));
}

void fragment() {
	vec3 ray = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	vec3 axis = normalize(vec3(-0.43, 0.50, -0.75));
	vec3 sun = normalize(vec3(-0.45, 0.16, 0.88));
	float limb = 0.823;
	float d = dot(ray, axis);
	float altitude = limb - d;
	vec3 color = vec3(0.0);
	if (altitude > -0.003) {
		vec2 uv = ray.xy * 0.41 + ray.z * vec2(-0.3, 0.21);
		float dust = field(uv) * field(uv * 4.3);
		float band = dot(ray, normalize(vec3(0.61, 0.78, -0.13)));
		color = vec3(0.001, 0.003, 0.012) + vec3(0.046, 0.064, 0.14) * dust * exp(-band * band * 12.0);
		color += stars(ray * 69.0) * 1.8 + stars(ray * 147.0) * 0.63;
		float distance_to_sun = length(ray - sun);
		color += vec3(2.8, 1.53, 0.79) * (exp(-distance_to_sun * 24.0) + 0.06 * exp(-distance_to_sun * 5.0));
	}

	if (altitude < 0.003) {
		// Analytic ray-sphere hit, then local tangent coordinates on the visible cap.
		vec3 n = normalize(ray * (d - sqrt(max(0.0, d * d - limb * limb))) - axis);
		vec3 east = normalize(cross(vec3(0.0, 1.0, 0.0), axis));
		vec2 p = vec2(dot(n, east), dot(n, cross(axis, east)));
		float sunlight = smoothstep(-0.19, 0.92, dot(n, sun));
		float coast = field(p * 0.96) * 0.74 + field(p * 4.8) * 0.19 + field(p * 15.5) * 0.07;
		vec3 sea = mix(vec3(0.003, 0.026, 0.089), vec3(0.016, 0.089, 0.144), smoothstep(0.54, 0.72, coast));
		float spec = pow(max(0.0, dot(reflect(ray, n), sun)), 85.0);
		sea += vec3(0.55, 0.47, 0.36) * spec;
		vec3 land = mix(vec3(0.047, 0.067, 0.047), vec3(0.23, 0.172, 0.108), field(p * 7.1));
		vec3 surface = weather_system(p, mix(sea, land, smoothstep(0.677, 0.70, coast)), sunlight);
		surface *= mix(vec3(0.012, 0.025, 0.06), vec3(1.04, 1.01, 0.98), sunlight);
		// Near the limb a longer optical path veils detail in blue light.
		float view_cos = clamp(dot(-ray, n), 0.015, 1.0);
		float air = exp(-0.12 * (1.0 / view_cos - 0.68));
		vec3 haze = vec3(0.099, 0.32, 0.79) * (0.19 + 0.91 * sunlight);
		surface = mix(haze, surface, air);
		color = mix(surface, color, smoothstep(-0.0005, 0.0005, altitude));
	}

	float facing = dot(normalize(ray * limb - axis), sun);
	float dawn = smoothstep(0.75, 0.95, facing);
	vec3 glow = mix(vec3(0.12, 0.58, 1.55), vec3(1.36, 0.86, 0.56), dawn);
	glow *= 0.28 + 0.87 * smoothstep(-0.34, 0.61, facing);
	color += glow * (0.175 * exp(-abs(altitude) * 94.0) + 1.1 * exp(-abs(altitude) * 580.0));
	ALBEDO = color;
}
