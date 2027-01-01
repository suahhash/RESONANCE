shader_type spatial;
// 창문 유리. 켜진 정도는 CityWindows가 창문마다 따로 정한다.
// INSTANCE_CUSTOM: x 밝기, y 빛의 색, z 커튼, w 무작위 값

uniform vec3 glass : source_color = vec3(0.07, 0.085, 0.11);
uniform vec3 warm : source_color = vec3(1.0, 0.66, 0.34);
uniform vec3 pale : source_color = vec3(1.0, 0.87, 0.68);
uniform float brightness = 1.7;

varying flat vec4 info;

void vertex() {
	info = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = UV - 0.5;
	// 창살: 세로 하나, 위쪽에 가로 하나.
	float bar = max(step(abs(p.x), 0.03), step(abs(p.y + 0.2), 0.022));
	bar = max(bar, max(step(0.455, abs(p.x)), step(0.47, abs(p.y))));
	float curtain = smoothstep(0.10 + info.z * 0.22, 0.5, abs(p.x));
	float fold = 0.88 + 0.12 * sin(p.x * 70.0 + info.w * 20.0);
	// 방 안쪽의 등은 위에서 비춘다.
	float room = 0.62 + 0.55 * smoothstep(0.55, -0.45, p.y) * smoothstep(0.75, 0.0, length(p - vec2((info.w - 0.5) * 0.4, -0.25)));
	vec3 light = mix(warm, pale, info.y) * room * mix(1.0, 0.62 * fold, curtain);
	ALBEDO = mix(glass, vec3(0.19, 0.20, 0.22), bar);
	ROUGHNESS = mix(0.12, 0.7, bar);
	SPECULAR = 0.6;
	EMISSION = light * info.x * brightness * (1.0 - bar * 0.93);
}
