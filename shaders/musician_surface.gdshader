shader_type spatial;
// 주인공의 겉면. 색은 모델의 꼭짓점에 칠해 둔 것을 쓰고, 직물의 짜임과 붓 자국을 더한다.
// UV와 UV2에는 가만히 서 있을 때의 자리(m)가 들어 있어, 팔다리가 움직여도 무늬가 미끄러지지 않는다.
#include "res://shaders/include/painterly.gdshaderinc"

uniform float rough : hint_range(0.0, 1.0) = 0.9;

group_uniforms paint;
uniform float brush : hint_range(0.0, 1.0) = 0.3;
uniform float brush_size : hint_range(0.005, 0.2) = 0.04;

group_uniforms cloth;
// 헤링본 짜임이 보이는 정도와 실 한 가닥의 너비(m).
uniform float weave : hint_range(0.0, 1.0) = 0.0;
uniform float thread : hint_range(0.0005, 0.02) = 0.0022;
// 여러 색 실이 섞여 생기는 희끗한 점.
uniform float fleck : hint_range(0.0, 1.0) = 0.0;
// 모직의 보풀이 빛을 받아 가장자리가 부드럽게 밝아지는 정도.
uniform float fuzz : hint_range(0.0, 1.0) = 0.0;

group_uniforms state;
// 1이면 온전하고 0이면 보이지 않는다. 반투명 대신 점점이 흩어져 사라진다.
uniform float solidity : hint_range(0.0, 1.0) = 1.0;

float herringbone(vec2 p) {
	vec2 q = p / thread;
	float column = floor(q.x / 7.0);
	float side = mod(column, 2.0) * 2.0 - 1.0;
	float fade = 1.0 - smoothstep(0.35, 1.1, max(fwidth(q.x), fwidth(q.y)));
	float twill = sin((q.y + side * q.x) * 2.1) * fade;
	// 멀리서는 실 대신 줄무늬의 옅은 명암만 남긴다.
	float stripe = side * 0.16 * (1.0 - smoothstep(0.5, 1.4, max(fwidth(q.x), fwidth(q.y)) / 3.0));
	return twill * 0.5 + stripe;
}

void fragment() {
	if (solidity < 0.999 && paint_hash(floor(FRAGCOORD.xy) + 0.5) >= solidity) {
		discard;
	}
	vec3 color = pow(COLOR.rgb, vec3(2.2));
	vec2 front = UV;
	vec2 side = vec2(UV2.x, UV.y);
	float turn = smoothstep(0.35, 0.65, UV2.y);
	float stroke = mix(brush_strokes(front, brush_size), brush_strokes(side + 3.0, brush_size), turn);
	color *= 1.0 + stroke * brush * 0.75;
	if (weave > 0.0) {
		color *= 1.0 + mix(herringbone(front), herringbone(side), turn) * weave * 0.45;
	}
	if (fleck > 0.0) {
		float dots = mix(quick_noise(front * 260.0).x, quick_noise(side * 260.0).x, turn);
		color *= 1.0 + (smoothstep(0.62, 0.9, dots) - 0.16) * fleck * 0.7;
	}
	ALBEDO = max(color, 0.0);
	ROUGHNESS = clamp(rough + stroke * 0.1, 0.05, 1.0);
	SPECULAR = 0.3;
	RIM = fuzz;
	RIM_TINT = 0.7;
}
