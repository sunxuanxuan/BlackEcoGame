shader_type canvas_item;

// Soft surround for the second-level access gate. The door leaf and its
// braces sit inside the protected core; the rock shell beyond that core
// dissolves into the wall instead of ending on a hard silhouette.
varying vec2 local;
uniform vec2 core_center = vec2(0.0, -111.0);
uniform vec2 core_half = vec2(82.0, 125.0);
uniform float fade_width = 108.0;
uniform float roughness = 52.0;
uniform float base_alpha = 0.94;

float grain(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(grain(i), grain(i + vec2(1.0, 0.0)), f.x),
		mix(grain(i + vec2(0.0, 1.0)), grain(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	// Signed distance to a rounded core: negative inside, positive outside.
	vec2 q = abs(local - core_center) - core_half;
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
	float n = wash(local * 0.10) * 0.65 + wash(local * 0.035) * 0.35;
	float edge = d + (n - 0.5) * roughness;
	float soft = 1.0 - smoothstep(0.0, fade_width, edge);
	COLOR.a *= base_alpha * soft;
}
