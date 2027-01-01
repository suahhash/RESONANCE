shader_type spatial;
// 테스트 지형용 1m 격자 + 공명 파동 + 색 복원.
// 월드 좌표를 쓰므로 파동이 바닥, 벽, 경사로를 이어서 타고 번진다.
// 아래 전역 값은 표현에만 쓰인다. 게임 판정은 ResonanceEmitter와 WorldRestorer가 한다.

global uniform vec3 wave_origin;
global uniform float wave_radius;
global uniform float wave_strength;

// 구역마다 재질이 달라서 색 복원도 구역별로 따로 번진다. WorldRestorer가 바꾼다.
uniform vec3 restore_origin = vec3(0.0);
uniform float restore_radius = 0.0;
uniform vec3 base_color : source_color = vec3(0.42, 0.44, 0.47);
uniform vec3 line_color : source_color = vec3(0.3, 0.32, 0.35);
uniform vec3 restored_floor : source_color = vec3(0.15, 0.29, 0.31);
uniform vec3 restored_wall : source_color = vec3(0.37, 0.33, 0.37);
uniform vec3 wave_color : source_color = vec3(0.62, 0.95, 0.9);
// 소리 오브젝트와 연결된 물체(문)가 스스로 내는 빛.
uniform vec3 glow_color : source_color = vec3(0.0);
uniform float glow_energy = 0.0;
uniform float line_width : hint_range(0.005, 0.1) = 0.02;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float grid(vec2 p) {
	vec2 d = abs(fract(p - 0.5) - 0.5);
	vec2 aa = fwidth(p);
	vec2 l = 1.0 - smoothstep(vec2(line_width), vec2(line_width) + aa * 1.5, d);
	// 멀리서는 격자를 서서히 지워 물결무늬를 막는다.
	float fade = 1.0 - smoothstep(0.2, 0.6, max(aa.x, aa.y));
	return max(l.x, l.y) * fade;
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 uv = world_pos.xz;
	if (n.x > n.y && n.x > n.z) {
		uv = world_pos.zy;
	} else if (n.z > n.y) {
		uv = world_pos.xy;
	}

	// 색 복원: 안쪽은 색이 돌아오고 경계가 은은하게 빛난다.
	float restore_gap = restore_radius - distance(world_pos, restore_origin);
	float restored = restore_radius > 0.0 ? smoothstep(0.0, 2.5, restore_gap) : 0.0;
	float restore_edge = restore_radius > 0.0 ? exp(-pow((restore_gap - 0.6) / 0.6, 2.0)) : 0.0;
	vec3 alive = mix(restored_wall, restored_floor, smoothstep(0.5, 0.8, world_normal.y));
	vec3 surface = mix(base_color, alive, restored);
	vec3 lines = mix(line_color, alive * 0.72, restored);
	ALBEDO = mix(surface, lines, grid(uv));
	ROUGHNESS = 0.95;

	// 공명 파동: 얇은 앞줄과 뒤따르는 옅은 여운.
	float wave_gap = wave_radius - distance(world_pos, wave_origin);
	float front = exp(-pow(wave_gap / 0.11, 2.0));
	float trail = wave_gap > 0.0 ? exp(-wave_gap / 0.9) * 0.22 : 0.0;
	EMISSION = glow_color * glow_energy;
	EMISSION += wave_color * (front + trail) * wave_strength + wave_color * restore_edge * 0.35;
}
