extends "res://machinery.gd"

const RailRoom = preload("res://rail_room.gd")
const bounds := Vector2(11820,20540)
const hearths := [Vector2(13400,560),Vector2(14040,650),Vector2(15370,730),
	Vector2(15900,1010),Vector2(18150,1010),Vector2(20100,1010)]
const fires := [false,false,true,false,false,false]
const drafts := [Vector2(14260,15370)]
const LIP := Vector2(20560,1010)
const REPLY := [2.1,2.42,3.13]
const WINCH := Vector2(14086,273)
const PAWL := WINCH+Vector2(59,19)
const SHEAVE := Vector2(14745,119)
const SEAT := Vector2(14500,650)
const BRACE := Vector2(12602,591)
const posts := [Vector2(12220,800),Vector2(12500,800),Vector2(13500,560),Vector2(14090,650),
	Vector2(15480,730),Vector2(15980,1010),Vector2(16410,1010),Vector2(17570,1010),
	Vector2(18060,1010),Vector2(18780,1010),Vector2(19980,1010),Vector2(20210,1010)]
const cables := [[Vector2(12220,458),Vector2(12500,430)],[Vector2(15480,341),Vector2(15980,666)],
	[Vector2(17570,595),Vector2(18060,608)],[Vector2(19980,635),Vector2(20210,539)]]

var prompt := Label.new()
var answer := -1.0
var knocks := 0
var lift_echo := 0.0
var cracks := 0
var delayed: Array[Dictionary] = []
var pulses: Array[Dictionary] = []
var carts := [RailRoom.new(16200,false),RailRoom.new(18600,true)]

class Deck:
	var base: Vector2
	var end: Vector2
	var start_angle: float
	var plank: StaticBody2D
	var length: float
	var fall := -1.0
	var shake := 0.0
	var sag := 0.0
	func _init(a: Vector2,b: Vector2,angle: float):
		base = a
		end = b
		length = a.distance_to(b)
		start_angle = angle
	func down() -> bool:
		return fall>=1
	func tip() -> Vector2:
		return base+Vector2.from_angle(plank.rotation+PI)*length

var ramp := Deck.new(Vector2(13195,560),Vector2(12655,800),0.08)
var bridge := Deck.new(Vector2(15100,730),SEAT,1.14)

func build(world) -> void:
	# Start just to the right of the sealed gate, leaving its soft surround
	# clear of both the left boundary and the miner's spawn point.
	world.checkpoint = Vector2(12060,795)
	world.floor_section([Vector2(11600,800),Vector2(13195,800),Vector2(13195,560),
		Vector2(13630,560),Vector2(14020,650),SEAT])
	world.floor_section([bridge.base,Vector2(15490,730),Vector2(15880,1010),LIP])
	world.rock([Vector2(11600,1790),Vector2(21360,1790),Vector2(21360,2170),Vector2(11600,2170)]).add_to_group("shaft_bed")
	var roof := [Vector2(11600,-480),Vector2(21360,-480),Vector2(21360,440),Vector2(20630,396),
		Vector2(20100,578),Vector2(19900,453),Vector2(19600,155),Vector2(18390,100),
		Vector2(18180,443),Vector2(17600,498),Vector2(17320,275),Vector2(16150,89),
		Vector2(15820,320),Vector2(15420,318),Vector2(15090,-56),Vector2(14470,-35),
		Vector2(14010,70),Vector2(13965,348),Vector2(13825,300),Vector2(13410,90),
		Vector2(12600,205),Vector2(12300,313),Vector2(11600,263)]
	world.rock(roof)
	world.dress(roof.slice(2),true)
	slab(Vector2(11780,0),Vector2(11780,800),60)
	slab(Vector2(21350,0),Vector2(21350,1790),60)
	for d in [ramp,bridge]:
		d.plank = slab(d.end,d.base,26)
	# The ramp swings down behind the miner. Walk back under it to its foot,
	# or jump onto the slope from below, without being teleported through it.
	ramp.plank.get_child(0).one_way_collision = true
	for c in carts:
		c.build(world,self)

func _ready() -> void:
	z_index = -1
	prompt.size = Vector2(720,60)
	prompt.position = LIP+Vector2(-480,-315)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size",26)
	prompt.hide()
	add_child(prompt)
	toss.impact.connect(probe)

func restore(at: Vector2) -> void:
	signals_in_air.clear()
	pulses.clear()
	delayed.clear()
	answer = -1
	knocks = 0
	lift_echo = 0
	prompt.hide()
	focus = 0
	rise = 0
	cracks = 2 if at.x>ramp.base.x else 0
	for d in [ramp,bridge]:
		d.fall = 1 if at.x>d.base.x else -1
		d.shake = 0
		d.sag = 0
		place(d)
	for c in carts:
		c.restore(at.x>c.gate.x)

func place(d: Deck) -> void:
	var u := clampf(d.fall,0,1)
	var angle := lerp_angle(d.start_angle-d.sag,(d.base-d.end).angle(),u*u)
	d.plank.rotation = angle
	d.plank.position = d.base-Vector2.from_angle(angle)*d.length
	d.plank.collision_layer = 1 if d.down() else 2

# A return is another local sound source. Never propagate the brightness of a
# single impact to an entire assembly. Clear pending returns on checkpoint reset.
func after(delay: float,p: Vector2,clip: AudioStream,power := 0.55,pitch := 1.0,chips := 0) -> void:
	delayed.append({"at":elapsed+delay,"p":p,"clip":clip,"power":power,"pitch":pitch,"chips":chips})

func listen(wave: Dictionary) -> void:
	pulses.append({"wave":wave,"start":elapsed})
	var sill := Geometry2D.get_closest_point_to_segment(wave.p,LIP-Vector2(236,2),LIP-Vector2(0,2))
	listen_at(wave,sill,func(): lift_echo = 1.5)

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
		result = maxf(result,edge*minf(1,w.power*1.22)*(1-smoothstep(0.62,1.85,age)))
	return result

func shade(p: Vector2) -> float:
	return maxf(patina(p),glow(p))

func probe(kind: String,p: Vector2) -> void:
	if kind=="pit":
		if p.x>=LIP.x and answer<0 and miner.position.x>19900:
			answer = 0
		elif bridge.fall<0 and p.x>SEAT.x and p.x<bridge.base.x:
			after(0.13,SEAT+Vector2(-6,-7),IRON,0.55,0.72)
			after(0.49,bridge.base+Vector2(-5,-7),WOOD,0.46,0.85)
	elif kind=="wall" and ramp.fall<0 and absf(p.x-ramp.base.x)<12:
		after(0.25,ramp.base-Vector2(9,5),IRON,0.66,0.87)

func strikes_line(a: Vector2,b: Vector2,u: Vector2,v: Vector2) -> bool:
	return Geometry2D.segment_intersects_segment(a,b,u,v)!=null or near_segment(b,u,v,7)

func contact(a: Vector2,b: Vector2,hit: Dictionary) -> bool:
	var obj = hit.get("collider")
	if obj and obj.is_in_group("shaft_bed") and b.x>=LIP.x:
		toss.impact.emit("pit",b)
		return true
	if ramp.fall<0 and near_segment(BRACE,a,b,59):
		cracks += 1
		ramp.shake = 0.65
		flash(BRACE,BREAK,0.94,1.15,9*cracks)
		if cracks==1:
			ramp.sag = 0.046
			place(ramp)
		else:
			ramp.fall = 0
			toss.sound(PULLEY,ramp.base,-12,0.82)
		return true
	if bridge.fall<0:
		if near_segment(PAWL,a,b,46):
			bridge.fall = 0
			flash(PAWL,IRON,0.98,1.27,6)
			after(0.16,WINCH,PULLEY,0.92,0.8)
			after(0.32,SHEAVE,IRON)
			return true
		if near_segment(WINCH,a,b,52):
			flash(b,IRON,0.86,0.7)
			return true
		if strikes_line(a,b,WINCH,SHEAVE) or strikes_line(a,b,SHEAVE,bridge.tip()) or near_segment(SHEAVE,a,b,26):
			flash(b,IRON,0.83,1.24)
			var toward := WINCH if b.x<SHEAVE.x+18 else SHEAVE
			after(0.22,b.move_toward(toward,187),PULLEY,0.61)
			return true
	for d in [ramp,bridge]:
		if obj!=null and obj==d.plank:
			var pivot: bool = b.distance_to(d.base)<44
			flash(b+hit.normal*2,IRON if pivot else WOOD,0.9,0.93,0 if pivot else 4)
			if d.fall<0 and not pivot:
				d.shake = 0.56
				if d==ramp:
					after(0.32,BRACE+Vector2(0,-20),WOOD,0.38,0.73,6)
				else:
					after(0.28,bridge.tip(),IRON,0.58,1.27)
					after(0.54,SHEAVE,PULLEY,0.49,0.9)
			return true
	for c in carts:
		if c.contact(a,b,obj):
			return true
	return false

func indicated_key(pointer: Vector2) -> Vector2:
	if ramp.fall<0 and pointer.distance_to(BRACE)<70:
		return BRACE
	if bridge.fall<0 and pointer.distance_to(PAWL)<51:
		return PAWL
	for c in carts:
		var target: Vector2 = c.target(pointer)
		if target!=Vector2.ZERO:
			return target
	return Vector2.ZERO

func advance(dt: float) -> void:
	super.advance(dt)
	while not pulses.is_empty() and elapsed-pulses.front().start>1.85:
		pulses.pop_front()
	for note in delayed.duplicate():
		if elapsed>=note.at:
			delayed.erase(note)
			flash(note.p,note.clip,note.power,note.pitch,note.chips)
	lift_echo = maxf(0,lift_echo-dt)
	for d in [ramp,bridge]:
		d.shake = maxf(0,d.shake-dt)
		if d.fall<0 or d.down():
			continue
		var prev: float = d.fall
		d.fall = minf(1,d.fall+dt*(0.94 if d==ramp else 0.58))
		place(d)
		if int(prev*6)!=int(d.fall*6):
			flash(d.tip(),WOOD if d==ramp else PULLEY,0.47,0.8+d.fall*0.3)
		if d.down():
			flash(d.end+Vector2.UP*4,IRON,1.22,0.56,19)
			flash(d.base+Vector2.UP*4,GRIT,0.65)
	var pan := 0.0
	var dip := 0.0
	for c in carts:
		c.advance(dt)
		if c.travelling() and absf(c.point.x-miner.position.x)<1550:
			# Keep the miner and the destination in frame even when the brake
			# was thrown facing left. Aiming still holds the horizontal camera.
			var travel: float = c.point.x-miner.position.x
			var follow := smoothstep(0,390,travel+150)
			pan = follow*(clampf(travel*0.54+106,0,564)-205*miner.turn)
			dip = -follow*clampf(c.point.y-miner.position.y+90,0,154)
	focus = move_toward(focus,pan,dt*560)
	rise = move_toward(rise,dip,dt*295)
	if answer>=0:
		answer += dt
		var source := LIP+Vector2(215,275)
		if answer>=1.22 and answer-dt<1.22:
			flash(source+Vector2(0,68),DEEP,1.1,0.72)
		if knocks<REPLY.size() and answer>=REPLY[knocks]:
			flash(source,KNOCK,0.95,0.75+0.08*knocks)
			knocks += 1
	var close: bool = miner.position.x>LIP.x-340 and miner.is_on_floor()
	prompt.visible = close and answer>4.7
	prompt.text = "E    乘升降机进入井下试验段"
	prompt.modulate.a = smoothstep(4.7,5.6,answer)*0.82

func _unhandled_input(event: InputEvent) -> void:
	if prompt.visible and not mine.transitioning and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_E:
		get_viewport().set_input_as_handled()
		mine.transitioning = true
		miner.set_physics_process(false)
		toss.reset()
		toss.set_process_unhandled_input(false)
		toss.sound(PULLEY,LIP,-6,0.58)
		var tween := create_tween()
		tween.tween_property(mine.blackout,"color:a",1.0,1.2)
		tween.tween_callback(func(): get_tree().change_scene_to_file("res://depths.tscn"))

func _draw() -> void:
	if visible_at(ramp.base) or visible_at(BRACE):
		draw_deck(ramp)
		draw_brace()
	if visible_at(WINCH) or visible_at(bridge.base):
		draw_deck(bridge)
		draw_hoist()
	for c in carts:
		if visible_at(c.start) or visible_at(c.gate):
			c.draw()
	draw_set_transform(Vector2.ZERO)
	if visible_at(LIP):
		draw_lift()
	draw_signals()

# Reserve white for the struck surface or moving part. Broad contours stay grey.
# Surface marks are driven by torchlight only. Echo strength never reaches
# them, so a revealed mechanism keeps its continuous silhouette and load
# points instead of filling up with grain, bolts and sleepers.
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
		draw_line(a+offset+direction*lead+wobble,b+offset-direction*tail-wobble,ink(lit*tone),width,true)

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

func draw_deck(d: Deck) -> void:
	var loose := d.shake*0.019*sin(43*elapsed)
	var angle := d.plank.rotation+loose
	var tip := d.tip()
	var moving := d.fall>=0 and not d.down()
	var body := segment_echo(d.base,tip)
	# Both edges describe the same plank. A faint seam holds the shape
	# together; the struck stretch and its pivot read at different values.
	var a := maxf(0.61 if moving else 0.0,body*0.48)
	draw_set_transform(d.base,angle)
	draw_rect(Rect2(-d.length,0,d.length,26),Color.BLACK)
	# Short broken grain strokes keep the deck reading as timber. Long,
	# evenly spaced bars turned it into a ladder in the first pass.
	for i in 12:
		var at := fposmod(0.07+i*0.083+0.02*sin(i*2.4+d.base.x*0.01),0.92)
		var span := 0.032+0.05*absf(sin(i*1.73+d.base.x*0.02))
		var x0 := -d.length*at
		var x1 := x0-d.length*span
		var y := 6.4+(i%3)*5.4+0.8*sin(i*1.4)
		var surface := light(d.base+Vector2((x0+x1)*0.5,13).rotated(angle))
		draw_line(Vector2(x0,y),Vector2(x1,y+0.7*sin(i*1.9)),ink(surface*0.27),1.8,true)
	var seam_x := -d.length*0.56
	var seam_light := light(d.base+Vector2(seam_x,13).rotated(angle))
	draw_line(Vector2(seam_x,2),Vector2(seam_x,24),ink(seam_light*0.15),1.7,true)
	draw_line(Vector2(seam_x-1.7,2),Vector2(seam_x-1.7,24),Color(0,0,0,0.45),2.2,true)
	var hinge_light := light(d.base+Vector2(0,13).rotated(angle))
	iron_strap(Vector2(-13,13),Vector2(0,1),26,8,hinge_light,2)
	var tip_light := light(d.base+Vector2(-d.length+9,13).rotated(angle))
	if d == bridge:
		iron_strap(Vector2(-d.length+11,13),Vector2(0,1),26,7,tip_light,2)
	else:
		draw_line(Vector2(-d.length+3,4),Vector2(-d.length+3,22),ink(tip_light*0.21),1.9,true)
	var edge := PackedVector2Array()
	var tones := PackedColorArray()
	for i in 25:
		var u := i/24.0
		var v := d.base.lerp(tip,u)
		edge.append(Vector2(-d.length*u,0))
		tones.append(ink(maxf(a,shade(v)*0.94)))
	draw_polyline_colors(edge,tones,3.8,true)
	draw_line(Vector2(-d.length,24),Vector2(0,24),ink(a*0.67),2.5,true)
	draw_line(Vector2(-d.length,0),Vector2(-d.length,24),ink(a),3,true)
	draw_set_transform(Vector2.ZERO)
	wheel(d.base,22,angle,maxf(a,shade(d.base)),light(d.base),1.0 if moving else 0.0)

func draw_brace() -> void:
	var top := Vector2(12562,203)
	var p := BRACE+Vector2(0,6*sin(elapsed*41)*ramp.shake)
	var a := maxf(shade(p),segment_echo(top,p)*0.65)
	var base := BRACE-Vector2(0,67) if cracks==2 else p+Vector2(0,15)
	draw_line(top,base,Color.BLACK,19,true)
	var grain_top := top+Vector2(0,14)
	for i in 4:
		var at := 0.12+i*0.21+0.025*sin(i*2.3)
		var grain_start := grain_top.lerp(base,at)
		var grain_end := grain_start+top.direction_to(base)*(42.0+26.0*absf(sin(i*1.49)))
		var lateral := 3.2*sin(i*1.7+1.1)
		var mid := grain_start.lerp(grain_end,0.5)+Vector2(lateral,0)
		wood_grain(grain_start+Vector2(lateral,0),grain_end+Vector2(lateral,0),0.9,light(mid),40+i,1,1.6)
	var band := top.lerp(base,0.69)
	iron_strap(band,top.direction_to(base).orthogonal(),27,8,light(band),2)
	draw_line(top-Vector2(8,0),base-Vector2(8,0),ink(a*0.54),2.8,true)
	draw_line(top+Vector2(8,0),base+Vector2(8,0),ink(a*0.54),2.8,true)
	if cracks==2:
		return
	var heel := ramp.tip()+Vector2(0,25)
	draw_line(heel-Vector2(20,0),heel+Vector2(43,2),ink(a),7,true)
	draw_line(heel,p+Vector2(0,14),ink(a*0.38),16,true)
	if cracks==1:
		draw_polyline([p+Vector2(-13,-11),p+Vector2(6,-4),p+Vector2(-6,3),
			p+Vector2(13,11)],ink(a),4.8,true)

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
		var half_wide := 5.7 if flat else 3.5
		var outline := PackedVector2Array()
		for j in 24:
			var theta := j*TAU/24.0
			outline.append(center+axis*cos(theta)*half_len+across*sin(theta)*half_wide)
		draw_colored_polygon(outline,Color.BLACK)
		var closed := PackedVector2Array(outline)
		closed.append(outline[0])
		draw_polyline(closed,ink(maxf(reveal*0.86,lit*0.29)),2.4 if flat else 1.9,true)
		if lit > 0.02 and flat:
			draw_line(center-axis*half_len*0.38,center+axis*half_len*0.38,ink(lit*0.31),1.7,true)
	for end in [u,v]:
		var eye := maxf(active*0.78,maxf(segment_echo(end,end)*0.51,light(end)*0.33))
		if eye > 0.01:
			draw_arc(end,7.8,0,TAU,20,ink(eye),2.2,true)

func draw_hoist() -> void:
	var moving := 0.0 if bridge.fall<0 or bridge.down() else 0.66
	var angle := maxf(0,bridge.fall)*12
	chain(WINCH,SHEAVE,moving,angle)
	chain(SHEAVE,bridge.tip(),moving,angle)
	wheel(SHEAVE,22,angle,maxf(moving,shade(SHEAVE)),light(SHEAVE),moving)
	var a := maxf(moving,shade(WINCH)*0.74)
	wheel(WINCH,41,angle,a,light(WINCH),moving)
	for i in 9:
		var axis := Vector2.from_angle(angle+i*TAU/9)
		draw_line(WINCH+axis*40,WINCH+axis*49,ink(a*0.72),5,true)
	if light(WINCH) > 0.02:
		for i in 3:
			draw_arc(WINCH,29.0+4.0*i,-2.18+0.16*i,0.34+0.16*i,14,ink(light(WINCH)*0.20),2.0,true)
	var tip := PAWL+Vector2(-19,0).rotated(-clampf(bridge.fall*6,0,1)*1.9)
	var b := maxf(moving,shade(PAWL))
	draw_line(PAWL+Vector2(24,27),tip,ink(b),9,true)
	draw_circle(PAWL,6,ink(b))
	draw_circle(PAWL,2.5,Color.BLACK)
	iron_strap(PAWL+Vector2(0,26),Vector2(1,0),34,8,light(PAWL),2)
	var s := shade(SEAT)
	draw_line(SEAT-Vector2(66,4),SEAT+Vector2(2,-4),ink(s),5,true)
	draw_line(SEAT,SEAT+Vector2(0,-33),ink(s),7,true)
	iron_strap(SEAT+Vector2(0,-16),Vector2(1,0),32,7,light(SEAT),2)

func draw_lift() -> void:
	var a := maxf(patina(LIP-Vector2(80,132)),smoothstep(0,1,lift_echo))
	draw_set_transform(LIP)
	for x in [-209,-14]:
		draw_line(Vector2(x,-460),Vector2(x,-239),ink(0.36*a),3,true)
		wheel(Vector2(x,-234),18,0,a*0.68,light(LIP+Vector2(x,-234)),0.0)
		draw_line(Vector2(x,-217),Vector2(x,0),ink(0.48*a),6,true)
	draw_line(Vector2(-224,-212),Vector2(0,-212),ink(0.47*a),10,true)
	draw_line(Vector2(-236,0),Vector2(0,0),ink(a),7,true)
	draw_line(Vector2(-209,-210),Vector2(-209,0),ink(a*0.49),3,true)
	wood_grain(Vector2(-218,-209),Vector2(-6,-209),2.4,light(LIP+Vector2(-112,-209)),71,2,1.9)
	wood_grain(Vector2(-209,-451),Vector2(-209,-247),1.6,light(LIP+Vector2(-209,-350)),73,1,1.6)
	iron_strap(Vector2(-112,-212),Vector2(1,0),216,7,light(LIP+Vector2(-112,-212)),4)
	if answer<0:
		var t := fposmod(elapsed,3.3)
		draw_circle(Vector2(27+63*t,163*t*t),3.6,ink(a*(1-smoothstep(0.6,1.48,t))))
	elif answer>3.3:
		for x in [208,223]:
			draw_line(Vector2(x,251),Vector2(x+5,250),ink(smoothstep(3.3,3.65,answer)*(1-smoothstep(4.21,4.82,answer))),3,true)
	draw_set_transform(Vector2.ZERO)
