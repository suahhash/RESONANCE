// 도시의 모든 겉면이 함께 쓰는 표현: 공명 파동, 색 복원, 귀 기울이기.
// 전역 값은 표현에만 쓰인다. 게임 판정은 ResonanceEmitter, WorldRestorer, Listening이 한다.

global uniform vec3 wave_origin;
global uniform float wave_radius;
global uniform float wave_strength;
global uniform vec3 listen_center;
global uniform float listen_phase;
global uniform vec4 listen_a;
global uniform vec4 listen_b;
global uniform vec3 listen_color_a;
global uniform vec3 listen_color_b;
global uniform float listen_spacing_a;
global uniform float listen_spacing_b;

// 구역마다 재질이 달라서 복원도 구역별로 따로 번진다. WorldRestorer가 바꾼다.
uniform vec3 restore_origin = vec3(0.0);
uniform float restore_radius = 0.0;
// 번져 나가는 경계의 빛. 다 번지면 사라진다.
uniform float restore_edge = 1.0;
uniform vec3 wave_color : source_color = vec3(0.45, 0.85, 0.85);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 0이면 아직 침묵, 1이면 색이 돌아온 곳.
float restored_at(vec3 pos) {
	return restore_radius > 0.0
			? smoothstep(0.0, 4.0, restore_radius - distance(pos, restore_origin)) : 0.0;
}

// 소리에서 플레이어의 발밑까지 바닥을 타고 오는 물결과, 그쪽으로 밝아지는 발밑의 고리.
// 낮은 소리는 물결이 굵고 넓고, 높은 소리는 가늘고 촘촘해서 색 없이도 구별된다.
vec3 listening(vec3 pos, float up, vec4 source, vec3 color, float spacing) {
	if (source.w < 0.001 || up < 0.5) {
		return vec3(0.0);
	}
	vec2 to_player = listen_center.xz - source.xz;
	float span = max(length(to_player), 0.001);
	vec2 dir = to_player / span;
	vec2 p = pos.xz - source.xz;
	float along = dot(p, dir);
	float across = length(p - dir * along);
	float path = exp(-pow(across / 1.7, 2.0)) * smoothstep(0.3, 1.2, along)
			* (1.0 - smoothstep(span - 2.6, span - 1.3, along));
	float beat = fract((length(p) - listen_phase) / spacing) - 0.5;
	float ripple = exp(-pow(beat / 0.075, 2.0)) + 0.06;
	vec2 q = pos.xz - listen_center.xz;
	float d = length(q);
	float lobe = smoothstep(0.72, 1.0, dot(q / max(d, 0.001), -dir));
	float ring = exp(-pow((d - 0.95 - lobe * 0.12) / (0.022 + lobe * spacing * 0.022), 2.0))
			* (0.10 + lobe) * (1.0 - smoothstep(0.3, 0.8, abs(pos.y - listen_center.y)));
	ring *= smoothstep(1.0, 2.5, span);
	return color * (path * ripple * 0.75 + ring * 0.9) * source.w;
}

// 파동의 앞줄, 복원의 경계, 귀 기울이기의 물결을 더한 빛.
vec3 world_light(vec3 pos, float up) {
	float wave_gap = wave_radius - distance(pos, wave_origin);
	float front = exp(-pow(wave_gap / 0.11, 2.0));
	float trail = wave_gap > 0.0 ? exp(-wave_gap / 0.9) * 0.16 : 0.0;
	vec3 light = wave_color * (front + trail) * wave_strength * 0.8;
	if (restore_radius > 0.0) {
		float gap = restore_radius - distance(pos, restore_origin);
		light += wave_color * exp(-pow((gap - 0.6) / 0.6, 2.0)) * 0.16 * restore_edge;
	}
	light += listening(pos, up, listen_a, listen_color_a, listen_spacing_a);
	light += listening(pos, up, listen_b, listen_color_b, listen_spacing_b);
	return light;
}
