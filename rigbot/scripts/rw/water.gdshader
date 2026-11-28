shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_always;

// River water for the real world: rolling waves, a fresnel sheen, a dark deep colour.
// Works in both renderers (no screen/depth textures needed).

uniform vec4 shallow : source_color = vec4(0.16, 0.42, 0.46, 1.0);
uniform vec4 deep : source_color = vec4(0.03, 0.11, 0.16, 1.0);
uniform float wave_height = 0.12;
uniform float speed = 0.8;

varying vec3 world_pos;

float wave(vec2 p, float t) {
	return sin(p.x * 0.35 + t) * 0.5 + sin(p.y * 0.55 - t * 1.3) * 0.35 + sin((p.x + p.y) * 0.9 + t * 1.7) * 0.15;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * speed;
	VERTEX.y += wave(world_pos.xz, t) * wave_height;
	float e = 0.4;
	float hx = wave(world_pos.xz + vec2(e, 0.0), t) - wave(world_pos.xz - vec2(e, 0.0), t);
	float hz = wave(world_pos.xz + vec2(0.0, e), t) - wave(world_pos.xz - vec2(0.0, e), t);
	NORMAL = normalize(vec3(-hx * wave_height * 4.0, 1.0, -hz * wave_height * 4.0));
}

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(deep.rgb, shallow.rgb, 0.35 + 0.25 * sin(world_pos.x * 0.07 + world_pos.z * 0.05));
	ALBEDO = mix(col, vec3(0.75, 0.8, 0.9), fres * 0.5);
	ROUGHNESS = 0.06;
	METALLIC = 0.15;
	SPECULAR = 0.8;
	ALPHA = mix(0.82, 0.97, fres);
}
