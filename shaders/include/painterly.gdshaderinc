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

// 짧은 붓질을 겹쳐 칠한 자국. size는 붓의 너비(m). 평균이 0이라 전체 밝기를 바꾸지 않는다.
// 칸마다 붓질 하나를 놓고, 이웃 칸의 붓질이 서로 덮게 한다.
float brush_strokes(vec2 p, float size) {
	p /= size * 1.6;
	vec2 cell = floor(p);
	float top = -1.0;
	float value = 0.5;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 id = cell + vec2(float(x), float(y));
			float order = paint_hash(id + 71.0);
			if (order <= top) {
				continue;
			}
			vec2 at = id + 0.5 + (vec2(paint_hash(id), paint_hash(id + 19.0)) - 0.5) * 0.7;
			float turn = 0.55 + (paint_hash(id + 43.0) - 0.5) * 1.5;
			vec2 away = p - at;
			vec2 q = vec2(away.x * cos(turn) + away.y * sin(turn), away.y * cos(turn) - away.x * sin(turn));
			// 붓털이 갈라진 끝.
			float bristle = paint_noise(vec2(q.x * 1.5, q.y * 17.0) + id * 5.0);
			if (abs(q.y) < 0.46 + bristle * 0.08 && abs(q.x) < 0.95 + bristle * 0.35) {
				top = order;
				value = paint_hash(id + 7.0) * 0.72 + bristle * 0.28;
			}
		}
	}
	return value - 0.5;
}
