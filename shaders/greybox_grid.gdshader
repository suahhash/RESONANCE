shader_type spatial;
// 테스트 지형용 1m 격자. 월드 좌표를 쓰므로 상자 크기를 바꿔도 격자 간격이 유지된다.

uniform vec3 base_color : source_color = vec3(0.42, 0.44, 0.47);
uniform vec3 line_color : source_color = vec3(0.3, 0.32, 0.35);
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
	ALBEDO = mix(base_color, line_color, grid(uv));
	ROUGHNESS = 0.95;
}
