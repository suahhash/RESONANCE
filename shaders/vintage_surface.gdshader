shader_type spatial;
// 1950~60년대 실내의 겉면: 월넛, 무광 칠, 벽, 마룻바닥, 종이, 직물.
// 사진 무늬 대신 셰이더가 결과 붓 자국과 닳은 자리를 그린다. 값은 재질마다 인스펙터에서 바꾼다.
#include "res://shaders/include/painterly.gdshaderinc"

uniform vec3 color : source_color = vec3(0.4);
uniform vec3 deep_color : source_color = vec3(0.2);
// 켜면 모델에 칠해 둔 색을 곱한다(소품).
uniform bool use_model_color = false;
uniform float rough : hint_range(0.0, 1.0) = 0.8;

group_uniforms paint;
uniform float brush : hint_range(0.0, 1.0) = 0.4;
uniform float brush_size : hint_range(0.01, 0.6) = 0.12;
// 물감의 두께가 빛에 드러나는 정도. 0이면 평평하다.
uniform float relief : hint_range(0.0, 1.0) = 0.16;

group_uniforms wood;
// 0이면 나뭇결이 없다.
uniform float wood_grain : hint_range(0.0, 1.0) = 0.0;
// 눕힌 면의 결 방향. 세운 면은 upright가 켜져 있으면 위아래로 흐른다.
uniform vec2 grain_direction = vec2(0.0, 1.0);
uniform bool upright = true;
// 마루판의 너비(m). 0이면 이음매가 없다.
uniform float plank_width : hint_range(0.0, 0.5) = 0.0;

group_uniforms age;
// 칠이 닳아 속이 드러난 정도와 그 색.
uniform float wear : hint_range(0.0, 1.0) = 0.2;
uniform vec3 worn_color : source_color = vec3(0.5);
uniform float stain : hint_range(0.0, 1.0) = 0.3;
uniform float cracks : hint_range(0.0, 1.0) = 0.0;

group_uniforms wall;
// 벽 아래쪽을 다른 색으로 칠한 높이(m). 0이면 쓰지 않는다.
uniform float dado_height = 0.0;
uniform vec3 dado_color : source_color = vec3(0.2);
uniform float wallpaper : hint_range(0.0, 1.0) = 0.0;

group_uniforms cloth;
uniform float weave : hint_range(0.0, 1.0) = 0.0;
uniform float weave_size : hint_range(0.001, 0.05) = 0.006;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float crack_lines(vec2 p) {
	p += (vec2(paint_noise(p * 3.0), paint_noise(p * 3.0 + 9.0)) - 0.5) * 0.5;
	float line = abs(paint_noise(p * 1.3) - 0.5);
	return (1.0 - smoothstep(0.002, 0.012, line)) * smoothstep(0.52, 0.72, paint_noise(p * 0.55 + 4.0));
}

void fragment() {
	vec3 n = abs(world_normal);
	bool lying = n.y > 0.5;
	vec2 uv = lying ? world_pos.xz : (n.x > n.z ? world_pos.zy : world_pos.xy);
	vec3 base = color;
	vec3 deep = deep_color;
	float roughness = rough;

	if (wood_grain > 0.0) {
		vec2 dir = lying ? normalize(grain_direction) : (upright ? vec2(0.0, 1.0) : vec2(1.0, 0.0));
		float along = dot(uv, dir);
		float across = dot(uv, vec2(-dir.y, dir.x));
		float board = 0.0;
		float seam = 0.0;
		if (plank_width > 0.0) {
			board = floor(across / plank_width);
			float offset = paint_hash(vec2(board, 3.0)) * 3.0;
			float row = floor((along + offset) / 1.7);
			seam = smoothstep(plank_width * 0.5 - 0.006, plank_width * 0.5 - 0.001, abs(fract(across / plank_width) - 0.5) * plank_width);
			seam = max(seam, 1.0 - smoothstep(0.001, 0.005, abs(fract((along + offset) / 1.7)) * 1.7));
			board = board * 7.0 + row * 13.0;
		}
		vec2 g = vec2(across + board, along + board * 3.1);
		float wander = quick_noise(vec2(g.x * 5.0, g.y * 0.9)).x;
		float rings = sin(g.x * 95.0 + wander * 15.0 + quick_noise(vec2(g.x * 22.0, g.y * 2.0)).x * 3.5) * 0.5 + 0.5;
		float pores = quick_noise(vec2(g.x * 420.0, g.y * 11.0)).x;
		float tone = (paint_hash(vec2(board, 1.0)) - 0.5) * 0.35;
		float amount = clamp(rings * 0.55 + wander * 0.35 + (pores - 0.5) * 0.35 + tone, 0.0, 1.0);
		base = mix(base, mix(deep, base, amount), wood_grain);
		base *= 1.0 - 0.72 * seam;
		roughness += (pores - 0.5) * 0.12;
	}
	if (dado_height > 0.0 && !lying) {
		float edge = world_pos.y - dado_height + (quick_noise(vec2(uv.x * 30.0, 1.0)).x - 0.5) * 0.006;
		float lower = 1.0 - smoothstep(0.0, 0.004, edge);
		if (wallpaper > 0.0) {
			// 옛 벽지의 가는 줄. 인쇄가 바래 군데군데 흐리다.
			float stripe = smoothstep(0.30, 0.36, abs(fract(uv.x / 0.16) - 0.5)) * 0.6
					+ (1.0 - smoothstep(0.012, 0.03, abs(fract(uv.x / 0.16) - 0.5))) * 0.7;
			base = mix(base, deep, stripe * wallpaper * (0.45 + 0.55 * quick_noise(uv * 2.3).x) * (1.0 - lower));
		}
		base = mix(base, dado_color, lower);
	}
	if (weave > 0.0) {
		vec2 t = uv / weave_size;
		float fade = 1.0 - smoothstep(0.25, 0.8, max(fwidth(t.x), fwidth(t.y)));
		float thread = sin(t.x * 6.283) * sin(t.y * 6.283);
		base *= 1.0 + (thread * 0.25 * fade + (quick_noise(uv * 90.0).x - 0.5) * 0.3) * weave;
	}
	if (use_model_color) {
		base *= pow(COLOR.rgb, vec3(2.2)) * 2.0;
	}

	// 닳은 자리, 얼룩, 갈라진 금, 그리고 붓 자국.
	// 닳은 자리는 큰 얼룩이 아니라 잘게 부서진 가장자리를 갖는다.
	float chips = quick_noise(uv * 3.1 + 5.0).x * 0.42 + quick_noise(uv * 13.0).x * 0.30 + quick_noise(uv * 47.0).x * 0.28;
	float patches = smoothstep(0.60, 0.74, chips) * 0.7;
	float scratches = smoothstep(0.80, 0.90, quick_noise(uv * vec2(7.0, 95.0)).x * 0.55 + quick_noise(uv * 4.0 + 8.0).x * 0.45);
	base = mix(base, worn_color, clamp(patches * 0.75 + scratches * 0.6, 0.0, 1.0) * wear);
	base *= 1.0 - stain * 0.45 * smoothstep(0.45, 0.85, quick_noise(uv * 1.1 + 2.0).x * 0.7 + quick_noise(uv * 4.5).x * 0.3);
	if (cracks > 0.0) {
		base *= 1.0 - cracks * 0.55 * crack_lines(uv);
	}
	vec3 paint = brush_paint(uv + n.zy * 3.0, brush_size);
	base *= 1.0 + paint.x * brush * 0.75;
	NORMAL = normalize((VIEW_MATRIX * vec4(paint_relief(normalize(world_normal), paint.yz, relief), 0.0)).xyz);

	ALBEDO = max(base, 0.0);
	ROUGHNESS = clamp(roughness + patches * wear * 0.2, 0.05, 1.0);
	SPECULAR = 0.35;
}
