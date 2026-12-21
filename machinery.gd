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
var pulses: Array[Dictionary] = []
var delayed: Array[Dictionary] = []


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
	while not pulses.is_empty() and elapsed-pulses.front().start>1.85:
		pulses.pop_front()
	for note in delayed.duplicate():
		if elapsed>=note.at:
			delayed.erase(note)
			flash(note.p,note.clip,note.power,note.pitch,note.chips)
	for i in range(signals_in_air.size()-1,-1,-1):
		toss.advance_ripple(signals_in_air[i],dt)
		if signals_in_air[i].age>toss.DURATION+2*toss.SPACING:
			signals_in_air.remove_at(i)
	queue_redraw()

func advance_cart(cart,dt: float) -> void:
	cart.advance(dt)
	var pan := 0.0
	var dip := 0.0
	if cart.travelling() and absf(cart.point.x-miner.position.x)<1550:
		# Keep both the miner and the impact in view, even after a leftward throw.
		var travel: float = cart.point.x-miner.position.x
		var follow := smoothstep(0,390,travel+150)
		pan = follow*(clampf(travel*0.54+106,0,564)-205*miner.turn)
		dip = -follow*clampf(cart.point.y-miner.position.y+90,0,154)
	focus = move_toward(focus,pan,dt*560)
	rise = move_toward(rise,dip,dt*295)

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

func charcoal_stroke(a: Vector2,b: Vector2,width: float,tone: float) -> void:
	if tone < 0.005:
		return
	var n := a.direction_to(b).orthogonal()*width
	draw_colored_polygon([a,a.lerp(b,0.23)+n*0.51,a.lerp(b,0.67)+n*0.28,
		b,a.lerp(b,0.61)-n*0.55,a.lerp(b,0.28)-n*0.36],ink(tone))

func wheel(p: Vector2,r: float,angle: float,alpha: float,lit := -1.0,moving := 0.0) -> void:
	if lit < 0.0:
		lit = light(p)
	draw_circle(p,r,Color.BLACK)
	draw_arc(p,r,0,TAU,36,ink(alpha),3.2,true)
	draw_arc(p,r*0.79,0,TAU,32,ink(alpha*0.31+lit*0.06),1.8,true)
	if r>=17:
		var spoke_tone := maxf(moving*0.46,lit*0.30)
		if spoke_tone > 0.008:
			for i in 2:
				var spoke := Vector2.from_angle(angle+i*PI*0.5)*r*0.78
				draw_line(p-spoke,p+spoke,ink(spoke_tone),2.3,true)
	draw_circle(p,maxf(2.2,r*0.17),ink(maxf(alpha*0.85,lit*0.32)))
	if lit > 0.02 and r >= 12:
		# A short graze on the flange reads as iron under the flame.
		draw_arc(p,r*0.86,-2.72,-1.62,10,ink(lit*0.34),1.8,true)

# Transmission hubs share one silhouette. Fewer, deeper teeth keep the
# switch and latch readable at the default window size.
func gear(p: Vector2,r: float,angle: float,alpha: float,moving := 0.0) -> void:
	var lit := light(p)
	wheel(p,r,angle,alpha,lit,moving)
	var count := 6 if r < 17 else (8 if r < 30 else 9)
	var depth := maxf(4.5,r*8.0/41.0)
	var width := maxf(2.7,r*6.0/41.0)
	var stroke := clampf(r*0.09,1.6,2.5)
	for i in count:
		var axis := Vector2.from_angle(angle+i*TAU/count)
		var n := axis.orthogonal()*width
		var root := p+axis*(r-stroke*0.8)
		var tip := p+axis*(r+depth)
		var tooth := PackedVector2Array([root+n,tip+n*0.67,tip-n*0.67,root-n])
		draw_colored_polygon(tooth,Color.BLACK)
		if alpha > 0.01:
			draw_polyline(tooth,ink(alpha*0.72),stroke,true)
		if lit > 0.02:
			charcoal_stroke(tip-axis+n*0.83,tip-axis-n*0.83,stroke*1.2,lit*0.28)
	if lit > 0.02 and r >= 30:
		draw_arc(p,r*0.71,-2.18,0.34,14,ink(lit*0.20),2.0,true)

func near_segment(p: Vector2,a: Vector2,b: Vector2,radius: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(p,a,b).distance_squared_to(p)<radius*radius

# Supply local impact feedback without consuming the stone or changing its bounce.
func bounce_contact(_body: Object,_p: Vector2,_power: float) -> bool:
	return false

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

func after(delay: float,p: Vector2,clip: AudioStream,power := 0.55,pitch := 1.0,chips := 0) -> void:
	delayed.append({"at":elapsed+delay,"p":p,"clip":clip,"power":power,"pitch":pitch,"chips":chips})

# Retain a short afterimage at each point swept by the actual, wall-clipped front.
func glow(p: Vector2,local_radius := INF) -> float:
	return segment_echo(p,p,local_radius)

# The first reachable point excites a whole part, with a common fade.
# Connected parts still need their own arrival or a delayed mechanical reply.
func segment_echo(a: Vector2,b: Vector2,local_radius := INF) -> float:
	var result := 0.0
	for pulse in pulses:
		var w: Dictionary = pulse.wave
		var p := a if a==b else Geometry2D.get_closest_point_to_segment(w.p,a,b)
		var delta: Vector2 = p-w.p
		var r := delta.length()
		if r>w.reach or r>local_radius:
			continue
		var ray := posmod(roundi(delta.angle()/toss.STEP_ANGLE),toss.ARC_STEPS)
		if r>w.limits[ray]+2:
			continue
		var age: float = elapsed-pulse.start
		var front: float = toss.ring_radius(w.reach,minf(1,age/toss.DURATION))
		if r>front:
			continue
		var edge := smoothstep(0,16,front-r)*(1-smoothstep(w.reach*0.6,w.reach,r))
		result = maxf(result,edge*w.get("opacity",1.0)*minf(1,w.power*1.22)*(1-smoothstep(0.62,1.85,age)))
	return result

func wood_grain(a: Vector2,b: Vector2,spread: float,lit: float,seed := 0,passes := 2,width := 2.0) -> void:
	if lit < 0.012 or passes < 1:
		return
	var axis := b-a
	var length := axis.length()
	if length < 5.0:
		return
	var direction := axis/length
	var across := direction.orthogonal()
	for i in passes:
		var lane := 0.0 if passes==1 else lerpf(-0.72,0.72,float(i)/(passes-1))
		var offset := across*spread*lane
		var lead := (0.06+0.09*absf(sin(seed*1.27+i*2.4)))*length
		var tail := (0.06+0.09*absf(sin(seed*2.61+i*1.38)))*length
		var wobble := across*spread*0.13*sin(seed*2.2+i*1.7)
		var tone := 0.28+0.045*absf(sin(seed*0.9+i*2.6))
		charcoal_stroke(a+offset+direction*lead+wobble,b+offset-direction*tail-wobble,width*1.7,lit*tone*0.85)

func iron_strap(center: Vector2,axis: Vector2,length: float,width: float,lit: float,bolts := 2) -> void:
	if lit < 0.012:
		return
	var direction := axis.normalized()
	if direction == Vector2.ZERO:
		return
	var across := direction.orthogonal()
	var half := length*0.5
	draw_line(center-direction*half,center+direction*half,Color(0,0,0,0.72),width,true)
	draw_line(center-direction*half-across*width*0.24,center+direction*half-across*width*0.24,ink(lit*0.36),maxf(1.5,width*0.22),true)
	draw_line(center-direction*half+across*width*0.24,center+direction*half+across*width*0.24,ink(lit*0.22),maxf(1.2,width*0.17),true)
	for i in bolts:
		var t := 0.5 if bolts==1 else lerpf(0.2,0.8,float(i)/(bolts-1))
		draw_circle(center+direction*lerpf(-half,half,t),maxf(1.3,width*0.13),ink(lit*0.44))

func chain(u: Vector2,v: Vector2,active: float,phase := 0.0) -> void:
	var length := u.distance_to(v)
	if length < 2.0:
		return
	var axis := u.direction_to(v)
	var across := axis.orthogonal()
	# Real interlocking links, not a dotted line. The rings advance with the
	# mechanism and each ring waits for the visible echo front to reach it.
	var pitch := 17.0
	var drift := fposmod(phase*17.0,pitch*2.0)
	var rings := ceili(length/pitch)+3
	for i in rings:
		var at := i*pitch-pitch+drift
		if at < -pitch*0.5 or at > length+pitch*0.5:
			continue
		var center := u+axis*at
		var echo := segment_echo(center,center)*0.51
		var lit := light(center)
		var reveal := maxf(active*0.78,echo)
		var visible := maxf(reveal,lit*0.36)
		if visible < 0.01:
			continue
		var flat := i%2==0
		var half_len := 9.6 if flat else 7.1
		var half_wide := 5.9 if flat else 2.3
		var outline := PackedVector2Array()
		for j in 24:
			var theta := j*TAU/24.0
			outline.append(center+axis*cos(theta)*half_len+across*sin(theta)*half_wide)
		draw_colored_polygon(outline,Color.BLACK)
		var closed := PackedVector2Array(outline)
		closed.append(outline[0])
		draw_polyline(closed,ink(maxf(reveal*0.86,lit*0.29)),2.4 if flat else 1.9,true)
		if lit > 0.02 and flat:
			charcoal_stroke(center-axis*6+across*4,center+axis*4+across*5,2.4,lit*0.38)
	for end in [u,v]:
		var eye := maxf(active*0.78,maxf(segment_echo(end,end)*0.51,light(end)*0.33))
		if eye > 0.01:
			draw_arc(end,7.8,0,TAU,20,ink(eye),2.2,true)


# Rough timber beams have a single lit edge. Keep grain out of echo silhouettes.
func timber(a: Vector2,b: Vector2,w: float,tone: float) -> void:
	if a.distance_squared_to(b)<1:
		return
	var n := a.direction_to(b).orthogonal()*w*0.5
	var lit := light(a.lerp(b,0.5))
	draw_colored_polygon([a-n,a+n,b+n*0.91,b-n*1.04],Color.BLACK)
	draw_line(a+n,b+n*0.91,ink(maxf(tone,lit*0.18)),2.6,true)
	draw_line(a-n,b-n*1.04,ink(tone*0.38),1.9,true)
	wood_grain(a,b,w*0.28,lit,int(a.x+b.y)%83,2,1.7)

func cage_mesh_side(ci: CanvasItem,side: float,post: Vector2,a: float,closure: float) -> void:
	for i in 4:
		var x: float = -side*(6+closure*123)/4.0
		var bar := post+Vector2(x*i,-7)
		for j in 2:
			var q := bar-Vector2(0,j*99)
			ci.draw_line(q,q+Vector2(x,-99),ink(a*closure*0.44),3,true)
			ci.draw_line(q+Vector2(x,0),q-Vector2(0,99),ink(a*closure*0.44),3,true)

func cage(base: Vector2,a: float,closure: float,draw_mesh := true) -> void:
	var crown := base+Vector2(0,-256)
	for side in [-1,1]:
		var post := base+Vector2(131*side,0)
		var cap := post+Vector2(0,-218)
		timber(cap,post,18,a*0.77)
		timber(cap,crown,13,a*0.64)
		timber(cap+Vector2(0,51),cap-Vector2(side*48,0),11,a*0.66)
		timber(post-Vector2(0,65),post-Vector2(side*60,0),11,a*0.6)
		for y in [-201,-24]:
			var strap := post+Vector2(0,y)
			iron_strap(strap,Vector2.RIGHT,26,9,light(strap))
		var hanger := cap+Vector2(0,-13)
		wheel(hanger,12,0,a*0.7)
		# Fold the mesh back into the side jambs at the landings.
		if draw_mesh:
			cage_mesh_side(self,side,post,a,closure)
	timber(base+Vector2(-149,-217),base+Vector2(149,-217),21,a)
	timber(base+Vector2(-152,12),base+Vector2(152,12),25,a)
	draw_line(base-Vector2(152,0),base+Vector2(152,0),ink(a),4,true)
	iron_strap(base+Vector2(0,11),Vector2.RIGHT,296,12,light(base+Vector2(0,-25)),7)
	draw_arc(crown,13,0,TAU,20,ink(a),4,true)
