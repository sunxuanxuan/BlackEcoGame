extends Node2D

signal impact(kind: String, point: Vector2)
const EchoWave = preload("res://echo_wave.gd")
const CLACK = preload("res://audio/clack.wav")
const KNOCK = preload("res://audio/knock.wav")
const DEEP = preload("res://audio/deep.wav")
const TOSS = preload("res://audio/toss.wav")
const GRAVITY := 1540.0
const RELEASE := 0.23
var miner
var machinery
var released := false
var aiming := false
var elapsed := -1.0
var charge := 0.0
var aim := Vector2.RIGHT
var stones: Array[Dictionary] = []
var waves: Array[Dictionary] = []
var rebound_opacity := 1.0
var impact_opacity := 1.0

func active() -> bool:
	return aiming or elapsed >= 0

func cancel() -> void:
	released = false
	aiming = false
	elapsed = -1.0
	charge = 0.0

func reset() -> void:
	cancel()
	stones.clear()
	waves.clear()
	for child in get_children():
		child.queue_free()

func target(point: Vector2) -> void:
	var delta: Vector2 = point-miner.position-Vector2(0,-120)
	if delta.length_squared() > 64:
		aim = delta.normalized()
		if machinery:
			aim = machinery.assist(point,miner.position+Vector2(0,-118),lerpf(355,1260,charge),aim)

func _unhandled_input(event: InputEvent) -> void:
	if miner.washing:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and aiming:
			cancel()
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and not active():
				aiming = true
				target(get_global_mouse_position())
			elif not event.pressed and aiming:
				target(get_global_mouse_position())
				aiming = false
				elapsed = 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and aiming:
		cancel()

func advance(delta: float) -> void:
	if aiming:
		target(get_global_mouse_position())
		charge = minf(1,charge+delta/0.87)
	elif elapsed >= 0:
		elapsed += delta
		if elapsed >= 0.51:
			cancel()
	if active() and absf(aim.x) > (0.115 if aiming else 0.015):
		miner.facing = 1 if aim.x>0 else -1

func weight() -> float:
	if aiming:
		return smoothstep(0,0.18,charge)
	if elapsed < 0:
		return 0
	return smoothstep(0,0.14,charge+elapsed)*(1-smoothstep(0.31,0.51,elapsed))

func swing() -> float:
	return smoothstep(0.09,RELEASE,elapsed)

func cast_ray(a: Vector2,b: Vector2,mask := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters2D.create(a,b,mask,[miner.get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(q)

func launch(origin: Vector2, velocity: Vector2) -> void:
	stones.append({"p":origin,"v":velocity,"age":0.0,"hits":0,"quiet":0.0})
	sound(TOSS,origin,-15,1)

func sound(clip: AudioStream, point: Vector2, db: float, pitch: float) -> AudioStreamPlayer2D:
	var voice := AudioStreamPlayer2D.new()
	voice.stream = clip
	voice.position = point
	voice.volume_db = db
	voice.pitch_scale = pitch*randf_range(0.96,1.04)
	voice.max_distance = 2100
	voice.panning_strength = 1.8
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
	return voice

func tick(delta: float) -> void:
	if elapsed >= RELEASE and not released:
		released = true
		var chest: Vector2 = miner.position+Vector2(0,-118)
		var hand: Vector2 = miner.position+miner.throw_hand*Vector2(miner.facing,1)
		var block := cast_ray(chest,hand)
		if block:
			hand = block.position+block.normal*3
		if machinery and block and machinery.contact(chest,hand,block):
			return
		launch(hand,aim*lerpf(355,1260,charge))
	for wave in waves.duplicate():
		advance_ripple(wave,delta)
		if wave.age >= wave.delay and wave.age-delta < wave.delay and wave.power > 0.55:
			sound(wave.clip,wave.reflection,-21,0.79)
		if wave.age > 1.72:
			waves.erase(wave)
	for s in stones.duplicate():
		s.age += delta
		s.quiet -= delta
		s.v.y += GRAVITY*delta
		if machinery:
			s.v += machinery.stone_force(s.p)*delta
		var end: Vector2 = s.p+s.v*delta
		var hit := cast_ray(s.p,end,3 if machinery else 1)
		if machinery and machinery.contact(s.p,hit.get("position",end),hit):
			stones.erase(s)
			continue
		if hit:
			var n: Vector2 = hit.normal
			var speed := absf(s.v.dot(n))
			s.p = hit.position+n*0.65
			if n.y < -0.6 and hit.collider.is_in_group("shaft_bed"):
				sound(DEEP,s.p,-11,0.76)
				impact.emit("pit",s.p)
				stones.erase(s)
				continue
			var slope := absf(n.x)>0.12 and n.y < -0.6
			if s.quiet <= 0 and (speed > 73 or (slope and s.v.length()>70) or s.hits==0):
				var kind := "floor"
				if slope:
					kind = "slope"
				elif n.y > 0.65:
					kind = "ceiling"
				elif absf(n.x)>0.65:
					kind = "wall"
				var power := clampf(speed/660,0.14,1)
				# Both the ordinary and machinery contacts can emit a ripple.
				# Keep the visual attenuation local to this one collision.
				impact_opacity = 1.0 if s.hits==0 else rebound_opacity
				if not machinery or not machinery.bounce_contact(hit.collider,s.p,power):
					strike(s.p,n,kind,power,s.hits==0)
				impact_opacity = 1.0
				s.hits += 1
				s.quiet = 0.085
			var bounce := 0.56 if absf(n.x)>0.75 else 0.43
			s.v = s.v.slide(n)*(0.95 if slope else 0.77)+n*speed*bounce
			if s.v.length()<54 and not slope:
				stones.erase(s)
		else:
			s.p = end
		if s.age > 5 or s.p.y > 2050:
			stones.erase(s)
	queue_redraw()

func trace_surface(p: Vector2, n: Vector2, direction: Vector2) -> PackedVector2Array:
	var line := PackedVector2Array([p])
	for i in range(1,37):
		var sample := line[-1]+direction*7
		var hit := cast_ray(sample+n*38,sample-n*38)
		if not hit or hit.normal.dot(n)<0.6:
			break
		var next: Vector2 = hit.position+hit.normal*2.0
		# Independent probes can find a buried face beyond a wall junction.
		if next.distance_to(line[-1])>12 or cast_ray(line[-1],next):
			break
		line.append(next)
	return line

# Only solid terrain (layer 1) blocks sound. Cache the first obstruction
# in every direction once, including the backs of thin walls.
const ARC_STEPS := EchoWave.ARC_STEPS
const STEP_ANGLE := EchoWave.STEP_ANGLE
const DURATION := EchoWave.DURATION
const SPACING := EchoWave.SPACING
var echo_style: int = EchoWave.Style.CHARCOAL

func ripple(origin: Vector2,power: float) -> Dictionary:
	var reach := EchoWave.reach(power)
	var limits := PackedFloat32Array()
	limits.resize(ARC_STEPS+1)
	var space := get_world_2d().direct_space_state
	var ray := PhysicsRayQueryParameters2D.create(origin,origin,1,[miner.get_rid()])
	for i in ARC_STEPS:
		ray.to = origin+Vector2.from_angle(i*STEP_ANGLE)*(reach+2)
		var hit := space.intersect_ray(ray)
		limits[i] = origin.distance_to(hit.position) if hit else reach+2
	limits[ARC_STEPS] = limits[0]
	var wave := {"p":origin,"age":0.0,"power":power,"opacity":impact_opacity,"reach":reach,"limits":limits,"arrivals":[]}
	if machinery:
		machinery.listen(wave)
	return wave

func advance_ripple(wave: Dictionary,delta: float) -> void:
	wave.age += delta
	update_front(wave)
	if wave.arrivals.is_empty():
		return
	var front := ring_radius(wave.reach,minf(wave.age/DURATION,1.0))
	for i in range(wave.arrivals.size()-1,-1,-1):
		if wave.arrivals[i].distance<=front:
			var event: Dictionary = wave.arrivals.pop_at(i)
			event.notify.call()

func add_wave(wave: Dictionary) -> void:
	wave.merge(ripple(wave.p,wave.power))
	attach_front(wave)
	waves.append(wave)

func ring_radius(reach: float,u: float) -> float:
	return EchoWave.ring_radius(reach,u)

func ring_alpha(power: float,u: float,index: int) -> float:
	return EchoWave.ring_alpha(power,u,index)

func attach_front(wave: Dictionary,mechanical := false) -> void:
	if DisplayServer.get_name()=="headless":
		return
	var shape := Polygon2D.new()
	var points := PackedVector2Array()
	for i in ARC_STEPS:
		points.append(Vector2.from_angle(i*STEP_ANGLE)*maxf(0.1,wave.limits[i]))
	shape.polygon = points
	shape.position = wave.p
	shape.z_index = 2 if mechanical else 0
	shape.material = EchoWave.material(echo_style)
	add_child(shape)
	wave.front = shape
	update_front(wave)

func update_front(wave: Dictionary) -> void:
	if not is_instance_valid(wave.get("front")):
		return
	if wave.age>=DURATION+SPACING:
		wave.front.queue_free()
		wave.erase("front")
		return
	EchoWave.write_front(wave.front.material,wave.reach,wave.power*wave.get("opacity",1.0),wave.age)

func strike(p: Vector2,n: Vector2,kind: String,power: float,first: bool) -> void:
	impact.emit(kind,p)
	var clip := KNOCK if kind in ["wall","ceiling"] else CLACK
	sound(clip,p,-22+power*15,1.23 if kind=="slope" else 1.0)
	# Follow the actual surface in both directions. Stop at a gap or an abrupt corner.
	var lines: Array[PackedVector2Array] = []
	if first or power>0.38:
		for side in [-1,1]:
			lines.append(trace_surface(p,n,n.orthogonal()*side))
	var far := cast_ray(p+n*3,p+n*820)
	var reflection: Vector2 = far.get("position",p+n*820)
	add_wave({"p":p,"power":power,"lines":lines,"clip":clip,
		"reflection":reflection,"delay":p.distance_to(reflection)/2000.0})

# Trace both lips of the tutorial shaft as the deep echo returns.
func reveal_shaft(center: Vector2) -> void:
	for side in [-1,1]:
		var outward := Vector2(side,0)
		var wall := cast_ray(center,center+outward*180)
		if not wall:
			continue
		var probe: Vector2 = wall.position+outward*10
		var floor_hit := cast_ray(probe-Vector2(0,200),probe)
		if not floor_hit:
			continue
		var lip := Vector2(wall.position.x,floor_hit.position.y)+Vector2.UP*1.5-outward*1.5
		var lines: Array[PackedVector2Array] = [
			trace_surface(lip,Vector2.UP,outward),
			trace_surface(lip,-outward,Vector2.DOWN)]
		add_wave({"p":lip,"power":0.95,"lines":lines,
			"clip":DEEP,"reflection":center,"delay":0.0})

func _draw() -> void:
	if aiming:
		var origin: Vector2 = miner.position+Vector2(0,-118)
		for i in 5:
			var reach := 80+i*12+charge*i*9
			draw_circle(origin+aim*reach,2.5,Color(1,1,1,0.85-i*0.1))
	for s in stones:
		draw_circle(s.p,4.2,Color(1,1,1,1-smoothstep(170,520,s.p.y-miner.position.y)))
	for w in waves:
		var t: float = w.age
		var opacity: float = w.get("opacity",1.0)
		for line in w.lines:
			if line.size()<2:
				continue
			var colors := PackedColorArray()
			for i in line.size():
				var age: float = t-i*0.012
				var fade := smoothstep(0.0,0.065,age)*(1-smoothstep(0.26,1.24,age))
				var alpha: float = fade*opacity*(1-smoothstep(19,36,i))*(0.57+0.29*w.power)
				colors.append(Color(1,1,1,alpha))
			draw_polyline_colors(line,colors,3.2,true)
