shader_type canvas_item;
// 귀를 기울일 때 화면 가장자리를 어둡게 한다. 가운데는 그대로 둔다.

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, 0.9);
	COLOR = vec4(0.02, 0.03, 0.05, smoothstep(0.18, 0.72, length(p)) * COLOR.a);
}
