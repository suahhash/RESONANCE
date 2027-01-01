shader_type spatial;
// 물길을 막은 철문. 연결된 막대와 같은 빛이 안쪽에서 배어 나온다.
#include "res://shaders/include/world_common.gdshaderinc"

uniform vec3 iron : source_color = vec3(0.23, 0.25, 0.28);
uniform vec3 iron_alive : source_color = vec3(0.24, 0.33, 0.36);
// LinkedGlow가 막대에 맞춰 바꾼다.
uniform vec3 glow_color : source_color = vec3(0.0);
uniform float glow_energy = 0.0;

varying vec3 world_pos;
varying vec3 local_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_pos = VERTEX;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 p = local_pos.xy;
	// 가로로 덧댄 철판, 가장자리의 못, 가운데의 이음매.
	float band = abs(fract(p.y / 0.7) - 0.5) * 0.7;
	float seam = smoothstep(0.335, 0.35, band);
	float middle = 1.0 - smoothstep(0.008, 0.02, abs(p.x));
	vec2 rivet = vec2(abs(abs(p.x) - 1.34), abs(fract(p.y / 0.35) - 0.5) * 0.35);
	float head = 1.0 - smoothstep(0.03, 0.042, length(rivet));
	float rust = value_noise(p * vec2(3.0, 0.8)) * 0.5 + value_noise(p * 9.0) * 0.5;
	vec3 color = mix(iron, iron_alive, restored_at(world_pos)) * (0.65 + 0.6 * rust);
	ALBEDO = color * (1.0 - 0.6 * max(seam, middle)) + head * 0.06;
	METALLIC = 0.55;
	ROUGHNESS = 0.38 + 0.3 * rust;
	// 철판 사이의 틈에서 빛이 더 새어 나온다.
	EMISSION = glow_color * glow_energy * (0.16 + 0.8 * max(seam, middle)) + world_light(world_pos, 0.0);
}
