shader_type canvas_item;
render_mode unshaded;
// 아날로그 필름과 옛 인쇄물의 느낌. 화면을 휘거나 흔들지 않고, 줄무늬 잡음도 넣지 않는다.
// 모든 값은 FilmLook이 챕터별 FilmProfile과 설정을 섞어 넣는다.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;

group_uniforms grain;
uniform float grain : hint_range(0.0, 1.0) = 0.4;
uniform float grain_size : hint_range(0.5, 4.0) = 1.2;
uniform float grain_rate : hint_range(1.0, 30.0) = 14.0;
uniform float print_grain : hint_range(0.0, 1.0) = 0.3;

group_uniforms halation;
uniform float halation : hint_range(0.0, 1.0) = 0.4;
uniform float halation_threshold : hint_range(0.2, 0.95) = 0.55;
uniform vec3 halation_color : source_color = vec3(1.0, 0.42, 0.22);

group_uniforms color;
uniform float saturation : hint_range(0.0, 1.5) = 1.0;
uniform float contrast : hint_range(0.5, 1.5) = 1.0;
uniform float black_lift : hint_range(0.0, 0.2) = 0.02;
uniform vec3 shadow_tint : source_color = vec3(0.5);
uniform vec3 light_tint : source_color = vec3(0.5);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.3;

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

float hash(vec2 p) {
	// 가로세로 결이 보이지 않는 무작위 값.
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float speck(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 크기가 다른 두 겹의 알갱이. 평균이 0이라 화면 밝기를 바꾸지 않는다.
float grains(vec2 p) {
	p = mat2(vec2(0.829, 0.559), vec2(-0.559, 0.829)) * p;
	return (speck(p) + 0.6 * speck(p.yx * 1.9 + 17.0)) / 1.6 - 0.5;
}

// 밝은 빛이 필름 뒷면에서 되비쳐 가장자리로 붉게 새는 정도.
float spill(vec2 uv, float lod, float threshold) {
	vec3 c = textureLod(screen, uv, lod).rgb;
	return max(max(c.r, max(c.g, c.b)) - threshold, 0.0) / (1.0 - threshold);
}

void fragment() {
	// 720줄을 기준으로 알갱이와 번짐의 크기를 맞춰, 해상도가 달라도 같은 느낌이 나게 한다.
	float scale = max((1.0 / SCREEN_PIXEL_SIZE.y) / 720.0, 0.25);
	vec3 c = textureLod(screen, SCREEN_UV, 0.0).rgb;

	if (halation > 0.001) {
		float lod = log2(scale);
		float glow = spill(SCREEN_UV, max(2.2 + lod, 0.0), halation_threshold) * 0.5
				+ spill(SCREEN_UV, max(3.6 + lod, 0.0), halation_threshold * 0.72) * 0.45
				+ spill(SCREEN_UV, max(4.9 + lod, 0.0), halation_threshold * 0.5) * 0.3;
		float own = smoothstep(halation_threshold, 1.0, max(c.r, max(c.g, c.b)));
		vec3 rim = halation_color * clamp(glow, 0.0, 1.0) * halation * (1.0 - own * 0.85);
		c = 1.0 - (1.0 - c) * (1.0 - clamp(rim * 0.55, 0.0, 1.0));
	}

	float light = dot(c, LUMA);
	c = mix(vec3(light), c, saturation);
	c = max((c - 0.22) * contrast + 0.22, 0.0);
	// 어두운 곳과 밝은 곳에 서로 다른 잉크색을 아주 옅게 섞는다. 밝기는 그대로 두고 색만 기울인다.
	light = clamp(dot(c, LUMA), 0.0, 1.0);
	vec3 low = shadow_tint - dot(shadow_tint, LUMA);
	vec3 high = light_tint - dot(light_tint, LUMA);
	c += (low * (1.0 - light) * smoothstep(0.0, 0.12, light + 0.03) * 0.35 + high * light * 0.5) * tint_amount;
	c += black_lift * pow(1.0 - light, 5.0) * (0.75 + 0.5 * shadow_tint);

	// 중간 밝기에서 가장 잘 보이고, 아주 어둡거나 밝은 곳에서는 잦아든다.
	float middle = sqrt(clamp(light, 0.0, 1.0)) * (1.0 - light * 0.8) + 0.10;
	vec2 cell = FRAGCOORD.xy / (grain_size * scale);
	c *= 1.0 + grains(cell * 0.62 + 300.0) * print_grain * 0.38;
	float tick = floor(TIME * grain_rate);
	vec2 jump = vec2(hash(vec2(tick, 3.1)), hash(vec2(7.7, tick))) * 913.0;
	vec3 film = vec3(grains(cell + jump)) + 0.25 * vec3(grains(cell + jump + 31.0), 0.0, grains(cell + jump + 67.0));
	c += film * grain * 0.20 * middle;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
