extends "res://machinery.gd"

# The middle floor is the ceiling of the return passage.
const GATE := Vector2(1200,900)
const SEAL_RADIUS := 90.0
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
const LANDING := Vector2(3150,1000)
const FORK := Vector2(3970,89)
const DRIVE := Vector2(4170,147)
const BRAKE := Vector2(4828,98)
const CATCH := Vector2(818,1625)
const TRIP := Vector2(2588,1160)
const PIN := Vector2(1200,1572)
const PIVOT := Vector2(1400,1490)
const CABLE := [Vector2(2465,1155),Vector2(2260,1260),Vector2(1650,1260),Vector2(1650,1655)]
const INNER := Vector2(6310,895)
const RIDE_PROMPT := "E   乘坐升降机"
const ENTER_PROMPT := "E   进入巨门"
const RETURN_PROMPT := "E   返回大厅"
enum Stage { ENTRY, EDGE, LOFT, BELOW, LIFTED, PIN_OUT, RELEASED, HOME, BEYOND }
var stage := Stage.ENTRY
var lift: StaticBody2D
var carrier: StaticBody2D
var brake: StaticBody2D
var pawl: StaticBody2D
var planks: Array[StaticBody2D] = []
# Only completed movements become checkpoints. The moving parts share these clocks.
var load_drop := 0.0
var ejection := 0.0
var release := 0.0
var jam_at := -INF
var sway_at := -INF
var trip_known := false
var trip_hint_pending := false
var cable_at := -INF
var toward_well := false
var gate_hit := -INF
var reply_due := INF
var replied_at := -INF
var reply_spent := false
var trip: StaticBody2D
var weight: StaticBody2D
var pin: StaticBody2D
var panels: Array[StaticBody2D] = []
# Stage records where to stand. Neither return route can clear a completed chain.
var upper_free := false
var lower_free := false
var fork: StaticBody2D
var mesh := 0.0
var slip_at := -INF
var tension := 0.0
var loaded_at := -INF
var link = preload("res://sealed_link.gd").new()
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
var reactions: Dictionary[Vector2,float] = {}

func build(world) -> void:
	world.checkpoint = START
	world.miner.throwing.rebound_opacity = 0.32
	world.add_child(art)
	art.compose(GATE,WELL,ALTAR,HALF_LID)
	var shape := CollisionShape2D.new()
	var plate := CircleShape2D.new()
	plate.radius = SEAL_RADIUS
	shape.shape = plate
	boss.add_child(shape)
	boss.position = GATE+art.BOSS
	boss.collision_layer = 2
	add_child(boss)
	# The narrow joint lies behind the raised seal. Once open, the two
	# recessed leaves take stones at their inner edges, clear of the passage.
	for offset in [0,-129,129]:
		var seam := GATE+Vector2(offset,-590)
		panels.append(slab(seam-Vector2(24,0),seam+Vector2(24,0),570,2))
	trip = slab(TRIP-Vector2(38,24),TRIP+Vector2(38,-24),48,2)
	weight = slab(Vector2.ZERO,Vector2(122,0),120,2)
	pin = slab(PIN-Vector2(104,20),PIN+Vector2(104,-20),40,2)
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
	fork = slab(FORK-Vector2(38,24),FORK+Vector2(38,-24),48,2)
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
	link.rig = self
	world.add_child(link)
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
	bed.volume_db = -48
	add_child(bed)
	bed.play()
	create_tween().tween_property(bed,"volume_db",-26.0,1.1)

	prompt.position = Vector2(610,890)
	prompt.size = Vector2(700,50)
	prompt.add_theme_font_size_override("font_size",26)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.modulate.a = 0

func restore(_at: Vector2) -> void:
	pulses.clear()
	reactions.clear()
	shocks.clear()
	signals_in_air.clear()
	delayed.clear()
	last_hit = -INF
	link.finish()
	loaded_at = -INF
	tension = 1.0 if upper_free else 0.0
	mesh = 1.0 if upper_free else 0.0
	slip_at = -INF
	riding = false
	cruise = 0
	miner.set_physics_process(true)
	toss.set_process_unhandled_input(true)
	prompt.modulate.a = 0
	load_drop = 1.0 if lower_free or stage==Stage.LIFTED or stage==Stage.PIN_OUT else 0.0
	ejection = 1.0 if lower_free or stage==Stage.PIN_OUT else 0.0
	release = 1.0 if lower_free else 0.0
	jam_at = -INF
	sway_at = -INF
	cable_at = -INF
	gate_hit = -INF
	reply_due = INF
	replied_at = -INF
	weight.position = weight_center()-Vector2(61,60)
	lift.position = CAGE-Vector2(152,1030 if lower_free and stage!=Stage.RELEASED else 0)
	carrier.position = (LANDING if upper_free else CARRIER)-Vector2(151,0)
	apply_lock()
	lamps.reset()

func apply_lock() -> void:
	art.set_chains(upper_free,lower_free)
	var freed: bool = art.freed
	fork.collision_layer = 0 if mesh>0 else 2
	brake.collision_layer = 0 if upper_free else 2
	trip.collision_layer = 2 if load_drop==0 else 0
	pin.collision_layer = 2 if ejection==0 else 0
	pawl.collision_layer = 2 if release==0 else 0
	panels[0].collision_layer = 0 if freed else 2
	for i in [1,2]:
		panels[i].collision_layer = 2 if freed else 0
	boss.collision_layer = 0 if freed else 2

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

# Only real impacts (super.flash in bounce_contact and strike_lock) survey
# their surroundings. A delayed answer lights just its own piece of iron.
func flash(p: Vector2,clip: AudioStream,power := 1.0,pitch := 1.0,_chips := 0) -> void:
	if clip:
		toss.sound(clip,p,-20+power*13,pitch)
	reactions[p] = elapsed

func reaction(p: Vector2) -> float:
	var age := elapsed-float(reactions.get(p,-INF))
	return 0.73*(1-smoothstep(0.16,0.83,age))

func glow(p: Vector2,local_radius := INF) -> float:
	return maxf(reaction(p),super.glow(p,local_radius)*0.72)

func contact(a: Vector2,b: Vector2,_hit: Dictionary) -> bool:
	# Under the boss the raised hand can already be inside the disc. A ray
	# cast from inside misses it. Count only an inward throw at the seal.
	if not art.freed and a.distance_squared_to(boss.position)<SEAL_RADIUS*SEAL_RADIUS:
		if (b-a).dot(boss.position-a)>0:
			return bounce_contact(boss,a,0.78)
	return false

func indicated_key(pointer: Vector2) -> Vector2:
	if fork.collision_layer and pointer.distance_to(FORK)<76:
		return FORK
	if brake.collision_layer and pointer.distance_to(BRAKE)<72:
		return BRAKE
	if load_drop==0 and pointer.distance_to(TRIP)<74:
		return TRIP
	if ejection==0 and absf(pointer.y-PIN.y)<55 and absf(pointer.x-PIN.x)<136:
		return PIN
	if release==0 and pointer.distance_to(CATCH)<72:
		return CATCH
	if not art.freed and pointer.distance_to(boss.position)<SEAL_RADIUS:
		return boss.position
	if pointer.distance_to(ALTAR+art.BOWL)<72:
		return ALTAR+art.BOWL
	return Vector2.ZERO

func transmit(reverse: bool) -> void:
	if reverse:
		trip_known = true
		trip_hint_pending = true
	cable_at = elapsed
	toward_well = reverse
	after(0.32,CABLE[2] if reverse else CABLE[1],PULLEY,0.45,0.76)
	after(0.87,TRIP if reverse else PIVOT,IRON,0.55,0.68)

func strike_lock(body: Object,p: Vector2) -> void:
	super.flash(p,IRON,0.84,0.79,4)
	if body==trip and load_drop==0:
		load_drop = 0.001
		trip.collision_layer = 0
		toss.sound(PULLEY,TRIP,-12,0.73)
		transmit(false)
	elif body==pin and ejection==0:
		if load_drop<1:
			jam_at = elapsed
			toss.sound(GRIT,PIN,-10,0.65)
			after(0.20,PIVOT,IRON,0.55,0.53,6)
			if load_drop==0:
				transmit(true)
		else:
			ejection = 0.001
			pin.collision_layer = 0
	elif body==pawl and release==0:
		if ejection<1:
			after(0.25,PIN,IRON,0.58,0.65,3)
		else:
			release = 0.001
			pawl.collision_layer = 0
			toss.sound(PULLEY,CATCH,-12,0.73)

func bounce_contact(body: Object,p: Vector2,power: float) -> bool:
	if body==fork or body==brake:
		# A hit can only drive the laden pinion. Never store a release for a later passenger.
		super.flash(p,IRON,0.81,0.82,4)
		if riding or upper_free:
			return true
		if tension<1 or not aboard(CARRIER):
			if body==brake:
				slip_at = elapsed
			after(0.16,driven_center() if body==fork else DRIVE,IRON,0.6,0.73)
			after(0.39,Vector2(CARRIER.x,55),PULLEY,0.52,0.82)
			after(0.63,CARRIER,WOOD,0.66,0.71)
		elif body==fork and mesh==0:
			mesh = 0.001
			fork.collision_layer = 0
		elif body==brake and mesh<1:
			slip_at = elapsed
			after(0.17,Vector2(CARRIER.x,55),PULLEY,0.66,1.1)
			after(0.41,DRIVE,IRON,0.62,0.75)
			after(0.68,FORK,IRON,0.57,0.84)
		elif body==brake:
			brake.collision_layer = 0
			board(false)
		return true
	if body in [trip,pin,pawl]:
		strike_lock(body,p)
		return true
	if body in panels:
		super.flash(p,KNOCK,power,0.57,3)
		if art.freed and stage==Stage.HOME and lamps.lit and not lamps.presenting and not reply_spent and reply_due==INF:
			reply_due = elapsed+2.0
		return true
	if body==weight:
		sway_at = elapsed
		super.flash(p,IRON,power,0.6,4)
		if trip_known and load_drop==0:
			after(0.21,TRIP,IRON,0.48,0.84)
		return true
	if power < 0.29 or elapsed-last_hit < 0.24:
		return false
	var point := p+Vector2.UP*2
	if body == boss:
		super.flash(p,IRON,power,0.52,4)
		sound_chains()
	elif body == bowl:
		super.flash(p,KNOCK,power,0.72,5)
		if ejection==0:
			after(0.24,PIN,IRON,0.58,0.73)
			if load_drop==0:
				transmit(true)
		elif release==0:
			after(0.27,PIVOT,IRON,0.42,0.83)
			after(0.50,CATCH,IRON,0.56,0.71)
	elif body == lid:
		var underneath := p.y>WELL.y+44
		super.flash(p+Vector2.DOWN*2 if underneath else point,IRON,power,0.68,3)
		shocks.append({"at":elapsed,"x":p.x,"strength":power,"sounded":false,"below":underneath})
	elif body==carrier:
		super.flash(point,WOOD,power,0.8,3)
		if not riding and not upper_free:
			after(0.28,BRAKE if mesh==1 else driven_center(),IRON,0.62,0.89)
	elif body in planks:
		super.flash(point,WOOD,power,0.97,3)
	elif absf(p.x-GATE.x)<330 and absf(p.y-GATE.y)<5:
		super.flash(point,KNOCK,power,0.59,4)
	elif absf(p.x-ALTAR.x)<340 and absf(p.y-ALTAR.y)<5:
		super.flash(point,DEEP,power*0.85,0.81,2)
	else:
		return false
	last_hit = elapsed
	return true

func aboard(p: Vector2) -> bool:
	var reach := 151 if p==CARRIER else 116
	return miner.is_on_floor() and absf(miner.position.y-p.y)<6 and absf(miner.position.x-p.x)<reach

func action() -> String:
	if link.active or riding or lamps.presenting or mine.transitioning or not miner.is_on_floor():
		return ""
	if stage==Stage.RELEASED and aboard(CAGE):
		return RIDE_PROMPT
	if stage==Stage.HOME and art.freed and miner.position.distance_to(GATE)<146:
		return ENTER_PROMPT
	if stage==Stage.BEYOND and miner.position.distance_to(INNER)<146:
		return RETURN_PROMPT
	return ""

func _unhandled_input(event: InputEvent) -> void:
	if (lamps.presenting or link.active) and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E,KEY_SPACE]:
		get_viewport().set_input_as_handled()
		if link.active:
			link.finish()
		else:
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

# The trolley first clears the high deck, then runs along the sloped guide
# to the lip. It cannot bypass the broken span on the way to the altar.
func trolley_at(t: float) -> Vector2:
	var bend := Vector2(CARRIER.x,748)
	if t<0.32:
		return CARRIER.lerp(bend,smoothstep(0,0.32,t))
	return bend.lerp(LANDING,smoothstep(0.32,1,t))

func ride(dt: float) -> void:
	cruise = minf(1,cruise+dt/(3.25 if upwards else 4.8))
	var platform := lift if upwards else carrier
	var center := CAGE.lerp(Vector2(CAGE.x,900),smoothstep(0,1,cruise)) if upwards else trolley_at(cruise)
	platform.position = center-Vector2(152 if upwards else 151,0)
	miner.position = Vector2(move_toward(miner.position.x,center.x,dt*193) if upwards or cruise<0.32 else center.x,center.y-0.5)
	mine.last_ground = center.y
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
		save(Stage.HOME,Vector2(660,895))
		if art.freed:
			lamps.strike()
		else:
			flash(boss.position,IRON,0.65,0.66,3)
			sound_chains()
	else:
		upper_free = true
		apply_lock()
		save(Stage.EDGE,LANDING-Vector2(0,5))
		link.begin(true)

func sound_chains() -> void:
	gate_hit = elapsed
	if not lower_free:
		after(0.27,GATE+Vector2(326,-86),IRON,0.56,0.69)
		after(0.96,GATE-Vector2(0,5),DEEP,0.68,0.57,6)
	if not upper_free:
		after(0.46,GATE+Vector2(368,-431),IRON,0.59,0.86)
		after(0.73,Vector2(1810,345),PULLEY,0.58,0.88)

func enter_gate() -> void:
	var outward := stage==Stage.BEYOND
	mine.transitioning = true
	reply_due = INF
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
	for at in reactions.keys():
		if elapsed-reactions[at]>0.83:
			reactions.erase(at)
	if link.active:
		return
	if riding:
		ride(dt)
	elif miner.is_on_floor():
		var p: Vector2 = miner.position
		if stage==Stage.LIFTED and p.x<1580 and p.y>1910 and mine.checkpoint.x>2000:
			save(Stage.LIFTED,Vector2(1520,1925))
		elif p.y>1910 and p.x>3900 and stage in [Stage.ENTRY,Stage.LOFT,Stage.EDGE,Stage.HOME]:
			lift.position.y = CAGE.y
			save(Stage.RELEASED if lower_free else Stage.BELOW,Vector2(4510,1925))
		elif p.y>960 and p.y<1010 and p.x>3030 and p.x<3300:
			save(Stage.EDGE,Vector2(3160,995))
		elif p.y>380 and p.y<390 and p.x>2400 and p.x<4440:
			save(Stage.LOFT,Vector2(4140,381) if p.x>4140 else Vector2(2500,381))
		elif stage in [Stage.EDGE,Stage.LOFT] and p.x<1420 and absf(p.y-GATE.y)<8:
			# Returning from above after the cage already reached its striker.
			save(Stage.HOME,Vector2(1360,895))
			if art.freed:
				lamps.strike()
			else:
				flash(boss.position,IRON,0.65,0.66,3)
				sound_chains()
	if trip_hint_pending and load_drop==0 and miner.position.y>1470 and absf(miner.position.x-TRIP.x)<470:
		trip_hint_pending = false
		reactions[TRIP] = elapsed
	if not riding and not upper_free:
		advance_drive(dt)
	advance_lock(dt)
	if reply_due<=elapsed:
		reply_due = INF
		if stage==Stage.HOME:
			reply_spent = true
			replied_at = elapsed
			toss.sound(KNOCK,GATE+Vector2(145,-340),-12,0.74)
	var label := action()
	if not label.is_empty():
		prompt.text = label
	prompt.modulate.a = move_toward(prompt.modulate.a,0.88 if not label.is_empty() else 0.0,dt*4)
	compose_camera()
	if release>0.66 and release<1:
		rise += sin(release*128)*24*(1-smoothstep(0.66,1,release))
	var thud := elapsed-gate_hit-0.96
	if not lower_free and thud>=0 and thud<0.24:
		rise += sin(thud*68)*10*(1-thud/0.24)
	for shock in shocks:
		if not shock.sounded and elapsed-shock.at >= 0.32:
			shock.sounded = true
			sway_at = elapsed
			if shock.below and trip_known and load_drop==0:
				after(0.22,TRIP,IRON,0.46,0.79)
			toss.sound(DEEP,Vector2(shock.x,WELL.y-15 if shock.below else WELL.y+310),-24+shock.strength*13,0.64)
	while not shocks.is_empty() and elapsed-shocks.front().at>1.1:
		shocks.pop_front()
	# The camera moves during ignition, but the rig is parked. Its material
	# still receives the expanding light front independently of geometry.
	if not lamps.presenting:
		architecture.queue_redraw()

# Keep survey traces outside the light mask. Reveal only the struck edge or
# connected part reached by the stone's clipped wave, never the whole mural.
# Broken charcoal edges anchored to the part, never randomized per frame.
func rub(a: Vector2,b: Vector2,width: float,value: float) -> void:
	if value<0.006 or a.distance_squared_to(b)<1:
		return
	var normal := a.direction_to(b).orthogonal()
	var count := maxi(1,ceili(a.distance_to(b)/36))
	charcoal_stroke(a,b,width*0.93,value*0.54)
	var seed_phase := a.x*0.047+a.y*0.031
	for i in count:
		var f := float(i)/count
		var grain := sin(seed_phase+i*7.71)
		var p := a.lerp(b,f)+normal*grain*1.3
		var q := a.lerp(b,minf(1,f+1.15/count))+normal*cos(seed_phase+i*2.1)
		charcoal_stroke(p,q,width*(0.84+0.27*grain),value*(0.56+0.13*grain))
		var offset := normal*width*0.63
		charcoal_stroke(p.lerp(q,0.19)+offset,q+offset*0.64,width*0.34,value*0.39)

func rubbed_arc(center: Vector2,r: float,start: float,end: float,value: float,width: float) -> void:
	var count := maxi(5,ceili((end-start)*r/18))
	for i in count:
		var angle := lerpf(start,end,float(i)/count)
		var next := lerpf(start,end,(i+1.12)/count)
		var a := center+Vector2.from_angle(angle)*(r+sin(i*3.8)*1.4)
		var b := center+Vector2.from_angle(next)*r
		rub(a,b,width*1.35,value*(0.85+0.15*sin(i*1.8)))

func worn_edge(rect: Rect2,value: float) -> void:
	var a := rect.position
	var b := rect.end
	var corner := Vector2(b.x,a.y)
	var heel := Vector2(a.x,b.y)
	rub(a,corner,5,value)
	rub(corner,b,4,value*0.71)
	rub(b,heel,4,value*0.54)
	rub(heel,a,4,value*0.83)

func grip_echo(pivot: Vector2,tip: Vector2,value: float) -> void:
	var side := pivot.direction_to(tip).orthogonal()
	rub(pivot,tip,8,value)
	rub(tip-side*36,tip+side*36,12,value)
	for sign_x in [-1,1]:
		var end: Vector2 = tip+side*sign_x*30
		rub(end-side.orthogonal()*12,end+side.orthogonal()*12,6,value*0.8)

func trace_edge(a: Vector2,b: Vector2) -> void:
	var n := ceili(a.distance_to(b)/320)
	for i in n:
		var u := a.lerp(b,i/float(n))
		var v := a.lerp(b,(i+1.0)/n)
		var tone := segment_echo(u,v)
		if tone>0:
			rub(u,v,5,tone*0.78)

func survey() -> void:
	if pulses.is_empty() and reactions.is_empty():
		return
	for plank in planks:
		var width: float = plank.get_child(0).shape.size.x
		trace_edge(plank.position,plank.position+Vector2.RIGHT*width)
	trace_edge(Vector2(2320,1000),Vector2(3020,1000))
	trace_edge(Vector2(2320,1088),Vector2(3020,1088))
	trace_edge(carrier.position,carrier.position+Vector2(302,0))
	trace_edge(lift.position,lift.position+Vector2(304,0))
	for handle in [pawl,trip]:
		if handle.collision_layer==0 or (handle==trip and not trip_known):
			continue
		var tip: Vector2 = handle.position+Vector2(38,24)
		var a := glow(tip)
		if a>0:
			var axis := Vector2(80,-52).normalized()
			grip_echo(tip-axis*95,tip,a)
			if handle==trip:
				var seat := tip+Vector2(-172,137)
				rub(tip-Vector2(80,-52),seat,6,a*0.53)
				rub(seat,seat+Vector2(86,0),7,a*0.64)
	if not art.freed and elapsed-gate_hit>0.6:
		var seal := glow(boss.position)
		if seal>0.0:
			rubbed_arc(boss.position,89,0,TAU,0.48*seal,3)

func advance_lock(dt: float) -> void:
	if load_drop>0 and load_drop<1:
		load_drop = minf(1,load_drop+dt/1.52)
		if load_drop>=1:
			save(Stage.LIFTED,Vector2(2740,1655))
			flash(PIN,IRON,0.71,1.14,3)
			flash(weight_center(),DEEP,0.64,0.79,5)
	weight.position = weight_center()-Vector2(61,60)
	if ejection>0 and ejection<1:
		var last := ejection
		ejection = minf(1,ejection+dt/1.46)
		for hit in [0.48,0.72,0.89,1.0]:
			if last<hit and ejection>=hit:
				flash(pin_center(hit),IRON,1.08-hit*0.76,0.78+hit*0.31,2)
		if ejection>=1:
			save(Stage.PIN_OUT,Vector2(1420,1925))
			after(0.26,CATCH,PULLEY,0.52,0.8)
	if release>0 and release<1:
		var last := release
		release = minf(1,release+dt/1.66)
		if last<0.66 and release>=0.66:
			flash(ALTAR-Vector2(0,88),DEEP,1.0,0.59,12)
			after(0.16,Vector2(1024,1280),IRON,0.75,0.67,7)
			after(0.33,Vector2(832,1150),IRON,0.68,0.52,8)
		if release>=1:
			lower_free = true
			apply_lock()
			save(Stage.RELEASED,Vector2(1420,1925))
			link.begin(false)

func weight_center() -> Vector2:
	var t := elapsed-sway_at
	var sway := sin(t*12)*exp(-t*3)*11 if t<2 else 0.0
	return Vector2(2465+sway,1235+195*minf(1,load_drop*1.15)**2)

func lever_angle() -> float:
	return 0.29*smoothstep(0.58,1,load_drop)-0.97*smoothstep(0.03,0.42,release)

func bolt_bottom() -> float:
	var jam := elapsed-jam_at
	var shake := sin(jam*72)*exp(-jam*6)*6 if jam<0.8 else 0.0
	var fall := clampf((release-0.13)/0.53,0,1)
	return 1554+shake-57*smoothstep(0.58,1,load_drop)+345*fall*fall

func pin_center(f: float) -> Vector2:
	if f==0:
		var t := elapsed-jam_at
		return PIN+Vector2(16*sin(t*32)*exp(-t*9) if t<0.7 else 0.0,5*load_drop)
	# The head clears the socket, tips over the plinth and bounces down the steps.
	var points := [PIN+Vector2(0,5),Vector2(1332,1577),Vector2(1384,1698),
		Vector2(1460,1810),Vector2(1520,1836),Vector2(1574,1862)]
	var times := [0.0,0.16,0.48,0.72,0.89,1.0]
	var heights := [0,121,103,78,48]
	for i in heights.size():
		if f<=times[i+1]:
			var u := inverse_lerp(times[i],times[i+1],f)
			return points[i].lerp(points[i+1],u)-Vector2.DOWN*heights[i]*u*(1-u)
	return points.back()

func _draw() -> void:
	survey()
	if link.active:
		var t: float = link.clock-link.SNAP
		falling_dust(boss.position,t,66)
		falling_dust(GATE-Vector2(0,66),t-0.64,215)
	draw_mechanism_echo()
	draw_signals()
	for mark in signals_in_air:
		var at: Vector2 = mark.p
		var shade: float = mark.power*(1-smoothstep(0.05,0.58,mark.age))
		if at.distance_to(boss.position)<94:
			var angle := boss.position.angle_to_point(at)
			var span := minf(PI,mark.age*7)
			rubbed_arc(boss.position,89,angle-span,angle+span,shade,3.1)
		elif at.distance_to(ALTAR+art.BOWL)<78:
			rub(bowl.position,bowl.position+Vector2(142,0),5,shade)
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

func falling_dust(origin: Vector2,age: float,spread: float) -> void:
	if age<0 or age>0.82:
		return
	for i in 22:
		var t := age-0.013*(i%11)
		if t<=0:
			continue
		var q := origin+Vector2(sin(35*i)*(spread+t*86),t*(i%5)*18+345*t*t)
		charcoal_stroke(q,q+Vector2(1,5+i%9),2+i%3,0.7*(1-smoothstep(0.11,0.69,t)))

func draw_mechanism_echo() -> void:
	var moving := load_drop>0 and load_drop<1
	var w := weight_center()
	var mass := segment_echo(w-Vector2(0,57),w+Vector2(0,57))*0.63
	if trip_known and load_drop==0:
		mass = maxf(mass,reaction(TRIP)*0.65)
	if moving or elapsed-sway_at<0.94:
		mass = maxf(mass,0.7 if moving else 0.52*(1-smoothstep(0.39,0.94,elapsed-sway_at)))
	if mass>0 and miner.position.y>WELL.y+88:
		worn_edge(Rect2(w-Vector2(61,60),Vector2(122,120)),mass)
		for side in [-1,1]:
			var x := Vector2(side*25,0)
			charcoal_stroke(CABLE[0]+x,w+x-Vector2(0,60),4,mass*0.66)
		rubbed_arc(CABLE[0],28,PI,TAU,mass*0.63,3)
	var time := elapsed-cable_at
	if time<1.32:
		for i in 3:
			var a: Vector2 = CABLE[i]
			var b: Vector2 = CABLE[i+1]
			for j in 12:
				var u := (i+j/12.0)/3.0
				var age := time-(1-u if toward_well else u)*0.85
				if age>0 and age<0.44:
					rub(a.lerp(b,j/12.0),a.lerp(b,(j+1.13)/12.0),5,0.64*(1-age/0.44))
	var jam := elapsed-jam_at
	var edge := maxf(reaction(PIN),0.76*segment_echo(PIN-Vector2(102,0),PIN+Vector2(102,0)))
	var shaft := maxf(edge*0.38,glow(PIVOT)*0.68)
	if moving or (release>0 and release<1):
		shaft = maxf(shaft,0.64)
	if jam<0.6:
		falling_dust(PIN-Vector2(0,16),jam,49)
		shaft = maxf(shaft,0.46)
	if shaft>0:
		var foot := Vector2(1200,minf(1658,bolt_bottom()))
		for side in [-1,1]:
			var q := foot+Vector2(side*39,0)
			charcoal_stroke(q,q+Vector2.UP*277,5,shaft*0.65)
		rub(foot-Vector2(63,0),foot+Vector2(63,0),6,shaft)
		var arm := Vector2(200,0).rotated(lever_angle())
		var heel := PIVOT-arm*(1-0.44*smoothstep(0.02,0.29,release))
		charcoal_stroke(heel,PIVOT+arm,8,shaft*0.82)
		rubbed_arc(PIVOT,37,0,TAU,shaft*0.78,3)
		charcoal_stroke(PIVOT+arm,CABLE[-1],4,shaft*0.66)

	if ejection<1:
		var p := pin_center(ejection)
		var roll := smoothstep(0.16,0.48,ejection)
		var span := lerpf(103,8,roll)
		var alpha := 0.73 if ejection>0 or moving else edge
		if alpha>0:
			draw_set_transform(p,roll*0.72)
			worn_edge(Rect2(-span,-15,span*2,30),alpha)
			rubbed_arc(Vector2(span-6,0),19,0,TAU,alpha,4)
			draw_set_transform(Vector2.ZERO)
	if release>0 and release<1:
		var loose := smoothstep(0.68,1,release)
		chain(Vector2(837,1090),Vector2(837-132*loose,1375+269*loose),loose*0.78,loose*16)
		falling_dust(Vector2(1200,1170),release*1.66-0.96,261)
	draw_gate_echo()
	draw_drive_echo()
	falling_dust(GATE+Vector2(176,-365),elapsed-replied_at,70)

# Echo follows the two actual diagonals. A loose end can rattle locally,
# but only a taut chain can carry the impact to the stair or the threshold.
func draw_gate_echo() -> void:
	var age := elapsed-gate_hit
	if age>1.87:
		return
	for side in [-1,1]:
		var top := GATE+Vector2(368*side,-431)
		var foot := GATE+Vector2(-326*side,-86)
		var slack := upper_free if side>0 else lower_free
		var t := age-(0.19 if side>0 else 0.0)
		if t<=0:
			continue
		if slack:
			var level := 0.24*smoothstep(0,0.25,t)*(1-smoothstep(0.36,0.91,t))
			var end := GATE+Vector2(-141*side,-24)
			for i in 7:
				var u := (i+0.5)/7.0
				var q := foot.lerp(end,u)+Vector2.DOWN*148*u*(1-u)
				var axis := end-foot+Vector2.DOWN*148*(1-2*u)
				draw_set_transform(q,axis.angle(),Vector2(1,0.52 if i%2 else 0.21))
				rubbed_arc(Vector2.ZERO,17,0,TAU,level,3)
				draw_set_transform(Vector2.ZERO)
			continue
		for i in 20:
			var u := (i+0.5)/20.0
			var q := top.lerp(foot,u)+Vector2.DOWN*148*u*(1-u)
			var pulse := t-absf(2*u-1)*0.27
			if pulse<0 or pulse>1.03:
				continue
			var axis := (foot-top+Vector2.DOWN*148*(1-2*u)).normalized()
			var alpha := 0.65*(1-smoothstep(0.12,0.86,pulse))
			if i%2:
				charcoal_stroke(q-axis*24,q+axis*24,7,alpha)
			else:
				draw_set_transform(q,axis.angle(),Vector2(1,0.48))
				# This pulse runs across up to 40 links every frame. One cheap
				# flattened arc keeps the hit response readable without the
				# hundreds of polygon commands a rubbed_arc would expand into.
				draw_arc(Vector2.ZERO,23,0,TAU,20,ink(alpha*0.9),4.2,true)
				draw_set_transform(Vector2.ZERO)
		if not link.active:
			var tug := 0.16*sin(t*29)*exp(-t*5)
			link.draw_latch(self,side,tug,0.86*smoothstep(0,0.08,t)*(1-smoothstep(0.36,0.85,t)))
	if not lower_free:
		falling_dust(GATE-Vector2(0,124),age-0.96,194)
	if not upper_free and age>0.46:
		var u := clampf((age-0.46)/0.27,0,1)
		charcoal_stroke(GATE+Vector2(368,-431),Vector2(1568,469).lerp(Vector2(1810,345),u),
			5,0.72*(1-smoothstep(0.72,1.24,age)))

func advance_drive(dt: float) -> void:
	var loaded := aboard(CARRIER)
	if not loaded and tension==0:
		return
	if loaded and tension==0:
		loaded_at = elapsed
		flash(CARRIER,WOOD,0.52,0.65)
		after(0.17,Vector2(CARRIER.x,55),PULLEY,0.48,0.72)
	var before := tension
	tension = move_toward(tension,1.0 if loaded else 0.0,dt/0.39)
	if not loaded:
		if mesh>0:
			flash(driven_center(),IRON,0.58,0.6)
			mesh = 0
			# Only the engaged shaft can carry a cue to the brake.
			for note in delayed.duplicate():
				if note.p == BRAKE:
					delayed.erase(note)
			reactions.erase(BRAKE)
			fork.collision_layer = 2
	elif before<1 and tension==1:
		flash(driven_center(),IRON,0.61,0.71)
		after(0.23,FORK,IRON,0.57,0.85)
	elif mesh>0 and mesh<1:
		mesh = minf(1,mesh+dt/0.43)
		if mesh==1:
			flash(DRIVE,IRON,0.81,0.7,4)
			after(0.24,Vector2(CARRIER.x,55),PULLEY,0.53,0.86)
			after(0.47,BRAKE,IRON,0.62,0.89)

func driven_center() -> Vector2:
	return DRIVE+Vector2(-lerpf(146,85,smoothstep(0,1,mesh)),86*(1-smoothstep(0,1,tension)))

func drive_angle() -> float:
	if upper_free:
		return 16
	if riding and not upwards:
		return cruise*16
	var t := elapsed-slip_at
	return 1.8*sin(t*14)*exp(-t*4) if t<1.4 else 0.0

func draw_drive_echo() -> void:
	var start := driven_center()
	var strength := maxf(glow(DRIVE),glow(start))
	var spinning := riding and not upwards
	var age := elapsed-loaded_at
	var deck := reaction(CARRIER)
	if deck>0 and not spinning:
		charcoal_stroke(CARRIER-Vector2(146,0),CARRIER+Vector2(146,0),6,deck)
	var drum := reaction(Vector2(CARRIER.x,55))
	if drum>0:
		rubbed_arc(Vector2(CARRIER.x,55),54,0,TAU,drum*0.57,3)
	if age<0.97 and tension>0:
		var level := 0.58*(1-smoothstep(0.38,0.97,age))
		strength = maxf(strength,level*smoothstep(0.05,0.22,age))
	for tip in [FORK,BRAKE]:
		var value := glow(tip)
		if tip==FORK and mesh>0:
			value *= 1-smoothstep(0.08,1,mesh)
		if value>0:
			var pivot: Vector2 = tip+Vector2(-80,52)
			var tilt := mesh if tip==FORK else float(spinning or upper_free or elapsed-slip_at<0.23)
			var grip: Vector2 = tip+Vector2(0,98*tilt)
			grip_echo(pivot,grip,value)
	if spinning or (mesh>0 and mesh<1):
		strength = maxf(strength,0.69)
	if strength>0:
		gear(DRIVE,40,drive_angle(),strength*0.8,strength if spinning else 0.0)
		gear(start,38,-drive_angle()*mesh,strength*0.8,strength if spinning else 0.0)
		charcoal_stroke(DRIVE,Vector2(CARRIER.x,55),4,strength*0.46)
		if mesh<1:
			charcoal_stroke(FORK+Vector2(-80,52),start,4,strength*0.55)
	if spinning:
		var p := carrier.position+Vector2(151,0)
		draw_line(p-Vector2(146,0),p+Vector2(146,0),ink(0.56),4,true)
		var a := trolley_at(0.32)-Vector2(0,240)
		var b := LANDING-Vector2(0,240)
		charcoal_stroke(a,b,5,0.44)
		rubbed_arc(p-Vector2(0,240),23,0,TAU,0.64,3)
