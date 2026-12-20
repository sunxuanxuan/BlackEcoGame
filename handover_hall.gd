extends Node2D

# Chapter 2 opening: a quiet, torch-lit handover hall. Everything is illustrated
# here and deliberately ignored by throwing, echoes, checkpoints and collisions.

const Fire = preload("res://fire.gd")

const TORCHES := [
	Vector2(8250, 485), Vector2(8730, 410), Vector2(9130, 520), Vector2(9600, 400),
	Vector2(10400, 400), Vector2(10830, 510), Vector2(11130, 365), Vector2(11520, 500)]
const TORCH_RADIUS := [520.0, 480.0, 610.0, 760.0, 760.0, 620.0, 540.0, 520.0]
const TORCH_HALO := [300.0, 255.0, 260.0, 285.0, 285.0, 260.0, 250.0, 245.0]
const TORCH_PHASE := [0.0, 1.7, 3.1, 4.4, 5.8, 7.2, 8.5, 9.9]
const FLOOR := 800.0
const LAMP := Vector2(9990, 557)
const MURAL_SHIFT := -975.0
# The wound-down hoist, cart, loose boards and rubble used to sit between the
# first pit and the ramp. They now fill the gap between the mural and the pit.
const WRECK_SHIFT := -1220.0

class Layer extends Node2D:
	var hall
	var role := ""
	func _draw() -> void:
		if hall:
			hall.paint(self, role)

var time := 0.0
var _mine
var _ink: ShaderMaterial
var _mural: Layer
var _back: Layer
var _sway: Layer
var _glow: Layer
var _fires: Layer
var _front: Layer
var _halo: GradientTexture2D
var _rocks: Array[Dictionary] = []
var _motes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_mine = get_parent()
	_ink = _mine.strata.ink
	_halo = _make_halo()
	_build_rubble()
	_build_motes()
	# The painted panel and its plaster move together; the gate, spawn point and
	# the rest of the hall stay where they are.
	_mural = _layer("mural", -2, _ink)
	_mural.position.x = MURAL_SHIFT
	_back = _layer("back", -2, _ink)
	_sway = _layer("sway", -2, _ink)
	_glow = _layer("glow", -1, _additive())
	_fires = _layer("fires", -1, null)
	# Keep solid wreckage below the throw layer (z=-2, added after this hall).
	# Echo rings and the white surface trace then draw over every decoration.
	_front = _layer("front", -2, _ink)
	_fires.modulate = Color(1.0, 0.94, 0.82)

func _layer(role: String, z: int, mat: Material) -> Layer:
	var l := Layer.new()
	l.hall = self
	l.role = role
	l.z_index = z
	if mat:
		l.material = mat
	add_child(l)
	return l

func _additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m

func _make_halo() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.64, 1.0])
	gradient.colors = PackedColorArray([
		Color(1, 1, 1, 1), Color(1, 1, 1, 0.56), Color(1, 1, 1, 0.15), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex

func advance(delta: float) -> void:
	time += delta
	if _sway:
		_sway.queue_redraw()
		_glow.queue_redraw()
		_fires.queue_redraw()

func _flicker(i: int) -> float:
	var phase: float = TORCH_PHASE[i]
	return clampf(0.84 + 0.095 * sin(time * 7.1 + phase)
		+ 0.055 * sin(time * 12.3 + phase * 1.9) + 0.03 * sin(time * 21.0 + phase),
		0.68, 1.02)

# Passed into strata.illuminate every tick; the ink's hall light slots read these.
func sconce_lights() -> Array:
	var out: Array = []
	for i in TORCHES.size():
		out.append({
			"position": TORCHES[i],
			"power": 0.88 * _flicker(i),
			"radius": TORCH_RADIUS[i],
		})
	return out

func paint(canvas: Node2D, role: String) -> void:
	match role:
		"mural":
			_paint_mural_wall(canvas)
		"back":
			_paint_back(canvas)
		"sway":
			_paint_sway(canvas)
		"glow":
			_paint_glow(canvas)
		"fires":
			_paint_fires(canvas)
		"front":
			_paint_front(canvas)

func _tone(v: float, a := 1.0) -> Color:
	return Color(v, v, v, a)

# ---------------------------------------------------------------- back wall

func _paint_back(c: Node2D) -> void:
	_paint_beams(c)
	_paint_hoist(c)
	_paint_brackets(c)

func _paint_mural_wall(c: Node2D) -> void:
	_paint_plaster(c)
	_paint_mural(c)

func _paint_plaster(c: Node2D) -> void:
	# The handover is a compact two-figure scene. Keep the lit plaster panel a
	# little wider than the pair and let the raw rock close in on both sides.
	var wall := PackedVector2Array([
		Vector2(9570, 470), Vector2(9640, 404), Vector2(9800, 380), Vector2(10020, 360),
		Vector2(10190, 374), Vector2(10300, 398), Vector2(10410, 462), Vector2(10455, 565),
		Vector2(10430, 685), Vector2(10400, 786), Vector2(10240, 796), Vector2(10010, 800),
		Vector2(9800, 796), Vector2(9640, 780), Vector2(9580, 700), Vector2(9590, 590),
	])
	c.draw_colored_polygon(wall, _tone(0.39, 0.96))
	# Uneven, worn patches: lighter plaster islands and soot worn through to stone.
	var patches := [
		[Vector2(9665, 445), 30, 37, 0.21, 0.7], [Vector2(9800, 414), 48, 17, 0.23, 0.78],
		[Vector2(10010, 392), 62, 19, 0.25, 0.72], [Vector2(10240, 430), 38, 24, 0.22, 0.78],
		[Vector2(10315, 625), 38, 52, 0.25, 0.72], [Vector2(10190, 724), 42, 25, 0.21, 0.7],
		[Vector2(9720, 660), 35, 41, 0.22, 0.72], [Vector2(9870, 752), 45, 18, 0.24, 0.7],
	]
	for q in patches:
		_blob(c, q[0], q[1], q[2], q[3], q[4], 0.28, int(q[0].x * 3))
	# Ragged soot bites around the panel edge; they keep the plaster from reading
	# as a clean rectangle against the dark rock.
	for q in [[9588, 510, 12, 38], [9585, 628, 13, 42], [9600, 730, 22, 35],
			[9650, 412, 28, 14], [9770, 389, 28, 13], [9915, 371, 30, 12],
			[10070, 371, 26, 12], [10240, 395, 30, 14], [10350, 432, 22, 20],
			[10432, 520, 12, 35], [10445, 625, 12, 37], [10424, 733, 18, 30],
			[10330, 786, 30, 13], [10130, 797, 35, 12], [9920, 799, 35, 11],
			[9740, 790, 28, 12]]:
		_blob(c, Vector2(q[0], q[1]), q[2], q[3], 0.23, 0.64, 0.30,
			int(q[0] * 5 + q[1] * 3), (q[0] - 9990.0) * 0.0009)
	# Fine cracks and losses around the edges of the painted figure group.
	var cracks := [
		[Vector2(9650, 500), Vector2(9690, 532), Vector2(9675, 566)],
		[Vector2(10365, 495), Vector2(10320, 525), Vector2(10345, 560)],
		[Vector2(9730, 420), Vector2(9748, 444), Vector2(9718, 462)],
		[Vector2(10095, 755), Vector2(10050, 740), Vector2(10078, 714)],
		[Vector2(9845, 762), Vector2(9812, 745), Vector2(9820, 721)],
	]
	for line in cracks:
		_polyline_from_array(c, line, 0.24, 2.4, 0.85)
	# A few surviving stone courses show through behind the plaster.
	for q in [[Vector2(9720, 470), 55, 19, 0.31], [Vector2(9970, 598), 70, 19, 0.29],
			[Vector2(10190, 670), 56, 20, 0.29], [Vector2(9820, 690), 38, 15, 0.30]]:
		var a: Vector2 = q[0]
		c.draw_line(a, a + Vector2(q[1], -6), _tone(q[3], 0.48), 2.1, true)
		c.draw_line(a + Vector2(q[1] * 0.26, -3), a + Vector2(q[1] * 0.17, 13), _tone(q[3], 0.4), 1.8, true)
		c.draw_line(a + Vector2(q[1] * 0.68, -5), a + Vector2(q[1] * 0.74, 14), _tone(q[3], 0.46), 1.8, true)

func _paint_beams(c: Node2D) -> void:
	# Heavy cross-beam just under the roof: present as a dark silhouette, with
	# only its lower lip catching the sconces.
	_beam(c, Vector2(7905, 344), Vector2(11585, 339), 20, 0.145, 0.30)
	for p in [Vector2(8210, 356), Vector2(9020, 344), Vector2(9940, 348), Vector2(10840, 344), Vector2(11300, 354)]:
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 0), p + Vector2(9, 0),
			p + Vector2(5, 23), p + Vector2(-5, 22)]), _tone(0.18))
		c.draw_line(p + Vector2(-8, 1), p + Vector2(8, 1), _tone(0.34), 2.0, true)
	# One side brace is still whole; the other has lost its lower arm.
	_beam(c, Vector2(8250, 352), Vector2(8410, 300), 12, 0.13, 0.25)
	_beam(c, Vector2(11370, 352), Vector2(11240, 300), 12, 0.13, 0.25)
	_beam(c, Vector2(11240, 352), Vector2(11170, 405), 10, 0.15, 0.29)
	# A broken stub of a second beam hangs down above the hoist.
	_beam(c, Vector2(10610, 350), Vector2(10820, 366), 16, 0.15, 0.27)
	_beam(c, Vector2(10820, 366), Vector2(10870, 402), 13, 0.14, 0.25)
	# Two heavier wall posts frame the painted wall. Their knee braces lean
	# toward the top beam like the surviving staging elsewhere in the mine.
	for post_x in [8915.0, 11005.0]:
		_beam(c, Vector2(post_x, 792), Vector2(post_x - 12.0, 342), 23, 0.135, 0.28)
		_beam(c, Vector2(post_x + 1.0, 548), Vector2(post_x + 94.0, 342), 12, 0.125, 0.23)
		_beam(c, Vector2(post_x - 43.0, 586), Vector2(post_x - 19.0, 502), 10, 0.125, 0.22)
		for band_y in [408.0, 518.0, 690.0]:
			var lean: float = -12.0 * (792.0 - band_y) / 450.0
			c.draw_line(Vector2(post_x + lean - 13.0, band_y), Vector2(post_x + lean + 13.0, band_y),
				_tone(0.19), 4.0, true)
			c.draw_circle(Vector2(post_x + lean - 9.0, band_y), 2.5, _tone(0.34))
			c.draw_circle(Vector2(post_x + lean + 9.0, band_y), 2.5, _tone(0.34))

func _paint_mural(c: Node2D) -> void:
	# Neutral greys only: patina.gdshader reads red-minus-blue as a rim tag.
	var paint := Color(0.66, 0.66, 0.66, 0.96)
	var soft := Color(0.50, 0.50, 0.50, 0.82)
	var bright := Color(0.82, 0.82, 0.82, 0.84)
	var shade := Color(0.27, 0.27, 0.27, 0.82)
	# Painted ground wash anchors the figures to the wall. Keep the wash close
	# to the figures so the scene reads as one compact handover, not a long cast.
	for i in 2:
		var x0 := 9795.0 + i * 205.0
		c.draw_line(Vector2(x0, 728 + 5 * sin(i * 1.9)), Vector2(x0 + 180, 720 + 7 * sin(i * 2.2)),
			_tone(0.44, 0.34), 4.0, true)

	var left_foot := Vector2(9830, 742)
	var right_foot := Vector2(10150, 742)
	var left_hand := Vector2(LAMP.x - 21, LAMP.y + 13)
	var right_hand := Vector2(LAMP.x + 21, LAMP.y + 13)
	_paint_pilgrim(c, left_foot, 0.90, 1, left_hand, paint, soft, bright, shade)
	_paint_pilgrim(c, right_foot, 0.90, -1, right_hand, paint, soft, bright, shade)
	_paint_painted_lamp(c, paint, soft, bright, shade)
	# Fingers fold over the handle of the shared lamp.
	c.draw_circle(left_hand, 7.4, paint)
	c.draw_circle(right_hand, 7.4, paint)
	c.draw_arc(left_hand, 7.4, 0.2, 2.3, 9, bright, 1.8, true)
	c.draw_arc(right_hand, 7.4, 0.8, 2.9, 9, bright, 1.8, true)

	# Flaking plaster takes a few deliberate bites out of the paint, never the
	# meeting of the hands. Each patch uses the wall tone again.
	var losses := [
		[Vector2(9700, 498), 30, 40, -0.10], [Vector2(10275, 545), 28, 36, 0.10],
		[Vector2(9970, 765), 36, 13, 0.02], [Vector2(10150, 454), 38, 16, 0.04],
	]
	for q in losses:
		_blob(c, q[0], q[1], q[2], 0.30, 0.88, 0.30, int(q[0].x * 7 + q[0].y), q[3])
	# Dark lines of age bleeding through the most obscure parts of the painting.
	for q in [
		[Vector2(9660, 590), Vector2(9695, 612), Vector2(9678, 638)],
		[Vector2(10360, 600), Vector2(10322, 620), Vector2(10342, 650)],
		[Vector2(9990, 612), Vector2(9960, 634), Vector2(9978, 654)],
		[Vector2(10240, 750), Vector2(10215, 730), Vector2(10235, 710)],
	]:
		_polyline_from_array(c, q, 0.24, 2.1, 0.7)

func _paint_pilgrim(c: Node2D, foot: Vector2, s: float, facing: int, hand_world: Vector2,
		paint: Color, soft: Color, bright: Color, shade: Color) -> void:
	c.draw_set_transform(foot, 0.0, Vector2(facing * s, s))
	var hand := Vector2((hand_world.x - foot.x) / (facing * s), (hand_world.y - foot.y) / s)
	# Boots and legs.
	c.draw_colored_polygon(PackedVector2Array([Vector2(-44, -128), Vector2(-12, -128),
		Vector2(-24, -12), Vector2(-55, -4)]), soft)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-55, -8), Vector2(-24, -8),
		Vector2(-16, 3), Vector2(-58, 4)]), soft)
	c.draw_colored_polygon(PackedVector2Array([Vector2(4, -128), Vector2(38, -128),
		Vector2(44, -4), Vector2(12, -4)]), soft)
	c.draw_colored_polygon(PackedVector2Array([Vector2(12, -8), Vector2(44, -8),
		Vector2(55, 3), Vector2(8, 3)]), soft)
	# Jacket and hips.
	c.draw_colored_polygon(PackedVector2Array([Vector2(-46, -200), Vector2(-22, -236),
		Vector2(20, -245), Vector2(52, -220), Vector2(44, -148), Vector2(48, -118),
		Vector2(-35, -116), Vector2(-48, -156)]), paint)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-31, -142), Vector2(16, -128),
		Vector2(35, -148), Vector2(37, -122), Vector2(-33, -119)]), shade)
	# Collar and neck.
	c.draw_colored_polygon(PackedVector2Array([Vector2(-9, -241), Vector2(22, -241),
		Vector2(28, -216), Vector2(2, -223)]), soft)
	# The reaching arm; it is drawn before the head so the shoulder stays clean.
	# The hands now meet ninety-odd pixels from each shoulder, which keeps the
	# arm shorter than the torso and reads as a human proportion at hall scale.
	var shoulder := Vector2(34, -215)
	var elbow := shoulder.lerp(hand, 0.52) + Vector2(4, 12)
	c.draw_polyline(PackedVector2Array([shoulder, elbow, hand]), paint, 19.0, true)
	c.draw_circle(shoulder, 12.0, paint)
	c.draw_circle(elbow, 11.0, paint)
	c.draw_circle(hand, 9.8, paint)
	c.draw_line(shoulder + Vector2(8, -7), elbow + Vector2(7, -4), bright, 2.3, true)
	c.draw_line(elbow + Vector2(4, -6), hand + Vector2(2, -7), bright, 2.1, true)
	# A resting arm on the far side hangs by the jacket.
	c.draw_polyline(PackedVector2Array([Vector2(-36, -198), Vector2(-50, -154), Vector2(-36, -122)]),
		soft, 19.0, true)
	# Head and the miner's helmet, both seen just off profile.
	c.draw_circle(Vector2(9, -254), 24.5, paint)
	c.draw_colored_polygon(PackedVector2Array([Vector2(9, -262), Vector2(27, -256),
		Vector2(35, -242), Vector2(12, -242), Vector2(7, -252)]), soft)
	c.draw_colored_polygon(PackedVector2Array([Vector2(26, -241), Vector2(32, -240),
		Vector2(31, -233), Vector2(24, -236)]), paint)
	var dome := PackedVector2Array()
	for i in 9:
		var a := PI - i * PI / 8.0
		dome.append(Vector2(8 + 30.0 * cos(a), -265.0 - 26.0 * sin(a)))
	dome.append(Vector2(38, -265))
	dome.append(Vector2(-22, -265))
	c.draw_colored_polygon(dome, paint)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-29, -267), Vector2(47, -267),
		Vector2(49, -255), Vector2(-26, -255)]), soft)
	c.draw_line(Vector2(-27, -266), Vector2(46, -267), bright, 3.1, true)
	var crest := PackedVector2Array()
	for i in 7:
		var a := PI - i * PI / 6.0
		crest.append(Vector2(8 + 27.0 * cos(a), -265.0 - 23.5 * sin(a)))
	c.draw_polyline(crest, bright, 2.2, true)
	# A couple of crease marks keep it a drawing rather than a flat icon.
	c.draw_line(Vector2(-8, -204), Vector2(10, -166), _tone(0.32, 0.55), 2.0, true)
	c.draw_line(Vector2(-30, -170), Vector2(-22, -141), _tone(0.32, 0.45), 2.0, true)
	c.draw_set_transform(Vector2.ZERO)

func _paint_painted_lamp(c: Node2D, paint: Color, soft: Color, bright: Color, shade: Color) -> void:
	c.draw_set_transform(LAMP, 0.0, Vector2(1.22, 1.22))
	# Short painted rays; they are only chalk marks until firelight finds them.
	for k in 12:
		var a := 0.26 + k * TAU / 12.0
		c.draw_line(Vector2.from_angle(a) * 45.0, Vector2.from_angle(a) * 59.0,
			_tone(0.66, 0.46), 1.6, true)
	# Hanging bail and cap. Only pale charcoal strokes: no light is emitted here.
	c.draw_arc(Vector2(0, -20), 19.0, PI, TAU, 14, bright, 3.4, true)
	c.draw_line(Vector2(-17, -22), Vector2(-15, -14), bright, 3.0, true)
	c.draw_line(Vector2(17, -22), Vector2(15, -14), bright, 3.0, true)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-17, -15), Vector2(17, -15),
		Vector2(13, -4), Vector2(-13, -4)]), bright)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-13, -4), Vector2(13, -4),
		Vector2(17, 23), Vector2(11, 32), Vector2(-11, 32), Vector2(-17, 23)]), bright)
	c.draw_polyline(PackedVector2Array([Vector2(-13, -4), Vector2(-17, 23), Vector2(-11, 32),
		Vector2(11, 32), Vector2(17, 23), Vector2(13, -4)]), _tone(0.94, 0.9), 3.0, true)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-8, 3), Vector2(8, 3),
		Vector2(10, 22), Vector2(-10, 22)]), shade)
	c.draw_colored_polygon(PackedVector2Array([Vector2(0, 4), Vector2(7, 17),
		Vector2(4, 23), Vector2(-4, 23), Vector2(-7, 17)]), _tone(0.96, 0.95))
	c.draw_line(Vector2(-19, 27), Vector2(19, 27), _tone(0.92, 0.9), 3.4, true)
	c.draw_line(Vector2(-15, -12), Vector2(15, -12), _tone(0.92, 0.9), 2.8, true)
	c.draw_line(Vector2(-12, 33), Vector2(12, 33), shade, 3.2, true)
	c.draw_set_transform(Vector2.ZERO)

func _paint_hoist(c: Node2D) -> void:
	c.draw_set_transform(Vector2(WRECK_SHIFT,0))
	var hub := Vector2(11175, 548)
	var r := 112.0
	# The dark A-frame that once carried the winding wheel.
	_beam(c, Vector2(10880, 790), hub + Vector2(-14, 0), 16, 0.17, 0.32)
	_beam(c, Vector2(11450, 790), hub + Vector2(10, 0), 16, 0.17, 0.32)
	_beam(c, Vector2(10945, 492), hub + Vector2(-35, -88), 12, 0.14, 0.26)
	# Rim, broken into a few surviving lengths. Gaps face down and to the left.
	for span in [[-2.92, -2.05], [-1.80, -0.50], [-0.22, 0.82], [1.08, 1.95], [2.23, 2.72]]:
		var a: float = span[0]
		var b: float = span[1]
		c.draw_arc(hub, r, a, b, 30, _tone(0.24, 0.96), 10.0, true)
		c.draw_arc(hub, r - 8.0, a + 0.025, b - 0.025, 28, _tone(0.46, 0.8), 3.0, true)
		for i in 3:
			var ang := lerpf(a, b, 0.18 + 0.3 * i)
			var dir := Vector2.from_angle(ang)
			c.draw_line(hub + dir * 14.0, hub + dir * (r - 12.0), _tone(0.26, 0.9), 4.4, true)
	# Jagged snapped ends of the missing arc.
	for side in [-1, 1]:
		var ang := -2.92 if side < 0 else 2.72
		var d := Vector2.from_angle(ang)
		c.draw_line(hub + d * (r - 5.0), hub + d * (r + 13.0) + Vector2(8, 3), _tone(0.31, 0.8), 3.0, true)
	# Hub rings and a small broken tooth left on the rim.
	c.draw_circle(hub, 16.0, _tone(0.13))
	c.draw_arc(hub, 16.0, 0, TAU, 24, _tone(0.41), 3.0, true)
	c.draw_circle(hub, 4.0, _tone(0.36))
	c.draw_line(hub + Vector2(70, -76), hub + Vector2(88, -95), _tone(0.36), 4.0, true)
	c.draw_line(hub + Vector2(88, -95), hub + Vector2(103, -96), _tone(0.29), 3.0, true)
	c.draw_set_transform(Vector2.ZERO)

func _paint_brackets(c: Node2D) -> void:
	for i in TORCHES.size():
		var p: Vector2 = TORCHES[i]
		# Forged scrolled bracket and a shallow drip pan, deliberately simple.
		c.draw_polyline(PackedVector2Array([p + Vector2(30, 34), p + Vector2(24, 20),
			p + Vector2(12, 12), p + Vector2(4, 8)]), _tone(0.13, 0.95), 5.0, true)
		c.draw_line(p + Vector2(30, 34), p + Vector2(29, 42), _tone(0.15), 3.0, true)
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 6), p + Vector2(9, 6),
			p + Vector2(7, 17), p + Vector2(3, 21), p + Vector2(-3, 21), p + Vector2(-7, 17)]),
			_tone(0.14))
		c.draw_line(p + Vector2(-8, 6), p + Vector2(8, 6), _tone(0.44), 2.0, true)
		c.draw_line(p + Vector2(-6, 16), p + Vector2(6, 16), _tone(0.26), 1.6, true)
		c.draw_circle(p + Vector2(4, 8), 2.4, _tone(0.36))

# --------------------------------------------------------------- foreground

func _paint_front(c: Node2D) -> void:
	# Thick rubble clusters are seeded once, so every revisit tells the same story.
	for cluster in [Vector2(8385, 784), Vector2(8590, 786), Vector2(9090, 787),
			Vector2(9730, 784), Vector2(10390, 788)]:
		_draw_rubble(c, cluster)
	c.draw_set_transform(Vector2(WRECK_SHIFT,0))
	_draw_rubble(c, Vector2(10800, 783))
	_draw_rubble(c, Vector2(11470, 788))
	c.draw_set_transform(Vector2.ZERO)
	_draw_left_rack(c)
	_draw_center_debris(c)
	_draw_hoist_debris(c)
	_draw_cart(c)
	_draw_loose_planks(c)

func _build_rubble() -> void:
	_rng.seed = 2026122103
	var clusters := [
		[8360.0, 55.0, 6, 34.0], [8560.0, 56.0, 5, 42.0], [9100.0, 115.0, 9, 29.0],
		[9700.0, 76.0, 5, 22.0], [10420.0, 96.0, 7, 25.0], [10810.0, 94.0, 7, 36.0],
		[11480.0, 88.0, 7, 30.0],
	]
	for cl in clusters:
		var cx: float = cl[0]
		var spread: float = cl[1]
		var count: int = cl[2]
		var max_w: float = cl[3]
		for k in count:
			var w := _rng.randf_range(max_w * 0.48, max_w)
			var h := w * _rng.randf_range(0.46, 0.82)
			var x := cx + _rng.randf_range(-spread, spread)
			var y := FLOOR - 3.0 - _rng.randf_range(0.0, 1.4)
			_rocks.append({"x": x, "y": y, "w": w, "h": h,
				"tone": _rng.randf_range(0.27, 0.43), "edge": _rng.randf_range(0.46, 0.65),
				"seed": _rng.randi()})
	# A handful of larger floor stones break up the tidy edge of the path.
	for q in [[8275.0, 34.0, 22.0], [8690.0, 30.0, 20.0], [8990.0, 46.0, 30.0],
			[9340.0, 26.0, 21.0], [10120.0, 30.0, 20.0], [10640.0, 39.0, 25.0],
			[11020.0, 46.0, 28.0], [11620.0, 32.0, 23.0]]:
		_rocks.append({"x": q[0], "y": FLOOR - 4.0, "w": q[1] * 0.62, "h": q[2],
			"tone": 0.37, "edge": 0.62, "seed": int(q[0] * 31)})

func _draw_rubble(c: Node2D, center: Vector2) -> void:
	for r in _rocks:
		if absf(r.x - center.x) > (58.0 if center.x < 9000.0 else 96.0):
			continue
		_draw_rock(c, r)

func _draw_rock(c: Node2D, r: Dictionary) -> void:
	var w: float = r.w
	var h: float = r.h
	var x: float = r.x
	var y: float = r.y
	var tone: float = r.tone
	var edge: float = r.edge
	var rng := RandomNumberGenerator.new()
	rng.seed = r.seed
	var lean := rng.randf_range(-0.25, 0.25)
	var pts := PackedVector2Array([
		Vector2(x - w * 0.53, y + 2.5),
		Vector2(x - w * 0.48 + lean * 10, y - h * 0.42),
		Vector2(x - w * 0.28 + lean * 12, y - h * 0.82),
		Vector2(x - w * 0.07 + lean * 8, y - h),
		Vector2(x + w * 0.17 + lean * 5, y - h * 0.84),
		Vector2(x + w * 0.37, y - h * 0.52),
		Vector2(x + w * 0.53, y + 2.5),
	])
	c.draw_colored_polygon(pts, _tone(tone, 1.0))
	# Short, dry facets: only the side turned toward the sconces catches an edge.
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(x - w * 0.37, y - h * 0.53), Vector2(x - w * 0.07 + lean * 8, y - h),
		Vector2(x + w * 0.03, y - h * 0.60), Vector2(x - w * 0.19, y - h * 0.30)]),
		_tone(tone + 0.09, 0.58))
	c.draw_polyline(PackedVector2Array([
		Vector2(x - w * 0.51, y - h * 0.12), Vector2(x - w * 0.41, y - h * 0.52),
		Vector2(x - w * 0.25 + lean * 12, y - h * 0.81), Vector2(x - w * 0.07 + lean * 8, y - h)]),
		_tone(edge, 0.9), 2.0, true)
	c.draw_line(Vector2(x + w * 0.05, y - h * 0.73), Vector2(x + w * 0.11, y - h * 0.45),
		_tone(tone * 0.55, 0.8), 1.8, true)
	if h > 23.0:
		c.draw_line(Vector2(x - w * 0.04, y - h * 0.35), Vector2(x + w * 0.31, y - h * 0.29),
			_tone(edge, 0.48), 1.7, true)

func _draw_left_rack(c: Node2D) -> void:
	# The splash of broken staging just past the gate; the floor under it is clear.
	_beam(c, Vector2(8340, 790), Vector2(8432, 636), 17, 0.22, 0.46)
	_beam(c, Vector2(8532, 790), Vector2(8468, 682), 15, 0.22, 0.43)
	_beam(c, Vector2(8234, 777), Vector2(8536, 735), 15, 0.23, 0.46)
	_beam(c, Vector2(8376, 710), Vector2(8490, 679), 11, 0.20, 0.37)
	_beam(c, Vector2(8440, 675), Vector2(8380, 642), 10, 0.20, 0.36)
	# Splintered end.
	c.draw_line(Vector2(8432, 636), Vector2(8402, 612), _tone(0.28), 3.0, true)
	c.draw_line(Vector2(8432, 636), Vector2(8448, 606), _tone(0.27), 2.5, true)
	c.draw_line(Vector2(8432, 636), Vector2(8460, 626), _tone(0.24), 2.3, true)
	# A bent iron strap hangs from the surviving post.
	c.draw_polyline(PackedVector2Array([Vector2(8428, 650), Vector2(8407, 666),
		Vector2(8404, 691), Vector2(8416, 708)]), _tone(0.17), 3.0, true)
	c.draw_line(Vector2(8430, 648), Vector2(8428, 637), _tone(0.35), 2.0, true)

func _draw_center_debris(c: Node2D) -> void:
	# At the left foot of the painting: a burst coal crate and its fallen lid.
	_beam(c, Vector2(9128, 788), Vector2(9170, 701), 13, 0.22, 0.43)
	_beam(c, Vector2(9270, 788), Vector2(9238, 711), 13, 0.23, 0.45)
	_beam(c, Vector2(9130, 735), Vector2(9268, 719), 13, 0.24, 0.47)
	_beam(c, Vector2(9118, 744), Vector2(9274, 758), 9, 0.20, 0.38)
	_beam(c, Vector2(9230, 716), Vector2(9385, 787), 11, 0.21, 0.40)
	c.draw_line(Vector2(9385, 787), Vector2(9418, 771), _tone(0.28), 2.5, true)
	c.draw_line(Vector2(9385, 787), Vector2(9377, 763), _tone(0.22), 2.2, true)
	for q in [[9170.0, 786.0, 25.0, 19.0, 0.29, 0.47, 36], [9202.0, 789.0, 17.0, 12.0, 0.24, 0.40, 74],
			[9254.0, 786.0, 20.0, 15.0, 0.26, 0.41, 19], [9336.0, 788.0, 15.0, 10.0, 0.23, 0.36, 53],
			[9105.0, 792.0, 14.0, 9.0, 0.22, 0.38, 61]]:
		_draw_rock(c, {"x": q[0], "y": q[1], "w": q[2], "h": q[3], "tone": q[4],
			"edge": q[5], "seed": q[6]})
	# A fallen timber trestle lies across the right foot of the painting.
	_beam(c, Vector2(10120, 785), Vector2(10256, 690), 14, 0.22, 0.43)
	_beam(c, Vector2(10400, 788), Vector2(10290, 694), 14, 0.23, 0.45)
	_beam(c, Vector2(10190, 738), Vector2(10382, 728), 13, 0.21, 0.40)
	_beam(c, Vector2(10256, 690), Vector2(10278, 722), 10, 0.19, 0.35)
	_beam(c, Vector2(10392, 735), Vector2(10492, 786), 13, 0.23, 0.44)
	c.draw_line(Vector2(10120, 785), Vector2(10086, 797), _tone(0.26), 2.6, true)
	c.draw_line(Vector2(10120, 785), Vector2(10118, 764), _tone(0.21), 2.3, true)
	c.draw_line(Vector2(10492, 786), Vector2(10522, 774), _tone(0.27), 2.4, true)
	# A snapped hook and a short length of chain still fixed to the left leg.
	c.draw_polyline(PackedVector2Array([Vector2(10208, 742), Vector2(10190, 756),
		Vector2(10194, 773)]), _tone(0.16), 2.9, true)
	c.draw_arc(Vector2(10194, 779), 7.0, -1.4, 1.7, 9, _tone(0.32), 2.4, true)
	# Two loose slats and a split block between the trestle and the cart.
	_beam(c, Vector2(10320, 791), Vector2(10558, 764), 12, 0.21, 0.39)
	_beam(c, Vector2(10448, 792), Vector2(10646, 779), 9, 0.20, 0.36)
	_draw_rock(c, {"x": 10298.0, "y": 792.0, "w": 36.0, "h": 27.0,
		"tone": 0.34, "edge": 0.58, "seed": 84})

func _draw_hoist_debris(c: Node2D) -> void:
	# The broken uprights of the winding frame stand behind the cart.
	c.draw_set_transform(Vector2(WRECK_SHIFT,0))
	_beam(c, Vector2(10910, 790), Vector2(10982, 596), 18, 0.22, 0.45)
	_beam(c, Vector2(11510, 790), Vector2(11428, 590), 19, 0.23, 0.47)
	_beam(c, Vector2(10978, 605), Vector2(11310, 580), 15, 0.21, 0.41)
	_beam(c, Vector2(11310, 580), Vector2(11436, 608), 13, 0.18, 0.35)
	_beam(c, Vector2(11428, 612), Vector2(11564, 668), 13, 0.19, 0.37)
	# Broken end of the crossbar and torn hangings.
	c.draw_line(Vector2(11310, 580), Vector2(11330, 554), _tone(0.27), 2.5, true)
	c.draw_line(Vector2(11310, 580), Vector2(11282, 557), _tone(0.23), 2.3, true)
	c.draw_polyline(PackedVector2Array([Vector2(11440, 622), Vector2(11423, 638),
		Vector2(11431, 657)]), _tone(0.15), 3.0, true)
	# A rusty hook left swinging on its chain.
	c.draw_line(Vector2(11554, 663), Vector2(11564, 700), _tone(0.18), 2.7, true)
	c.draw_arc(Vector2(11564, 712), 12.0, -0.35, 2.55, 11, _tone(0.31), 3.2, true)
	c.draw_arc(Vector2(11564, 712), 12.0, -0.35, 2.55, 11, _tone(0.17), 1.5, true)
	c.draw_set_transform(Vector2.ZERO)

func _draw_cart(c: Node2D) -> void:
	# The lower wheel just touches the floor; the tilt is gentle enough that no
	# corner, wheel or rim dips under the ground line.
	var origin := Vector2(11242 + WRECK_SHIFT, 756)
	c.draw_set_transform(origin, -0.40, Vector2(1.02, 1.02))
	# The wheels have turned out from under it; their rims stay as outline.
	for wx in [-48.0, 50.0]:
		c.draw_arc(Vector2(wx, 0), 24.0, 0, TAU, 22, _tone(0.27), 6.5, true)
		c.draw_arc(Vector2(wx, 0), 23.0, 0.35, 2.9, 18, _tone(0.58), 2.4, true)
		c.draw_circle(Vector2(wx, 0), 5.4, _tone(0.16))
		for k in 3:
			var a := 0.5 + k * 2.05
			c.draw_line(Vector2(wx, 0) + Vector2.from_angle(a) * 5.4,
				Vector2(wx, 0) + Vector2.from_angle(a) * 20.0, _tone(0.4), 2.2, true)
	# Tilted body: low dark silhouette, a lip and straps only where fire touches.
	c.draw_colored_polygon(PackedVector2Array([Vector2(-87, -119), Vector2(87, -119),
		Vector2(66, -18), Vector2(-63, -16)]), _tone(0.085))
	c.draw_colored_polygon(PackedVector2Array([Vector2(-77, -105), Vector2(77, -105),
		Vector2(59, -24), Vector2(-57, -23)]), _tone(0.15, 0.95))
	# A diagonal band of lighter wear catches the sconce across the broad face.
	c.draw_colored_polygon(PackedVector2Array([Vector2(-74, -53), Vector2(-37, -102),
		Vector2(-6, -102), Vector2(-55, -26), Vector2(-60, -26)]), _tone(0.19, 0.65))
	c.draw_line(Vector2(-89, -121), Vector2(89, -121), _tone(0.63), 5.2, true)
	c.draw_line(Vector2(-89, -116), Vector2(89, -116), _tone(0.22), 2.4, true)
	c.draw_line(Vector2(-88, -116), Vector2(-64, -18), _tone(0.42), 3.5, true)
	c.draw_line(Vector2(87, -119), Vector2(65, -18), _tone(0.42), 3.5, true)
	c.draw_line(Vector2(-64, -18), Vector2(65, -18), _tone(0.52), 3.7, true)
	c.draw_line(Vector2(-72, -72), Vector2(77, -72), _tone(0.35), 3.3, true)
	for q in [Vector2(-58, -102), Vector2(-36, -72), Vector2(-50, -45), Vector2(52, -102),
			Vector2(35, -72), Vector2(48, -45), Vector2(67, -100)]:
		c.draw_circle(q, 3.0, _tone(0.5))
	# The front rim has crumpled inward at one corner.
	c.draw_polyline(PackedVector2Array([Vector2(66, -118), Vector2(77, -92),
		Vector2(72, -75)]), _tone(0.62), 3.8, true)
	c.draw_line(Vector2(-77, -105), Vector2(-66, -28), _tone(0.44), 2.1, true)
	# A stray riveted patch on the tipped panel.
	c.draw_polyline(PackedVector2Array([Vector2(-25, -58), Vector2(8, -62), Vector2(22, -38),
		Vector2(-10, -32)]), _tone(0.33), 2.4, true)
	c.draw_circle(Vector2(-15, -50), 2.1, _tone(0.44))
	c.draw_circle(Vector2(10, -42), 2.1, _tone(0.44))
	c.draw_set_transform(Vector2(WRECK_SHIFT,0))
	# Coal has spilled from the crushed lip and settled under the rim.
	for q in [[11198, 794, 16, 12, 0.19, 0.36, 102], [11230, 794, 22, 15, 0.24, 0.42, 115],
			[11272, 795, 17, 12, 0.18, 0.36, 126], [11304, 794, 13, 10, 0.16, 0.31, 133],
			[11202, 788, 11, 9, 0.13, 0.29, 140], [11255, 790, 12, 10, 0.15, 0.33, 148]]:
		_draw_rock(c, {"x": q[0], "y": q[1], "w": q[2], "h": q[3], "tone": q[4],
			"edge": q[5], "seed": q[6]})
	# A lost rim piece lies just clear of the cart.
	c.draw_arc(Vector2(11492, 772), 27.0, 2.3, 5.2, 20, _tone(0.39), 5.5, true)
	c.draw_arc(Vector2(11492, 772), 27.0, 2.35, 4.55, 18, _tone(0.59), 2.0, true)
	for k in 3:
		c.draw_line(Vector2(11492, 772), Vector2(11492, 772) + Vector2.from_angle(2.8 + k * 0.8) * 27.0,
			_tone(0.31), 2.3, true)
	c.draw_set_transform(Vector2.ZERO)

func _draw_loose_planks(c: Node2D) -> void:
	# Collapsed planks and the snapped end of the staging cross the foot of the wreck.
	c.draw_set_transform(Vector2(WRECK_SHIFT,0))
	_beam(c, Vector2(11010, 783), Vector2(11312, 714), 14, 0.24, 0.47)
	_beam(c, Vector2(11408, 783), Vector2(11650, 752), 12, 0.21, 0.39)
	_beam(c, Vector2(11036, 792), Vector2(11374, 770), 9, 0.19, 0.34)
	_beam(c, Vector2(11536, 731), Vector2(11634, 690), 10, 0.18, 0.32)
	c.draw_line(Vector2(11312, 714), Vector2(11343, 699), _tone(0.27), 2.4, true)
	c.draw_line(Vector2(11312, 714), Vector2(11292, 696), _tone(0.22), 2.2, true)
	c.draw_line(Vector2(11650, 752), Vector2(11668, 738), _tone(0.25), 2.3, true)
	c.draw_set_transform(Vector2.ZERO)

func _beam(c: Node2D, a: Vector2, b: Vector2, width: float, tone: float, edge: float) -> void:
	var dir := b - a
	if dir.length_squared() < 0.01:
		return
	var n := dir.normalized().orthogonal() * width * 0.5
	c.draw_colored_polygon(PackedVector2Array([a - n, b - n, b + n, a + n]), _tone(tone))
	c.draw_line(a - n, b - n, _tone(edge, 0.88), maxf(1.3, width * 0.095), true)
	c.draw_line(a + n, b + n, _tone(maxf(0.03, tone - 0.12), 0.75), maxf(1.1, width * 0.065), true)
	if width > 11.0:
		var offset := n * 0.28
		c.draw_line(a + offset, b + offset, _tone(edge, 0.24), 1.2, true)

func _blob(c: Node2D, center: Vector2, rx: float, ry: float, tone: float, alpha: float,
		jag: float, seed_value: int, rotation := 0.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pts := PackedVector2Array()
	for i in 13:
		var a := TAU * i / 13.0
		var f := 1.0 + rng.randf_range(-jag, jag)
		var p := Vector2(cos(a) * rx * f, sin(a) * ry * f).rotated(rotation) + center
		pts.append(p)
	c.draw_colored_polygon(pts, _tone(tone, alpha))

func _polyline_from_array(c: Node2D, points: Array, tone: float, width: float, alpha: float) -> void:
	var pts := PackedVector2Array()
	for p in points:
		pts.append(p)
	c.draw_polyline(pts, _tone(tone, alpha), width, true)

# ----------------------------------------------------------- glow and flames

func _build_motes() -> void:
	_rng.seed = 2026122122
	for i in TORCHES.size():
		for k in 7:
			var a := _rng.randf() * TAU
			var r := _rng.randf_range(35.0, 165.0)
			_motes.append({
				"torch": i,
				"offset": Vector2(cos(a) * r, sin(a) * r * 0.75 + 22.0),
				"phase": _rng.randf() * TAU,
				"rate": _rng.randf_range(0.28, 0.58),
				"size": _rng.randf_range(1.1, 1.8),
			})

func _paint_glow(c: Node2D) -> void:
	for i in TORCHES.size():
		var p: Vector2 = TORCHES[i]
		var f := _flicker(i)
		var r: float = TORCH_HALO[i]
		c.draw_texture_rect(_halo, Rect2(p + Vector2(-r, -r - 6.0), Vector2(r, r) * 2.0),
			false, Color(1.0, 0.73, 0.43, 0.235 * f))
		c.draw_texture_rect(_halo, Rect2(p + Vector2(-76, -86), Vector2(152, 152)),
			false, Color(1.0, 0.87, 0.64, 0.31 * f))
		# The fire lays a flat, soft pool at the foot of the wall.
		c.draw_texture_rect(_halo, Rect2(p.x - 180, FLOOR - 85, 360, 175),
			false, Color(1.0, 0.72, 0.44, 0.13 * f))
	for m in _motes:
		var mphase: float = m.phase
		var p: Vector2 = TORCHES[m.torch]
		var t: float = time * m.rate + mphase
		var q: Vector2 = p + m.offset + Vector2(5.0 * sin(t * 0.63 + mphase),
			4.0 * sin(t * 0.47 + mphase * 1.7))
		var a: float = 0.11 + 0.11 * sin(time * 0.82 + mphase * 2.0)
		if a > 0.015:
			c.draw_circle(q, m.size, Color(0.92, 0.79, 0.59, a))

func _paint_fires(c: Node2D) -> void:
	for i in TORCHES.size():
		var p: Vector2 = TORCHES[i]
		var phase: float = TORCH_PHASE[i]
		var drift := 2.7 * sin(time * 1.75 + phase) + 1.3 * sin(time * 4.2 + phase * 2.3)
		var height := 33.0 + 3.0 * sin(time * 7.8 + phase * 1.1)
		Fire.tongue(c, p + Vector2(0, 7), height + 7.0, 10.5, time * 7.3 + phase, drift, 0.38)
		Fire.tongue(c, p + Vector2(0, 7), height, 7.6, time * 9.1 + phase * 1.6, drift, 1.0)
		c.draw_circle(p + Vector2(0, 3), 5.0, Color(1.0, 0.95, 0.82, 1.0))
		for k in 3:
			var age := fposmod(time * (0.58 + 0.075 * k) + phase * 0.31 + k * 0.27, 1.0)
			var ex := p.x + drift * age * 1.8 + sin(age * 6.7 + k * 3.1 + phase) * 8.0
			var ey := p.y - 10.0 - age * (40.0 + 9.0 * k)
			var a := 0.58 * sin(PI * age)
			c.draw_line(Vector2(ex, ey), Vector2(ex + sin(time * 4.2 + phase) * 1.5, ey - 3.0),
				Color(1.0, 0.94, 0.8, a), 1.5, true)

# -------------------------------------------------------------------- sway

func _paint_sway(c: Node2D) -> void:
	_hanging_chain(c, Vector2(11175 + WRECK_SHIFT, 560), Vector2(11182 + WRECK_SHIFT, 665),
		12.0, 0.0, 1.0)
	_hanging_chain(c, Vector2(11048 + WRECK_SHIFT, 578), Vector2(11060 + WRECK_SHIFT, 650),
		0.0, 0.9, 0.8)
	_hanging_chain(c, Vector2(10822, 372), Vector2(10820, 555), 1.1, 2.2, 0.72)

func _hanging_chain(c: Node2D, top: Vector2, bottom: Vector2, swing: float, phase: float,
		scale: float) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		var u := i / 12.0
		var p := top.lerp(bottom, u)
		p.x += swing * u * u * sin(time * 1.24 + phase)
		p.y += 1.4 * u * sin(time * 0.83 + phase)
		pts.append(p)
	c.draw_polyline(pts, _tone(0.16), 4.2 * scale, true)
	for i in range(1, 12):
		var p: Vector2 = pts[i]
		var t := (pts[i + 1] - pts[i - 1]).normalized()
		var n := t.orthogonal()
		c.draw_line(p - n * 3.0 * scale, p + n * 3.0 * scale, _tone(0.39), 1.7 * scale, true)
	# Snapped bottom link and frayed end.
	if scale > 0.9:
		c.draw_arc(bottom + Vector2(2, 8), 6.5, -0.4, 4.1, 10, _tone(0.32), 2.6, true)
		c.draw_line(bottom + Vector2(-2, 2), bottom + Vector2(-7, 15), _tone(0.25), 1.6, true)
		c.draw_line(bottom + Vector2(5, 2), bottom + Vector2(10, 12), _tone(0.22), 1.4, true)

# ------------------------------------------------------------------ helpers

func _paint_main(c: Node2D, role: String) -> void:
	paint(c, role)
