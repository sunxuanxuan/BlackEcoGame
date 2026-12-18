extends Node2D

# Shared by the haulage gallery and the experiments below the lift.
const IRON = preload("res://audio/iron.wav")
const WOOD = preload("res://audio/timber.wav")
const BREAK = preload("res://audio/splinter.wav")
const PULLEY = preload("res://audio/pulley.wav")
const WHEEL = preload("res://audio/wheel.wav")
const GRIT = preload("res://audio/gravel.wav")
const WATER = preload("res://audio/splash.wav")
const DEEP = preload("res://audio/deep.wav")
const KNOCK = preload("res://audio/knock.wav")
@onready var mine = get_parent()
@onready var miner = mine.miner
@onready var toss = miner.throwing
var signals_in_air: Array[Dictionary] = []
var elapsed := 0.0
var focus := 0.0
var rise := 0.0

func slab(a: Vector2,b: Vector2,width: float,layer := 1) -> StaticBody2D:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(a.distance_to(b),width)
	shape.shape = box
	shape.position = Vector2(box.size.x,width)*0.5
	body.position = a
	body.rotation = (b-a).angle()
	body.collision_layer = layer
	body.add_child(shape)
	add_child(body)
	return body

func flash(p: Vector2, clip: AudioStream, power := 1.0, pitch := 1.0, chips := 0) -> void:
	if clip:
		toss.sound(clip,p,-20+power*13,pitch)
	var mark: Dictionary = toss.ripple(p,power)
	toss.attach_front(mark,true)
	mark.chips = chips
	signals_in_air.append(mark)

# Queue only reachable contacts, then wait for the visible leading ring.
func listen_at(wave: Dictionary,point: Vector2,notify: Callable) -> void:
	var distance: float = wave.p.distance_to(point)
	if distance>wave.reach:
		return
	var blocker: Dictionary = toss.cast_ray(wave.p,point)
	if blocker and blocker.position.distance_to(point)>2.0:
		return
	wave.arrivals.append({"distance":distance,"notify":notify})

func advance(dt: float) -> void:
	elapsed += dt
	for i in range(signals_in_air.size()-1,-1,-1):
		toss.advance_ripple(signals_in_air[i],dt)
		if signals_in_air[i].age>toss.DURATION+2*toss.SPACING:
			signals_in_air.remove_at(i)
	queue_redraw()

func draw_signals() -> void:
	draw_set_transform(Vector2.ZERO)
	for mark in signals_in_air:
		var age: float = mark.age
		var p: Vector2 = mark.p
		for j in mini(mark.chips,12):
			var v := Vector2(sin(j*73.0)*151,-45-absf(cos(j*39.0))*189)
			var pos := p+age*v+Vector2.DOWN*420*age*age
			draw_line(pos,pos+Vector2.from_angle(age*9+j)*lerpf(2,11,absf(sin(j))),ink(0.5*(1-smoothstep(0.26,0.88,age))),2.5,true)

func ink(value: float) -> Color:
	return Color(1,1,1,clampf(value,0,1))

func light(p: Vector2) -> float:
	return 1-smoothstep(112,265,p.distance_to(miner.flame_position())) if miner.lit else 0.0

# Keep the unexcited metal and timber in the same tonal range as the mine.
func patina(p: Vector2) -> float:
	return 0.115*light(p)

func visible_at(p: Vector2) -> bool:
	return absf(p.x-mine.camera.position.x)<1200

func wheel(p: Vector2,r: float,angle: float,alpha: float) -> void:
	draw_circle(p,r,Color.BLACK)
	draw_arc(p,r,0,TAU,36,ink(alpha),3,true)
	draw_arc(p,r*0.77,0,TAU,32,ink(alpha*0.45),2,true)
	for j in 4:
		var v := Vector2.from_angle(angle+j*PI/4)*r*0.82
		draw_line(p-v,p+v,ink(alpha*0.55),2.6,true)
	draw_circle(p,r*0.21,ink(alpha))

# A split wooden key with a metal ring is the same visual clue in every room.
func key(p: Vector2, brightness: float, angle := 0.0) -> void:
	draw_set_transform(p,angle)
	var a := clampf(brightness,0,1)
	var poly := PackedVector2Array([Vector2(-32,-13),Vector2(-17,-10),Vector2(29,1),Vector2(-29,15)])
	# The key casts a dark silhouette against the torch even at close range.
	draw_colored_polygon(poly,Color(0.18*a,0.18*a,0.18*a,0.88))
	poly.append(poly[0])
	draw_polyline(poly,ink(a),3.5,true)
	draw_line(Vector2(-28,3),Vector2(-8,0),ink(a),2,true)
	draw_arc(Vector2(-35,1),8,0,TAU,20,ink(a),3,true)
	draw_set_transform(Vector2.ZERO)

func hint(p: Vector2,hit: float) -> void:
	var a := maxf(patina(p),hit)
	key(p+Vector2(2*sin(36*elapsed)*hit,0),a)

func near_segment(p: Vector2,a: Vector2,b: Vector2,radius: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(p,a,b).distance_squared_to(p)<radius*radius

func stone_force(_p: Vector2) -> Vector2:
	return Vector2.ZERO

# Compensate for gravity only when the pointer is on a revealed key. Keep the
# chosen launch speed, so a short toss cannot reach the far side of a shaft.
func assist(pointer: Vector2,origin: Vector2,speed: float,aim: Vector2) -> Vector2:
	var pin := indicated_key(pointer)
	if pin==Vector2.ZERO:
		return aim
	var hand := origin+aim*49
	var d := pin-hand
	if absf(d.x)<45 or d.dot(aim)<0:
		return aim
	var g: float = toss.GRAVITY
	var v2 := speed*speed
	var disc := v2*v2-g*(g*d.x*d.x-2*d.y*v2)
	if disc<0:
		return aim
	var elevation := (v2-sqrt(disc))/(g*absf(d.x))
	var direction := Vector2(signf(d.x),-elevation).normalized()
	return aim.rotated(clampf(aim.angle_to(direction),-0.39,0.39))

func indicated_key(_pointer: Vector2) -> Vector2:
	return Vector2.ZERO
