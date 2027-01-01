shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// 비 맺힌 창. rain_time을 멈추면 빗방울도 허공에 멈춘다(studio_room.gd).

uniform float rain_time = 0.0;
uniform vec3 glass : source_color = vec3(0.2, 0.26, 0.33);
uniform vec3 drop : source_color = vec3(0.68, 0.78, 0.88);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float streaks(vec2 uv, float columns, float speed, float seed) {
	float column = floor(uv.x * columns);
	float offset = hash(vec2(column, seed));
	float y = uv.y * 1.6 - rain_time * speed * (0.6 + offset * 0.8) + offset * 9.0;
	float cell = floor(y);
	float chance = step(0.45, hash(vec2(column, cell + seed)));
	float along = fract(y);
	float width = abs(fract(uv.x * columns) - 0.5);
	return chance * smoothstep(0.12, 0.0, width) * smoothstep(0.75, 1.0, along) * (1.0 - step(0.995, along));
}

void fragment() {
	float rain = streaks(UV, 46.0, 1.5, 1.0) * 0.9 + streaks(UV, 27.0, 0.9, 7.0) * 0.6;
	// 유리에 맺혀 거의 움직이지 않는 물방울.
	vec2 grid = UV * vec2(34.0, 28.0);
	vec2 cell = floor(grid);
	vec2 jitter = vec2(hash(cell), hash(cell + 31.0)) * 0.6 + 0.2;
	float bead = smoothstep(0.13, 0.05, distance(fract(grid), jitter)) * step(0.72, hash(cell + 77.0));
	float wet = clamp(rain + bead * 0.55, 0.0, 1.0);
	ALBEDO = mix(glass, drop, wet);
	ALPHA = 0.3 + wet * 0.6;
}
