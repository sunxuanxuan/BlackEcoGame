extends RefCounted

# Identical control geometry in both rooms. Only the two branch ends differ.
enum State { PARKED, ROLLING, STOPPED, RETURNING, BROKEN }
const FORK := 475.0
const STOP := 681.0
const FAR := 1020.0
const SIDING := 820.0
const RUN := 1180.0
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

func restore(cleared: bool) -> void:
	state = State.BROKEN if cleared else State.PARKED
	wall.collision_layer = 0 if cleared else 1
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
	return state in [State.ROLLING,State.RETURNING,State.STOPPED] or (state==State.BROKEN and clock<1.1)

func target(pointer: Vector2) -> Vector2:
	if state!=State.PARKED:
		return Vector2.ZERO
	for p in [lever,brake]:
		if pointer.distance_to(p)<55:
			return p
	return Vector2.ZERO

func gate_hit(p: Vector2) -> void:
	rattle = 0.5
	hall.flash(p,hall.WOOD,0.86,0.61,6)
	# One short answer above and behind the player. No trace to the controls.
	hall.after(0.39,track(847 if not heavy or latched else 657,false),hall.IRON,0.62,1.21)

func test_plate(p: Vector2) -> void:
	hall.flash(p,hall.IRON,0.78,0.87)
	if state==State.PARKED and not latched:
		tremor = 0.85
		hall.after(0.16,drum,hall.PULLEY,0.59,1.13)
		hall.after(0.36,bridge_tip(),hall.IRON,0.55,0.82)

func probe_rail(x: float,branch: bool) -> void:
	var p := track(x,branch)
	hall.flash(p,hall.IRON,0.74,0.97)
	if x>=FORK-89 and x<FORK+30:
		hall.after(0.25,lever,hall.IRON,0.49,1.12)
		return
	if x<FORK-30:
		hall.after(0.23,p.move_toward(start,154),hall.WHEEL,0.51,1.2)
		return
	if branch:
		hall.after(0.34,track(SIDING,true),hall.PULLEY if heavy else hall.WHEEL,0.68,1.33)
	elif heavy and not latched and x<=STOP:
		hall.after(0.28,track(STOP,false),hall.IRON,0.64,0.68)
	else:
		if x<RUN-300:
			hall.after(0.19,track(x+165,false),hall.WHEEL,0.45,1.13)
		hall.after(0.44,track(RUN,false),hall.WOOD,0.64,0.61)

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
			hall.after(0.24,track(FORK,false),hall.PULLEY,0.93,0.79)
			hall.after(0.48,track(FORK+131,side),hall.IRON,0.57,1.16)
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
			hall.after(0.19,brake,hall.WHEEL,0.56,0.82)
		return true
	if heavy:
		if x>SIDING-92 and x<SIDING+98 and absf(b.y-track(SIDING,true).y)<23:
			test_plate(b)
			return true
		if not latched:
			if hall.strikes_line(a,b,track(FAR,false),bridge_tip()):
				hall.flash(b,hall.IRON,0.88,0.77)
				hall.after(0.25,pulley,hall.PULLEY,0.6)
				return true
			if hall.strikes_line(a,b,drum,pulley) or hall.strikes_line(a,b,drum,track(SIDING,true)) or hall.strikes_line(a,b,pulley,bridge_tip()):
				hall.flash(b,hall.IRON,0.84,1.16)
				hall.after(0.32,drum if x<FAR-95 else pulley,hall.PULLEY,0.62)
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
		hall.flash(point,hall.PULLEY if side else hall.IRON,1.08,0.7)
		if side and heavy:
			hall.after(0.21,drum,hall.PULLEY,0.92,0.7)
			hall.after(0.46,pulley,hall.IRON,0.75,0.94)
		elif not side:
			hall.after(0.29,track(FAR,false),hall.IRON,0.8,0.87)
			hall.after(0.58,bridge_tip(),hall.PULLEY,0.75)
			hall.after(0.86,pulley,hall.IRON,0.62)
		return
	state = State.BROKEN
	wall.collision_layer = 0
	hall.flash(point,hall.BREAK,1.26,0.74,34)
	hall.flash(gate-Vector2(38,92),hall.GRIT,0.87,0.7,17)
	hall.toss.sound(hall.DEEP,gate,-10,1.08)

func advance(dt: float) -> void:
	clock += dt
	blade = move_toward(blade,float(side),4.3*dt)
	rattle = maxf(0,rattle-dt)
	twitch = maxf(0,twitch-dt)
	tremor = maxf(0,tremor-dt)
	if state==State.PARKED:
		press = 0.105*sin(PI*tremor/0.85)
		return
	if state==State.BROKEN:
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
				hall.flash(track(STOP,false),hall.IRON,1.13,0.62,9)
				hall.after(0.19,track(FAR,false),hall.WHEEL,0.74)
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
				hall.flash(brake,hall.IRON,0.8,1.13)
	point = track(distance,side)
	if absf(distance-last_beat)>=85:
		last_beat = distance
		hall.flash(point+Vector2.UP*8,hall.WHEEL,0.68,0.72+speed/1100)

func draw() -> void:
	for step in STEPS:
		var u := Vector2(x0+step.x,step.y)
		var v := Vector2(x0+step.z,step.y)
		var a := maxf(hall.patina(u.lerp(v,0.5)),hall.segment_echo(u,v,50)*0.48)
		hall.draw_rect(Rect2(u,Vector2(v.x-u.x,14)),Color.BLACK)
		hall.wood_grain(Vector2(u.x+11,u.y+5),Vector2(v.x-11,u.y+5),2.2,hall.light(u.lerp(v,0.5)),int(step.x)+29,2,1.7)
		hall.draw_line(u,v,hall.ink(a),3.6,true)
		hall.draw_line(u+Vector2(0,12),v+Vector2(0,12),hall.ink(0.48*a),2,true)
	draw_track(track(-104,false),track(FORK,false))
	draw_track(track(FORK+95,true),track(SIDING-91 if heavy else SIDING,true))
	draw_track(track(FORK+95,false),track(STOP,false))
	draw_track(track(FAR,false),track(RUN+40,false))
	var joint := track(FORK,false)
	var blade_end := track(FORK+96,false).lerp(track(FORK+96,true),blade)
	draw_track(joint,blade_end,1 if blade!=float(side) else 0)
	draw_switch(joint,blade_end)
	if heavy:
		draw_hoist()
	else:
		draw_track(track(STOP,false),track(FAR,false))
		draw_buffer(track(SIDING,true))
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
		path.append(p)
		colors.append(hall.ink(a*0.86))
		bed.append(hall.ink(a*0.37))
	hall.draw_polyline_colors(path,colors,3.7,true)
	for i in path.size():
		path[i] += down*10
	hall.draw_polyline_colors(path,bed,2.1,true)

func draw_switch(joint: Vector2,blade_end: Vector2) -> void:
	var foot := joint-Vector2(44,14)
	var grip := lever+Vector2(48*blade-24,4)
	var a := maxf(hall.patina(grip),hall.segment_echo(foot,grip))
	var b := maxf(hall.shade(joint),a*0.82)
	var switching := blade!=float(side)
	if blade!=float(side):
		a = 0.95
		b = 0.98
	hall.iron_strap(foot+Vector2(-20,8),Vector2(1,0),34,7,hall.light(foot+Vector2(-20,8)),2)
	hall.draw_line(foot,grip,Color.BLACK,9,true)
	hall.draw_line(foot,grip,hall.ink(a*0.61),4,true)
	hall.draw_line(grip,grip.lerp(foot,0.18),hall.ink(a),10,true)
	hall.draw_line(foot,joint,hall.ink(b),4,true)
	hall.wheel(foot,11,blade,b,hall.light(foot),1.0 if switching else 0.0)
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
	draw_track(tip,pivot,moving if not latched else 0.0)
	var a := maxf(moving,hall.shade(plate))
	hall.draw_line(plate-Vector2(91,0),plate+Vector2(96,0),Color.BLACK,18,true)
	hall.wood_grain(plate-Vector2(85,0),plate+Vector2(89,0),6.4,hall.light(plate),61,2,1.8)
	hall.iron_strap(plate+Vector2(84,-4),Vector2(1,0),25,7,hall.light(plate+Vector2(84,-4)),2)
	hall.draw_line(plate-Vector2(91,0),plate+Vector2(96,0),hall.ink(a),4,true)
	hall.draw_line(plate-Vector2(91,-13),plate+Vector2(96,13),hall.ink(a*0.55),3,true)
	hall.chain(plate,drum,moving,press*4)
	hall.chain(drum,pulley,moving,press*4)
	hall.chain(pulley,tip,moving,press*4)
	for p in [drum,pulley,pivot]:
		hall.wheel(p,21,press*4,maxf(moving,hall.shade(p)),hall.light(p),moving)
	var b := maxf(moving,hall.shade(base))
	hall.draw_line(base,base+Vector2(-8,-63).rotated(-1.69 if latched else 0.0),hall.ink(b),10,true)
	hall.wheel(base,12,0,b,hall.light(base),1.0 if latched else 0.0)

func draw_cart() -> void:
	if state==State.BROKEN and clock>1.05:
		return
	var pos := point
	var angle := (track(distance+1,side)-pos).angle()
	var motion := 0.0 if state==State.PARKED else 0.76
	if state==State.BROKEN:
		var u := smoothstep(0,0.69,clock)
		pos += Vector2(201*u,203*u*u-80*sin(u*PI))
		angle += u*0.36
		motion *= 1-smoothstep(0.31,1.05,clock)
	elif state==State.RETURNING:
		var reel := start-Vector2(76,24)
		hall.wheel(reel,18,distance/14,0.72,hall.light(reel),1.0)
		hall.draw_line(reel,track(minf(distance,FORK),side)-Vector2(0,22),hall.ink(0.36),2,true)
		if distance>FORK:
			hall.draw_line(track(FORK,side)-Vector2(0,22),pos-Vector2(0,22),hall.ink(0.36),2,true)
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
	hall.draw_colored_polygon(tub,Color.BLACK)
	# Planked side, hoops and corner irons belong to firelight. Echo reveals
	# the clean tub outline, rim and wheels as before.
	if surface > 0.012:
		for seam_x in [-44.0,-15.0,14.0,43.0]:
			hall.draw_line(Vector2(seam_x,-134),Vector2(seam_x*68.0/88.0,-45),hall.ink(surface*0.16),1.8,true)
		for i in 3:
			var panel_x: float = [-29.0,0.0,29.0][i]
			hall.wood_grain(Vector2(panel_x,-126),Vector2(panel_x*0.93,-48),2.3,surface,90+i,1,1.6)
		for hoop_y in [-110.0,-68.0]:
			var t: float = (float(hoop_y)+136.0)/93.0
			var half := lerpf(88.0,68.0,t)
			hall.iron_strap(Vector2(0,hoop_y),Vector2(1,0),half*2.0-5.0,7.0,surface,5)
		for side in [-1,1]:
			hall.iron_strap(Vector2(79.0*side,-116),Vector2(20.0*side,93).normalized(),38,6,surface,2)
	hall.draw_polyline(tub,hall.ink(outline),3.5,true)
	var rim := maxf(outline,tub_hit) if state==State.PARKED else motion
	hall.draw_line(Vector2(-93,-136),Vector2(93,-136),hall.ink(rim),5,true)
	hall.draw_line(Vector2(-81,-43),Vector2(81,-43),hall.ink(outline),4,true)
	for k in [-1,1]:
		var hub := Vector2(51*k,-25)
		var a := outline
		if state==State.PARKED:
			a = maxf(a,hall.glow(rear if k<0 else fore))
		var wheel_light: float = hall.light(rear if k<0 else fore)
		hall.wheel(hub,20,distance/20+twitch*0.24,a,wheel_light,rolling)
	hall.draw_set_transform(Vector2.ZERO)
	var foot := start+Vector2(88,21)
	var handle := foot+(brake-foot).rotated(1.12 if state!=State.PARKED else 0.0)
	var b := maxf(hall.patina(handle),hall.glow(handle,64))
	hall.draw_line(foot,handle,hall.ink(b),6,true)
	hall.draw_line(handle-Vector2(12,5),handle+Vector2(12,5),hall.ink(b),8,true)
	hall.draw_line(foot,foot+Vector2(-15,-23 if state==State.PARKED else 4),hall.ink(b),9,true)
	hall.draw_circle(foot,5,hall.ink(b))

func draw_gate() -> void:
	if state==State.BROKEN and clock>1.5:
		return
	var u := clock if state==State.BROKEN else 0.0
	var bottom := gate-Vector2(38,3)
	var top := bottom-Vector2(0,750)
	var signal_level: float = hall.segment_echo(bottom,top)
	if state==State.BROKEN:
		signal_level = 1-smoothstep(0.21,1.3,u)
	var a := maxf(hall.patina(bottom-Vector2(0,120)),signal_level*0.58)
	# The two uprights and cross-braces read as a single barricade. Only
	# the struck crossbar catches the strongest part of the echo.
	for j in [0,1,3,4,2]:
		var p := gate+Vector2(j*10-36,0)+Vector2((j+1)*51*u,540*u*u-215*u)
		var tilt: float = u*(1.1+j*0.69)+0.008*sin(j+clock*36)*rattle
		hall.draw_set_transform(p,tilt)
		hall.draw_rect(Rect2(0,-750,11,750),Color.BLACK)
		for k in 2:
			var gy := -78.0-k*286.0-36.0*absf(sin(j*1.5+k*1.9))
			var glen := 66.0+46.0*absf(sin(j*2.2+k*1.2))
			var gx := 3.5+k*3.9+1.2*sin(j*1.3+k*2.0)
			var grain_light: float = hall.light(p+Vector2(gx,gy-glen*0.5).rotated(tilt))
			hall.wood_grain(Vector2(gx,gy),Vector2(gx+0.6*sin(j+k),gy-glen),0.9,grain_light,110+j*5+k,1,1.6)
		if j in [0,4] and state!=State.BROKEN:
			hall.iron_strap(Vector2(5.5,-7),Vector2(1,0),15,6,hall.light(p+Vector2(5.5,-7).rotated(tilt)),1)
		if j==0 or j==4 or state==State.BROKEN:
			hall.draw_line(Vector2(0,0),Vector2(0,-750),hall.ink(a),3,true)
		if j==2:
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
