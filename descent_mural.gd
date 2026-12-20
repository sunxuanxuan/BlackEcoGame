extends Node2D

# Chapter 2, after the wrecked cart: the second wall painting.
# The mine hands its lamp on, then lowers it into the dark. Like the first
# hall everything here is illustration: no collision, echo, interaction or
# gameplay state. The four sconces only feed patina.gdshader through
# strata.illuminate (the hall owns slots 0–7, this scene uses 8–11).

const Fire = preload("res://fire.gd")

const TORCHES := [
	Vector2(18042, 552), Vector2(18256, 492),
	Vector2(18594, 488), Vector2(18799, 557)]
const TORCH_RADIUS := [780.0, 880.0, 880.0, 780.0]
const TORCH_HALO := [265.0, 285.0, 285.0, 270.0]
const TORCH_PHASE := [1.2, 2.8, 4.3, 5.9]
const FLOOR := 1010.0
const LAMP := Vector2(18416, 752)

class Layer extends Node2D:
	var mural
	var role := ""
	func _draw() -> void:
		if mural:
			mural.paint(self, role)

var time := 0.0
var revealed := false
var _mine
var _ink: ShaderMaterial
var _wall: Layer
var _back: Layer
var _glow: Layer
var _fires: Layer
var _front: Layer
var _halo: GradientTexture2D
var _motes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_mine = get_parent()
	_ink = _mine.strata.ink
	_halo = _make_halo()
	_build_motes()
	_wall = _layer("wall", -2, _ink)
	_back = _layer("back", -2, _ink)
	_glow = _layer("glow", -1, _additive())
	_fires = _layer("fires", -1, null)
	_fires.modulate = Color(1.0, 0.94, 0.82)
	# Foreground wreckage shares the wall's z layer but is added last, so it
	# covers the plaster while the throw layer still draws over every splinter.
	_front = _layer("front", -2, _ink)
	# The timber gate is opaque until the loaded cart breaks it. Start hidden
	# before any state sync so neither the picture nor its lights can leak out
	# during the first rendered frame.
	set_revealed(false)

func set_revealed(value: bool) -> void:
	revealed = value
	visible = value

func _layer(role: String, z: int, mat: Material) -> Layer:
	var l := Layer.new()
	l.mural = self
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
	if _back:
		_back.queue_redraw()
		_glow.queue_redraw()
		_fires.queue_redraw()

func _flicker(i: int) -> float:
	var phase: float = TORCH_PHASE[i]
	return clampf(0.84 + 0.095 * sin(time * 7.1 + phase)
		+ 0.055 * sin(time * 12.3 + phase * 1.9) + 0.03 * sin(time * 21.0 + phase),
		0.68, 1.02)

# Gets appended after the eight hall lights in mine.gd.
func sconce_lights() -> Array:
	if not revealed:
		return []
	var out: Array = []
	for i in TORCHES.size():
		out.append({
			"position": TORCHES[i],
			"power": 0.93 * _flicker(i),
			"radius": TORCH_RADIUS[i],
		})
	return out

func paint(canvas: Node2D, role: String) -> void:
	match role:
		"wall":
			_paint_plaster(canvas)
			_paint_picture(canvas)
			_paint_age_cracks(canvas)
		"back":
			_paint_brackets(canvas)
		"glow":
			_paint_glow(canvas)
		"fires":
			_paint_fires(canvas)
		"front":
			_paint_front(canvas)

func _tone(v: float, a := 1.0) -> Color:
	return Color(v, v, v, a)

# ------------------------------------------------------------- plaster panel

func _paint_plaster(c: Node2D) -> void:
	var wall := PackedVector2Array([
		Vector2(17988, 634), Vector2(18018, 536), Vector2(18094, 478), Vector2(18234, 444),
		Vector2(18406, 428), Vector2(18567, 441), Vector2(18706, 481), Vector2(18816, 551),
		Vector2(18872, 657), Vector2(18862, 805), Vector2(18836, 952), Vector2(18697, 1004),
		Vector2(18395, 1010), Vector2(18165, 1004), Vector2(18028, 958), Vector2(17982, 844)])
	c.draw_colored_polygon(wall, _tone(0.39, 0.96))
	# Worn islands and surviving structure, kept faint so the paint is the page.
	var patches := [
		[Vector2(18064, 504), 31, 32, 0.23, 0.7], [Vector2(18212, 458), 45, 18, 0.24, 0.75],
		[Vector2(18382, 444), 56, 16, 0.22, 0.7], [Vector2(18572, 470), 39, 23, 0.24, 0.72],
		[Vector2(18735, 550), 31, 40, 0.23, 0.68], [Vector2(18792, 730), 26, 45, 0.25, 0.7],
		[Vector2(18695, 926), 45, 29, 0.22, 0.7], [Vector2(18380, 960), 48, 21, 0.24, 0.7],
		[Vector2(18106, 778), 24, 48, 0.22, 0.65], [Vector2(18310, 560), 38, 20, 0.23, 0.68],
	]
	for q in patches:
		_blob(c, q[0], q[1], q[2], q[3], q[4], 0.28, int(q[0].x * 3))
	# Ragged soot bites pull the panel into the surrounding black rock.
	for q in [[18009, 568, 13, 35], [17996, 705, 15, 40], [18034, 886, 27, 35],
			[18084, 492, 28, 13], [18194, 449, 30, 13], [18320, 436, 30, 12],
			[18458, 430, 31, 12], [18594, 451, 29, 15], [18716, 487, 22, 20],
			[18825, 572, 16, 31], [18873, 676, 13, 38], [18865, 808, 13, 36],
			[18824, 936, 22, 30], [18668, 990, 27, 16], [18490, 1009, 34, 12],
			[18330, 1007, 36, 12], [18174, 999, 32, 14], [18046, 942, 24, 18]]:
		_blob(c, Vector2(q[0], q[1]), q[2], q[3], 0.23, 0.64, 0.30,
			int(q[0] * 5 + q[1] * 3), (q[0] - 18420.0) * 0.0009)
	var cracks := [
		[Vector2(18080, 526), Vector2(18115, 562), Vector2(18098, 596)],
		[Vector2(18810, 600), Vector2(18766, 630), Vector2(18792, 670)],
		[Vector2(18590, 459), Vector2(18609, 481), Vector2(18584, 500)],
		[Vector2(18200, 970), Vector2(18163, 954), Vector2(18175, 925)],
		[Vector2(18768, 898), Vector2(18722, 877), Vector2(18736, 849)],
	]
	for line in cracks:
		_polyline_from_array(c, line, 0.24, 2.4, 0.85)
	for q in [[Vector2(18068, 934), 56, 19, 0.31], [Vector2(18268, 966), 62, 17, 0.30],
			[Vector2(18520, 952), 64, 19, 0.29], [Vector2(18652, 780), 42, 16, 0.29]]:
		var a: Vector2 = q[0]
		c.draw_line(a, a + Vector2(q[1], -6), _tone(q[3], 0.44), 2.1, true)
		c.draw_line(a + Vector2(q[1] * 0.26, -3), a + Vector2(q[1] * 0.17, 13), _tone(q[3], 0.38), 1.8, true)
		c.draw_line(a + Vector2(q[1] * 0.68, -5), a + Vector2(q[1] * 0.74, 14), _tone(q[3], 0.42), 1.8, true)

# ---------------------------------------------------------------- the picture

func _paint_picture(c: Node2D) -> void:
	# Neutral greys only: patina.gdshader reads red-minus-blue as a rim tag.
	var paint := Color(0.66, 0.66, 0.66, 0.96)
	var soft := Color(0.50, 0.50, 0.50, 0.82)
	var bright := Color(0.82, 0.82, 0.82, 0.84)
	var shade := Color(0.27, 0.27, 0.27, 0.82)
	# Two huddled silhouettes from the shift that just went down. They stay
	# behind the single bright worker and give the group a past, not a crowd.
	_paint_shift_shadow(c, Vector2(18063, 950), 0.66, 0.56)
	_paint_shift_shadow(c, Vector2(18123, 957), 0.76, 0.62)
	# Painted ground wash; the picture grows out of the wall, not a frame.
	for i in 3:
		var x0 := 18068.0 + i * 210.0
		c.draw_line(Vector2(x0, 965 + 4 * sin(i * 1.9)), Vector2(x0 + 178, 958 + 6 * sin(i * 2.2)),
			_tone(0.43, 0.30), 3.5, true)
	# A rope and a thin ladder lead the eye down. They live in the plaster only.
	_paint_rope_and_ladder(c)
	# The same young miner from the first panel, now holding the lamp by its
	# bail. His far shoulder and arm are turned toward the descending line.
	var hand_world := Vector2(LAMP.x - 22, LAMP.y + 12)
	_paint_pilgrim(c, Vector2(18228, 958), 0.93, 1, hand_world, paint, soft, bright, shade)
	_paint_painted_lamp(c, paint, soft, bright, shade)
	c.draw_circle(hand_world, 7.4, paint)
	c.draw_arc(hand_world, 7.4, 0.3, 2.5, 9, bright, 1.8, true)
	# The receiving hand comes out of the dark, below the painted flaking hole.
	# It is only a hand and forearm: no face, no eyes, no body.
	_paint_reaching_hand(c, paint, soft, bright, shade)
	# Empty helmet of the missing receiver, lying beside the miner's boots.
	_paint_empty_helmet(c, Vector2(18300, 986), paint, soft, bright, shade)
	# Peeling plaster swallows the rope, lamp and hand. The hole is painted last
	# so the picture really stops there, with three shallow pick marks beside it.
	_paint_loss(c)
	# Small flaked losses elsewhere, all in the wall tone.
	for q in [[Vector2(18054, 682), 26, 30, 0.04], [Vector2(18766, 782), 22, 31, -0.06],
			[Vector2(18494, 478), 32, 13, 0.0], [Vector2(18110, 870), 20, 28, 0.3]]:
		_blob(c, q[0], q[1], q[2], 0.30, 0.88, 0.30, int(q[0].x * 7 + q[0].y), q[3])
	for q in [
		[Vector2(18054, 612), Vector2(18086, 636), Vector2(18070, 664)],
		[Vector2(18820, 700), Vector2(18786, 721), Vector2(18806, 751)],
		[Vector2(18490, 674), Vector2(18466, 695), Vector2(18481, 718)],
		[Vector2(18284, 1024), Vector2(18256, 1002), Vector2(18271, 980)],
	]:
		_polyline_from_array(c, q, 0.24, 2.1, 0.7)

# The first pass left the plaster reading almost whole. These fractures cut
# through the paint itself, growing from missing corners and running around
# the lamp, hand, helmet and ladder without crossing their meeting point.
func _paint_age_cracks(c: Node2D) -> void:
	var spalls := [
		PackedVector2Array([Vector2(18022, 542), Vector2(18048, 514), Vector2(18078, 493),
			Vector2(18096, 507), Vector2(18083, 531), Vector2(18058, 548), Vector2(18036, 560)]),
		PackedVector2Array([Vector2(18845, 625), Vector2(18820, 607), Vector2(18798, 617),
			Vector2(18803, 643), Vector2(18822, 664), Vector2(18842, 673), Vector2(18858, 650)]),
		PackedVector2Array([Vector2(17995, 831), Vector2(18022, 817), Vector2(18048, 833),
			Vector2(18042, 858), Vector2(18017, 874), Vector2(17999, 862)]),
	]
	for shape in spalls:
		c.draw_colored_polygon(shape, _tone(0.205, 0.94))
	_polyline_from_array(c, [Vector2(18038, 552), Vector2(18061, 541), Vector2(18082, 523)], 0.58, 1.4, 0.34)
	_polyline_from_array(c, [Vector2(18810, 633), Vector2(18826, 650), Vector2(18848, 646)], 0.58, 1.4, 0.32)
	_polyline_from_array(c, [Vector2(18002, 850), Vector2(18021, 860), Vector2(18039, 848)], 0.57, 1.3, 0.30)

	var fractures := [
		{"line": [Vector2(18102, 514), Vector2(18131, 537), Vector2(18117, 568),
			Vector2(18149, 593), Vector2(18132, 622)],
			"branches": [[Vector2(18131, 537), Vector2(18165, 548), Vector2(18181, 531)],
				[Vector2(18117, 568), Vector2(18093, 590)]]},
		{"line": [Vector2(18493, 451), Vector2(18505, 482), Vector2(18480, 510),
			Vector2(18506, 543), Vector2(18488, 574)],
			"branches": [[Vector2(18505, 482), Vector2(18539, 492)],
				[Vector2(18506, 543), Vector2(18535, 562), Vector2(18547, 590)]]},
		{"line": [Vector2(18805, 642), Vector2(18772, 667), Vector2(18791, 701),
			Vector2(18760, 730), Vector2(18782, 766), Vector2(18754, 796)],
			"branches": [[Vector2(18772, 667), Vector2(18748, 650)],
				[Vector2(18791, 701), Vector2(18816, 716)],
				[Vector2(18782, 766), Vector2(18759, 781)]]},
		{"line": [Vector2(18038, 838), Vector2(18066, 819), Vector2(18087, 784),
			Vector2(18113, 765), Vector2(18104, 733)],
			"branches": [[Vector2(18087, 784), Vector2(18067, 763)],
				[Vector2(18113, 765), Vector2(18135, 744)]]},
		{"line": [Vector2(18787, 958), Vector2(18756, 930), Vector2(18777, 895),
			Vector2(18749, 862)],
			"branches": [[Vector2(18756, 930), Vector2(18723, 925)],
				[Vector2(18777, 895), Vector2(18808, 884)]]},
	]
	for i in fractures.size():
		var fracture: Dictionary = fractures[i]
		var line: Array = fracture["line"]
		var lip := Vector2(1.4, -0.9) if i % 2 == 0 else Vector2(-1.3, -0.8)
		var chipped: Array = []
		for p in line:
			chipped.append(p + lip)
		_polyline_from_array(c, chipped, 0.60, 1.15, 0.34)
		_polyline_from_array(c, line, 0.155, 3.1 if i == 2 else 2.65, 0.90)
		for branch in fracture["branches"]:
			_polyline_from_array(c, branch, 0.175, 2.05, 0.84)

	# Three grains of fallen plaster remain caught on the lower ledges.
	for q in [[Vector2(18118, 624), 4.0], [Vector2(18753, 798), 4.5], [Vector2(18748, 864), 3.6]]:
		c.draw_colored_polygon(PackedVector2Array([q[0] + Vector2(-q[1], 1),
			q[0] + Vector2(0, -q[1]), q[0] + Vector2(q[1] * 0.9, 0),
			q[0] + Vector2(1, q[1] * 0.7)]), _tone(0.46, 0.72))

func _paint_shift_shadow(c: Node2D, foot: Vector2, s: float, a: float) -> void:
	# A dark, half-finished back figure. It is not a second hero: no face, no
	# hands, just a helmet dome, stooped shoulders and a dim pair of legs.
	c.draw_set_transform(foot, 0.0, Vector2(s, s))
	c.draw_colored_polygon(PackedVector2Array([Vector2(-34, -132), Vector2(-4, -132),
		Vector2(-16, -6), Vector2(-45, 2)]), _tone(0.26, a))
	c.draw_colored_polygon(PackedVector2Array([Vector2(2, -132), Vector2(31, -132),
		Vector2(33, -4), Vector2(8, -4)]), _tone(0.26, a))
	c.draw_colored_polygon(PackedVector2Array([Vector2(-37, -211), Vector2(-7, -238),
		Vector2(28, -228), Vector2(37, -173), Vector2(30, -126), Vector2(-30, -124),
		Vector2(-39, -158)]), _tone(0.32, a))
	c.draw_circle(Vector2(6, -258), 21.5, _tone(0.36, a))
	var dome := PackedVector2Array()
	for i in 9:
		var ang := PI - i * PI / 8.0
		dome.append(Vector2(6 + 26.0 * cos(ang), -263.0 - 23.0 * sin(ang)))
	dome.append(Vector2(32, -263))
	dome.append(Vector2(-20, -263))
	c.draw_colored_polygon(dome, _tone(0.34, a))
	c.draw_line(Vector2(-24, -264), Vector2(34, -264), _tone(0.47, a), 2.2, true)
	c.draw_set_transform(Vector2.ZERO)

func _paint_rope_and_ladder(c: Node2D) -> void:
	var top := Vector2(LAMP.x + 1.0, 446.0)
	var bail := Vector2(LAMP.x, LAMP.y - 22.0)
	for i in 5:
		var a: Vector2 = top.lerp(bail, i / 5.0)
		var b: Vector2 = top.lerp(bail, (i + 1) / 5.0)
		c.draw_line(a, b, _tone(0.41, 0.82), 3.4, true)
		c.draw_line(a + Vector2(1.5, 0), b + Vector2(1.5, 0), _tone(0.60, 0.32), 1.1, true)
		for k in 4:
			var u := (k + 0.4) / 4.0
			var q := a.lerp(b, u)
			c.draw_line(q + Vector2(-3.2, 2.0), q + Vector2(3.2, -2.0), _tone(0.27, 0.62), 1.5, true)
	c.draw_circle(bail + Vector2(0, -2), 4.5, _tone(0.37, 0.95))
	c.draw_arc(bail + Vector2(0, 1), 4.6, PI, TAU, 8, _tone(0.64, 0.72), 1.7, true)
	# A thin ladder in the wall's own paint; it continues under the lamp.
	var lx := LAMP.x + 81.0
	for side in [-1, 1]:
		var a := Vector2(lx + side * 19.0, 612.0)
		var b := Vector2(lx + side * 18.0, 1005.0)
		c.draw_line(a, b, _tone(0.56, 0.82), 4.6, true)
		c.draw_line(a + Vector2(side * 2.0, 0), b + Vector2(side * 2.0, 0), _tone(0.70, 0.34), 1.3, true)
	for i in 7:
		var y := 652.0 + i * 51.0
		c.draw_line(Vector2(lx - 21.0, y), Vector2(lx + 20.0, y - 2.0), _tone(0.58, 0.82), 4.0, true)
		c.draw_line(Vector2(lx - 18.0, y - 3.0), Vector2(lx + 15.0, y - 4.0), _tone(0.70, 0.34), 1.2, true)

func _paint_reaching_hand(c: Node2D, paint: Color, soft: Color, bright: Color, shade: Color) -> void:
	# The forearm starts inside the flaked hole in the lower-right and ends in
	# the cupped hand. The hole is painted afterwards, so the arm really grows
	# out of it: no sleeve, no shoulder, no face.
	var shoulder := Vector2(18678, 918)
	var elbow := Vector2(18616, 866)
	var wrist := Vector2(18542, 827)
	var palm := Vector2(18492, 817)
	c.draw_polyline(PackedVector2Array([shoulder, elbow, wrist]), soft, 37.0, true)
	c.draw_polyline(PackedVector2Array([elbow, wrist]), paint, 27.0, true)
	c.draw_circle(elbow, 18.0, paint)
	c.draw_circle(wrist, 14.0, paint)
	c.draw_line(elbow + Vector2(-10, -15), wrist + Vector2(-11, -8), bright, 2.6, true)
	# The cupped palm under the lamp's base.
	c.draw_colored_polygon(PackedVector2Array([
		palm + Vector2(-27, -7), palm + Vector2(-6, -17), palm + Vector2(18, -13),
		palm + Vector2(29, 5), palm + Vector2(17, 22), palm + Vector2(-10, 21),
		palm + Vector2(-26, 9)]), paint)
	c.draw_arc(palm + Vector2(2, 10), 19.0, 0.35, 2.65, 12, bright, 2.2, true)
	# Four fingers curl up around the lower-right of the lantern body, thumb on
	# the other side. Each tip overlaps the lamp itself, so it reads as holding.
	var roots := [Vector2(18, -10), Vector2(22, 0), Vector2(21, 10), Vector2(15, 20)]
	var tips := [Vector2(8, -24), Vector2(15, -16), Vector2(18, -5), Vector2(16, 7)]
	for i in 4:
		var root: Vector2 = palm + roots[i]
		var tip: Vector2 = Vector2(LAMP.x, LAMP.y) + tips[i]
		var mid := root.lerp(tip, 0.55) + Vector2(4.0, 3.0)
		c.draw_polyline(PackedVector2Array([root, mid, tip]), paint, 8.2, true)
		c.draw_circle(tip, 4.7, paint)
		c.draw_line(mid + Vector2(0, -2.5), tip + Vector2(0, -2.5), bright, 1.7, true)
	var thumb_root := palm + Vector2(-16, -7)
	c.draw_polyline(PackedVector2Array([thumb_root, Vector2(18477, 778), Vector2(18496, 767)]),
		soft, 9.0, true)
	c.draw_circle(Vector2(18496, 767), 4.5, soft)
	# Creases on the palm.
	c.draw_line(palm + Vector2(-18, 2), palm + Vector2(2, 8), _tone(0.30, 0.7), 1.7, true)
	c.draw_line(palm + Vector2(-4, -9), palm + Vector2(9, 7), _tone(0.30, 0.55), 1.5, true)

func _paint_empty_helmet(c: Node2D, at: Vector2, paint: Color, soft: Color,
		bright: Color, shade: Color) -> void:
	c.draw_set_transform(at, -0.12, Vector2(1, 1))
	var dome := PackedVector2Array()
	for i in 11:
		var a := PI - i * PI / 10.0
		dome.append(Vector2(25.0 * cos(a), -4.0 - 21.0 * sin(a)))
	dome.append(Vector2(27, -3))
	dome.append(Vector2(-27, -3))
	c.draw_colored_polygon(dome, soft)
	c.draw_line(Vector2(-30, -3), Vector2(31, -3), paint, 5.0, true)
	c.draw_line(Vector2(-29, -4), Vector2(30, -4), bright, 2.1, true)
	var crest := PackedVector2Array()
	for i in 7:
		var a := PI - i * PI / 6.0
		crest.append(Vector2(22.0 * cos(a), -4.0 - 19.0 * sin(a)))
	c.draw_polyline(crest, bright, 2.0, true)
	c.draw_line(Vector2(0, -26), Vector2(0, -4), _tone(0.30, 0.7), 1.8, true)
	# A little dark inside the mouth of the overturned helmet.
	c.draw_colored_polygon(PackedVector2Array([Vector2(-17, -2), Vector2(18, -2),
		Vector2(12, 7), Vector2(-11, 6)]), shade)
	c.draw_line(Vector2(-12, 6), Vector2(14, 7), paint, 2.3, true)
	c.draw_set_transform(Vector2.ZERO)

func _paint_loss(c: Node2D) -> void:
	# Ragged exposed rock where the forearm breaks through the plaster. This is
	# painted after the arm, so it bites off the shoulder and makes the hand
	# appear to come out of the wall itself.
	_blob(c, Vector2(18678, 902), 58.0, 55.0, 0.235, 0.96, 0.31, 88413, -0.14)
	_blob(c, Vector2(18658, 893), 25.0, 21.0, 0.165, 0.82, 0.35, 81702, 0.2)
	# Crumbling plaster lip around the dark opening.
	_polyline_from_array(c, [Vector2(18622, 854), Vector2(18648, 844), Vector2(18668, 849)],
		0.62, 2.8, 0.66)
	_polyline_from_array(c, [Vector2(18715, 878), Vector2(18723, 906), Vector2(18714, 932)],
		0.57, 2.3, 0.6)
	for i in 3:
		var p := Vector2(18725.0 - i * 7.0, 824.0 + i * 13.0)
		c.draw_line(p, p + Vector2(15.0, 14.0), _tone(0.68, 0.84), 3.0, true)
		c.draw_line(p + Vector2(1.0, 1.0), p + Vector2(12.0, 12.0), _tone(0.29, 0.92), 1.5, true)
	# Two stray flakes cling to the bottom rim.
	c.draw_colored_polygon(PackedVector2Array([Vector2(18634, 951), Vector2(18652, 943),
		Vector2(18666, 960), Vector2(18642, 968)]), _tone(0.43, 0.68))

# Low wreckage in front of the wall gives the mural a foreground plane without
# hiding the hand, lantern, helmet or the ladder's readable upper length. All
# bases stop above FLOOR; solid ground still cleanly cuts the row at y=1010.
func _paint_front(c: Node2D) -> void:
	# Broken staging upright and a long fallen board at the entrance end.
	_beam(c, Vector2(17978, 1003), Vector2(18050, 884), 16.0, 0.115, 0.36)
	var left_break := Vector2(18050, 884)
	c.draw_line(left_break, left_break + Vector2(-24, -22), _tone(0.25), 2.8, true)
	c.draw_line(left_break, left_break + Vector2(8, -31), _tone(0.21), 2.4, true)
	c.draw_line(left_break, left_break + Vector2(27, -18), _tone(0.18), 2.2, true)
	_beam(c, Vector2(18010, 1003), Vector2(18138, 970), 11.0, 0.185, 0.39)
	_beam(c, Vector2(18100, 974), Vector2(18127, 932), 8.0, 0.17, 0.35)
	for r in [
		{"x": 17999.0, "y": 1006.0, "w": 31.0, "h": 23.0, "tone": 0.29, "edge": 0.51, "seed": 301},
		{"x": 18034.0, "y": 1006.0, "w": 43.0, "h": 34.0, "tone": 0.24, "edge": 0.46, "seed": 307},
		{"x": 18084.0, "y": 1007.0, "w": 28.0, "h": 22.0, "tone": 0.27, "edge": 0.48, "seed": 311},
		{"x": 18117.0, "y": 1007.0, "w": 21.0, "h": 16.0, "tone": 0.23, "edge": 0.42, "seed": 313},
	]:
		_draw_rock(c, r)

	# Low shattered boards under the painted ladder: only its last step is lost.
	_beam(c, Vector2(18428, 1003), Vector2(18572, 985), 10.0, 0.17, 0.36)
	_beam(c, Vector2(18525, 1004), Vector2(18610, 972), 8.0, 0.155, 0.32)
	for r in [
		{"x": 18456.0, "y": 1006.0, "w": 31.0, "h": 22.0, "tone": 0.26, "edge": 0.46, "seed": 331},
		{"x": 18507.0, "y": 1006.0, "w": 44.0, "h": 29.0, "tone": 0.23, "edge": 0.44, "seed": 337},
		{"x": 18559.0, "y": 1007.0, "w": 27.0, "h": 19.0, "tone": 0.28, "edge": 0.48, "seed": 347},
		{"x": 18602.0, "y": 1008.0, "w": 18.0, "h": 13.0, "tone": 0.24, "edge": 0.41, "seed": 349},
	]:
		_draw_rock(c, r)

	# A snapped pit-prop leans in at the dark right edge, clear of the hand.
	_beam(c, Vector2(18848, 1003), Vector2(18792, 875), 18.0, 0.12, 0.38)
	var right_break := Vector2(18792, 875)
	c.draw_line(right_break, right_break + Vector2(-19, -24), _tone(0.25), 2.9, true)
	c.draw_line(right_break, right_break + Vector2(11, -31), _tone(0.21), 2.4, true)
	c.draw_line(right_break, right_break + Vector2(29, -17), _tone(0.18), 2.2, true)
	_beam(c, Vector2(18766, 1001), Vector2(18863, 949), 13.0, 0.19, 0.40)
	_beam(c, Vector2(18812, 962), Vector2(18852, 982), 8.0, 0.16, 0.33)
	for r in [
		{"x": 18778.0, "y": 1006.0, "w": 32.0, "h": 24.0, "tone": 0.29, "edge": 0.51, "seed": 359},
		{"x": 18816.0, "y": 1006.0, "w": 45.0, "h": 35.0, "tone": 0.23, "edge": 0.45, "seed": 367},
		{"x": 18855.0, "y": 1007.0, "w": 24.0, "h": 19.0, "tone": 0.27, "edge": 0.48, "seed": 373},
	]:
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
		Vector2(x - w * 0.53, y + 2.5), Vector2(x - w * 0.48 + lean * 10, y - h * 0.42),
		Vector2(x - w * 0.28 + lean * 12, y - h * 0.82), Vector2(x - w * 0.07 + lean * 8, y - h),
		Vector2(x + w * 0.17 + lean * 5, y - h * 0.84), Vector2(x + w * 0.37, y - h * 0.52),
		Vector2(x + w * 0.53, y + 2.5)])
	c.draw_colored_polygon(pts, _tone(tone, 1.0))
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

# ---------------------------------------------------- borrowed drawing helpers

func _paint_pilgrim(c: Node2D, foot: Vector2, s: float, facing: int, hand_world: Vector2,
		paint: Color, soft: Color, bright: Color, shade: Color) -> void:
	c.draw_set_transform(foot, 0.0, Vector2(facing * s, s))
	var hand := Vector2((hand_world.x - foot.x) / (facing * s), (hand_world.y - foot.y) / s)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-44, -128), Vector2(-12, -128),
		Vector2(-24, -12), Vector2(-55, -4)]), soft)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-55, -8), Vector2(-24, -8),
		Vector2(-16, 3), Vector2(-58, 4)]), soft)
	c.draw_colored_polygon(PackedVector2Array([Vector2(4, -128), Vector2(38, -128),
		Vector2(44, -4), Vector2(12, -4)]), soft)
	c.draw_colored_polygon(PackedVector2Array([Vector2(12, -8), Vector2(44, -8),
		Vector2(55, 3), Vector2(8, 3)]), soft)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-46, -200), Vector2(-22, -236),
		Vector2(20, -245), Vector2(52, -220), Vector2(44, -148), Vector2(48, -118),
		Vector2(-35, -116), Vector2(-48, -156)]), paint)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-31, -142), Vector2(16, -128),
		Vector2(35, -148), Vector2(37, -122), Vector2(-33, -119)]), shade)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-9, -241), Vector2(22, -241),
		Vector2(28, -216), Vector2(2, -223)]), soft)
	var shoulder := Vector2(34, -215)
	var elbow := shoulder.lerp(hand, 0.52) + Vector2(4, 12)
	c.draw_polyline(PackedVector2Array([shoulder, elbow, hand]), paint, 19.0, true)
	c.draw_circle(shoulder, 12.0, paint)
	c.draw_circle(elbow, 11.0, paint)
	c.draw_circle(hand, 9.8, paint)
	c.draw_line(shoulder + Vector2(8, -7), elbow + Vector2(7, -4), bright, 2.3, true)
	c.draw_line(elbow + Vector2(4, -6), hand + Vector2(2, -7), bright, 2.1, true)
	c.draw_polyline(PackedVector2Array([Vector2(-36, -198), Vector2(-50, -154), Vector2(-36, -122)]),
		soft, 19.0, true)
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
	c.draw_line(Vector2(-8, -204), Vector2(10, -166), _tone(0.32, 0.55), 2.0, true)
	c.draw_line(Vector2(-30, -170), Vector2(-22, -141), _tone(0.32, 0.45), 2.0, true)
	c.draw_set_transform(Vector2.ZERO)

func _paint_painted_lamp(c: Node2D, paint: Color, soft: Color, bright: Color, shade: Color) -> void:
	c.draw_set_transform(LAMP, 0.0, Vector2(1.06, 1.06))
	for k in 12:
		var a := 0.26 + k * TAU / 12.0
		c.draw_line(Vector2.from_angle(a) * 45.0, Vector2.from_angle(a) * 59.0,
			_tone(0.66, 0.46), 1.6, true)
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

func _paint_brackets(c: Node2D) -> void:
	for i in TORCHES.size():
		var p: Vector2 = TORCHES[i]
		c.draw_polyline(PackedVector2Array([p + Vector2(30, 34), p + Vector2(24, 20),
			p + Vector2(12, 12), p + Vector2(4, 8)]), _tone(0.13, 0.95), 5.0, true)
		c.draw_line(p + Vector2(30, 34), p + Vector2(29, 42), _tone(0.15), 3.0, true)
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 6), p + Vector2(9, 6),
			p + Vector2(7, 17), p + Vector2(3, 21), p + Vector2(-3, 21), p + Vector2(-7, 17)]),
			_tone(0.14))
		c.draw_line(p + Vector2(-8, 6), p + Vector2(8, 6), _tone(0.44), 2.0, true)
		c.draw_line(p + Vector2(-6, 16), p + Vector2(6, 16), _tone(0.26), 1.6, true)
		c.draw_circle(p + Vector2(4, 8), 2.4, _tone(0.36))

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
	_rng.seed = 2026122111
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
