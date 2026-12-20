extends RefCounted

# One wavefront definition for every echo. The levels clip this front against
# solid terrain; the menu's distant echo only scales the same curve in space
# and time.
const ARC_STEPS := 128
const STEP_ANGLE := TAU / ARC_STEPS
const DURATION := 0.76
const SPACING := 0.158

enum Style { DUST, SOFT, CHARCOAL }

static func reach(power: float) -> float:
	return 46.0 + 102.0 * power

static func ring_radius(reach: float, u: float) -> float:
	return 3.0 + (reach - 3.0) * u * (1.46 - 0.46 * u)

static func ring_alpha(power: float, u: float, index: int) -> float:
	return minf(power, 1.0) * pow(1.0 - u, 1.32) * (1.0 - 0.18 * index) * smoothstep(0.0, 0.105, u)

static func material(style: int) -> ShaderMaterial:
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://echo.gdshader")
	shader.set_shader_parameter("style", style)
	return shader

static func write_front(shader: ShaderMaterial, reach: float, power: float, age: float) -> void:
	var a := clampf(age / DURATION, 0.0, 1.0)
	var b := clampf((age - SPACING) / DURATION, 0.0, 1.0)
	shader.set_shader_parameter("front", Vector2(ring_radius(reach, a), ring_radius(reach, b)))
	shader.set_shader_parameter("strength", Vector2(ring_alpha(power, a, 0), ring_alpha(power, b, 1)))
	shader.set_shader_parameter("age", age)
