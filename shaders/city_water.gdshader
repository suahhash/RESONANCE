shader_type spatial;
// 거리를 덮은 얕은 물. 건물과 하늘이 비치고, 빗방울과 발걸음과 공명이 물결을 남긴다.
#include "res://shaders/include/world_common.gdshaderinc"

uniform vec3 night_water : source_color = vec3(0.20, 0.22, 0.26);
uniform vec3 dawn_water : source_color = vec3(0.17, 0.23, 0.33);
// 비가 내리는 정도(0~1)와 흐르는 시간. Rain과 WaterRings가 바꾼다.
uniform float rain = 1.0;
uniform float clock = 0.0;
// 발걸음이 남긴 둥근 물결. xy는 자리(x, z), z는 시작한 시각, w는 세기.
uniform vec4 steps[8];

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// 칸마다 다른 때에 떨어지는 빗방울의 동그란 물결. 돌려주는 값은 기울기.
vec2 drops(vec2 p, float size, float speed) {
	vec2 sum = vec2(0.0);
	vec2 cell = floor(p / size);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 id = cell + vec2(float(x), float(y));
			float seed = hash21(id + size);
			float t = clock * speed + seed * 9.0;
			float turn = floor(t);
			float age = fract(t);
			if (hash21(id + turn * 7.13) > rain * 0.75) {
				continue;
			}
			vec2 at = (id + 0.2 + 0.6 * vec2(hash21(id + turn), hash21(id.yx + turn * 3.7))) * size;
			vec2 away = p - at;
			float d = length(away);
			float ring = d - age * size * 0.85;
			float wave = cos(ring * 62.0) * exp(-pow(ring * 15.0, 2.0)) * (1.0 - age) * (1.0 - age);
			sum += away / max(d, 0.001) * wave;
		}
	}
	return sum;
}

void fragment() {
	vec2 p = world_pos.xz;
	float away = length(world_pos - CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(9.0, 26.0, away);
	// 잔잔한 흔들림. 멀수록 지워 반짝거림을 막는다.
	float e = 0.06;
	vec2 drift = vec2(clock * 0.10, -clock * 0.07);
	float h0 = value_noise(p * 0.9 + drift) + 0.4 * value_noise(p * 2.6 - drift * 1.7);
	float hx = value_noise((p + vec2(e, 0.0)) * 0.9 + drift) + 0.4 * value_noise((p + vec2(e, 0.0)) * 2.6 - drift * 1.7);
	float hz = value_noise((p + vec2(0.0, e)) * 0.9 + drift) + 0.4 * value_noise((p + vec2(0.0, e)) * 2.6 - drift * 1.7);
	vec2 slope = vec2(h0 - hx, h0 - hz) / e * mix(0.006, 0.013, near);
	if (rain > 0.01 && near > 0.01) {
		slope += (drops(p, 0.42, 1.5) * 0.16 + drops(p + 3.3, 0.71, 1.15) * 0.14) * near;
	}
	for (int i = 0; i < 8; i++) {
		float age = clock - steps[i].z;
		if (steps[i].w <= 0.0 || age > 2.2) {
			continue;
		}
		vec2 to = p - steps[i].xy;
		float d = length(to);
		float ring = d - 0.12 - age * 0.75;
		slope += to / max(d, 0.001) * cos(ring * 24.0) * exp(-pow(ring * 5.0, 2.0))
				* exp(-age * 1.9) * 0.17 * steps[i].w;
	}
	// 공명 파동은 빛만이 아니라 진짜 물결로도 지나간다.
	float wave_gap = wave_radius - distance(world_pos, wave_origin);
	slope += normalize(p - wave_origin.xz + 0.001) * sin(wave_gap * 9.0)
			* exp(-pow(wave_gap / 0.8, 2.0)) * wave_strength * 0.16;

	vec3 n = normalize(vec3(slope.x, 1.0, slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float alive = restored_at(world_pos);
	// 얕은 물 아래로 포석이 희미하게 보인다.
	vec2 stone = p * vec2(1.6, 2.4);
	stone.x += floor(stone.y) * 0.5;
	vec2 f = abs(fract(stone) - 0.5);
	float joint = smoothstep(0.38, 0.48, max(f.x, f.y));
	float paving = (0.85 + 0.35 * hash21(floor(stone))) * (1.0 - 0.45 * joint);
	ALBEDO = mix(night_water, dawn_water, alive) * mix(1.0, paving, near * 0.55);
	ROUGHNESS = mix(0.05, 0.13, rain * (1.0 - near * 0.5));
	SPECULAR = 0.85;
	EMISSION = world_light(world_pos, 1.0);
}
