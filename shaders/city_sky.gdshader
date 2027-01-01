shader_type sky;
// 비구름에 덮인 한밤중에서, 수평선이 붉어지는 여명으로.

// 0은 한밤중, 0.5는 푸른 새벽, 1은 여명. WorldRestorer가 바꾼다.
uniform float dawn : hint_range(0.0, 1.0) = 0.0;
// 해가 뜨는 쪽.
uniform vec3 sunrise = vec3(0.15, 0.0, -1.0);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 three(vec3 night, vec3 blue, vec3 rose) {
	return dawn < 0.5 ? mix(night, blue, dawn * 2.0) : mix(blue, rose, dawn * 2.0 - 1.0);
}

void sky() {
	float up = max(EYEDIR.y, 0.0);
	float side = dot(normalize(EYEDIR.xz + 0.0001), normalize(sunrise.xz)) * 0.5 + 0.5;
	vec3 top = three(vec3(0.006, 0.009, 0.018), vec3(0.018, 0.045, 0.14), vec3(0.055, 0.11, 0.28));
	vec3 low = three(vec3(0.026, 0.034, 0.055), vec3(0.075, 0.125, 0.27), vec3(0.24, 0.23, 0.42));
	vec3 glow = three(vec3(0.0), vec3(0.22, 0.10, 0.14), vec3(0.95, 0.34, 0.22));
	vec3 color = mix(low, top, pow(smoothstep(0.0, 0.75, up), 0.7));
	color += glow * pow(side, 3.0) * exp(-up * mix(6.5, 4.2, dawn));
	// 낮게 깔린 구름. 여명에는 아래쪽이 물든다.
	vec2 p = EYEDIR.xz / (up + 0.16);
	float cloud = noise(p * vec2(0.7, 1.9)) * 0.55 + noise(p * vec2(1.7, 4.3) + 4.0) * 0.3 + noise(p * 7.0) * 0.15;
	cloud = smoothstep(mix(0.28, 0.52, dawn), 0.85, cloud) * smoothstep(0.02, 0.22, up);
	vec3 cloud_color = three(vec3(0.022, 0.028, 0.044), vec3(0.05, 0.075, 0.165), vec3(0.20, 0.17, 0.30));
	cloud_color += glow * pow(side, 2.0) * 0.55 * exp(-up * 2.6);
	COLOR = mix(color, cloud_color, cloud * 0.8);
}
