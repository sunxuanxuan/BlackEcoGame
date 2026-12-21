extends "res://machinery.gd"

# The middle floor is the ceiling of the return passage.
const GATE := Vector2(1200,900)
const WELL := Vector2(2670,1000)
const ALTAR := Vector2(1200,1930)
const HALF_LID := 350.0
const hearths := []
const fires := []
const drafts := []
const posts := [Vector2(3250,1000),Vector2(6860,900)]
const cables := [[Vector2(3731,81),Vector2(4162,75)]]
const START := Vector2(650,895)
const STEPS := [Vector3(1760,770,1950),Vector3(1970,642,2160),Vector3(2180,514,2370),
	Vector3(2390,386,4440)]
const LEDGES := [Vector3(3290,1240,3580),Vector3(3570,1470,3890),Vector3(4130,1700,4410)]
const CAGE := Vector2(433,1930)
const CARRIER := Vector2(4590,386)
const BRAKE := Vector2(4828,165)
const CATCH := Vector2(818,1625)
const INNER := Vector2(6310,895)
enum Stage { ENTRY, EDGE, LOFT, BELOW, RELEASED, HOME, BEYOND }
var stage := Stage.ENTRY
var lift: StaticBody2D
var carrier: StaticBody2D
var brake: StaticBody2D
var pawl: StaticBody2D
var planks: Array[StaticBody2D] = []
var release := 0.0
var armed := false
var riding := false
var upwards := false
var cruise := 0.0
var prompt := Label.new()
var architecture = preload("res://sealed_works.gd").new()
var lamps = preload("res://sealed_lamps.gd").new()
var lid: StaticBody2D
var boss := StaticBody2D.new()
var bowl: StaticBody2D
var art = preload("res://sealed_ink.gd").new()
var shocks: Array[Dictionary] = []
var last_hit := -INF

func build(world) -> void:
	world.checkpoint = START
	world.add_child(art)
	art.compose(GATE,WELL,ALTAR,HALF_LID)
	var shape := CollisionShape2D.new()
	var plate := CircleShape2D.new()
	plate.radius = 90
	shape.shape = plate
	boss.add_child(shape)
	boss.position = GATE+art.BOSS
	boss.collision_layer = 2
	add_child(boss)
	var rim: Vector2 = ALTAR+art.BOWL
	bowl = slab(rim-Vector2(71,0),rim+Vector2(71,0),18,2)
	world.miner.collision_mask |= 4
	world.rock([Vector2(585,900),Vector2(1870,900),Vector2(2250,1000),Vector2(2320,1000),
		Vector2(2320,1165),Vector2(2155,1208),Vector2(1840,1174),Vector2(1560,1108),
		Vector2(1220,1065),Vector2(906,1122),Vector2(585,1102)],6)
	world.dress([Vector2(585,900),Vector2(1870,900),Vector2(2250,1000),Vector2(2320,1000)],false)
	lid = slab(WELL-Vector2(HALF_LID+6,0),WELL+Vector2(HALF_LID+6,0),88)
	world.rock([Vector2(3020,1000),Vector2(3300,1000),Vector2(3300,1184),Vector2(3130,1225),Vector2(3020,1145)],5)
	world.dress([Vector2(3020,1000),Vector2(3300,1000)],false)
	world.floor_section([Vector2(100,1930),Vector2(1720,1930),Vector2(2250,1660),Vector2(2320,1660)])
	world.floor_section([Vector2(3020,1660),Vector2(3090,1660),Vector2(3610,1930),Vector2(5180,1930)])
	planks.append(slab(Vector2(2316,1660),Vector2(3024,1660),23))
	for span in STEPS:
		# Timber is one-way for the miner but responds to thrown stones too.
		var deck := slab(Vector2(span.x,span.y),Vector2(span.z,span.y),22,6)
		deck.get_child(0).one_way_collision = true
		planks.append(deck)
	for span in LEDGES:
		planks.append(slab(Vector2(span.x,span.y),Vector2(span.z,span.y),22))
	# The top safety grille supports the miner while the return cage is below.
	var grille := slab(Vector2(240,900),Vector2(590,900),18,4)
	grille.get_child(0).one_way_collision = true
	lift = slab(CAGE-Vector2(152,0),CAGE+Vector2(152,0),22,4)
	carrier = slab(CARRIER-Vector2(151,0),CARRIER+Vector2(151,0),24,6)
	brake = slab(BRAKE-Vector2(38,24),BRAKE+Vector2(38,-24),48,2)
	pawl = slab(CATCH-Vector2(38,24),CATCH+Vector2(38,-24),48,2)
	var roof := [Vector2(-160,-540),Vector2(5240,-540),Vector2(5240,-68),Vector2(4760,-102),
		Vector2(4520,-193),Vector2(4100,-64),Vector2(3700,-135),Vector2(3220,19),
		Vector2(2790,-153),Vector2(2440,-97),Vector2(2070,36),Vector2(1930,128),
		Vector2(1650,41),Vector2(1210,-104),Vector2(800,1),Vector2(515,224),Vector2(275,330),Vector2(-160,300)]
	world.rock(roof)
	world.dress(roof.slice(2),true)
	world.rock([Vector2(-160,90),Vector2(175,225),Vector2(248,485),Vector2(205,730),Vector2(253,970),
		Vector2(218,1510),Vector2(260,1970),Vector2(-160,1970)])
	world.rock([Vector2(4930,-220),Vector2(5240,-220),Vector2(5240,2000),Vector2(4880,2000),
		Vector2(4820,1490),Vector2(4940,815),Vector2(4900,381)])
	# A short playable antechamber behind the gate, separated by solid rock.
	world.floor_section([Vector2(5900,900),Vector2(7050,900),Vector2(7540,1040),Vector2(8100,1040)])
	world.rock([Vector2(5900,100),Vector2(6140,200),Vector2(6030,635),Vector2(6110,935),Vector2(5900,935)])
	world.rock([Vector2(5900,0),Vector2(8100,0),Vector2(8100,205),Vector2(7540,148),Vector2(6790,305),Vector2(6110,139)])
	world.rock([Vector2(7870,130),Vector2(8100,122),Vector2(8100,1080),Vector2(7800,1080),Vector2(7870,816)])
	world.add_child(architecture)
	architecture.rig = self
	lamps.install(self)
	world.add_child(lamps)
	world.checkpoint_restored.connect(frame_entry.bind(world))

func frame_entry(world) -> void:
	world.camera.zoom = Vector2.ONE*1.04
	compose_camera()
	world.camera.position = world.miner.position+Vector2(205+focus,-121-rise)
	world.camera.reset_smoothing()
	lamps.illuminate()

func in_frame(p: Vector2) -> bool:
	return lamps.presenting or visible_at(p)

func _ready() -> void:
	z_index = -1
	var bed := AudioStreamPlayer.new()
	var loop: AudioStreamWAV = preload("res://audio/underground.wav").duplicate()
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length()*loop.mix_rate)
	bed.stream = loop
	bed.volume_db = -26
	add_child(bed)
	bed.play()
	add_title.call_deferred()

func add_title() -> void:
	var title_layer := CanvasLayer.new()
	mine.add_child(title_layer)
	title_layer.add_child(preload("res://chapter_title.gd").new(4))
	prompt.position = Vector2(610,890)
	prompt.size = Vector2(700,50)
	prompt.add_theme_font_size_override("font_size",26)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.modulate.a = 0
	title_layer.add_child(prompt)

func restore(_at: Vector2) -> void:
	pulses.clear()
	shocks.clear()
	signals_in_air.clear()
	delayed.clear()
	last_hit = -INF
	armed = false
	brake.collision_layer = 2
	riding = false
	cruise = 0
	miner.set_physics_process(true)
	toss.set_process_unhandled_input(true)
	prompt.modulate.a = 0
	release = 1.0 if stage>=Stage.RELEASED else 0.0
	lift.position = CAGE-Vector2(152,1030 if stage>=Stage.HOME else 0)
	carrier.position = CARRIER-Vector2(151,0)
	apply_lock()
	lamps.reset()

func apply_lock() -> void:
	var freed := release>=1
	pawl.collision_layer = 0 if freed else 2
	boss.collision_layer = 0 if freed else 2
	art.set_freed(freed)

func save(which: Stage,where: Vector2) -> void:
	stage = which
	mine.checkpoint = where

func compose_camera() -> void:
	var x: float = miner.position.x
	var y: float = miner.position.y
	var projected: float = x+205*miner.turn
	var below := smoothstep(1180,1510,y)
	var framing := lerpf(1100,886,below)
	if x<785 and (riding or stage==Stage.HOME):
		framing = 880
	focus = clampf(projected,framing,4380)-projected
	rise = 219-194*(1-smoothstep(210,920,absf(x-WELL.x)))
	if x>3020:
		rise = lerpf(rise,lerpf(72,-191,smoothstep(570,925,y)),smoothstep(3020,3330,x))
	if y<695:
		rise = lerpf(-56,rise,smoothstep(425,695,y))
	if y>1280:
		rise = lerpf(rise,lerpf(214,32,smoothstep(2900,3700,x)),smoothstep(1320,1690,y))
	if riding:
		rise = 57 if upwards else -90
	if x>5700:
		focus = clampf(projected,6660,7310)-projected
		rise = 110

func listen(wave: Dictionary) -> void:
	pulses.append({"wave":wave,"start":elapsed})

func contact(_a: Vector2,_b: Vector2,_hit: Dictionary) -> bool:
	return false

func indicated_key(pointer: Vector2) -> Vector2:
	if not armed and pointer.distance_to(BRAKE)<72:
		return BRAKE
	if release==0 and pointer.distance_to(CATCH)<72:
		return CATCH
	if release==0 and pointer.distance_to(boss.position)<90:
		return boss.position
	if pointer.distance_to(ALTAR+art.BOWL)<72:
		return ALTAR+art.BOWL
	return Vector2.ZERO

func bounce_contact(body: Object,p: Vector2,power: float) -> bool:
	# Only actual impacts release a catch, including a low-energy ricochet.
	if body==brake or body==pawl:
		if body==brake and not armed:
			armed = true
			brake.collision_layer = 0
			after(0.18,CARRIER,WOOD,0.54)
		elif body==pawl and release==0:
			pawl.collision_layer = 0
			release = 0.001
			toss.sound(PULLEY,CATCH,-12,0.73)
		flash(p,IRON,0.84,0.79,4)
		return true
	if power < 0.29 or elapsed-last_hit < 0.24:
		return false
	var point := p+Vector2.UP*2
	if body == boss:
		flash(p,IRON,power,0.52,4)
		after(0.27,GATE-Vector2(326,86),IRON,0.56,0.69)
		after(0.58,GATE-Vector2(369,5),KNOCK,0.48,0.59,3)
	elif body == bowl:
		flash(p,KNOCK,power,0.72,5)
		if release==0:
			after(0.27,Vector2(1002,1556),IRON,0.42,0.83)
			after(0.50,CATCH,IRON,0.56,0.71)
	elif body == lid:
		var underneath := p.y>WELL.y+44
		flash(p+Vector2.DOWN*2 if underneath else point,IRON,power,0.68,3)
		shocks.append({"at":elapsed,"x":p.x,"strength":power,"sounded":false,"below":underneath})
	elif body==carrier:
		flash(point,WOOD,power,0.8,3)
		if not armed:
			after(0.28,BRAKE,IRON,0.62,0.89)
	elif body in planks:
		flash(point,WOOD,power,0.97,3)
	elif absf(p.x-GATE.x)<330 and absf(p.y-GATE.y)<5:
		flash(point,KNOCK,power,0.59,4)
	elif absf(p.x-ALTAR.x)<340 and absf(p.y-ALTAR.y)<5:
		flash(point,DEEP,power*0.85,0.81,2)
	else:
		return false
	last_hit = elapsed
	return true

func aboard(p: Vector2) -> bool:
	return miner.is_on_floor() and absf(miner.position.y-p.y)<6 and absf(miner.position.x-p.x)<116

func action() -> String:
	if riding or lamps.presenting or mine.transitioning or not miner.is_on_floor():
		return ""
	if stage==Stage.RELEASED and aboard(CAGE):
		return "E   乘坐升降机"
	if stage==Stage.HOME and miner.position.distance_to(GATE)<146:
		return "E   进入巨门"
	if stage==Stage.BEYOND and miner.position.distance_to(INNER)<146:
		return "E   返回大厅"
	return ""

func _unhandled_input(event: InputEvent) -> void:
	if lamps.presenting and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E,KEY_SPACE]:
		get_viewport().set_input_as_handled()
		lamps.finish()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_E and not action().is_empty():
		get_viewport().set_input_as_handled()
		if stage==Stage.RELEASED:
			board(true)
		else:
			enter_gate()

func board(going_up: bool) -> void:
	upwards = going_up
	riding = true
	cruise = 0
	miner.set_physics_process(false)
	miner.velocity = Vector2.ZERO
	miner.reset_feet()
	toss.cancel()
	toss.set_process_unhandled_input(false)
	toss.sound(PULLEY,miner.position,-9,0.76)

func ride(dt: float) -> void:
	cruise = minf(1,cruise+dt/(3.25 if upwards else 4.1))
	var platform := lift if upwards else carrier
	var origin := CAGE if upwards else CARRIER
	var y := lerpf(origin.y,900 if upwards else 1930,smoothstep(0,1,cruise))
	platform.position.y = y
	miner.position = Vector2(move_toward(miner.position.x,origin.x,dt*193),y-0.5)
	mine.last_ground = y
	miner.time += dt
	miner.queue_redraw()
	toss.tick(dt)
	if cruise<1:
		return
	riding = false
	miner.set_physics_process(true)
	toss.set_process_unhandled_input(true)
	flash(miner.position,WOOD,0.7,0.68,5)
	if upwards:
		armed = false
		brake.collision_layer = 2
		carrier.position = CARRIER-Vector2(151,0)
		save(Stage.HOME,Vector2(660,895))
		lamps.strike()
	else:
		if stage==Stage.HOME:
			lift.position.y = CAGE.y
			save(Stage.RELEASED,Vector2(4510,1925))
		else:
			save(Stage.BELOW,Vector2(4510,1925))

func enter_gate() -> void:
	var outward := stage==Stage.BEYOND
	mine.transitioning = true
	prompt.modulate.a = 0
	toss.reset()
	toss.set_process_unhandled_input(false)
	miner.entering = true
	miner.door_x = INNER.x if outward else GATE.x
	toss.sound(DEEP,miner.position,-7,0.57)
	var tween := create_tween()
	var center := Vector2(miner.door_x,775)
	tween.set_parallel()
	tween.tween_property(mine.camera,"position",center,1.7).set_trans(Tween.TRANS_SINE)
	tween.tween_property(mine.camera,"zoom",Vector2.ONE*1.48,1.9).set_trans(Tween.TRANS_SINE)
	tween.tween_property(miner,"scale",Vector2.ONE*0.49,1.1).set_delay(0.77)
	tween.tween_property(miner,"modulate:a",0.0,0.83).set_delay(1.0)
	tween.tween_property(mine.blackout,"color:a",1.0,0.64).set_delay(1.31)
	tween.chain().tween_callback(func():
		miner.entering = false
		miner.enter_hold = 0
		miner.enter_dir = 0
		miner.scale = Vector2.ONE
		miner.modulate.a = 1
		mine.transitioning = false
		if outward:
			save(Stage.HOME,Vector2(1360,895))
		else:
			save(Stage.BEYOND,INNER)
		mine.reset()
	)
	tween.chain().tween_property(mine.blackout,"color:a",0.0,1.05)

func advance(dt: float) -> void:
	super.advance(dt)
	if riding:
		ride(dt)
	elif miner.is_on_floor():
		var p: Vector2 = miner.position
		if armed and aboard(CARRIER):
			board(false)
		elif stage==Stage.HOME and p.y>1910 and p.x>3900:
			# A second circuit must not strand the player beneath an empty shaft.
			save(Stage.RELEASED,Vector2(4510,1925))
			lift.position.y = CAGE.y
		elif stage<Stage.BELOW and p.y>1910 and p.x>3900:
			save(Stage.BELOW,Vector2(4510,1925))
		elif stage<Stage.BELOW and p.y>960 and p.y<1010 and p.x>3030 and p.x<3300:
			save(Stage.EDGE,Vector2(3160,995))
		elif stage<Stage.BELOW and p.y>380 and p.y<390 and p.x>2400 and p.x<4440:
			save(Stage.LOFT,Vector2(4140,381) if p.x>4140 else Vector2(2500,381))
	if release>0 and release<1:
		release = minf(1,release+dt/1.66)
		if release>=1:
			apply_lock()
			save(Stage.RELEASED,Vector2(1420,1925))
			flash(Vector2(727,1844),DEEP,1.0,0.59,12)
			after(0.35,Vector2(834,1190),IRON,0.75,0.67)
			after(0.64,CAGE-Vector2(0,246),PULLEY,0.68,0.8)
	var label := action()
	if not label.is_empty():
		prompt.text = label
	prompt.modulate.a = move_toward(prompt.modulate.a,0.88 if not label.is_empty() else 0.0,dt*4)
	compose_camera()
	if release>0.8 and release<1:
		rise += sin(release*128)*7
	for shock in shocks:
		if not shock.sounded and elapsed-shock.at >= 0.32:
			shock.sounded = true
			toss.sound(DEEP,Vector2(shock.x,WELL.y-15 if shock.below else WELL.y+310),-24+shock.strength*13,0.64)
	while not shocks.is_empty() and elapsed-shocks.front().at>1.1:
		shocks.pop_front()
	architecture.queue_redraw()

# Keep survey traces outside the light mask. Reveal only the struck edge or
# connected part reached by the stone's clipped wave, never the whole mural.
func trace_edge(a: Vector2,b: Vector2) -> void:
	var n := ceili(a.distance_to(b)/320)
	for i in n:
		var u := a.lerp(b,i/float(n))
		var v := a.lerp(b,(i+1.0)/n)
		var tone := segment_echo(u,v)
		if tone>0:
			draw_line(u,v,ink(tone*0.83),3.6,true)
			draw_line(u+Vector2.DOWN*16,v+Vector2.DOWN*16,ink(tone*0.32),2,true)

func survey() -> void:
	if pulses.is_empty():
		return
	for plank in planks:
		var width: float = plank.get_child(0).shape.size.x
		trace_edge(plank.position,plank.position+Vector2.RIGHT*width)
	trace_edge(Vector2(2320,1000),Vector2(3020,1000))
	trace_edge(Vector2(2320,1088),Vector2(3020,1088))
	trace_edge(carrier.position,carrier.position+Vector2(302,0))
	trace_edge(lift.position,lift.position+Vector2(304,0))
	for handle in [brake,pawl]:
		if handle.collision_layer==0:
			continue
		var tip: Vector2 = handle.position+Vector2(38,24)
		var a := glow(tip)
		if a>0:
			var axis := Vector2(80,-52).normalized()
			draw_line(tip-axis*95,tip,ink(a*0.78),5,true)
			draw_line(tip-axis.orthogonal()*34,tip+axis.orthogonal()*34,ink(a*0.9),8,true)
	if not art.freed:
		var seal := segment_echo(GATE-Vector2(326,86),boss.position)
		if seal>0.0:
			draw_arc(boss.position,89,0,TAU,52,ink(0.48*seal),3,true)

func weight_center() -> Vector2:
	return Vector2(694,1390+smoothstep(0.12,0.9,release*release)*401)

func _draw() -> void:
	survey()
	if release>0 and release<1:
		# A moving edge in the dark ties the strike to the falling mass.
		var weight := weight_center()
		var a := smoothstep(0.08,0.26,release)*(1-smoothstep(0.88,1,release))
		draw_line(Vector2(696,1210),weight-Vector2(0,62),ink(0.3*a),3,true)
		draw_rect(Rect2(weight-Vector2(57,63),Vector2(114,115)),ink(0.52*a),false,3,true)
	draw_signals()
	for mark in signals_in_air:
		var at: Vector2 = mark.p
		var shade: float = mark.power*(1-smoothstep(0.05,0.58,mark.age))
		if at.distance_to(boss.position)<94:
			var angle := boss.position.angle_to_point(at)
			var span := minf(PI,mark.age*7)
			draw_arc(boss.position,89,angle-span,angle+span,50,ink(shade),3.1,true)
			var fraction := clampf(mark.age/0.27,0,1)
			var foot := GATE-Vector2(326,86)
			var q := boss.position.lerp(foot,fraction)+Vector2.DOWN*37*fraction*(1-fraction)
			if fraction>0.22:
				charcoal_stroke(q,q+Vector2(44,-14),6,shade*0.84)
		elif at.distance_to(ALTAR+art.BOWL)<78:
			draw_line(bowl.position,bowl.position+Vector2(142,0),ink(shade),3,true)
	for shock in shocks:
		var t: float = elapsed-shock.at-0.32
		if t<0:
			continue
		var p := Vector2(shock.x,WELL.y+89)
		for i in 15:
			var v := Vector2(sin(45*i)*116,absf(sin(19*i))*69)
			var q := p+t*v+Vector2.DOWN*410*t*t
			if absf(q.x-WELL.x)<HALF_LID:
				charcoal_stroke(q,q+Vector2(1,6+i%8),2+i%3,shock.strength*0.61*(1-smoothstep(0.17,0.73,t)))
	for i in art.wicks.size():
		var p: Vector2 = art.wicks[i]
		if not in_frame(p) or lamps.flame_at(p)<=0:
			continue
		var heat: float = lamps.flame_at(p)
		var phase: float = elapsed*6+i*7.2
		var h := 14+sin(phase)*3+cos(phase*2.14)*2
		for j in 9:
			draw_circle(p+Vector2.UP*7,6+j*5,ink(heat*(0.034-0.003*j)))
		draw_colored_polygon([p+Vector2(-3,-3),p+Vector2(sin(phase)*4,-h),
			p+Vector2(3,-5),p+Vector2(1,0),p+Vector2(-2,0)],ink(heat*0.88))
	for i in 91:
		var x := fposmod(i*733.0+sin(elapsed*0.42+i)*22,4800)
		if not in_frame(Vector2(x,0)):
			continue
		var y := fposmod(i*631.0+elapsed*(6+i%11),780)+65
		var mote := Vector2(x,y)
		var glow_level := (0.12+0.12*sin(i+elapsed*0.77))*lamps.flame_at(mote)+0.2*light(mote)
		draw_circle(mote,1.2+i%3*0.5,ink(glow_level*smoothstep(65,223,y)*(1-smoothstep(714,845,y))))
