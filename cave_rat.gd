extends Node2D

# A background silhouette only. Sample the stone floor once per crossing.
const STEP := 12.0
const PAWS := 2.0
var rng := RandomNumberGenerator.new()
var timer := 0.0
var path := Curve2D.new()
var travelled := 0.0
var speed := 0.0
var reflection := 0.0
var size_factor := 1.0
var direction := 1.0
@onready var mine = get_parent().get_parent()
@onready var miner = mine.miner

func _ready() -> void:
	z_as_relative = false
	z_index = -2
	reset()

func reset() -> void:
	hide()
	path.clear_points()
	timer = rng.randf_range(6.0,12.0)

func ground_run(side: int) -> PackedVector2Array:
	var space := get_world_2d().direct_space_state
	var points := PackedVector2Array()
	var prev: Vector2 = miner.position
	var ray := PhysicsRayQueryParameters2D.create(prev,prev,1,[miner.get_rid()])
	for i in 24:
		var probe := prev if i == 0 else prev + Vector2(side * STEP,0)
		# Exclude the wet channel, lift and moving platforms.
		if mine.chapter == 3 and probe.x > 24660 and probe.x < 27700:
			break
		ray.from = probe + Vector2.UP * 32
		ray.to = probe + Vector2.DOWN * 14
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y > -0.78 or absf(hit.position.y - prev.y) > 9:
			break
		if hit.collider.get_parent() != mine or hit.collider.is_in_group("shaft_bed"):
			break
		# A closed door or a thin upright can stand between two floor samples.
		ray.from = prev + Vector2.UP * 16
		ray.to = hit.position + Vector2.UP * 16
		if i > 0 and not space.intersect_ray(ray).is_empty():
			break
		prev = hit.position
		points.append(prev)
	return points

func try_cross() -> bool:
	if not miner.is_on_floor() or not miner.lit or miner.washing or mine.transitioning:
		return false
	var left := ground_run(-1)
	var right := ground_run(1)
	if left.size() < 12 or right.size() < 12:
		return false
	left.reverse()
	var route := left
	route.append_array(right.slice(1))
	# Usually dart out ahead of a running miner. Vary both directions at rest.
	if absf(miner.velocity.x) > 50:
		direction = -signf(miner.velocity.x)
	else:
		direction = -1.0 if rng.randf() < 0.5 else 1.0
	if direction < 0:
		route.reverse()
	path.clear_points()
	for point in route:
		path.add_point(point)
	travelled = 0.0
	speed = rng.randf_range(225.0,305.0)
	size_factor = rng.randf_range(0.88,1.08)
	show()
	return true

func _physics_process(delta: float) -> void:
	var quiet: bool = mine.workings.eyes.theme_mix > 0.0 or (mine.chapter == 2 and mine.machinery.answer >= 0)
	if not visible:
		if quiet:
			return
		timer -= delta
		if timer > 0:
			return
		if not try_cross():
			timer = rng.randf_range(1.5,3.5)
			return
	advance_run(delta)

func advance_run(delta: float) -> void:
	var length := path.get_baked_length()
	travelled += speed * delta
	if travelled >= length or not miner.lit or mine.transitioning:
		hide()
		timer = rng.randf_range(17.0,34.0)
		return
	position = path.sample_baked(travelled)
	var tangent := path.sample_baked(travelled+8) - path.sample_baked(travelled-8)
	rotation = (tangent * direction).angle()
	# Vanish into shadow before the edge of the sampled ground.
	var edge := minf(travelled,length-travelled)
	var distance := (position + Vector2.UP * 18).distance_to(miner.flame_position())
	reflection = (1.0 - smoothstep(135,220,distance)) * (1.0 - miner.gust)
	modulate.a = smoothstep(12,76,edge) * (1.0 - smoothstep(176,270,distance))
	queue_redraw()

func _draw() -> void:
	var phase := travelled * TAU / (51.0 * size_factor)
	var arch := 0.5 + 0.5 * sin(phase)
	var back := -11.0 - 3.3 * arch
	var ink := Color(0.008,0.008,0.008)
	draw_set_transform(Vector2(0,-PAWS),0,Vector2(direction,1) * size_factor)
	# Tapered tail trails the stride. The feet tuck together under the arched back.
	var tail := Vector2(-16,back+3)
	for i in range(1,13):
		var u := i/12.0
		var tip := Vector2(-16-43*u,lerpf(back+3,-1.5,smoothstep(0,0.65,u))+2.5*u*sin(6*u-phase*0.55))
		draw_line(tail,tip,ink,3.2-2.2*u,true)
		tail = tip
	for side in [-1,1]:
		var paw := Vector2(side*(15-10*arch),1.0-3.5*maxf(0,side*cos(phase)))
		draw_line(Vector2(side*11,-8),paw,ink,3.4,true)
		draw_line(paw,paw+Vector2(5,0),ink,2.0,true)
	var body := PackedVector2Array()
	for i in 24:
		var a := TAU*i/24
		body.append(Vector2(-3+(20-2*arch)*cos(a),back+9*sin(a)+2*cos(a)))
	draw_colored_polygon(body,ink)
	var nose := Vector2(29,-7+sin(phase+0.4))
	draw_colored_polygon([Vector2(6,back-3),Vector2(16,-16),nose,Vector2(15,-4),Vector2(6,-5)],ink)
	var ear := Vector2(12,-17+sin(phase))
	draw_circle(ear,4.5,ink,true,-1,true)
	# A broken contour along the back, ear and muzzle.
	if reflection > 0.0:
		var rim := Color(0.56,0.55,0.52,reflection * 0.68)
		draw_polyline(body.slice(14,20),rim,1.6,true)
		draw_arc(ear,4.1,3.5,5.6,8,rim,1.4,true)
		draw_line(Vector2(17,-15),nose+Vector2(-3,-2),rim,1.0,true)
	draw_circle(nose,1.45,ink)
	draw_set_transform(Vector2.ZERO)
