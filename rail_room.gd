extends RefCounted

# Identical control geometry in both rooms. Only the two branch ends differ.
enum State { PARKED, ROLLING, STOPPED, RETURNING, BROKEN }
const FORK := 475.0
const STOP := 681.0
const FAR := 1020.0
const SIDING := 820.0
const RUN := 1180.0
const FLEX := 78.0
const FIRST_CONTACT := 0.51
const LAND_TIME := 0.69
const WRECK_TILT := 0.40
const REAR_HUB := Vector2(-51,-20)
const LOOSE_HUB := Vector2(139,-38)
const CRUSHED_TUB := [Vector2(-88,-136),Vector2(-69,-43),Vector2(64,-43),
	Vector2(80,-68),Vector2(63,-75),Vector2(80,-84),Vector2(60,-115),
	Vector2(26,-125),Vector2(15,-108),Vector2(10,-129),Vector2(-88,-136)]
const STEPS := [Vector3(846,845,1136),Vector3(577,735,816)]
var x0: float
var heavy: bool
var start: Vector2
var gate: Vector2
var point: Vector2
var brake: Vector2
var lever: Vector2
var drum: Vector2
var pulley: Vector2
var wall: StaticBody2D
var wreck := Node2D.new()
var hall
var state := State.PARKED
var side := false
var blade := 0.0
var clock := 0.0
var last_beat := 0.0
var speed := 0.0
var distance := 0.0
var latched := false
var press := 0.0
var tremor := 0.0
var rattle := 0.0
var twitch := 0.0
var replies: Array[Dictionary] = []

# Visual fragments only, in gate-local coordinates. Integrate on the same
# fixed clock as the cart. A corner hitting the floor also changes the spin.
class Timber:
	var center: Vector2
	var arm: Vector2
	var velocity: Vector2
	var spin: float
	var delay: float
	var width: float
	var lifetime: float

	func _init(a: Vector2,b: Vector2,v: Vector2,omega: float,lag: float,w: float):
		center = (a+b)*0.5
		arm = (b-a)*0.5
		velocity = v
		spin = omega
		delay = lag
		width = w
		lifetime = clampf(0.76-center.y*0.00064+delay,0.78,1.2)

	func advance(dt: float,age: float) -> void:
		if age<=delay:
			return
		dt = minf(dt,age-delay)
		velocity.y += 1550*dt
		center += velocity*dt
		arm = arm.rotated(spin*dt)
		var contact := arm if arm.y>=0 else -arm
		var depth := center.y+contact.y+width*0.5
		if depth<=0:
			return
		center.y -= depth
		var closing := velocity.y+spin*contact.x
		if closing>0:
			var inverse_inertia := 3.0/arm.length_squared()
			var impulse := 1.22*closing/(1.0+contact.x*contact.x*inverse_inertia)
			velocity.y -= impulse
			spin -= impulse*contact.x*inverse_inertia
			spin *= 0.77
			velocity.x *= 0.74

var debris: Array[Timber] = []

func _init(origin: float,is_heavy: bool):
	x0 = origin
	heavy = is_heavy
	start = Vector2(x0,500)
	point = start
	gate = Vector2(x0+1250,1010)
	brake = start+Vector2(130,-27)
	lever = Vector2(x0+431,395)
	drum = Vector2(x0+SIDING,308)
	pulley = Vector2(x0+FAR,308)

func build(world,host) -> void:
	hall = host
	# The upper rail bed is also the lower tunnel ceiling. The left end joins
	# the roof, so the only entrance is the pair of staging boards by the gate.
	var bed := [Vector2(x0-228,120),Vector2(x0-102,471),start,track(561,false)]
	var rock := bed + [Vector2(x0+561,716),Vector2(x0+102,729),
		Vector2(x0-366,688),Vector2(x0-367,46)]
	world.rock(rock,7)
	world.dress(bed.slice(1),false)
	world.dress(rock.slice(4,7),true)
	world.miner.collision_mask |= 4
	for step in STEPS:
		var wood = hall.slab(Vector2(x0+step.x,step.y),Vector2(x0+step.z,step.y),14,4)
		wood.get_child(0).one_way_collision = true
	wall = hall.slab(gate-Vector2(0,756),gate,38)
	# The settled cart is scenery, below the echo and miner. Its draw list
	# stays fixed while the same material as the rock debris handles light.
	wreck.position = gate+Vector2(84,18)
	wreck.use_parent_material = true
	wreck.hide()
	wreck.draw.connect(draw_wreck)
	world.strata.add_child(wreck)

func restore(cleared: bool) -> void:
	replies.clear()
	debris.clear()
	state = State.BROKEN if cleared else State.PARKED
	wall.collision_layer = 0 if cleared else 1
	wreck.visible = cleared
	side = not heavy and not cleared
	blade = float(side)
	point = track(RUN,false) if cleared else start
	distance = RUN if cleared else 0.0
	last_beat = distance
	clock = 5
	speed = 0
	latched = heavy and cleared
	press = 0
	tremor = 0
	rattle = 0
	twitch = 0

func track(x: float,branch: bool) -> Vector2:
	var y := 500+x*135/FORK
	if x>FORK:
		if branch:
			y = remap(x,FORK,SIDING,635,532)
			if heavy and x>SIDING-91:
				y = 559+press*54
		else:
			y = remap(x,FORK,RUN,635,803)
	return Vector2(x0+x,y)

func bridge_tip() -> Vector2:
	var pivot := track(FAR,false)
	var closed := track(STOP,false)-pivot
	var lower := 1.0 if latched else press
	return pivot+closed.rotated(1.13*(1-lower))

func travelling() -> bool:
	# Hold the second impact in view through the watcher's first growl.
	var impact_hold := 3.95 if heavy else 1.1
	return state in [State.ROLLING,State.RETURNING,State.STOPPED] or (state==State.BROKEN and clock<impact_hold)

func target(pointer: Vector2) -> Vector2:
	if state!=State.PARKED:
		return Vector2.ZERO
	for p in [lever,brake]:
		if pointer.distance_to(p)<55:
			return p
	return Vector2.ZERO

# On the loaded line a sound travelling through metal catches just the
# receiving edge. It cannot start another survey wave or reveal both tracks.
func answer(delay: float,at: Vector2,clip: AudioStream,power := 0.55,pitch := 1.0) -> void:
	if not heavy:
		if delay>0:
			hall.after(delay,at,clip,power,pitch)
		else:
			hall.flash(at,clip,power,pitch)
		return
	replies.append({"at":at,"age":-delay,"clip":clip,"power":power,"pitch":pitch})

func advance_replies(dt: float) -> void:
	for i in range(replies.size()-1,-1,-1):
		var note := replies[i]
		var before: float = note.age
		note.age += dt
		if before<=0 and note.age>0:
			hall.toss.sound(note.clip,note.at,-20+note.power*13,note.pitch)
		if note.age>1.18:
			replies.remove_at(i)

func reply_at(p: Vector2,radius := 64.0) -> float:
	var level := 0.0
	for note in replies:
		if note.age<=0:
			continue
		var d := p.distance_to(note.at)
		if d>radius:
			continue
		var fade := smoothstep(0,0.08,note.age)*(1-smoothstep(0.31,1.18,note.age))
		level = maxf(level,note.power*fade*(1-smoothstep(8,radius,d)))
	return level

func gate_hit(p: Vector2) -> void:
	rattle = 0.5
	hall.flash(p,hall.WOOD,0.86,0.61,6)
	# One short answer above and behind the player. No trace to the controls.
	answer(0.39,track(847 if not heavy or latched else 657,false),hall.IRON,0.62,1.21)

func test_plate(p: Vector2) -> void:
	hall.flash(p,hall.IRON,0.78,0.87)
	if state==State.PARKED and not latched:
		tremor = 0.85
		answer(0.16,drum,hall.PULLEY,0.59,1.13)
		answer(0.36,bridge_tip(),hall.IRON,0.55,0.82)

func probe_rail(x: float,branch: bool) -> void:
	var p := track(x,branch)
	hall.flash(p,hall.IRON,0.74,0.97)
	if x>=FORK-89 and x<FORK+30:
		answer(0.25,lever,hall.IRON,0.49,1.12)
		return
	if x<FORK-30:
		answer(0.23,p.move_toward(start,154),hall.WHEEL,0.51,1.2)
		return
	if branch:
		answer(0.34,track(SIDING,true),hall.PULLEY if heavy else hall.WHEEL,0.68,1.33)
	elif heavy and not latched and x<=STOP:
		answer(0.28,track(STOP,false),hall.IRON,0.64,0.68)
	else:
		if x<RUN-300:
			answer(0.19,track(x+165,false),hall.WHEEL,0.45,1.13)
		answer(0.44,track(RUN,false),hall.WOOD,0.64,0.61)

func contact(a: Vector2,b: Vector2,obj) -> bool:
	var x := b.x-x0
	if x< -150 or x>1300:
		return false
	if obj==wall:
		gate_hit(b+Vector2.LEFT*2)
		return true
	for step in STEPS:
		if x>=step.x and x<=step.z and (a.y-step.y)*(b.y-step.y)<=0:
			hall.flash(b,hall.WOOD,0.79,1.28,3)
			return true
	if state==State.BROKEN:
		return false
	if hall.near_segment(lever,a,b,49):
		hall.flash(lever,hall.IRON,0.85,1.19)
		if state==State.PARKED:
			side = not side
			answer(0.24,track(FORK,false),hall.PULLEY,0.93,0.79)
			answer(0.48,track(FORK+131,side),hall.IRON,0.57,1.16)
		return true
	if state==State.PARKED and hall.near_segment(brake,a,b,49):
		state = State.ROLLING
		speed = 0
		clock = 0
		hall.flash(brake,hall.IRON,0.86,0.74,4)
		return true
	if Rect2(point-Vector2(86,142),Vector2(172,146)).has_point(b):
		twitch = 0.53
		hall.flash(b,hall.IRON,0.78,0.83)
		if b.y>=point.y-51 and state==State.PARKED:
			answer(0.19,brake,hall.WHEEL,0.56,0.82)
		return true
	if heavy:
		if x>SIDING-92 and x<SIDING+98 and absf(b.y-track(SIDING,true).y)<23:
			test_plate(b)
			return true
		if not latched:
			if hall.strikes_line(a,b,track(FAR,false),bridge_tip()):
				hall.flash(b,hall.IRON,0.88,0.77)
				answer(0.25,pulley,hall.PULLEY,0.6)
				return true
			if hall.strikes_line(a,b,drum,pulley) or hall.strikes_line(a,b,drum,track(SIDING,true)) or hall.strikes_line(a,b,pulley,bridge_tip()):
				hall.flash(b,hall.IRON,0.84,1.16)
				answer(0.32,drum if x<FAR-95 else pulley,hall.PULLEY,0.62)
				return true
	elif hall.near_segment(track(SIDING,true)-Vector2(0,28),a,b,42):
		hall.flash(b,hall.WHEEL,0.72,1.43)
		return true
	if x>FORK+95 and x<=SIDING and absf(b.y-track(x,true).y)<10:
		probe_rail(x,true)
		return true
	if x> -90 and x<RUN+28 and absf(b.y-track(x,false).y)<11:
		if not heavy or latched or x<=STOP or x>=FAR:
			probe_rail(x,false)
			return true
	return false

func arrive() -> void:
	speed = 0
	clock = 0
	if side or (heavy and not latched):
		state = State.STOPPED
		answer(0,point,hall.PULLEY if side else hall.IRON,1.08,0.7)
		if side and heavy:
			answer(0.21,drum,hall.PULLEY,0.92,0.7)
			answer(0.46,pulley,hall.IRON,0.75,0.94)
		elif not side:
			answer(0.29,track(FAR,false),hall.IRON,0.8,0.87)
			answer(0.58,bridge_tip(),hall.PULLEY,0.75)
			answer(0.86,pulley,hall.IRON,0.62)
		return
	state = State.BROKEN
	debris = split_boards(1.0)
	# Small chips come from the lip of the tub, ahead of the larger pieces.
	for i in 10:
		var v := Vector2(480+238*sin(i*2.3),-118+293*cos(i*1.7))
		var a := Vector2(46,-312+22*sin(i*4.2))
		var chip := Timber.new(a,a+v.normalized()*(11+i*1.6),v,12*sin(i),0.004*i,3)
		chip.lifetime = 0.48+i*0.028
		debris.append(chip)
	wall.collision_layer = 0
	hall.flash(point,hall.BREAK,1.26,0.74)
	hall.flash(gate-Vector2(38,92),hall.GRIT,0.87,0.7)
	hall.toss.sound(hall.DEEP,gate,-10,1.08)

func advance(dt: float) -> void:
	advance_replies(dt)
	clock += dt
	blade = move_toward(blade,float(side),4.3*dt)
	rattle = maxf(0,rattle-dt)
	twitch = maxf(0,twitch-dt)
	tremor = maxf(0,tremor-dt)
	if state==State.PARKED:
		press = 0.105*sin(PI*tremor/0.85)
		return
	if state==State.BROKEN:
		for i in range(debris.size()-1,-1,-1):
			if clock>=debris[i].lifetime:
				debris.remove_at(i)
			else:
				debris[i].advance(dt,clock)
		if clock >= LAND_TIME and not wreck.visible:
			wreck.show()
		return
	if state==State.ROLLING:
		var limit := SIDING if side else (STOP-84 if heavy and not latched else RUN)
		var slope := track(distance,side).direction_to(track(distance+1,side)).y
		speed = clampf(speed+(980*slope-16)*dt,35,540)
		distance = minf(limit,distance+speed*dt)
		point = track(distance,side)
		if distance>=limit:
			arrive()
	elif state==State.STOPPED:
		var weighted := side and heavy
		if weighted:
			press = smoothstep(0.12,1.28,clock)
			if press>=1 and not latched:
				latched = true
				answer(0,track(STOP,false),hall.IRON,1.13,0.62)
				answer(0.19,track(FAR,false),hall.WHEEL,0.74)
		if clock>=(1.85 if weighted else 1.04):
			state = State.RETURNING
			clock = 0
			hall.toss.sound(hall.PULLEY,point,-10,1.21)
	else:
		# The raised buffer reverses the car. A spring reel takes up the
		# return cable on the uphill stretch, then re-engages the brake.
		press = move_toward(press,0,dt*2.7)
		if press<=0:
			speed = minf(386,speed+dt*638)
			distance = maxf(0,distance-speed*dt)
			if distance<=0:
				state = State.PARKED
				last_beat = 0
				speed = 0
				answer(0,brake,hall.IRON,0.8,1.13)
	point = track(distance,side)
	if absf(distance-last_beat)>=85:
		last_beat = distance
		if heavy:
			hall.toss.sound(hall.WHEEL,point+Vector2.UP*8,-11.16,0.72+speed/1100)
		else:
			hall.flash(point+Vector2.UP*8,hall.WHEEL,0.68,0.72+speed/1100)

func draw() -> void:
	for step in STEPS:
		var u := Vector2(x0+step.x,step.y)
		var v := Vector2(x0+step.z,step.y)
		var a := maxf(hall.patina(u.lerp(v,0.5)),hall.segment_echo(u,v,50)*0.48)
		hall.draw_rect(Rect2(u,Vector2(v.x-u.x,14)),Color.BLACK)
		hall.wood_grain(Vector2(u.x+11,u.y+5),Vector2(v.x-11,u.y+5),2.2,hall.light(u.lerp(v,0.5)),int(step.x)+29,2,1.7)
		hall.draw_line(u,v,hall.ink(a),3.6,true)
		if not heavy:
			hall.draw_line(u+Vector2(0,12),v+Vector2(0,12),hall.ink(0.48*a),2,true)
	draw_track(track(-104,false),track(FORK,false))
	draw_track(track(FORK+95,true),track(SIDING-91 if heavy else SIDING,true))
	draw_track(track(FORK+95,false),track(STOP,false))
	draw_track(track(FAR,false),track(RUN+40,false))
	var joint := track(FORK,false)
	var blade_end := track(FORK+96,false).lerp(track(FORK+96,true),blade)
	if not heavy:
		draw_track(joint,blade_end,1 if blade!=float(side) else 0)
	draw_switch(joint,blade_end)
	if heavy:
		draw_hoist()
	else:
		draw_track(track(STOP,false),track(FAR,false))
		draw_buffer(track(SIDING,true))
	# The cart punches through the boards before coming to rest in the back.
	if state==State.BROKEN:
		draw_gate()
		draw_cart()
	else:
		draw_cart()
		draw_gate()

func draw_track(u: Vector2,v: Vector2,motion := 0.0) -> void:
	# Keep the rail continuous and let a short bright stretch carry direction.
	# No rivets or individual sleeper outlines in the echo.
	var length := u.distance_to(v)
	var rail_axis := u.direction_to(v)
	var rail_down := -rail_axis.orthogonal()
	# Sleepers are flame-only material. They disappear as soon as the torch
	# leaves their stretch, and never join the echo pass.
	if length > 60.0:
		var ties := int(length/34.0)
		for i in ties:
			var at := 18.0+i*34.0
			if at > length-14.0:
				break
			var p := u+rail_axis*at
			var lit: float = hall.light(p)
			if lit < 0.012:
				continue
			hall.draw_line(p+rail_down*1.0,p+rail_down*15.0,hall.ink(lit*0.20),6.2,true)
			hall.draw_line(p+rail_down*8.0,p+rail_down*15.0,hall.ink(lit*0.32),1.7,true)
	var n := maxi(2,ceili(length/26))
	var path := PackedVector2Array()
	var colors := PackedColorArray()
	var bed := PackedColorArray()
	var down := -u.direction_to(v).orthogonal()
	for i in n+1:
		var p := u.lerp(v,float(i)/n)
		var a := maxf(motion,hall.shade(p))
		if heavy:
			# A narrow highlight under the axles travels with the selected
			# rail. Wheel beats retain their sound without relighting the lever.
			if state in [State.ROLLING,State.RETURNING] and absf(p.x-point.x)<144:
				if absf(p.y-track(p.x-x0,side).y)<4:
					a = maxf(a,0.58*(1-smoothstep(53,144,absf(p.x-point.x))))
			a = minf(a,0.79)
		path.append(p)
		colors.append(hall.ink(a*0.86))
		if not heavy:
			bed.append(hall.ink(a*0.37))
	hall.draw_polyline_colors(path,colors,3.7,true)
	if heavy:
		return
	for i in path.size():
		path[i] += down*10
	hall.draw_polyline_colors(path,bed,2.1,true)

func draw_switch(joint: Vector2,blade_end: Vector2) -> void:
	var foot := joint-Vector2(44,14)
	var grip := lever+Vector2(48*blade-24,4)
	var a := maxf(hall.patina(grip),hall.segment_echo(foot,grip))
	if heavy:
		a = maxf(a,reply_at(lever))
	var b := maxf(hall.shade(joint),a*0.82)
	var switching := blade!=float(side)
	if switching:
		a = 0.95
		b = 0.98
	if heavy:
		a = minf(a,0.71)
		b = minf(b,0.8)
	hall.iron_strap(foot+Vector2(-20,8),Vector2(1,0),34,7,hall.light(foot+Vector2(-20,8)),2)
	hall.draw_line(foot,grip,Color.BLACK,9,true)
	hall.draw_line(foot,grip,hall.ink(a*0.61),4,true)
	hall.draw_line(grip,grip.lerp(foot,0.18),hall.ink(a),10,true)
	hall.draw_line(foot,joint,hall.ink(b),4,true)
	hall.gear(foot,11,blade,b*0.53 if heavy else b,1.0 if switching else 0.0)
	if heavy:
		draw_track(joint,blade_end,b)
	else:
		hall.draw_line(joint,blade_end,hall.ink(b),5,true)

func draw_buffer(p: Vector2) -> void:
	var a: float = hall.shade(p)
	var recoil := 18*sin(clampf(clock*PI,0,PI)) if state==State.STOPPED else 0.0
	var head := p+Vector2(64+recoil,-26)
	hall.draw_line(p,p+Vector2(119,-35),hall.ink(a),4,true)
	hall.draw_line(head-Vector2(0,37),head+Vector2(0,22),hall.ink(a),9,true)
	hall.wood_grain(p+Vector2(8,1),p+Vector2(112,-31),3.1,hall.light(p+Vector2(60,-15)),57,2,1.8)
	for i in 7:
		var q := head+Vector2((53-recoil)*i/7,0)
		hall.draw_line(q-Vector2(2,10),q+Vector2(3,10),hall.ink(a*0.72),3,true)

func draw_hoist() -> void:
	var pivot := track(FAR,false)
	var tip := bridge_tip()
	var moving := 0.0
	if press>0 and press<1:
		moving = 0.33 if state==State.PARKED else 0.72
	var plate := track(SIDING,true)
	var base := track(STOP,false)
	var bridge_motion := 0.0 if latched else maxf(moving,reply_at(tip)*0.6)
	# Hold the single joined rail while the plate springs back. The wheels
	# still have a bearing surface when they first roll onto the plate.
	if latched and side:
		if state==State.STOPPED:
			bridge_motion = 0.65
		elif state==State.RETURNING:
			bridge_motion = 0.65*(1-smoothstep(0,0.72,clock))
	draw_track(tip,pivot,bridge_motion)
	var a := minf(0.75,maxf(moving,hall.shade(plate)))
	if side:
		a = maxf(a,0.54*smoothstep(SIDING-186,SIDING-105,distance))
	hall.draw_line(plate-Vector2(91,0),plate+Vector2(96,0),Color.BLACK,18,true)
	hall.wood_grain(plate-Vector2(85,0),plate+Vector2(89,0),6.4,hall.light(plate),61,2,1.8)
	hall.iron_strap(plate+Vector2(84,-4),Vector2(1,0),25,7,hall.light(plate+Vector2(84,-4)),2)
	hall.draw_line(plate-Vector2(91,0),plate+Vector2(96,0),hall.ink(a),4,true)
	# Give the weight and the bridge the brightest edges. The chain and
	# sprockets show how they are linked at a lower contrast.
	var tension := moving*0.48
	hall.chain(plate,drum,tension,press*4)
	hall.chain(drum,pulley,tension,press*4)
	hall.chain(pulley,tip,tension,press*4)
	for p in [drum,pulley]:
		hall.gear(p,21,press*4,maxf(tension,hall.shade(p)*0.65))
	hall.gear(pivot,21,pivot.angle_to_point(tip),maxf(bridge_motion,hall.shade(pivot))*0.62)
	var b := maxf(bridge_motion*0.48,hall.shade(base)*0.72)
	if not side and state==State.STOPPED:
		b = maxf(b,0.67*(1-smoothstep(0.45,1.04,clock)))
	var latch_angle := -1.69 if latched else 0.0
	hall.draw_line(base,base+Vector2(-8,-63).rotated(latch_angle),hall.ink(b),7,true)
	hall.gear(base,12,latch_angle,b*0.67)

func wreck_wheel(hub: Vector2,angle: float) -> void:
	wreck.draw_circle(hub,20,Color.BLACK)
	wreck.draw_arc(hub,19,0,TAU,32,Color("505050"),3.2,true)
	wreck.draw_arc(hub,16,-2.7,-0.9,12,Color("757575"),1.8,true)
	for i in 2:
		var spoke := Vector2.from_angle(angle+i*PI/2)*16
		wreck.draw_line(hub-spoke,hub+spoke,Color("515151"),2.6,true)
	wreck.draw_circle(hub,4,Color("696969"))

func draw_wreck() -> void:
	# Split boards under the axle and a sheared-off front wheel.
	for side in [-1,1]:
		var heel := Vector2(47*side,-21)
		var shard := heel+Vector2(76*side,-11 if side<0 else -24)
		wreck.draw_colored_polygon([heel,shard,shard+Vector2(-16*side,10),
			shard+Vector2(-22*side,7),heel+Vector2(0,9)],Color.BLACK)
		wreck.draw_line(heel,shard,Color("4e4e4e"),2.5,true)
	wreck_wheel(LOOSE_HUB,0.5)
	wreck.draw_set_transform(Vector2.ZERO,WRECK_TILT)
	wreck_wheel(REAR_HUB,-0.27)
	wreck.draw_colored_polygon(CRUSHED_TUB,Color("080808"))
	wreck.draw_polyline(CRUSHED_TUB,Color("424242"),3,true)
	wreck.draw_line(Vector2(-92,-136),Vector2(10,-129),Color("696969"),5,true)
	wreck.draw_line(Vector2(-76,-43),Vector2(65,-43),Color("515151"),5,true)
	wreck.draw_polyline([Vector2(16,-110),Vector2(3,-94),Vector2(20,-90),
		Vector2(-3,-64)],Color("656565"),3,true)
	wreck.draw_colored_polygon([Vector2(-70,-94),Vector2(2,-91),Vector2(-47,-88)],Color("474747"))
	wreck.draw_colored_polygon([Vector2(-48,-69),Vector2(61,-77),Vector2(28,-71)],Color("535353"))
	wreck.draw_line(Vector2(-64,-131),Vector2(-51,-48),Color("484848"),5,true)
	wreck.draw_circle(Vector2(-62,-117),2.6,Color("808080"))
	wreck.draw_set_transform(Vector2.ZERO)

# Retain forward speed through the break. The axle hits first, then
# makes a much shorter hop into the exact pose used by the backdrop.
func crash_pose(t: float) -> Transform2D:
	var u := clampf(t/FIRST_CONTACT,0,1)
	var hop := clampf((t-FIRST_CONTACT)/(LAND_TIME-FIRST_CONTACT),0,1)
	var travel := wreck.position-point
	var x := 1.0-pow(1.0-t/LAND_TIME,2.0)
	var lift := 4.0*hop*(1.0-hop)
	var offset := Vector2(travel.x*x,travel.y*u*u-82*u*(1-u)-10*lift)
	var slope := (track(RUN+1,false)-point).angle()
	var tilt := lerp_angle(slope,WRECK_TILT,u)-0.19*sin(PI*u)+0.045*lift
	return Transform2D(tilt,point+offset)

func loose_wheel(t: float) -> Vector2:
	var origin := crash_pose(0.14)*Vector2(51,-25)
	var destination := wreck.position+LOOSE_HUB
	var drop := clampf((t-0.14)/0.30,0,1)
	var hop := clampf((t-0.44)/(LAND_TIME-0.44),0,1)
	var roll := clampf((t-0.14)/(LAND_TIME-0.14),0,1)
	return Vector2(lerpf(origin.x,destination.x,roll*(1.55-0.55*roll)),
		lerpf(origin.y,destination.y,drop*drop)-96*hop*(1-hop))

func draw_cart() -> void:
	if wreck.visible:
		# Only the last glint of the impact fades. Never re-light the wreck
		# as a live mechanism when another stone passes through.
		if clock < 1.05:
			var glint: float = 0.76*(1-smoothstep(0.31,1.05,clock))
			hall.draw_set_transform(wreck.position,WRECK_TILT)
			hall.draw_polyline(CRUSHED_TUB,hall.ink(glint),3.5,true)
			hall.draw_arc(REAR_HUB,20,0,TAU,32,hall.ink(glint),3,true)
			hall.draw_set_transform(Vector2.ZERO)
			hall.draw_arc(wreck.position+LOOSE_HUB,20,0,TAU,32,hall.ink(glint),3,true)
		return
	var pos := point
	var angle := (track(distance+1,side)-pos).angle()
	var motion := 0.0 if state==State.PARKED else 0.76
	if state==State.BROKEN:
		var pose := crash_pose(clock)
		pos = pose.origin
		angle = pose.get_rotation()
		motion *= 1-smoothstep(0.31,1.05,clock)
	elif state==State.RETURNING:
		var reel := start-Vector2(76,24)
		var cord := 0.17 if heavy else 0.36
		hall.gear(reel,18,distance/14,0.36 if heavy else 0.72,1.0)
		hall.draw_line(reel,track(minf(distance,FORK),side)-Vector2(0,22),hall.ink(cord),2,true)
		if distance>FORK:
			hall.draw_line(track(FORK,side)-Vector2(0,22),pos-Vector2(0,22),hall.ink(cord),2,true)
	pos.x += sin(twitch*36)*twitch*6
	var body := pos+Vector2(0,-94).rotated(angle)
	var rear := pos+Vector2(-51,-25).rotated(angle)
	var fore := pos+Vector2(51,-25).rotated(angle)
	var tub_hit: float = hall.segment_echo(body-Vector2(67,0),body+Vector2(67,0))
	var wheel_hit := maxf(hall.glow(rear),hall.glow(fore))
	var outline := motion
	if state==State.PARKED:
		outline = maxf(hall.patina(body),maxf(tub_hit,wheel_hit)*0.64)
	var surface: float = hall.light(body)
	var rolling := 1.0 if state!=State.PARKED else 0.0
	hall.draw_set_transform(pos,angle)
	var tub := PackedVector2Array([Vector2(-88,-136),Vector2(-68,-43),Vector2(68,-43),
		Vector2(88,-136),Vector2(-88,-136)])
	# Buckle the rim around the impact before the first bounce. Matching
	# vertices prevent the intact tub from snapping into a broken silhouette.
	var crush := smoothstep(0.01,0.25,clock) if state==State.BROKEN else 0.0
	if crush>0:
		tub = PackedVector2Array([Vector2(-88,-136),Vector2(-68,-43),Vector2(68,-43),
			Vector2(73,-68),Vector2(75,-75),Vector2(77,-84),Vector2(84,-115),
			Vector2(88,-136),Vector2(19,-136),Vector2(10,-136),Vector2(-88,-136)])
		for i in tub.size():
			tub[i] = tub[i].lerp(CRUSHED_TUB[i],crush)
	hall.draw_colored_polygon(tub,Color.BLACK)
	# Leave most of the tub black. Only torchlight catches the tapered strokes.
	if surface > 0.012:
		hall.charcoal_stroke(Vector2(-81,-128),Vector2(76,-129).lerp(Vector2(8,-122),crush),4,surface*0.32)
		hall.charcoal_stroke(Vector2(-76,-93),Vector2(59,-95),3,surface*0.20)
		hall.charcoal_stroke(Vector2(-36,-67),Vector2(65,-69),2.8,surface*0.19)
		hall.charcoal_stroke(Vector2(-57,-85),Vector2(-24,-84),2.7,surface*0.25)
		hall.charcoal_stroke(Vector2(16,-103),Vector2(58,-105),2.3,surface*0.21)
		for side in [-1,1]:
			var strength: float = surface*(1.0-crush) if side==1 else surface
			hall.charcoal_stroke(Vector2(65*side,-133),Vector2(51*side,-44),6,strength*0.33)
			hall.draw_circle(Vector2(63*side,-118),2.4,hall.ink(strength*0.38))
	var rim := maxf(outline,tub_hit) if state==State.PARKED else motion
	if heavy and state!=State.BROKEN:
		# The rim and bottom used to be drawn twice. Let one stroke carry
		# each edge; keep the heavier stroke on the lip nearest the stone.
		hall.draw_polyline(tub.slice(0,4),hall.ink(outline*0.83),3,true)
		hall.draw_line(tub[0],tub[3],hall.ink(rim*0.84),4,true)
	else:
		hall.draw_polyline(tub,hall.ink(outline),3.5,true)
		hall.draw_line(Vector2(-93,-136),Vector2(93,-136).lerp(Vector2(10,-129),crush),hall.ink(rim),5,true)
	if crush>0:
		hall.draw_polyline([Vector2(16,-110),Vector2(3,-94),Vector2(20,-90),
			Vector2(-3,-64)],hall.ink(crush*rim*0.74),3,true)
	if not heavy or state==State.BROKEN:
		hall.draw_line(Vector2(-81,-43),Vector2(81,-43),hall.ink(outline),4,true)
	for k in [-1,1]:
		var hub := Vector2(51*k,-25)
		var spin := distance/20+twitch*0.24
		if state==State.BROKEN:
			spin += 12.0*clock
			if k==1 and clock>=0.14:
				hub = (loose_wheel(clock)-pos).rotated(-angle)
			elif k<0:
				hub = hub.lerp(REAR_HUB,smoothstep(0.36,FIRST_CONTACT,clock))
		var a := outline
		if state==State.PARKED:
			a = maxf(a,hall.glow(rear if k<0 else fore))
		var wheel_light: float = hall.light(pos+hub.rotated(angle))
		if heavy and state!=State.BROKEN:
			hall.draw_circle(hub,20,Color.BLACK)
			hall.draw_arc(hub,20,0,TAU,32,hall.ink(a*0.77),3,true)
			if speed>0:
				hall.draw_line(hub,hub+Vector2.from_angle(spin)*17,hall.ink(a*0.48),2.5,true)
		else:
			hall.wheel(hub,20,spin,a,wheel_light,rolling)
	hall.draw_set_transform(Vector2.ZERO)
	var foot := start+Vector2(88,21)
	var handle := foot+(brake-foot).rotated(1.12 if state!=State.PARKED else 0.0)
	var b := maxf(hall.patina(handle),hall.glow(handle,64))
	hall.draw_line(foot,handle,hall.ink(b),6,true)
	hall.draw_line(handle-Vector2(12,5),handle+Vector2(12,5),hall.ink(b),8,true)
	hall.draw_line(foot,foot+Vector2(-15,-23 if state==State.PARKED else 4),hall.ink(b),9,true)
	hall.draw_circle(foot,5,hall.ink(b))

# Once the front lip meets the timber, the middle bows out while both
# ends stay pinned. The same joints seed the free pieces at the break.
func split_boards(bend: float) -> Array[Timber]:
	var parts: Array[Timber] = []
	# Adjacent boards stay bound in strips of uneven width.
	var widths := [20.0,11.0,20.0]
	for j in widths.size():
		var x := -26.0+j*15.5
		var h := 25.0*sin(4.3*j)
		var joints := [Vector2(x,-605),Vector2(x+9*bend,-457+h),
			Vector2(x+FLEX*bend,-322+h),Vector2(x+44*bend,-219-h),
			Vector2(x+8*bend,-99+h),Vector2(x,-widths[j]*0.5)]
		for k in 5:
			var seed_angle := 2.7*j+4.1*k+(0.8 if heavy else 0.0)
			var kick: float = [0.12,0.83,1.0,0.64,0.27][k]
			var velocity := Vector2(45+kick*(336+159*sin(seed_angle)+85*j),
				(62.0*k-219)*kick+66*cos(1.7*seed_angle))
			var spin := (2.2+5.5*kick)*sin(seed_angle+0.8)
			parts.append(Timber.new(joints[k],joints[k+1],velocity,spin,
				0.019*j+0.058*(1-kick),widths[j]))
	# The straps and the diagonal brace tear free a beat after the split.
	for y in [-507,-228,-52]:
		var p := Vector2(-11+(44.0 if y==-228 else 0.0)*bend,y)
		parts.append(Timber.new(p-Vector2(26,0),p+Vector2(26,0),
			Vector2(175-0.4*y,-115),9.2,0.054,7))
	parts.append(Timber.new(Vector2(-29,-55),Vector2(7+44*bend,-226),
		Vector2(259,-68),-5.5,0.063,7))
	if heavy:
		parts.append(Timber.new(Vector2(7,-55),Vector2(-29+44*bend,-226),
			Vector2(191,-108),4.8,0.09,7))
	return parts

func draw_breakage(parts: Array[Timber],age: float,bend := 1.0) -> void:
	for part in parts:
		var a := part.center-part.arm
		var b := part.center+part.arm
		var normal := part.arm.orthogonal().normalized()*part.width*0.5
		var fade := 1.0-smoothstep(part.lifetime-0.34,part.lifetime,age)
		if fade<=0:
			continue
		if part.width<4:
			hall.charcoal_stroke(gate+a,gate+b,part.width,fade*0.75)
			continue
		# Light spreads from the impact. A muted face keeps the broad boards
		# legible against the dark tunnel when the torch is far away.
		var stress := 1.0-smoothstep(35,290,absf(part.center.y+315))
		var exposure := lerpf(0.12,0.5+0.5*stress,bend)
		exposure = lerpf(exposure,1.0,smoothstep(0,0.1,age))
		var light := exposure*(0.45+0.32*exp(-age*7.0))
		var split := smoothstep(0,0.05,age-part.delay)
		var notch := gate+b-part.arm*0.16*split
		var tone := light*0.22*split
		hall.draw_colored_polygon([gate+a-normal,gate+a+normal,gate+b+normal,
			notch,gate+b-normal],Color(tone,tone,tone,fade))
		hall.charcoal_stroke(gate+a+normal,gate+b+normal,3.6,light*fade)
		if split>0:
			hall.draw_line(gate+b-normal,notch,hall.ink(light*fade*split),2,true)

func draw_gate() -> void:
	if state==State.BROKEN:
		draw_breakage(debris,clock)
		return
	if state==State.ROLLING and not side and distance>RUN-FLEX:
		var bend := (distance-RUN+FLEX)/FLEX
		draw_breakage(split_boards(bend),0,bend)
		return
	var bottom := gate-Vector2(38,3)
	var top := bottom-Vector2(0,750)
	var a := maxf(hall.patina(bottom-Vector2(0,120)),hall.segment_echo(bottom,top)*0.58)
	# The two uprights and cross-braces read as a single barricade. Only
	# the struck crossbar catches the strongest part of the echo.
	for j in [0,1,3,4,2]:
		var p := gate+Vector2(j*10-36,0)
		var tilt: float = 0.008*sin(j+clock*36)*rattle
		hall.draw_set_transform(p,tilt)
		hall.draw_rect(Rect2(0,-750,11,750),Color.BLACK)
		for k in 2:
			var gy := -78.0-k*286.0-36.0*absf(sin(j*1.5+k*1.9))
			var glen := 66.0+46.0*absf(sin(j*2.2+k*1.2))
			var gx := 3.5+k*3.9+1.2*sin(j*1.3+k*2.0)
			var grain_light: float = hall.light(p+Vector2(gx,gy-glen*0.5).rotated(tilt))
			hall.wood_grain(Vector2(gx,gy),Vector2(gx+0.6*sin(j+k),gy-glen),0.9,grain_light,110+j*5+k,1,1.6)
		if j in [0,4]:
			hall.iron_strap(Vector2(5.5,-7),Vector2(1,0),15,6,hall.light(p+Vector2(5.5,-7).rotated(tilt)),1)
		if j==0 or j==4:
			hall.draw_line(Vector2(0,0),Vector2(0,-750),hall.ink(a),3,true)
		if j==2:
			var fire: float = hall.light(p+Vector2(0,-130).rotated(tilt))
			hall.charcoal_stroke(Vector2(-15,-202),Vector2(-13,-79),3.5,fire*0.26)
			hall.charcoal_stroke(Vector2(7,-145),Vector2(9,-39),3,fire*0.24)
			hall.charcoal_stroke(Vector2(-20,-226),Vector2(18,-54),2.4,fire*0.14)
			hall.charcoal_stroke(Vector2(-16,-59),Vector2(20,-229),4.3,fire*0.32)
			for y in [-52.0,-507.0]:
				hall.iron_strap(Vector2(0,y),Vector2(1,0),50,6,hall.light(p+Vector2(0,y).rotated(tilt)),2)
			for y in [-52,-228,-507]:
				var b := maxf(a,hall.glow(bottom+Vector2(0,y)))
				hall.draw_line(Vector2(-26,y),Vector2(26,y),hall.ink(b),6,true)
			hall.draw_line(Vector2(-18,-55),Vector2(18,-226),hall.ink(a),7,true)
			hall.draw_line(Vector2(18,-231),Vector2(-18,-504),hall.ink(a*0.64),6,true)
			if heavy:
				hall.draw_line(Vector2(18,-55),Vector2(-18,-226),hall.ink(a),7,true)
	hall.draw_set_transform(Vector2.ZERO)
