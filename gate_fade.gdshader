shader_type canvas_item;

uniform vec2 origin;
varying vec2 local;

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
	// Door leaves use a draw transform. Keep the same mask on leaves and braces.
	local = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - origin;
}

void fragment() {
	float n = wash(local * 0.046) * 0.72 + wash(local * 0.2) * 0.28 - 0.5;
	float side = abs(local.x + 1.0) + n * 19.0;
	float crown = length(vec2(local.x, (local.y + 153.0) * 1.07)) + n * 22.0;
	float edge = local.y < -153.0 ? crown : side;
	COLOR.a *= 0.95 * (1.0 - smoothstep(59.0, 82.0, edge));
}
