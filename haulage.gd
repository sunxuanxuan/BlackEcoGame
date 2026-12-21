extends "res://machinery.gd"

const RailRoom = preload("res://rail_room.gd")
const Deck = preload("res://hinge_deck.gd")
const LiftMesh = preload("res://lift_mesh.gd")
const WatcherEyes = preload("res://watcher_eyes.gd")
const WATCH = preload("res://audio/watch.wav")
const GAZE = preload("res://audio/gaze.wav")
const WELL_GROWL = preload("res://audio/seam_1.wav")
# Translate the entrance as a unit. Keep the ramp and every later puzzle fixed.
const HALL_OFFSET := Vector2(900,0)
const ENTRY := Vector2(8000,800) + HALL_OFFSET
const bounds := Vector2(7700 + HALL_OFFSET.x,21260)
const hearths := [Vector2(13400,560),Vector2(14040,650),Vector2(15370,730),
	Vector2(15900,1010),Vector2(19890,1010)]
const fires := [false,false,true,false,false]
const drafts := [Vector2(14260,15370)]
const FIRST_PIT := Vector2(10657.5,10837.5) + Vector2.ONE * HALL_OFFSET.x
# A walkable open grate, then an independent jump. The lift is a separate shaft.
const GRATE := Vector2(16050,16470)
const TIMBER_EDGE := [Vector2(16050,1128),Vector2(16188,1260)]
const RAIL_EDGE := [Vector2(16293,1448),Vector2(16470,1316)]
const LIP := Vector2(20460,1010)
const WELL_EYE := LIP + Vector2(475,268)
const WELL_DRUM := CALL + Vector2(29,-79)
const WELL_WHEEL := LIP + Vector2(152,-338)
const REPLY := [2.1,2.42,3.13]
const WINCH := Vector2(14086,273)
const PAWL := WINCH+Vector2(59,19)
const SHEAVE := Vector2(14745,119)
const SEAT := Vector2(14500,650)
const BRACE := Vector2(12602,591)
const posts := [Vector2(12220,800),Vector2(12500,800),Vector2(13500,560),Vector2(14090,650),
	Vector2(15480,730),Vector2(15980,1010),Vector2(17520,1010),
	Vector2(19880,1010),Vector2(20340,1010)]
const cables := [[Vector2(12220,458),Vector2(12500,430)],[Vector2(15480,341),Vector2(15980,666)],
	[Vector2(19880,635),Vector2(20340,539)]]

var shaft_timber: StaticBody2D
var shaft_rail: StaticBody2D
var prompt := Label.new()
var answer := -1.0
var knocks := 0
var eyes = WatcherEyes.new()
var crash_pending := false
var eye_wake := -1.0
var eye_woke := false
var eye_winch_look := false
var eye_lever_look := false
var eye_closing := false
var eye_gaze_lock := 0.0
var lift_echo := 0.0
var wheel_at := INF
var handle_at := INF
var docked_at := INF
var repeating_hint := false
var well_drops := 0
const CALL := LIP+Vector2(-307,-124)
var deck: StaticBody2D
var rail_stop: StaticBody2D
var released := false
var travel := 0.0
var cage_y := 627.0
var closure := 0.0
var cracks := 0


var cart := RailRoom.new(17340,true)

var ramp := Deck.new(Vector2(13195,560),Vector2(12655,800),0.08,0.022,0.30)
var bridge := Deck.new(Vector2(15100,730),SEAT,1.14,0.029,0.38)

func build(world) -> void:
	# Start just to the right of the sealed gate, leaving its soft surround
	# clear of both the left boundary and the miner's spawn point.
	world.checkpoint = ENTRY + Vector2(120,-5)
	world.floor_section([Vector2(7800,800)+HALL_OFFSET,Vector2(FIRST_PIT.x,800)])
	world.floor_section([Vector2(FIRST_PIT.y,800),Vector2(13195,800),Vector2(13195,560),
		Vector2(13630,560),Vector2(14020,650),SEAT])
	world.floor_section([bridge.base,Vector2(15490,730),Vector2(15880,1010),Vector2(GRATE.x,1010)])
	world.floor_section([Vector2(GRATE.y,1010),Vector2(16760,1010)])
	world.miner.collision_mask |= 4
	slab(Vector2(GRATE.x-6,1010),Vector2(GRATE.y+6,1010),18,4)
	shaft_timber = slab(TIMBER_EDGE[0],TIMBER_EDGE[1],15,2)
	shaft_rail = slab(RAIL_EDGE[0],RAIL_EDGE[1],10,2)
	world.floor_section([Vector2(16935,1010),Vector2(19970,1010)])
	world.floor_section([Vector2(20150,1010),LIP])
	world.rock([Vector2(bounds.x,1790),Vector2(21260,1790),Vector2(21260,2170),Vector2(bounds.x,2170)]).add_to_group("shaft_bed")
	# The last gap now starts 458 px past the mural. Keep the lift assembly
	# and the checkpoint fire at the same distances from the gap.
	var roof := [Vector2(7800,-480)+HALL_OFFSET,Vector2(21260,-480),Vector2(21260,440),Vector2(20530,396),
		Vector2(20000,578),Vector2(19440,453),Vector2(18340,155),Vector2(17130,100),
		Vector2(16920,443),Vector2(15960,485),
		Vector2(15820,320),Vector2(15420,318),Vector2(15090,-56),Vector2(14470,-35),
		Vector2(14010,70),Vector2(13965,348),Vector2(13825,300),Vector2(13410,90),
		Vector2(12600,205),Vector2(12300,313),Vector2(11850,300),Vector2(11580,318),
		Vector2(11200,298),Vector2(10820,322),Vector2(10420,308),Vector2(10120,325),
		Vector2(9680,300),Vector2(9310,325),Vector2(8810,324),Vector2(8700,380)]
	world.rock(roof)
	world.dress(roof.slice(2),true)
	slab(Vector2(7840,0)+HALL_OFFSET,Vector2(7840,800)+HALL_OFFSET,60)
	slab(Vector2(21250,0),Vector2(21250,1790),60)
	deck = slab(LIP,LIP+Vector2(304,0),25,0)
	rail_stop = slab(LIP+Vector2(307,-238),LIP+Vector2(307,0),18,0)
	for d in [ramp,bridge]:
		d.plank = slab(d.end,d.base,26)
	# The ramp swings down behind the miner. Walk back under it to its foot,
	# or jump onto the slope from below, without being teleported through it.
	ramp.plank.get_child(0).one_way_collision = true
	cart.build(world,self)

func _ready() -> void:
	eyes.attach_theme(self)
	z_index = -1
	prompt.text = "E  下井"
	prompt.size = Vector2(180,44)
	prompt.position = LIP+Vector2(62,43)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size",24)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.modulate.a = 0
	prompt.hide()
	add_child(prompt)
	toss.impact.connect(probe)
	var mesh_layer = LiftMesh.new()
	mesh_layer.name = "cage_front"
	mesh_layer.haulage = self
	mesh_layer.z_index = 2
	add_child(mesh_layer)

func restore(at: Vector2) -> void:
	signals_in_air.clear()
	pulses.clear()
	delayed.clear()
	answer = -1
	knocks = 0
	eyes.dismiss()
	crash_pending = false
	eye_wake = -1.0
	eye_woke = false
	eye_winch_look = false
	eye_lever_look = false
	eye_closing = false
	eye_gaze_lock = 0.0
	lift_echo = 0
	wheel_at = INF
	handle_at = INF
	docked_at = INF
	repeating_hint = false
	prompt.modulate.a = 0
	travel = 0
	released = false
	cage_y = 627
	closure = 0
	deck.collision_layer = 0
	rail_stop.collision_layer = 0
	prompt.hide()
	focus = 0
	rise = 0
	cracks = 2 if at.x>ramp.base.x else 0
	for d in [ramp,bridge]:
		d.fall = 1 if at.x>d.base.x else -1
		d.shake = 0
		d.sag = 0
		d.landing = 1.0
		place(d)
	cart.restore(at.x>cart.gate.x)
	sync_descent()

# The second mural is physically behind the loaded cart's timber gate. Keep
# its painted wall, fires, halos and rock lighting on the far side of that
# barrier until the boards actually break. Restoring a cleared checkpoint
# keeps the opening visible; resets to an earlier checkpoint close it again.
func sync_descent() -> void:
	if mine.descent:
		# Let the dust clear after impact. A runner can reach the painting
		# early, so the lamp also clears as the miner approaches the gate.
		var clear := maxf(smoothstep(1.85,3.85,cart.clock),
			smoothstep(cart.gate.x-180,cart.gate.x+185,miner.position.x))
		mine.descent.set_revealed(cart.state == RailRoom.State.BROKEN,0.23+0.77*clear)

func place(d: Deck) -> void:
	var u := clampf(d.fall,0,1)
	var angle := lerp_angle(d.start_angle-d.sag,(d.base-d.end).angle(),u*u)
	d.plank.rotation = angle
	d.plank.position = d.base-Vector2.from_angle(angle)*d.length
	d.plank.collision_layer = 1 if d.down() else 2

# A return is another local sound source. Never propagate the brightness of a
# single impact to an entire assembly. Clear pending returns on checkpoint reset.
func listen(wave: Dictionary) -> void:
	pulses.append({"wave":wave,"start":elapsed})
	var sill := Geometry2D.get_closest_point_to_segment(wave.p,LIP-Vector2(236,2),LIP-Vector2(0,2))
	listen_at(wave,sill,func(): lift_echo = 1.5)

func glow(p: Vector2,local_radius := INF) -> float:
	return maxf(super.glow(p,local_radius),cart.reply_at(p,minf(local_radius,64)))

func shade(p: Vector2) -> float:
	return maxf(patina(p),glow(p))

func probe(kind: String,p: Vector2) -> void:
	if kind=="pit":
		if p.x>GRATE.x and p.x<GRATE.y:
			flash(p,null,0.86)
			well_bed_response(p)
		elif p.x>=LIP.x and answer<0 and miner.position.x>cart.gate.x:
			answer = 0
		elif p.x>=LIP.x and knocks==3 and not released and elapsed>handle_at+1.5:
			repeating_hint = true
			wheel_at = elapsed+0.24
			handle_at = elapsed+0.67
		elif bridge.fall<0 and p.x>SEAT.x and p.x<bridge.base.x:
			after(0.13,SEAT+Vector2(-6,-7),IRON,0.55,0.72)
			after(0.49,bridge.base+Vector2(-5,-7),WOOD,0.46,0.85)
	elif kind=="wall" and ramp.fall<0 and absf(p.x-ramp.base.x)<12:
		after(0.25,ramp.base-Vector2(9,5),IRON,0.66,0.87)

func well_bed_response(p: Vector2) -> void:
	well_drops += 1
	if well_drops != 3:
		return
	# Place the answer at the bed. Its lower, quieter playback stays distinct
	# from the cart crash, chapter-end knocks and the sealed wall.
	var voice: AudioStreamPlayer2D = toss.sound(WELL_GROWL,Vector2(p.x,1788),-11,0.9)
	voice.max_distance = 2600

func bounce_contact(body: Object,p: Vector2,power: float) -> bool:
	if body==shaft_timber:
		flash(p,WOOD,power,0.82,3)
	elif body==shaft_rail:
		flash(p,IRON,power,0.74)
	elif p.y>1016 and p.x>=GRATE.x and p.x<=GRATE.y:
		# Keep stone-on-rock distinct from the three deliberate knocks.
		flash(p,toss.CLACK,power*0.64,0.73)
	else:
		return false
	return true

func strikes_line(a: Vector2,b: Vector2,u: Vector2,v: Vector2) -> bool:
	return Geometry2D.segment_intersects_segment(a,b,u,v)!=null or near_segment(b,u,v,7)

func contact(a: Vector2,b: Vector2,hit: Dictionary) -> bool:
	var obj = hit.get("collider")
	# The handle stays inert until the three replies from the shaft have
	# finished. An early stone must not turn the gear or prime the lift.
	if not released and knocks==REPLY.size() and near_segment(CALL,a,b,49):
		released = true
		flash(CALL,IRON,1.0,0.77)
		handle_at = INF
		wheel_at = elapsed+0.32
		return true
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
	return cart.contact(a,b,obj)

func indicated_key(pointer: Vector2) -> Vector2:
	if not released and knocks==REPLY.size() and pointer.distance_to(CALL)<56:
		return CALL
	if ramp.fall<0 and pointer.distance_to(BRACE)<70:
		return BRACE
	if bridge.fall<0 and pointer.distance_to(PAWL)<51:
		return PAWL
	return cart.target(pointer)

func advance(dt: float) -> void:
	super.advance(dt)
	eyes.advance(dt)
	eye_gaze_lock = maxf(0.0,eye_gaze_lock - dt)
	lift_echo = maxf(0,lift_echo-dt)
	for d in [ramp,bridge]:
		d.shake = maxf(0,d.shake-dt)
		d.landing = minf(1.0,d.landing+dt/d.settle_time)
		if d.fall<0 or d.down():
			continue
		var prev: float = d.fall
		d.fall = minf(1,d.fall+dt*(0.94 if d==ramp else 0.58))
		place(d)
		if int(prev*6)!=int(d.fall*6):
			flash(d.tip(),WOOD if d==ramp else PULLEY,0.47,0.8+d.fall*0.3)
		if d.down():
			d.landing = 0.0
			flash(d.end+Vector2.UP*4,IRON,1.22,0.56,19)
			flash(d.base+Vector2.UP*4,GRIT,0.65)
	var rolling := cart.state == RailRoom.State.ROLLING
	advance_cart(cart,dt)
	# Look a little deeper only when a stone goes through the walkway.
	if absf(miner.position.x-(GRATE.x+GRATE.y)*0.5)<520:
		for stone in toss.stones:
			if stone.p.x>GRATE.x and stone.p.x<GRATE.y and stone.p.y>1020:
				rise = move_toward(rise,-260,dt*770)
				break
	sync_descent()
	if rolling and cart.state == RailRoom.State.BROKEN:
		crash_pending = true
	if crash_pending and cart.clock >= 0.32:
		crash_pending = false
		mine.workings.eyes.play_crash_growl()
	var source := LIP+Vector2(215,275)
	if answer>=0:
		answer += dt
		if answer>=1.22 and answer-dt<1.22:
			flash(source+Vector2(0,68),DEEP,1.1,0.72)
		if knocks<REPLY.size() and answer>=REPLY[knocks]:
			flash(source,KNOCK,0.95,0.75+0.08*knocks)
			if knocks==0:
				eyes.begin(WELL_EYE,1.22,7)
			elif knocks==1:
				eyes.crack()
			else:
				eyes.open_for(miner.position)
				eye_wake = answer + WatcherEyes.OPEN_TIME
			knocks += 1
			if knocks==3:
				wheel_at = elapsed+0.83
				handle_at = elapsed+1.21
		if eye_wake>=0 and answer>=eye_wake and not eye_woke:
			eye_woke = true
			toss.sound(WATCH,WELL_EYE,-15,1.0)
		if eye_woke and not eye_winch_look and answer>=3.86:
			eye_winch_look = true
			eyes.aim_at(WELL_WHEEL)
			toss.sound(GAZE,WELL_EYE,-20,1.0)
			eye_gaze_lock = 0.35
		if released and eye_winch_look and not eye_lever_look and answer>=4.41:
			eye_lever_look = true
			eyes.aim_at(WELL_DRUM + (CALL-WELL_DRUM).rotated(1.17))
			if eye_gaze_lock<=0.0:
				toss.sound(GAZE,WELL_EYE,-20,1.0)
				eye_gaze_lock = 0.35
	# The shaft knocks are echoes. A bearing or handle answering them catches
	# a short edge of light without sending a new survey wave through the rig.
	if elapsed-dt<wheel_at and wheel_at<=elapsed:
		if released:
			toss.sound(WHEEL,WELL_WHEEL,-11.4,1.0)
		elif repeating_hint:
			toss.sound(PULLEY,WELL_WHEEL,-10.4,1.0)
		else:
			toss.sound(WHEEL,WELL_WHEEL,-11.3,0.74)
	if elapsed-dt<handle_at and handle_at<=elapsed:
		toss.sound(IRON,CALL,-7.8,1.0 if repeating_hint else 0.72)
	if released and answer>=4.64 and travel<1:
		if travel==0:
			toss.sound(PULLEY,LIP,-7,0.7)
			if not eye_closing:
				eye_closing = true
				eyes.start_closing()
		travel = minf(1,travel+dt/2.24)
		cage_y = 627*(1-smoothstep(0,1,travel))
		if travel==1:
			deck.collision_layer = 1
			rail_stop.collision_layer = 1
			docked_at = elapsed
			toss.sound(IRON,LIP+Vector2(39,-4),-8,0.71)
	if answer>=6.4 and not eye_closing:
		eye_closing = true
		eyes.start_closing()
	mine.workings.keep_in_darkness(eyes)
	var offset: Vector2 = miner.position-LIP
	prompt.visible = travel==1 and offset.x>21 and offset.x<286 and absf(offset.y)<6 and miner.is_on_floor()
	prompt.modulate.a = move_toward(prompt.modulate.a,0.78,dt*4.8) if prompt.visible else 0.0

func _unhandled_input(event: InputEvent) -> void:
	if not prompt.visible or mine.transitioning or not event is InputEventKey:
		return
	if event.pressed and not event.echo and event.keycode==KEY_E:
		get_viewport().set_input_as_handled()
		mine.transitioning = true
		prompt.hide()
		miner.set_physics_process(false)
		miner.reset_feet()
		miner.queue_redraw()
		toss.reset()
		toss.set_process_unhandled_input(false)
		toss.sound(IRON,miner.position,-8,0.73)
		var ride := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		ride.tween_method(descend.bind(miner.position,mine.camera.position),0.0,3.0,3.0)
		ride.tween_callback(func(): get_tree().change_scene_to_file("res://depths.tscn"))

func descend(t: float,start: Vector2,view: Vector2) -> void:
	if closure<1 and t>=0.46:
		toss.sound(PULLEY,miner.position,-5,0.58)
	closure = smoothstep(0,0.46,t)
	var s := maxf(0,t-0.46)
	cage_y = 204*s*s-3*sin(PI*minf(1,s/0.28))
	miner.position = start+Vector2.DOWN*cage_y
	mine.camera.position = view.lerp(LIP+Vector2(154,-98),smoothstep(0,0.97,t))+Vector2.DOWN*cage_y
	mine.blackout.color.a = smoothstep(1.74,2.66,t)
	elapsed += get_physics_process_delta_time()
	miner.time += get_physics_process_delta_time()
	miner.queue_redraw()
	queue_redraw()

func _draw() -> void:
	if visible_at(ramp.base) or visible_at(BRACE):
		draw_deck(ramp)
		draw_brace()
	if visible_at(WINCH) or visible_at(bridge.base):
		draw_deck(bridge)
		draw_hoist()
	if visible_at(cart.start) or visible_at(cart.gate):
		cart.draw()
	draw_set_transform(Vector2.ZERO)
	if visible_at(TIMBER_EDGE[0]):
		draw_exploration_well()
	if visible_at(LIP):
		draw_lift()
		eyes.draw(self)
	draw_signals()

func draw_exploration_well() -> void:
	# Riveted open grating. The uninterrupted rim is the miner's walking
	# surface. Leave the background between the bars open to light and stones.
	var left := Vector2(GRATE.x,1010)
	var right := Vector2(GRATE.y,1010)
	var near := 1.0-smoothstep(265,615,absf(miner.position.x-(left.x+right.x)*0.5))
	for side in [-1,1]:
		var edge := left if side<0 else right
		var step := Vector2(-side*12,0)
		timber(edge+step,edge+step+Vector2.DOWN*205,18,near*0.18)
		timber(edge+step+Vector2.DOWN*118,edge+step*9+Vector2.DOWN*22,12,near*0.21)
		for j in 8:
			var a := edge+Vector2.DOWN*(34+j*59)
			var b := a+Vector2.DOWN*58
			charcoal_stroke(a,b,5,maxf(near*0.12*(1-float(j)/8),segment_echo(a,b)*0.65))
	for i in 20:
		var p := left+Vector2(i*21,0)
		var lit := maxf(near*0.36,light(p)*0.52)
		draw_line(p,p+Vector2(19,0),Color.BLACK,8,true)
		draw_line(p,p+Vector2(18,0),ink(lit),3,true)
		draw_line(p,p+Vector2(13,19),ink(lit*0.68),3.5,true)
		if i%4==0:
			draw_line(p,p+Vector2.DOWN*20,ink(lit),4,true)
	draw_line(left+Vector2.DOWN*20,right+Vector2.DOWN*20,ink(near*0.23),3,true)
	# Only a local return brings the broken scaffold and twisted rail into view.
	var wood := segment_echo(TIMBER_EDGE[0],TIMBER_EDGE[1])
	var iron := segment_echo(RAIL_EDGE[0],RAIL_EDGE[1])
	timber(TIMBER_EDGE[0]+Vector2.DOWN*9,TIMBER_EDGE[1]+Vector2.DOWN*9,16,wood*0.88)
	timber(TIMBER_EDGE[0]+Vector2.DOWN*161,TIMBER_EDGE[1]-Vector2(40,24),12,wood*0.45)
	for i in 5:
		var tie: Vector2 = RAIL_EDGE[0].lerp(RAIL_EDGE[1],0.12+i*0.19)
		draw_line(tie,tie+Vector2(14,22),ink(iron*0.46),6,true)
	for h in [0,9]:
		var offset := Vector2(0,h)
		draw_line(RAIL_EDGE[0]+offset,RAIL_EDGE[1]+offset,ink(iron*0.78),3,true)

# Reserve white for the struck surface or moving part. Broad contours stay grey.
# Surface marks are driven by torchlight only. Echo strength never reaches
# them, so a revealed mechanism keeps its continuous silhouette and load
# points instead of filling up with grain, bolts and sleepers.
func draw_deck(d: Deck) -> void:
	var angle := d.draw_angle(elapsed)
	var tip := d.draw_tip(elapsed)
	var motion := d.motion()
	var body := segment_echo(d.base,tip)
	# Both edges describe the same plank. A faint seam holds the shape
	# together; the struck stretch and its pivot read at different values.
	var a := maxf(0.61*motion,body*0.48)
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
		if d == bridge:
			# The wind extinguishes the torch here. Reveal a few tapered marks
			# with the moving timber, independently of the echo envelope.
			var grain := maxf(surface*0.30,motion*0.25)
			charcoal_stroke(Vector2(x0,y),Vector2(x1,y+1.2*sin(i*1.9)),3.4,grain)
			if i%4 == 1:
				charcoal_stroke(Vector2(x0-6,y+4),Vector2(x1-10,y+3),2.1,grain*0.68)
		else:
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
	gear(d.base,22,angle,maxf(a,shade(d.base)),motion)

func draw_brace() -> void:
	var top := Vector2(12562,203)
	var p := BRACE+Vector2(0,6*sin(elapsed*41)*ramp.shake)
	var a := maxf(shade(p),segment_echo(top,p)*0.65)
	var base := BRACE-Vector2(0,67) if cracks==2 else p+Vector2(0,15)
	draw_colored_polygon([top-Vector2(10,0),top+Vector2(10,0),base.lerp(top,0.36)+Vector2(9,0),
		base+Vector2(13,0),base-Vector2(10,0),base.lerp(top,0.29)-Vector2(13,0)],Color.BLACK)
	var lit := light(base)
	charcoal_stroke(base+Vector2(-8,-12),base+Vector2(-16,-99),4,lit*0.23)
	charcoal_stroke(base+Vector2(4,-33),base+Vector2(1,-72),2.2,lit*0.25)
	var grain_top := top+Vector2(0,14)
	for i in 4:
		var at := 0.12+i*0.21+0.025*sin(i*2.3)
		var grain_start := grain_top.lerp(base,at)
		var grain_end := grain_start+top.direction_to(base)*(42.0+26.0*absf(sin(i*1.49)))
		var lateral := 3.2*sin(i*1.7+1.1)
		var mid := grain_start.lerp(grain_end,0.5)+Vector2(lateral,0)
		wood_grain(grain_start+Vector2(lateral,0),grain_end+Vector2(lateral,0),0.9,light(mid),40+i,1,1.6)
	var band := top.lerp(base,0.69)
	iron_strap(band,top.direction_to(base).orthogonal(),32,11,light(band),1)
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

func draw_hoist() -> void:
	var moving := 0.66*bridge.motion()
	var angle := maxf(0,bridge.fall)*12
	chain(WINCH,SHEAVE,moving,angle)
	chain(SHEAVE,bridge.draw_tip(elapsed),moving,angle)
	gear(SHEAVE,22,angle,maxf(moving,shade(SHEAVE)),moving)
	gear(WINCH,41,angle,maxf(moving,shade(WINCH)*0.74),moving)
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

func lift_cue(at: float,hold: float,end: float) -> float:
	var age := elapsed-at
	return smoothstep(0.0,0.08,age)*(1-smoothstep(hold,end,age))

func draw_lift() -> void:
	var moving: bool = travel>0 and travel<1 or mine.transitioning
	var base := LIP+Vector2(152,cage_y)
	var wheel := lift_cue(wheel_at,0.2,0.82)
	var handle := lift_cue(handle_at,0.78,2.13)
	var dock := lift_cue(docked_at,0.6,1.64) if not mine.transitioning else 0.0
	var sill := smoothstep(0,1,lift_echo)
	# Keep the fixed frame in torchlight. An ordinary probe locates the lip
	# without tracing both guide rails down the entire shaft.
	timber(WELL_DRUM-Vector2(0,173),WELL_DRUM+Vector2(0,186),27,0)
	timber(WELL_WHEEL+Vector2(-520,-45),WELL_WHEEL+Vector2(206,-45),27,0)
	timber(WELL_DRUM-Vector2(0,24),WELL_WHEEL-Vector2(0,36),12,0)
	for side in [-1,1]:
		var guide := WELL_WHEEL+Vector2(161*side,0)
		timber(guide,guide+Vector2(0,1580),14,0)
		for i in 8:
			var foot := guide+Vector2(0,82+i*188)
			timber(foot,foot+Vector2(side*44,-24),13,0)
	if travel==0 and sill>0:
		charcoal_stroke(LIP,LIP+Vector2(0,124),4,sill*0.46)
	var spool := cage_y/17
	var pull := 0.32 if moving else 0.0
	chain(WELL_DRUM,WELL_WHEEL,maxf(pull*0.6,wheel*0.43),spool)
	chain(WELL_WHEEL,base-Vector2(0,256),pull,spool)
	if mine.transitioning:
		for k in 24:
			var drop := fposmod(elapsed*0.75+k*0.13,1)
			var p := base+Vector2(sin(k*2.14)*(184+k*8),260-drop*880)
			charcoal_stroke(p,p+Vector2(-3,-15-12*closure),2.4,0.25*sin(drop*PI))
	var turn := smoothstep(0,0.4,elapsed-wheel_at)*0.46
	gear(WELL_WHEEL,36,cage_y/36+turn,maxf(shade(WELL_WHEEL),maxf(pull,wheel*0.73)),wheel)
	var brake := maxf(patina(CALL),maxf(handle*0.88,glow(CALL)*0.66))
	gear(WELL_DRUM,43,cage_y/43,maxf(pull*0.68,maxf(shade(WELL_DRUM),brake*0.55)))
	var lever := WELL_DRUM+(CALL-WELL_DRUM).rotated(1.17 if released else 0.08*handle*sin(elapsed*26))
	timber(WELL_DRUM,lever,9,brake*0.73)
	if brake>0:
		draw_line(lever.lerp(WELL_DRUM,0.29),lever,ink(brake),9,true)
	if travel>0:
		var landing := maxf(dock,maxf(sill,glow(base)))
		var frame := maxf(0.38 if moving else 0.0,maxf(landing*0.33,light(base-Vector2(0,127))*0.29))
		cage(base,frame,closure,false)
		var edge := maxf(0.48 if moving else 0.0,landing*0.76)
		draw_line(base-Vector2(152,0),base+Vector2(152,0),ink(edge),4,true)

func draw_cage_front(ci: CanvasItem) -> void:
	if closure<=0.0:
		return
	var base := LIP+Vector2(152,cage_y)
	for side in [-1,1]:
		cage_mesh_side(ci,side,base+Vector2(131*side,0),0.5,closure)
