// 물감으로 칠한 듯한 겉면. 여러 재질이 함께 쓴다.

float paint_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float paint_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(paint_hash(i), paint_hash(i + vec2(1.0, 0.0)), f.x),
			mix(paint_hash(i + vec2(0.0, 1.0)), paint_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 아래 두 그림은 tools/make_paint_texture.py가 위와 같은 수식으로 미리 그려 둔 것이다.
// 화면의 점마다 붓질 아홉 개를 계산하던 것을 그림 한 번 읽기로 바꿔 훨씬 가볍다.
uniform sampler2D stroke_map : hint_default_black, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_map : hint_default_black, repeat_enable, filter_linear;
const float STROKE_CELLS = 40.0;
const float NOISE_SIZE = 512.0;

// paint_noise와 value_noise(x는 앞의 것, y는 뒤의 것)를 그림에서 한 번에 읽는다.
// 아주 가는 선이나 기울기를 구할 때는 정밀도가 모자라므로 원래 함수를 쓴다.
vec2 quick_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(noise_map, (i + f + 0.5) / NOISE_SIZE, 0.0).rg;
}

// 짧은 붓질을 겹쳐 칠한 자국. size는 붓의 너비(m). 평균이 0이라 전체 밝기를 바꾸지 않는다.
float brush_strokes(vec2 p, float size) {
	return texture(stroke_map, p / (size * 1.6 * STROKE_CELLS)).r - 0.5;
}

// 붓 자국의 밝기(x)와 물감이 쌓인 두께의 기울기(yz)를 한 번에 읽는다.
vec3 brush_paint(vec2 p, float size) {
	vec3 paint = texture(stroke_map, p / (size * 1.6 * STROKE_CELLS)).rgb;
	return vec3(paint.r - 0.5, paint.gb * 2.0 - 1.0);
}

// 기울기만큼 겉면을 눕혀, 빛이 비스듬히 닿을 때 물감의 두께가 드러나게 한다. 돌려주는 값은 월드 방향.
vec3 paint_relief(vec3 normal, vec2 slope, float relief) {
	vec3 n = abs(normal);
	vec3 tilt = n.y > 0.5 ? vec3(slope.x, 0.0, slope.y)
			: (n.x > n.z ? vec3(0.0, slope.y, slope.x) : vec3(slope.x, slope.y, 0.0));
	return normalize(normal - tilt * relief);
}
