shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// 빗줄기 하나. 가까운 것만 또렷하고 양 끝은 사라진다.

uniform vec3 color : source_color = vec3(0.55, 0.66, 0.82);
uniform float strength = 0.16;
// 이 거리(m)부터 안 보인다.
uniform float far_fade = 15.0;

void fragment() {
	float shape = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.65, UV.y)
			* (1.0 - abs(UV.x - 0.5) * 2.0);
	float away = length(VERTEX);
	ALBEDO = color;
	ALPHA = shape * strength * COLOR.a * smoothstep(0.6, 2.0, away) * (1.0 - smoothstep(far_fade * 0.6, far_fade, away));
}
