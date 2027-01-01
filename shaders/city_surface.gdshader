shader_type spatial;
// 건물과 소품의 겉면. 색은 모델의 꼭짓점에 칠해 둔 것을 쓴다.
// 침묵 속에서는 색이 빠져 있다가, 복원이 지나가면 제 색이 돌아온다.
#include "res://shaders/include/world_common.gdshaderinc"
#include "res://shaders/include/painterly.gdshaderinc"

// 물감으로 칠한 듯한 붓 자국의 세기.
uniform float brush : hint_range(0.0, 1.0) = 0.5;
// 물감의 두께가 빛에 드러나는 정도. 0이면 평평하다.
uniform float relief : hint_range(0.0, 1.0) = 0.22;

// 비에 젖은 정도. Rain이 바꾼다.
uniform float wetness : hint_range(0.0, 1.0) = 1.0;
uniform vec3 dead_tint : source_color = vec3(0.90, 0.94, 1.0);

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 uv = n.y > 0.5 ? world_pos.xz : (n.x > n.z ? world_pos.zy : world_pos.xy);
	vec3 color = pow(COLOR.rgb, vec3(2.2));
	// UV.y가 1이면 회벽: 얼룩과 빗물 자국. 0이면 매끈한 물건.
	float stain = quick_noise(uv * vec2(1.7, 0.33)).y * 0.6 + quick_noise(uv * 5.0).y * 0.25 + quick_noise(uv * 17.0).y * 0.15;
	color *= mix(1.0, 0.72 + 0.5 * stain, UV.y);
	vec3 paint = brush_paint(uv, mix(0.05, 0.16, UV.y));
	color *= 1.0 + paint.x * brush * 0.62;
	NORMAL = normalize((VIEW_MATRIX * vec4(paint_relief(normalize(world_normal), paint.yz, relief), 0.0)).xyz);
	// 물에 잠겼던 높이까지 어둡게 젖어 있다.
	float tide = 1.0 - smoothstep(0.05, 0.75, world_pos.y + quick_noise(uv * 2.3).y * 0.35);
	color *= 1.0 - 0.5 * tide * UV.y;
	float grey = dot(color, vec3(0.3, 0.55, 0.15));
	ALBEDO = mix(vec3(grey) * dead_tint, color, restored_at(world_pos));
	ROUGHNESS = mix(UV.x, min(UV.x, mix(0.62, 0.22, smoothstep(0.5, 0.9, world_normal.y))), wetness * 0.8);
	EMISSION = world_light(world_pos, world_normal.y);
}
