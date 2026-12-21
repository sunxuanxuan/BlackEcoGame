extends "res://machinery.gd"

# Chapter 3: the flooded mine below the lift.
const bounds := Vector2(21900,31300)
const exit_point := Vector2(31100,430)
const FAN_HEARTH := Vector2(30194,430)
const hearths := [Vector2(23300,730),Vector2(24900,730),Vector2(26590,730),
	Vector2(28050,430),FAN_HEARTH,Vector2(30620,430)]
const fires := [false,false,false,false,true,false]
var drafts := [Vector2(28650,29100)]
var posts := [Vector2(22200,1050),Vector2(23200,730),Vector2(23650,730),Vector2(24800,730),
	Vector2(26460,730),Vector2(26620,730),Vector2(27930,430),Vector2(28920,430),Vector2(30800,430)]
var cables := [[Vector2(23200,318),Vector2(23650,345)],[Vector2(26460,359),Vector2(26620,303)]]

enum Device { LIFT, ORE, DRAIN, RAFT, FILL, VENT, FAN, WINCH, SEAM }
# A negative RAFT is moored, zero is released but waiting for a passenger.
const POINTS := [Vector2(22846,785),Vector2(23814,499),Vector2(25342,418),
	Vector2(26702,552),Vector2(27182,460),Vector2(28463,-215),Vector2(29460,302),
	Vector2(29912,-239),Vector2(30487,337)]
const EXITS := [22960,24660,26437,27700,27700,30098,30098,30098,30530]
const GUIDE := Vector2(23984,548)
const CRACK := Vector2(30502,139)
const LEDGE := Vector2(25170,571)
const BASIN := Rect2(25400,446,1037,285)
var encounter := preload("res://first_sight.gd").new()
const VENT_HINGE := Vector2(28520,-300)
const VENT_ANGLE := 0.30
const DUCT_Y := -336.0
const CHIMNEY := Rect2(29580,-315,440,765)
var platforms: Array[StaticBody2D] = []
var causeway: StaticBody2D
var sluice: StaticBody2D
var shutter: StaticBody2D
var shell: StaticBody2D
var progress := PackedFloat32Array()
var resonance := PackedFloat32Array()
var old_chain := 0.0
var load_count := 0
var sag := 0.0
var route_set := false
var guide_angle := 0.0
var miss := -1.0
var valve := 0.0
var fan_start := 0.0
const MOORING := Vector2(26757,630)
const DRIFT_SECONDS := 9.0
const UNHOOK_TIME := 0.34
const SHUTTER_TRAVEL := 644.0
var unhook_time := 0.0
var boarding_tug := false
var returning := false
var seam_found := false
var seam_split := false
var seam_hits := 0
const FIRST_GROWL = preload("res://audio/seam_1.wav")
const BREAK_GROWL = preload("res://audio/seam_4.wav")
var rubble_blocks: Array[StaticBody2D] = []
var ledge: StaticBody2D
var wash_ready := false
var drift_origins := PackedVector2Array()

func build(world) -> void:
	# Sample once so every piece keeps its own depth through the drawdown.
	var rng := RandomNumberGenerator.new()
	rng.seed = 25400
	for i in 88:
		var x := rng.randf_range(BASIN.position.x+30,BASIN.end.x-31)
		var depth := 0.0 if i<27 else rng.randf_range(0.1,0.91)
		drift_origins.append(Vector2(x,depth))
	world.checkpoint = Vector2(22000,1045)
	world.floor_section([Vector2(21700,1050),Vector2(22960,1050),Vector2(22960,730),
		Vector2(24120,730)])
	world.floor_section([Vector2(24660,730),Vector2(26800,730)])
	world.floor_section([Vector2(27700,430),Vector2(31500,430)])
	world.rock([Vector2(21700,1680),Vector2(31500,1680),Vector2(31500,2110),Vector2(21700,2110)]).add_to_group("shaft_bed")
	var roof := [Vector2(21700,-770),Vector2(31500,-770),Vector2(31500,-73),Vector2(30670,-46),
		Vector2(30200,-72),Vector2(30040,-335),Vector2(29590,-372),Vector2(29160,-438),
		Vector2(28590,-456),Vector2(28340,-372),Vector2(28000,-138),Vector2(27590,-30),Vector2(27000,154),
		Vector2(25400,111),Vector2(24650,220),Vector2(23970,130),Vector2(23200,203),
		Vector2(22600,214),Vector2(21700,421)]
	world.rock(roof)
	world.dress(roof.slice(2),true)
	slab(Vector2(21810,420),Vector2(21810,1050),40)
	slab(Vector2(31300,-100),Vector2(31300,430),32)
	platforms.append(slab(Vector2(22600,1050),Vector2(22960,1050),28))
	platforms.append(slab(Vector2(26796,730),Vector2(27120,730),24))
	causeway = slab(Vector2(24112,730),Vector2(24668,730),100)
	sluice = slab(Vector2(25400,131),Vector2(25400,731),36)
	shutter = slab(Vector2(30098,-315),Vector2(30098,430),41)
	shell = slab(Vector2(30530,-75),Vector2(30530,430),44)
	# After the sealed seam gives way, its debris becomes a mound in the path.
	for step in [Vector3(30602,30643,405),Vector3(30643,30697,361),
			Vector3(30697,30757,386),Vector3(30757,30800,410)]:
		rubble_blocks.append(slab(Vector2(step.x,step.z),Vector2(step.y,step.z),431-step.z))
	ledge = slab(LEDGE,Vector2(25380,571),18,4)
	ledge.get_child(0).one_way_collision = true
	world.miner.collision_mask |= 4
	progress.resize(POINTS.size())
	resonance.resize(POINTS.size())

func _ready() -> void:
	z_index = -1

# Pick up the downward motion on the other side of the blackout. This runs
# once on entry, never on a checkpoint restore or a mid-level preview.
const DOCK_TIME := 0.86
const LANDING := Vector2(22000,1050)
var cage_offset := 0.0

func arrive() -> void:
	mine.transitioning = true
	miner.set_physics_process(false)
	toss.set_process_unhandled_input(false)
	var mesh = preload("res://lift_mesh.gd").new()
	mesh.name = "cage_front"
	mesh.haulage = self
	mesh.z_index = 2
	add_child(mesh)
	land(0.0)
	var ride := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	ride.tween_method(land,0.0,DOCK_TIME,DOCK_TIME)
	ride.tween_callback(func():
		toss.sound(IRON,LANDING,-13,0.69)
		mine.transitioning = false
		miner.set_physics_process(true)
		toss.set_process_unhandled_input(true))
	ride.tween_interval(0.6)
	ride.tween_callback(mesh.queue_free)

func land(t: float) -> void:
	cage_offset = -164.0*pow(1.0-t/DOCK_TIME,2)
	miner.position = LANDING + Vector2.DOWN*cage_offset
	mine.camera.position = miner.position + Vector2(205,-121)
	queue_redraw()

func draw_cage_front(ci: CanvasItem) -> void:
	var closure := 1.0-smoothstep(0,0.56,elapsed)
	for side in [-1,1]:
		cage_mesh_side(ci,side,LANDING+Vector2(131*side,cage_offset),0.56,closure)

func restore(at: Vector2) -> void:
	progress.fill(-1)
	resonance.fill(0)
	signals_in_air.clear()
	delayed.clear()
	pulses.clear()
	focus = 0
	rise = 0
	for i in POINTS.size():
		if at.x>EXITS[i]:
			progress[i] = 1
	load_count = 2 if done(Device.LIFT) else 0
	sag = load_count*20
	route_set = done(Device.ORE)
	guide_angle = float(route_set)
	miss = -1
	valve = 1.0 if done(Device.RAFT) else 0.0
	unhook_time = 0
	boarding_tug = false
	if done(Device.RAFT) and not done(Device.FILL):
		progress[Device.FILL] = 0
	fan_start = elapsed
	returning = false
	seam_found = done(Device.SEAM)
	seam_split = seam_found
	seam_hits = 3 if seam_found else 0
	wash_ready = false
	old_chain = progress[Device.ORE]
	platforms[0].position = Vector2(22600,1050-320*u(Device.LIFT))
	platforms[1].position = Vector2(26796+584*u(Device.RAFT),730-300*u(Device.FILL))
	sync_barriers()

func sync_barriers() -> void:
	causeway.collision_layer = 1 if done(Device.ORE) else 0
	sluice.collision_layer = 0 if done(Device.DRAIN) else 1
	shutter.position.y = -315-SHUTTER_TRAVEL*u(Device.WINCH)
	shutter.collision_layer = 0 if done(Device.WINCH) else 1
	var clear := progress[Device.SEAM]>=PATH_CLEAR
	# Keep the original passage timing. Once the foot crumbles, only the miner
	# is still held back; the missing face no longer clips light or echoes.
	shell.collision_layer = 0 if clear else (4 if progress[Device.SEAM]>=FOOT_GONE else 1)
	for body in rubble_blocks:
		body.collision_layer = 1 if clear else 0
	drafts[0] = Vector2(40000,40000) if done(Device.VENT) else Vector2(28650,29100)

func done(i: int) -> bool:
	return progress[i]>=1

func u(i: int) -> float:
	return smoothstep(0,1,progress[i])

func stone_force(p: Vector2) -> Vector2:
	if CHIMNEY.has_point(p) and done(Device.FAN) and done(Device.VENT):
		return Vector2(340,-2580)
	return Vector2.ZERO

func basket() -> Vector2:
	return POINTS[Device.LIFT]+Vector2.DOWN*(sag+310*u(Device.LIFT))

func listen(wave: Dictionary) -> void:
	pulses.append({"wave":wave,"start":elapsed})
	for i in POINTS.size():
		if i!=Device.SEAM and not done(i):
			var target: Vector2 = basket() if i==Device.LIFT else POINTS[i]
			listen_at(wave,target,func(): resonance[i] = maxf(resonance[i],1.7))

func respond(i: int,at: Vector2,clip: AudioStream) -> void:
	resonance[i] = 1.9
	flash(at,clip,0.91,0.84,4 if clip==WOOD else 0)

func start_device(i: int,clip: AudioStream) -> void:
	progress[i] = 0
	respond(i,POINTS[i],clip)
	if i==Device.DRAIN:
		wash_ready = true
		after(0.12,Vector2(25392,694),WATER,0.82,0.73)

func contact(a: Vector2,b: Vector2,hit: Dictionary) -> bool:
	var body = hit.get("collider")
	var pocket := basket()
	if load_count<2 and absf(b.x-pocket.x)<87:
		# Clear the rim and fall into the basket. A blow from underneath
		# moves the links but can't add weight.
		if a.y<=pocket.y and b.y>=pocket.y and b.y>a.y:
			load_count += 1
			respond(Device.LIFT,b,GRIT)
			after(0.28,Vector2(22674,425),PULLEY,0.71)
			if load_count==2:
				progress[Device.LIFT] = 0
			return true
		if b.y>pocket.y+4 and b.y<pocket.y+79:
			respond(Device.LIFT,b,IRON)
			return true
	if progress[Device.ORE]<0 and miss<0:
		if near_segment(GUIDE,a,b,51) or near_segment(GUIDE+Vector2(34,-39),a,b,29):
			# The backstop takes force on its exposed (right) face only.
			if b.x<a.x:
				route_set = true
			flash(GUIDE,IRON,1.0,0.86)
			after(0.25,GUIDE+Vector2(86,21),WOOD,0.7)
			return true
		if near_segment(POINTS[Device.ORE],a,b,58):
			if route_set:
				start_device(Device.ORE,BREAK)
			else:
				miss = 0
				respond(Device.ORE,b,WOOD)
			return true
	if Geometry2D.segment_intersects_segment(a,b,LEDGE,LEDGE+Vector2(210,0))!=null:
		flash(b,WOOD,0.72,0.88,5)
		return true
	if progress[Device.DRAIN]<0 and near_segment(POINTS[Device.DRAIN],a,b,57):
		start_device(Device.DRAIN,PULLEY)
		return true
	if can_unhook() and near_segment(POINTS[Device.RAFT],a,b,53):
		start_device(Device.RAFT,IRON)
		unhook_time = UNHOOK_TIME
		after(UNHOOK_TIME,platforms[1].position+Vector2(41,0),WATER,0.64)
		return true
	for i in [Device.VENT,Device.FAN]:
		if progress[i]<0 and near_segment(POINTS[i],a,b,62):
			if i==Device.FAN and not done(Device.VENT):
				# The open bypass takes the pressure: the fan turns over once but
				# cannot hold a draft strong enough to lift a stone.
				respond(Device.FAN,b,IRON)
				after(0.28,POINTS[Device.VENT],WOOD,0.8)
				return true
			start_device(i,IRON)
			if i==Device.FAN:
				fan_start = elapsed
			toss.sound(mine.workings.WIND,b,-14,1.2)
			return true
	# A glancing hit rattles the chain but only the retaining end releases it.
	if progress[Device.VENT]<0:
		var tip := vent_tip()
		if near_segment(b,POINTS[Device.VENT],tip,12) or near_segment(b,VENT_HINGE,tip,16):
			respond(Device.VENT,b,IRON)
			return true
	if progress[Device.WINCH]<0 and near_segment(POINTS[Device.WINCH],a,b,83):
		if done(Device.FAN) and done(Device.VENT) and b.y<a.y:
			start_device(Device.WINCH,PULLEY)
		else:
			respond(Device.WINCH,b,IRON)
		return true
	if body==shell and progress[Device.SEAM]<0:
		var strike: Vector2 = b+hit.normal*2
		# Leave the two middle strikes clear for the hollow sound.
		if seam_hits == 0 or seam_found:
			var rear_x := minf(miner.position.x-395,mine.camera.get_screen_center_position().x-550)
			var rear := Vector2(rear_x,miner.position.y-95)
			var clip := BREAK_GROWL if seam_found else FIRST_GROWL
			var voice: AudioStreamPlayer2D = toss.sound(clip,rear,-4.05 if seam_found else -9.0,1.0)
			voice.panning_strength = 2.05
		# The first blows sound like solid rock. Only after a few attempts does
		# the answer come back hollow and the split become visible.
		if seam_found:
			seam_split = true
			progress[Device.SEAM] = 0
			respond(Device.SEAM,strike,BREAK)
			after(0.18,POINTS[Device.SEAM],GRIT,0.56,0.84,5)
			for j in [0,1,4,20]:
				var rock: Vector4 = SHARDS[j]
				var impact := impact_time(j)
				var at := shard_pose(j,impact)
				after(impact,Vector2(at.x,rock.y-5),GRIT,0.42+rock.z*0.006,1.2-rock.z*0.007,4)
		else:
			seam_hits += 1
			toss.strike(strike,hit.normal,"wall",0.82,true)
			if seam_hits>=3:
				seam_found = true
				after(0.28,CRACK,DEEP,0.96,0.79,4)
				after(0.46,POINTS[Device.SEAM],GRIT,0.58,0.76,2)
			else:
				after(0.21,b,GRIT,0.37,1.06,2)
		return true
	if body==shutter or body==sluice:
		respond(Device.WINCH if body==shutter else Device.DRAIN,b+hit.normal*1.5,IRON)
		if body==shutter:
			after(0.38,Vector2(29800,426),IRON,0.82)
		return true
	if body in platforms:
		respond(Device.LIFT if body==platforms[0] else Device.RAFT,b+hit.normal*1.5,WOOD)
		if body==platforms[0] and load_count<2:
			after(0.23,basket(),IRON,0.65)
		if body==platforms[1] and can_unhook():
			after(0.2,MOORING,IRON,0.6)
		if body==platforms[1] and done(Device.RAFT) and not done(Device.FILL):
			after(0.38,POINTS[Device.FILL],WATER,0.88)
		return true
	if hit and not done(Device.FAN) and absf(b.x-29800)<212 and b.y>=421:
		flash(b,IRON,0.84,0.63)
		after(0.34,POINTS[Device.FAN],WHEEL,0.84)
		return true
	if body==causeway:
		flash(b+hit.normal*1.5,GRIT,0.76,1.15,9)
		return true
	if (b.x>26800 and b.x<27700 and b.y>=platforms[1].position.y) or (not done(Device.DRAIN) and b.x>=25400 and b.x<=BASIN.end.x and b.y>=basin_surface()):
		flash(b,WATER,0.84,0.95,5)
		return true
	return false

func can_unhook() -> bool:
	return done(Device.DRAIN) and progress[Device.RAFT]<0

func indicated_key(pointer: Vector2) -> Vector2:
	var targets := []
	if can_unhook():
		targets.append(POINTS[Device.RAFT])
	if not route_set:
		targets.append(GUIDE)
	if seam_found and progress[Device.SEAM]<0:
		targets.append(POINTS[Device.SEAM] if seam_split else CRACK)
	for i in [Device.ORE,Device.DRAIN,Device.VENT,Device.FAN]:
		if progress[i]<0:
			targets.append(POINTS[i])
	for target in targets:
		if pointer.distance_to(target)<58:
			return target
	return Vector2.ZERO

func aboard(platform: StaticBody2D) -> bool:
	var delta: Vector2 = miner.position-platform.position
	return absf(delta.y)<6 and delta.x>8 and delta.x<(354 if platform==platforms[0] else 318) and miner.is_on_floor()

func transport(platform: StaticBody2D,pos: Vector2) -> void:
	if platform.position==pos:
		return
	if aboard(platform):
		miner.position += pos-platform.position
	platform.position = pos

func advance(dt: float) -> void:
	super.advance(dt)
	rise = 104*smoothstep(22000,22500,miner.position.x)*(1-u(Device.LIFT))
	# Frame the high bypass and the fan together, including the delayed reply.
	var shaft_view := 195*smoothstep(29200,29590,miner.position.x)*(1-smoothstep(29980,30200,miner.position.x))
	var vent_view := 245*smoothstep(27950,28250,miner.position.x)*(1-smoothstep(29200,29590,miner.position.x))
	rise += maxf(shaft_view,vent_view)
	sag = move_toward(sag,20*load_count,dt*65)
	guide_angle = move_toward(guide_angle,float(route_set),dt*2.8)
	valve = move_toward(valve,1.0 if done(Device.RAFT) else 0.0,dt*2.8)
	# The first step pulls the chain taut. Only a direct blow releases it.
	if can_unhook() and not boarding_tug and aboard(platforms[1]):
		boarding_tug = true
		flash(platforms[1].position+Vector2(41,-38),WOOD,0.56)
		after(0.19,MOORING,IRON,0.65)
	unhook_time = maxf(0,unhook_time-dt)
	if miss>=0:
		miss += dt
		if miss-dt<1.35 and miss>=1.35:
			flash(Vector2(24044,718),GRIT,1.0,0.65,13)
			after(0.49,POINTS[Device.ORE],WHEEL,0.71,0.71)
		if miss>2.1:
			miss = -1
	if done(Device.RAFT) and progress[Device.FILL]<0:
		start_device(Device.FILL,WATER)
	# Before the leak is closed, frame the vent and the fan together so the
	# escaping draft shows where the pressure is going.
	var look_x: float = miner.position.x+205.0*miner.turn
	var wind_center := clampf(29120.0,miner.position.x-600,miner.position.x+600)
	if not done(Device.VENT) and miner.position.x>28200 and miner.position.x<30000:
		focus = move_toward(focus,wind_center-look_x,dt*420)
	else:
		focus = move_toward(focus,0,dt*300)
	# A jump back to the near bank must never strand the only raft.
	if progress[Device.RAFT]>0 and progress[Device.FILL]<0 and miner.is_on_floor() and miner.position.x<=26800:
		returning = true
	if returning:
		progress[Device.RAFT] = maxf(0,progress[Device.RAFT]-dt/2.4)
		if progress[Device.RAFT]==0:
			returning = false
			progress[Device.RAFT] = -1
			boarding_tug = false
			flash(platforms[1].position,WATER,0.75)
	for i in POINTS.size():
		if returning and i==Device.RAFT:
			continue
		resonance[i] = maxf(0,resonance[i]-dt)
		if progress[i]<0 or done(i):
			continue
		# An early release arms the ride. It never leaves without its passenger.
		if progress[i]==0:
			if i==Device.LIFT and not aboard(platforms[0]):
				continue
			if i==Device.RAFT and (unhook_time>0 or not aboard(platforms[1])):
				continue
			if i==Device.FILL and (not done(Device.RAFT) or not aboard(platforms[1])):
				continue
			if i in [Device.LIFT,Device.WINCH,Device.DRAIN]:
				flash(POINTS[i],PULLEY,0.8,0.74)
		var duration: float = [2.25,3.35,1.8,DRIFT_SECONDS,2.05,0.6,0.6,1.2,COLLAPSE_TIME][i]
		var previous: float = progress[i]
		progress[i] = minf(1,progress[i]+dt/duration)
		if i==Device.SEAM:
			for threshold in [FOOT_GONE,PATH_CLEAR]:
				if previous<threshold and progress[i]>=threshold:
					sync_barriers()
		if i==Device.WINCH:
			# The same moving bottom edge clips torch rays, stones and the miner.
			shutter.position.y = -315-SHUTTER_TRAVEL*u(i)
		if done(i):
			sync_barriers()
			if i==Device.SEAM:
				continue # The last chips settle quietly, without a metal strike.
			if i==Device.RAFT:
				after(0.41,POINTS[Device.FILL],WATER,0.92)
			var at: Vector2 = Vector2(27645,730) if i==Device.RAFT else POINTS[i]
			flash(at,WATER if i in [Device.RAFT,Device.FILL,Device.DRAIN] else IRON,0.84,0.74)
	if wash_ready:
		var g := progress[Device.DRAIN]
		if g>=0.42:
			wash_ready = false
		elif miner.is_on_floor() and miner.position.y>650 and miner.position.x>24680 and miner.position.x<25390 and flood_front(g)<=miner.position.x+14:
			wash_ready = false
			miner.get_washed()
	var chain := progress[Device.ORE]
	if chain>0:
		for beat in [0.13,0.25,0.39,0.54,0.71,0.87]:
			if old_chain<beat and chain>=beat:
				if beat<0.39:
					flash(boulder(),GRIT,0.54,0.75,6)
				elif beat==0.39:
					flash(Vector2(24130,558),BREAK,1.13,0.84,22)
				elif beat==0.54:
					flash(Vector2(24267,452),IRON,1.05,0.55)
				else:
					flash(ore_position(0 if beat<0.8 else 13,beat),GRIT,1.0,0.61,27)
		old_chain = chain
	transport(platforms[0],Vector2(22600,1050-320*u(Device.LIFT)))
	transport(platforms[1],Vector2(26796+584*u(Device.RAFT),730-300*u(Device.FILL)))
	if platforms[0].position.y<915 and miner.position.y>platforms[0].position.y+120 and miner.position.x<22960:
		mine.reset()
		return
	if 24120<miner.position.x and miner.position.x<24660 and miner.position.y>960:
		mine.reset()
		return
	if miner.position.x>26808 and miner.position.x<27695 and miner.position.y>775-300*u(Device.FILL):
		mine.reset()

func boulder() -> Vector2:
	var f := clampf(progress[Device.ORE]/0.39,0,1)
	return Vector2(23751,443).lerp(Vector2(24128,553),f*f)

# A sound describes the struck assembly. Grain, rivets and laminations are
# sampled separately from the torch, and never become targets of their own.
func tone(p: Vector2) -> float:
	return maxf(light(p)*0.22,glow(p)*0.75)

func strength(i: int) -> float:
	var motion := 0.0
	if progress[i]>0 and not done(i):
		motion = 0.78
		if i==Device.RAFT and not returning:
			motion = lerpf(0.78,0.31,smoothstep(0,0.14,progress[i])*(1-smoothstep(0.86,1,progress[i])))
	return maxf(motion,maxf(tone(POINTS[i]),0.74*smoothstep(0,1,resonance[i])))

func _draw() -> void:
	if visible_at(LANDING):
		var base := LANDING + Vector2.DOWN*cage_offset
		var a := maxf(tone(base-Vector2(0,128)),0.52*(1-smoothstep(1.1,3.4,elapsed)))
		chain(LANDING-Vector2(0,684),base-Vector2(0,256),a*0.65,cage_offset/17)
		cage(base,a,0.0,false)
	if visible_at(platforms[0].position):
		draw_hoist()
	if visible_at(Vector2(24150,730)):
		draw_ore()
	if visible_at(POINTS[Device.DRAIN]) or visible_at(BASIN.end):
		draw_drain()
	if visible_at(Vector2(27250,650)):
		draw_river()
	if visible_at(Vector2(28990,210)):
		draw_vent()
	if visible_at(Vector2(29790,220)):
		draw_fan()
	if visible_at(POINTS[Device.SEAM]):
		draw_wall()
	draw_signals()

func hull(vertices: PackedVector2Array,a: float) -> void:
	draw_colored_polygon(vertices,Color.BLACK)
	if a>0.005:
		vertices.append(vertices[0])
		draw_polyline(vertices,ink(a),3,true)

func chunk(p: Vector2,r: float,angle: float,a: float,seed: int) -> void:
	var edge := PackedVector2Array()
	for k in 9:
		edge.append(p+Vector2.from_angle(angle+k*TAU/9)*r*(0.89+0.13*sin(k*3.7+seed)))
	hull(edge,a)
	var lit := light(p)
	if lit>0.01 and r>12:
		charcoal_stroke(edge[5],edge[8],r*0.1,lit*0.28)
		charcoal_stroke(edge[3],p,r*0.08,lit*0.21)

func draw_hoist() -> void:
	var floor_at := platforms[0].position
	var top := Vector2(22674,425)
	var weight := basket()
	var drive := Vector2(weight.x,425)
	var a := maxf(strength(Device.LIFT),segment_echo(floor_at,floor_at+Vector2(360,0))*0.6)
	var run := u(Device.LIFT)*320
	var rail := maxf(a*0.52,tone(top))
	timber(top+Vector2(-66,-42),drive+Vector2(88,-42),23,rail)
	for s in [-1,1]:
		var post := Vector2(22780+169*s,391)
		timber(post,post+Vector2(0,665),22,rail*0.68)
		timber(post+Vector2(0,87),post-Vector2(s*77,0),14,rail*0.8)
	chain(top,drive,a*0.77,run/17)
	chain(top,floor_at+Vector2(74,-86),a*0.8,-run/17)
	chain(drive,weight-Vector2(0,89),a*0.8,(sag+run)/17)
	for axle in [top,drive]:
		gear(axle,33,run/33,maxf(tone(axle),a),a*0.65)
	var link := floor_at+Vector2(74,-86)
	for dx in [10,154]:
		timber(link,floor_at+Vector2(dx,0),7,a*0.76)
	timber(floor_at+Vector2(0,13),floor_at+Vector2(360,13),25,maxf(a,light(floor_at)*0.26))
	for k in 4:
		var band := floor_at+Vector2(27+k*99,14)
		iron_strap(band,Vector2.DOWN,24,10,light(band))
	var glow_basket := maxf(a,tone(weight))
	if load_count<2:
		var t := fposmod(elapsed*0.63,1.0)
		var drip := weight+Vector2(-31+load_count*62,-147*(1-t*t))
		draw_line(drip,drip+Vector2(0,11*t),ink(glow_basket*sin(t*PI)),3,true)
	for s in [-1,1]:
		draw_line(weight-Vector2(0,91),weight+Vector2(s*80,0),ink(glow_basket*0.74),4,true)
	hull([weight+Vector2(-88,0),weight+Vector2(-63,74),weight+Vector2(61,74),weight+Vector2(88,0)],glow_basket)
	for j in load_count:
		chunk(weight+Vector2(-34+66*j,22),31,0.35*j,maxf(a*0.77,light(weight)*0.42),j)
	timber(weight+Vector2(-91,1),weight+Vector2(91,1),10,glow_basket)
	for i in [-1,1]:
		timber(weight+Vector2(i*58,4),weight+Vector2(i*42,74),7,glow_basket*0.45)

func draw_ore() -> void:
	var f := progress[Device.ORE]
	var a := strength(Device.ORE)
	var moving := f>0 and f<1 or miss>=0
	if moving:
		a = maxf(a,0.69)
	var start := Vector2(23628,457)
	var end := Vector2(23958,552)
	var ramp := maxf(a,segment_echo(start,end)*0.7)
	timber(start,end,16,ramp)
	timber(start+Vector2(37,11),start+Vector2(37,274),19,ramp*0.46)
	timber(start+Vector2(37,113),start+Vector2(138,37),12,ramp*0.58)
	var deflection := 0.11*glow(GUIDE)*sin(elapsed*22)*(1-guide_angle)
	var blade := GUIDE+Vector2.from_angle(lerpf(1.41,0.28,guide_angle)+deflection)*128
	var active := maxf(tone(GUIDE),maxf(0.59*glow(blade),0.65 if moving else 0.0))
	timber(GUIDE,blade,16,active)
	var paddle := GUIDE+Vector2(34,-39).rotated(guide_angle*1.58+deflection)
	timber(GUIDE,paddle,12,active)
	gear(GUIDE,23,guide_angle*1.8,active)
	if f<0.39:
		var ball := boulder()
		if miss>=0:
			var t := clampf(miss,0,1)
			ball = Vector2(23751,443)+Vector2(214,62)*t*t
			if miss>1:
				var off := minf(miss-1,0.35)
				ball += Vector2(off*224,off*140+off*off*1100)
			if miss>=1.35:
				ball = Vector2(23628,405).lerp(Vector2(23751,443),smoothstep(1.43,2.1,miss))
		chunk(ball,49,(ball.x-23751)/49,maxf(a,tone(ball)),21)
		if f<0:
			var stop: Vector2 = POINTS[Device.ORE]
			timber(stop+Vector2(0,15),stop+Vector2(-5,-52).rotated(1.74 if miss>=0 and miss<1.62 else 0.0),15,a)
			gear(stop,14,0,a)
	if f<0.39:
		timber(Vector2(24136,390),Vector2(24102,730),18,maxf(tone(Vector2(24118,560)),ramp*0.72))
	var tilt := bucket_angle(f)
	var bucket := maxf(a*0.89,tone(PIVOT))
	chain(PIVOT-Vector2(0,276),PIVOT,bucket*0.46)
	var rim := PackedVector2Array()
	for v in BUCKET:
		rim.append(PIVOT+v.rotated(tilt))
	draw_colored_polygon(rim,Color.BLACK)
	# The far edge of the mouth is behind the cargo. Only three sides are solid.
	timber(rim[0],rim[3],6,bucket*0.36)
	for j in LOAD.size():
		var age := f-spill_time(j)
		var pos := ore_position(j,f)
		var travel := clampf(age/flight_time(j),0,1)
		var roll := smoothstep(-0.10,0.0,age)
		var angle := j*1.7+bucket_angle(minf(f,spill_time(j)))+roll+travel*(2.6+sin(j))
		var alpha := maxf(tone(pos),bucket*(0.42+0.48*roll))
		chunk(pos,LOAD[j].z,angle,alpha,j)
	for k in 3:
		timber(rim[k],rim[k+1],9,bucket)
	for k in [0,3]:
		draw_circle(rim[k],6,ink(bucket))
	gear(PIVOT,32,tilt,bucket,0.55 if moving else 0.0)

const PIVOT := Vector2(24270,440)
const BUCKET := [Vector2(-141,-68),Vector2(-99,63),Vector2(93,63),Vector2(137,-68)]
# Local centres and radii, ordered from the leading corner to the back.
const LOAD := [
	Vector3(99,-44,20),Vector3(91,-6,13),Vector3(67,34,22),
	Vector3(64,-47,16),Vector3(53,-5,23),Vector3(29,43,14),
	Vector3(27,-43,19),Vector3(13,2,12),Vector3(-10,35,22),
	Vector3(-13,-44,18),Vector3(-16,-8,14),Vector3(-52,-4,21),
	Vector3(-50,41,16),Vector3(-56,-44,22),Vector3(-81,45,12),
	Vector3(-89,-48,16),Vector3(-91,7,15),Vector3(-107,-24,12)]

func bucket_angle(f: float) -> float:
	return 2.68*smoothstep(0.39,0.76,f)

func spill_time(j: int) -> float:
	return 0.562+j*0.015+0.004*sin(j*3.7)

func flight_time(j: int) -> float:
	return 0.148-0.037*smoothstep(0,9,j)

func ore_position(j: int,f: float) -> Vector2:
	var stone: Vector3 = LOAD[j]
	var release := spill_time(j)
	var age := f-release
	# Roll in bucket space until the entire stone clears the moving lip.
	var mouth := Vector2(78+17*sin(j*1.9),-68-1.36*stone.z)
	if age<0:
		var slide := clampf(1+age/(0.089+0.005*j),0,1)
		var local := Vector2(stone.x,stone.y).lerp(mouth,slide*slide)
		return PIVOT+local.rotated(bucket_angle(f))
	# Detach once. The bucket cannot drag a free stone around its pivot.
	var origin := PIVOT+mouth.rotated(bucket_angle(release))
	var offset := stone.z
	for k in j:
		offset += 2*LOAD[k].z
	var landing := Vector2(24660-offset*540.0/614.0,730+stone.z*(0.77+0.13*sin(j*2.1)))
	var t := clampf(age/flight_time(j),0,1)
	var p := origin.lerp(landing,t)
	p.y -= 0.5*1540*pow(3.35*flight_time(j),2)*t*(1-t)
	var hop := clampf((age-flight_time(j))/0.054,0,1)
	p.y -= (6+3*cos(j))*4*hop*(1-hop)
	return p

func waterline(start: float,end: float,y: float,a: float,direction: float) -> void:
	var span := end-start
	var steps := 76
	var last := Vector2(start,y)
	for k in range(1,steps+1):
		var t := k/float(steps)
		var xk := start+span*t
		var crest := sin(xk*0.047-elapsed*3.1*direction)*3.0+sin(xk*0.113+elapsed*5.3)*1.5+sin(xk*0.019+elapsed*1.7)*1.3
		var at := Vector2(xk,y+crest)
		draw_line(last,at,ink(maxf(a,light(at)*0.65)),2.5,true)
		if k>1 and sin(k*0.77+elapsed*2.1*direction)>0.86:
			draw_line(at+Vector2(-2,1),at+Vector2(7+6*absf(sin(k*1.7)),1.5*sin(k*0.7)),ink(minf(1.0,a+light(at)*0.4+0.08)),1.6,true)
		last = at
	# Broken ripples below the surface keep the current readable without a solid sheet.
	for j in 3:
		var last_low := Vector2(start,y+13+j*12)
		for k in range(1,55):
			var xl := start+span*k/54.0
			var at := Vector2(xl,y+13+j*12+sin(xl*0.052-elapsed*(2.5-j*0.55)*direction+j)*2.4+sin(xl*0.139+elapsed*4.8+j)*1.2)
			if sin(k*0.47-j+elapsed*direction)>0.02:
				draw_line(last_low,at,ink(maxf(a,light(at)*0.52)*(0.52-j*0.1)),1.7-j*0.22,true)
			last_low = at
	# Glints are short, uneven charcoal strokes and fade in and out separately.
	for i in 16:
		var u := fposmod(i*0.173+elapsed*0.028*direction,1.0)
		var xs := start+span*u
		var gy := y+5.0+sin(xs*0.047-elapsed*3.1*direction)*2.6+sin(i*2.1+elapsed*0.9)*5.5
		var w := 8.0+17.0*absf(sin(i*1.93+elapsed*0.33))
		draw_line(Vector2(xs,gy),Vector2(minf(end,xs+w),gy+sin(i)*1.2),ink(a*0.62+light(Vector2(xs,gy))*0.28),1.5,true)
	for i in 10:
		var u := fposmod(i*0.213+elapsed*0.016*direction,1.0)
		var xf := start+span*u
		var gy := y+25.0+7.0*sin(i*2.17+elapsed*0.61)
		var w := 10.0+12.0*absf(sin(i*1.37+elapsed*0.41))
		draw_line(Vector2(xf,gy),Vector2(minf(end,xf+w),gy),ink(a*0.31+light(Vector2(xf,gy))*0.22),1.2,true)
	water_depth(start,end,y,a,direction)
	water_flotsam(start,end,y,a,direction)

func water_depth(start: float,end: float,y: float,a: float,direction: float) -> void:
	var span := end-start
	# Sunken stones and half-buried boards remain visible through the ripples.
	for i in 5:
		var cx := start+span*(0.16+0.17*i)
		var cy := y+34.0+18.0*absf(sin(i*1.7+0.6))
		var r := 8.0+3.5*sin(i*2.1+0.3)
		var pts := PackedVector2Array()
		for k in 7:
			pts.append(Vector2(cx,cy)+Vector2.from_angle(k*TAU/7+i*0.6)*r*(0.75+0.22*sin(k*2.9+i)))
		pts.append(pts[0])
		draw_polyline(pts,ink(maxf(a*0.26,light(Vector2(cx,cy))*0.18)),1.8,true)
	for i in 3:
		var cx2 := start+span*(0.12+0.22*i)
		var cy2 := y+54.0+5.0*sin(i*2.3)
		var d := Vector2(25.0+9.0*sin(i*1.7),7.0).rotated(-0.16+0.05*sin(i))
		draw_line(Vector2(cx2,cy2),Vector2(cx2,cy2)+d,ink(maxf(a*0.23,light(Vector2(cx2,cy2))*0.15)),4.0,true)
		draw_line(Vector2(cx2,cy2)+d*0.2+Vector2(0,2),Vector2(cx2,cy2)+d*0.8+Vector2(0,2.2),ink(a*0.17),1.2,true)
	for i in 13:
		var u := fposmod(i*0.131+elapsed*(0.035+0.01*sin(i*1.9))*direction,1.0)
		var bx := start+span*(0.04+0.92*u)
		var by := y+19.0+24.0*absf(sin(i*1.67+elapsed*0.6))
		var rr := 0.9+0.65*absf(sin(i*2.31+elapsed*0.9))
		draw_circle(Vector2(bx,by),rr,ink(maxf(a*0.36,0.09)),true,-1,true)

func water_flotsam(start: float,end: float,y: float,a: float,direction: float) -> void:
	var span := end-start
	var dir := signf(direction)
	if dir==0.0:
		dir = 1.0
	for i in 10:
		var speed := 0.032+0.032*absf(sin(i*2.17+0.4))
		var u := fposmod(i*0.173+elapsed*speed*dir,1.0)
		var px := start+span*(0.05+0.9*u)
		var py := y-3.0+2.0*sin(elapsed*2.8+i*1.7)
		if i%3==0:
			var ln := 13.0+10.0*absf(sin(i*1.7+0.2))
			var tilt := 0.17*sin(elapsed*1.7+i*1.3)*dir
			var p0 := Vector2(px,py)
			var p1 := p0+Vector2(ln*dir,0).rotated(tilt)
			draw_line(p0,p1,ink(maxf(0.28,a*0.85)),3.1,true)
			draw_line(p0.lerp(p1,0.26)+Vector2(0,2),p0.lerp(p1,0.73)+Vector2(0,2.1),ink(maxf(0.16,a*0.52)),1.4,true)
		elif i%3==1:
			var r := 3.2+1.4*sin(i*2.3)
			var pts := PackedVector2Array()
			for k in 5:
				pts.append(Vector2(px,py)+Vector2.from_angle(k*TAU/5+elapsed*0.21*dir+i)*r*(0.8+0.23*sin(k*2.2+i)))
			hull(pts,maxf(0.3,a*0.62))
		else:
			var pts2 := PackedVector2Array([Vector2(px-4,py+1),Vector2(px,py-2.5),Vector2(px+6,py),Vector2(px+1,py+2.5)])
			draw_colored_polygon(pts2,Color.BLACK)
			pts2.append(pts2[0])
			draw_polyline(pts2,ink(maxf(0.28,a*0.72)),1.7,true)

# The reservoir, the travelling crest and the miner all use the gate clock.
# The downstream river has its own persistent waterline.
const BED := 730.0
const BANK := 24660.0

func basin_surface() -> float:
	return lerpf(BASIN.position.y,BED,smoothstep(0.06,0.86,progress[Device.DRAIN]))

func flood_front(g: float) -> float:
	return maxf(BANK,BASIN.position.x-2030*maxf(0,g-0.038))

func pool_y(x: float,g: float) -> float:
	var level := basin_surface()
	var depth := BED-level
	var swell := sin(x*0.045+elapsed*1.4)*2.2+sin(x*0.097-elapsed*2.3)*1.3
	# As the pool empties the depression must flatten, not expose a dry
	# ledge at the outlet while water is still running on either side.
	var drawdown := minf(49.0,depth*0.38)*smoothstep(0.04,0.34,g)
	return minf(BED,level+drawdown*exp((BASIN.position.x-x)/95)+swell*smoothstep(0,30,depth))

func stream_height(x: float,g: float) -> float:
	var distance := BASIN.position.x-x
	var behind := x-flood_front(g)
	# Until the raised boards clear the pool, the gap limits the jet.
	var mouth := BED-pool_y(BASIN.position.x,g)
	var head := minf(BED-sluice_bottom().y,mouth)
	var jet := head*exp(-distance/162.0)
	var surge := 91*smoothstep(0.04,0.18,g)*(1-smoothstep(0.24,0.83,g-distance/3100))
	var crest := 1+0.48*exp(-pow((behind-34)/41,2))
	var depth := lerpf(jet,maxf(jet,surge*crest),smoothstep(0,95,distance))
	var chop := sin(x*0.046+elapsed*11)*3.6+sin(x*0.11+elapsed*17)*2.3
	var flow := maxf(0,depth+chop*smoothstep(0,30,depth))*smoothstep(0,26,behind)*(1-smoothstep(0.87,1,g))
	# Match the pool's first segment at the lip, then curve into the jet.
	# Any remaining height difference lies inside the width of the boards.
	if distance<84:
		var run := BASIN.size.x/72.0
		var slope := (pool_y(BASIN.position.x+run,g)-(BED-mouth))/run
		var tangent := maxf(0.0,head+slope*distance)
		tangent += (mouth-head)*(1.0-smoothstep(0,20,distance))
		flow = lerpf(tangent,flow,smoothstep(0,84,distance))
	return flow

func water_y(x: float,g: float) -> float:
	return pool_y(x,g) if x>=BASIN.position.x else BED-stream_height(x,g)

# Clip the paint and draw the moving waterline from the same samples.
func illuminate_basin(torch: Vector2, power: float) -> void:
	encounter.visible = visible_at(POINTS[Device.DRAIN]) or visible_at(BASIN.end)
	if not encounter.visible:
		return
	var g := maxf(0,progress[Device.DRAIN])
	var edge: PackedVector2Array = encounter.water_edge
	if g<1.0 or edge.is_empty() or edge[-1].y != BED:
		edge = PackedVector2Array()
		for i in 73:
			var x := BASIN.position.x+BASIN.size.x*i/72.0
			edge.append(Vector2(x,pool_y(x,g)))
	encounter.expose(edge,torch,power,g,elapsed)

func draw_pool_reflections(g: float,strength: float) -> void:
	if strength<=0:
		return
	# Short reflections break up toward the muddy bottom.
	for i in 104:
		var z := pow(fposmod(i*0.618,1.0),2)
		var x := BASIN.position.x+8+fposmod(157.3*i-190*g*g+4*sin(elapsed+i),BASIN.size.x-60)
		var p := Vector2(x,lerpf(pool_y(x,g),BED,z))
		var w := 9+34*absf(sin(2.7*i+elapsed*0.41))
		charcoal_stroke(p,p+Vector2(w,1.5*sin(i)),3.4,strength*(0.49-0.31*z))

func draw_drift(g: float,a: float) -> void:
	# Finite cargo. Wood rides high, silt and splinters turn more slowly at depth.
	for i in drift_origins.size():
		var z := drift_origins[i].y
		var x := drift_origins[i].x+9*sin(elapsed*0.59+i*2.7)
		var drift := smoothstep(0.255-0.18*z,0.97-0.18*z,g)
		x -= (x-BANK+40)*drift
		var alpha := maxf(a*0.87,0.43)*(1-0.64*z)*smoothstep(BANK,BANK+75,x)
		if alpha<0.01:
			continue
		var top := water_y(x,g)
		var y := lerpf(top,BED,z)+(4+8*z)*sin(i*3.2+elapsed*(1.7-z))
		var p := Vector2(x,minf(BED-4,y))
		var roll := 0.18*sin(i+elapsed*1.9)+z*sin(elapsed+i)+drift*3.8
		if i%3==0:
			var d := Vector2.from_angle(roll)*(9+9*absf(cos(i*1.15)))
			var n := d.orthogonal().normalized()*(2.1+1.7*sin(i*1.7))
			var plank := PackedVector2Array([p-d-n,p+d-n,p+d*0.62,p+d+n,p-d+n])
			draw_colored_polygon(plank,ink(alpha*0.45))
			draw_line(p-d-n,p+d-n,ink(alpha),2.1,true)
			draw_line(p-d+n,p+d*0.38+n,ink(alpha*0.63),1.6,true)
		else:
			var r := 3.6+2.0*sin(i*4.3)
			var clod := PackedVector2Array()
			for k in 6:
				clod.append(p+Vector2.from_angle(k*TAU/6+roll+i)*r*(1+0.28*sin(k*2.1+i)))
			draw_colored_polygon(clod,ink(alpha*0.81))
			for k in 3:
				draw_circle(p+Vector2(7+k*3,sin(i+k)*4),1.6-k*0.3,ink(alpha*0.72))

func drain_outflow(g: float,strength: float) -> void:
	var front := flood_front(g)
	var span := BASIN.position.x-front
	var power := smoothstep(0.04,0.16,g)*(1-smoothstep(0.68,1,g))
	# One continuous stroke from the leading wave to the back of the pool.
	# The lip itself is supplied exactly once by the mural's water mask.
	var line := PackedVector2Array()
	var tones := PackedColorArray()
	if span>=2 and power>0:
		for k in 80:
			var x := front+span*k/80.0
			var h := stream_height(x,g)
			var at := Vector2(x,BED-h)
			var blend := smoothstep(0,95,BASIN.position.x-x)
			var shade := power*(0.38+0.16*sin(k*0.5+elapsed*9))*smoothstep(0,5,h)
			line.append(at)
			tones.append(ink(lerpf(strength,shade,blend)))
			if h>0.1:
				draw_line(at,Vector2(x,BED),ink(power*0.084*blend),span/80.0+0.5)
	if strength>0:
		for point in encounter.water_edge:
			line.append(point)
			tones.append(ink(strength))
	if line.size()>1:
		draw_polyline_colors(line,tones,2.6,true)
	if span<2 or power<=0:
		return
	for i in 78:
		var u := fposmod(i*0.618-g*(1.6+0.48*sin(i*1.9)),1.0)
		var x := front+span*u
		var z := 0.08+0.87*fposmod(i*0.293,1.0)
		var w := minf(x-front,12+39*absf(sin(i)))
		var p := Vector2(x,BED-stream_height(x,g)*z)
		var q := Vector2(x-w,BED-stream_height(x-w,g)*z)
		charcoal_stroke(p,q,2.8+1.8*z,power*(0.13+0.42*z*z)*sin(PI*u))
	# Spray follows the breaking edge, then collapses as the head runs out.
	for i in 35:
		var t := fposmod(elapsed*2.9+i*0.381,1.0)
		var x := front+minf(span,20+94*fposmod(i*0.754,1.0))
		var p := Vector2(x,BED-stream_height(x,g))
		p += Vector2(-t*(32+66*absf(sin(i))),-t*(1-t)*(55+135*absf(cos(i*2.3))))
		draw_line(p,p+Vector2(-4,9*t-4),ink(power*sin(t*PI)*0.69),1.6+1.1*sin(i),true)

# The gate finishes rising before the pool is safe to enter. Its visual
# shadow follows the planks independently of the remaining water barrier.
func sluice_lift() -> float:
	return smoothstep(0,0.48,progress[Device.DRAIN])

func sluice_bottom() -> Vector2:
	return Vector2(BASIN.position.x-20,BED-sluice_lift()*592.0)

func draw_drain() -> void:
	var g := maxf(0,progress[Device.DRAIN])
	var lift := sluice_lift()
	var hub: Vector2 = POINTS[Device.DRAIN]
	var a := strength(Device.DRAIN)
	var foot := LEDGE+Vector2(16,0)
	timber(LEDGE+Vector2(0,8),LEDGE+Vector2(210,8),16,maxf(a*0.58,tone(LEDGE)))
	timber(foot,foot+Vector2(0,158),19,a*0.38)
	timber(foot+Vector2(0,97),foot+Vector2(117,0),14,a*0.46)
	var bottom := sluice_bottom()
	var pool_ink := maxf(0.36,a*0.77)*smoothstep(0,42,BED-basin_surface())
	draw_pool_reflections(g,pool_ink)
	drain_outflow(g,pool_ink)
	if g<0.97:
		draw_drift(g,a)
	if lift<1:
		for i in 3:
			var x := bottom.x+(i-1)*14
			timber(Vector2(x,112),Vector2(x,bottom.y),13,a*(1.0-i*0.22))
		for j in 8:
			var y := bottom.y-j*79
			if y>122:
				timber(Vector2(25356,y),Vector2(25409,y),9,a*0.7)
	else:
		for i in 3:
			var x := bottom.x+(i-1)*14
			timber(Vector2(x,112),Vector2(x,151),10,a*0.55)
	# The float and its rod remain attached once the water settles; the rod
	# stretches from the gear hub into the basin instead of floating loose.
	var float_pos := Vector2(25491,pool_y(25491,g)-13)
	draw_line(hub,float_pos,ink(maxf(a*0.42,0.16)),3,true)
	hull([float_pos+Vector2(-37,-10),float_pos+Vector2(37,-10),float_pos+Vector2(23,13),float_pos+Vector2(-22,13)],a)
	gear(hub,41,lift*11,a,a*0.55)
	var arm := Vector2(-58,28).rotated(1.46*lift)
	var grip := hub+arm
	timber(hub,grip,12,a)
	var grip_side := arm.orthogonal().normalized()
	draw_line(grip-grip_side*11,grip+grip_side*11,ink(a),11,true)
	draw_circle(hub,12,ink(a))
	draw_circle(hub,4,Color.BLACK)

# Remains of a submerged trestle. Clip to the rising river, independent of the raft.
func draw_old_piers(surface: float) -> void:
	for pier in [Vector2(26984,591),Vector2(27272,534),Vector2(27422,612)]:
		var height: float = surface-pier.y
		if height<=0:
			continue
		var foot: Vector2 = pier+Vector2(0.12*height,height)
		var shade := 0.13*light(pier)
		draw_line(pier,foot,Color.BLACK,14,true)
		charcoal_stroke(pier-Vector2(6,0),foot-Vector2(6,0),3,shade)
		if height>38:
			draw_line(pier+Vector2(-27,20),pier+Vector2(33,15),Color.BLACK,10,true)
		if height>100:
			draw_line(pier+Vector2(24,20),pier+Vector2(9,91),Color.BLACK,7,true)
		for i in 4:
			var q := foot+Vector2(5*sin(elapsed*2+i),6+i*8)
			charcoal_stroke(q-Vector2(12,0),q+Vector2(15,1),2,shade*(1-i*0.22))

func draw_river() -> void:
	var p := platforms[1].position
	var pivot: Vector2 = POINTS[Device.FILL]
	var a := maxf(strength(Device.RAFT),strength(Device.FILL))
	var water := maxf(0.27,a)
	draw_old_piers(p.y+6)
	waterline(26800,27700,p.y+6,water,1-valve*1.62)
	var blade := pivot+Vector2.from_angle(lerpf(0.43,2.66,valve))*118
	var flow := maxf(strength(Device.FILL),segment_echo(pivot,blade)*0.65)
	timber(pivot-Vector2(0,355),pivot,35,flow*0.47)
	timber(pivot,blade,21,flow)
	gear(pivot,32,1.9*valve,flow)
	for j in 24:
		var t := fposmod(elapsed*1.68+j*0.043,1.0)
		var at := blade+Vector2((1-2*valve)*112*t+sin(j*2)*8,(p.y-blade.y)*t*t)
		if at.y<p.y:
			draw_line(at,at+Vector2(5-10*valve,16*t),ink((0.18+flow*0.55)*(1-t*t)),2.6,true)
	for j in 13:
		var t := fposmod(elapsed*0.28+j*0.137,1.0)
		var q := Vector2(26800+900*t,p.y+20+16*sin(j))
		charcoal_stroke(q,q+Vector2(34,2),3.3,water*(1-valve)*sin(PI*t))
	var raft := maxf(a,segment_echo(p,p+Vector2(324,0))*0.74)
	timber(p+Vector2(0,10),p+Vector2(324,10),21,maxf(raft,0.23))
	for i in 10:
		var log_end := p+Vector2(17+32*i,20)
		draw_circle(log_end,16,Color.BLACK)
		draw_arc(log_end,15,0,TAU,17,ink(maxf(raft*0.52,light(log_end)*0.22)),2.4,true)
		draw_arc(log_end,8,0.46*i,0.46*i+4.4,11,ink(light(log_end)*0.29),1.7,true)
	for x in [41,267]:
		var tie := p+Vector2(x,0)
		iron_strap(tie+Vector2(0,17),Vector2.DOWN,41,12,light(tie))
		timber(tie,tie-Vector2(0,53),13,raft)
	draw_mooring(p)
	if progress[Device.FILL]>0 and not done(Device.FILL):
		for j in 3:
			var ring := fposmod(elapsed*0.92+0.33*j,1.0)
			draw_arc(Vector2(27228,p.y+5),108*ring,-PI,0,30,ink(0.48*(1-ring)),2.5,true)

func draw_mooring(p: Vector2) -> void:
	var handle: Vector2 = POINTS[Device.RAFT]
	var released := 0.0 if progress[Device.RAFT]<0 else 1.0-unhook_time/UNHOOK_TIME
	var kick := smoothstep(0,0.55,released)
	var angle := -1.28*kick
	var end := MOORING+(handle-MOORING).rotated(angle)
	var hook := MOORING+Vector2(24,35).rotated(angle)
	var tie := p+Vector2(41,-38)
	var a := maxf(maxf(tone(MOORING),tone(end)),segment_echo(end,hook)*0.77)
	if unhook_time>0 or can_unhook():
		a = maxf(a,strength(Device.RAFT))
	timber(MOORING+Vector2(0,100),MOORING-Vector2(0,12),21,a*0.74)
	timber(MOORING+Vector2(-45,98),MOORING+Vector2(0,26),13,a*0.62)
	if released<1:
		var drop := smoothstep(0.18,1,released)
		var loose := hook.lerp(tie+Vector2(-14,61),drop)
		chain(loose,tie,maxf(a,tone(tie))*(1-drop))
	timber(end,hook,12,a)
	timber(hook,hook+Vector2(13,-19).rotated(angle),9,a)
	var grip := Vector2(16,-11).rotated(angle)
	timber(end-grip,end+grip,17,a)
	gear(MOORING,16,angle,a)

func breeze(x: float,y: float,h: float,direction: int,a: float) -> void:
	for i in 27:
		var t := fposmod(elapsed*0.76+i*0.073,1.0)
		var p := Vector2(x+99*sin(i*8.3)+12*cos(t*6+i),y+direction*h*t)
		if direction<0:
			p.x += 113*t*t
		charcoal_stroke(p,p+Vector2(3*sin(i+t*7),direction*(23+12*sin(i))),2.7,sin(PI*t)*a)

func vent_tip() -> Vector2:
	return VENT_HINGE+Vector2.from_angle(VENT_ANGLE*(1-u(Device.VENT)))*267

func draw_vent() -> void:
	var g := u(Device.VENT)
	var tip := vent_tip()
	var trip: Vector2 = POINTS[Device.VENT]
	var a := maxf(segment_echo(trip,tip)*0.7,0.74*smoothstep(0,1,resonance[Device.VENT]))
	if g>0 and g<1:
		a = 0.78
	a = maxf(a,segment_echo(VENT_HINGE,tip)*0.69)
	if g<1:
		breeze(28650,VENT_HINGE.y,430-VENT_HINGE.y,1,maxf(a,0.4))
	# Do not stencil a black silhouette into the torch haze during a jump.
	if a>0.005:
		if g<1:
			chain(trip,tip,a*0.69)
		timber(VENT_HINGE,tip,25,a)
		gear(VENT_HINGE,22,VENT_ANGLE*(1-g),a)
	var path := PackedVector2Array([Vector2(28648,VENT_HINGE.y),Vector2(28648,DUCT_Y),
		Vector2(29493,DUCT_Y),Vector2(29493,244)])
	for i in 3:
		var p := path[i]
		var q := path[i+1]
		var reveal := maxf(segment_echo(p,q)*0.46,a*0.37)
		if reveal>0.005 or i==2:
			timber(p,q,34,reveal)
	for i in 10:
		var t := fposmod(elapsed*0.64+i*0.1,1.0)
		var pos := Vector2(28648+845*(t if g>0 else 1-t),DUCT_Y+1)
		charcoal_stroke(pos,pos+Vector2(52,0),4,sin(t*PI)*maxf(a,g)*0.46)

func hearth_visibility(base: Vector2) -> float:
	if base!=FAN_HEARTH:
		return 1.0
	# Reveal the fire as the opening clears the bowl and then the flame.
	return smoothstep(30,125,SHUTTER_TRAVEL*u(Device.WINCH))

func draw_fan() -> void:
	var hub := Vector2(29514,310)
	var a := maxf(tone(hub),strength(Device.FAN))
	var g := u(Device.FAN)
	var flow := g
	if g==0:
		# A small draught tugs dust through the idle intake in the dark.
		breeze(hub.x,hub.y+76,138,-1,0.22)
	if flow>0:
		breeze(29788,426,674,-1,0.67)
	a = maxf(a,g*0.4)
	var phase := maxf(0,elapsed-fan_start)*5.6 if progress[Device.FAN]>=0 else 0.0
	draw_circle(hub,76,Color.BLACK)
	draw_arc(hub,74,0,TAU,44,ink(a),4,true)
	for i in 6:
		var blade := PackedVector2Array()
		for v in [Vector2(10,-3),Vector2(41,-21),Vector2(61,-14),Vector2(63,4),Vector2(33,3),Vector2(13,9)]:
			blade.append(hub+v.rotated(phase+i*TAU/6))
		hull(blade,a*0.65)
	gear(hub,17,phase,a)
	timber(hub+Vector2(-57,112),hub+Vector2(-35,64),14,a)
	timber(hub+Vector2(57,112),hub+Vector2(35,64),14,a)
	var grate := Vector2(29601,424)
	var grate_tone := maxf(0.38*flow,segment_echo(grate,grate+Vector2(406,0))*0.72)
	for j in 10:
		var start := grate+Vector2(41*j,0)
		timber(start,start+Vector2(31,0),9,maxf(grate_tone,light(start)*0.33))
	var winch := Vector2(30062,-239)
	var target: Vector2 = POINTS[Device.WINCH]
	var motion := u(Device.WINCH)
	var chain_light := maxf(strength(Device.WINCH),glow(winch))
	if not done(Device.WINCH):
		var lift := motion*SHUTTER_TRAVEL
		var bottom_y := FAN_HEARTH.y-lift
		# Direct rays already hit the moving slab. Mask the far-side scenery
		# and diffuse haze too, with a soft lower edge as the shutter lifts.
		var left := shutter.position.x-20
		var right := bounds.y
		if lift<210:
			var shadow := Color(0,0,0,1-smoothstep(65,210,lift))
			var fade := Color(0,0,0,1-smoothstep(0,95,lift))
			draw_rect(Rect2(left,-460,right-left,bottom_y+460),shadow)
			draw_polygon([Vector2(left,bottom_y),Vector2(right,bottom_y),
				Vector2(right,bottom_y+110),Vector2(left,bottom_y+110)],
				[shadow,shadow,fade,fade])
		var sail := maxf(chain_light,flow*(0.36+0.09*sin(elapsed*4)))
		var tilt := -motion*1.08+flow*0.04*sin(elapsed*9)
		var tip := winch+(target-winch).rotated(tilt)
		timber(winch,tip,13,sail)
		hull([tip+Vector2(-49,-9),tip+Vector2(47,-9),tip+Vector2(34,20),tip+Vector2(-40,20)],sail)
		chain(winch,Vector2(30062,bottom_y),chain_light,-motion*38)
		var gate := maxf(chain_light,segment_echo(Vector2(30060,430),winch)*0.66)
		for j in 3:
			var bottom := Vector2(30065+j*14,bottom_y)
			timber(bottom,bottom-Vector2(0,656),13,gate)
		for j in 6:
			var band := Vector2(30053,bottom_y-9-j*113)
			timber(band,band+Vector2(61,0),11,gate)
	gear(winch,27,-motion*24,chain_light)

func draw_wall() -> void:
	if done(Device.SEAM):
		draw_rubble()
		return
	var seconds := maxf(progress[Device.SEAM],0)*COLLAPSE_TIME
	# The torch ray fan stops at the face, but haze, reflected light and the
	# brazier are separate layers. Cover them until the foot breaks away.
	var cover := 1.0-smoothstep(FRACTURE_START,FOOT_GONE*COLLAPSE_TIME,seconds)
	if cover>0:
		# Continue into the roof and below the floor so a jump or a raised torch
		# never exposes the square end of the shadow.
		draw_colored_polygon([Vector2(FOOT.x,1000),Vector2(FOOT.x,-52),
			Vector2(30490,-73),Vector2(30482,-116),Vector2(30495,-159),
			Vector2(30476,-211),Vector2(30488,-450),Vector2(bounds.y,-450),
			Vector2(bounds.y,1000)],Color(0,0,0,cover))
	var lean := wall_pose(seconds)
	draw_set_transform_matrix(lean)
	var a := maxf(0.7*segment_echo(Vector2(30500,-60),Vector2(30500,429)),strength(Device.SEAM))
	var front := PackedVector2Array()
	var rear := PackedVector2Array()
	for i in 23:
		var y := 437-i*24.0
		front.append(Vector2(30493+8*sin(i*1.67)+7*cos(i*2.37),y))
		rear.append(Vector2(30557+11*sin(i*0.89)+9*cos(i*1.32),y))
	# As the foot gives out, the fracture travels upwards through the leaning slab.
	var cut := clampf((seconds-FRACTURE_START)/FRACTURE_SPAN,0,1)*22
	if cut<22:
		var n := floori(cut)
		front = front.slice(n)
		rear = rear.slice(n)
		front[0] = front[0].lerp(front[1],cut-n)
		rear[0] = rear[0].lerp(rear[1],cut-n)
		var mass := front.duplicate()
		if cut>0:
			mass.insert(0,front[0].lerp(rear[0],0.32)+Vector2(0,12*sin(cut)))
			mass.insert(0,front[0].lerp(rear[0],0.71)+Vector2(0,20*absf(sin(cut*0.8))))
		rear.reverse()
		mass.append_array(rear)
		draw_colored_polygon(mass,Color.BLACK)
		draw_polyline(front,ink(a*0.62),3.5,true)
		if seam_found:
			draw_polyline(rear,ink(a*0.37),2.3,true)
		for i in maxi(0,14-n):
			var q := front[1+i]
			var lit := light(lean*q)
			charcoal_stroke(q,q+Vector2(19+18*cos(i*2),-18),3+2*sin(i),lit*0.3)
			charcoal_stroke(q+Vector2(0,4),q+Vector2(25,-9),2,lit*0.19)
	if seam_found and seconds<0.32:
		var bright := maxf(a,tone(CRACK))*(1-smoothstep(0.18,0.32,seconds))
		var crown := PackedVector2Array([CRACK,CRACK+Vector2(8,-12),CRACK+Vector2(13,-21),
			CRACK+Vector2(21,-18),CRACK+Vector2(25,-31),CRACK+Vector2(31,-35),
			CRACK+Vector2(36,-46),CRACK+Vector2(48,-54)])
		draw_polyline(crown,ink(bright),3.2,true)
		draw_polyline(PackedVector2Array([CRACK+Vector2(13,-21),CRACK+Vector2(5,-28),
			CRACK+Vector2(7,-39),CRACK+Vector2(-2,-46)]),ink(bright*0.6),1.5,true)
		draw_polyline(PackedVector2Array([CRACK+Vector2(21,-18),CRACK+Vector2(31,-7),
			CRACK+Vector2(38,-9),CRACK+Vector2(44,2)]),ink(bright*0.55),1.5,true)
		draw_polyline(PackedVector2Array([CRACK+Vector2(31,-35),CRACK+Vector2(21,-39),
			CRACK+Vector2(17,-51)]),ink(bright*0.48),1.25,true)
		draw_circle(CRACK+Vector2(9,-12),1.6,ink(bright*0.82))
		if seam_split:
			draw_polyline(PackedVector2Array([CRACK,Vector2(30509,172),Vector2(30527,193),
				Vector2(30510,217),Vector2(30536,245),Vector2(30519,270),
				Vector2(30534,290),POINTS[Device.SEAM]]),ink(bright),3.4,true)
			draw_polyline(PackedVector2Array([Vector2(30527,193),Vector2(30547,203),
				Vector2(30553,221)]),ink(bright*0.55),1.5,true)
			draw_polyline(PackedVector2Array([Vector2(30536,245),Vector2(30511,254),
				Vector2(30504,269)]),ink(bright*0.6),1.5,true)
			draw_polyline(PackedVector2Array([Vector2(30519,270),Vector2(30540,281),
				Vector2(30542,302)]),ink(bright*0.5),1.35,true)
			draw_polyline(PackedVector2Array([Vector2(30534,290),Vector2(30517,308)]),
				ink(bright*0.55),1.4,true)
			charcoal_stroke(POINTS[Device.SEAM],Vector2(30539,325),7,bright*0.85)
	draw_set_transform(Vector2.ZERO)
	if seconds>0:
		draw_spall(seconds)
		draw_rubble(seconds)

# From back to front: broad slabs, a broken crest and small chips at the toes.
# Each entry fixes the centre X relative to 30500, resting bottom, width and height.
const SHARDS := [
	Vector4(133,430,50,29), Vector4(176,430,72,48), Vector4(227,430,60,36),
	Vector4(261,430,43,23), Vector4(173,392,52,35), Vector4(211,404,37,22),
	Vector4(147,415,27,33), Vector4(237,411,33,26), Vector4(110,430,27,19),
	Vector4(192,430,44,27), Vector4(282,430,36,20), Vector4(158,430,37,21),
	Vector4(209,422,15,18), Vector4(129,430,16,12), Vector4(248,430,26,15),
	Vector4(227,430,12,8), Vector4(81,430,15,7), Vector4(314,430,21,9),
	Vector4(96,430,7,6), Vector4(269,430,10,8), Vector4(335,430,8,5)
]

const COLLAPSE_TIME := 2.05
const FOOT_GONE := 0.36/COLLAPSE_TIME
const PATH_CLEAR := 0.8/COLLAPSE_TIME
const FALL_GRAVITY := 1540.0
const FRACTURE_START := 0.17
const FRACTURE_SPAN := 0.70
const LEAN_START := 0.10
const LEAN_SPAN := FRACTURE_START+FRACTURE_SPAN-LEAN_START
const SLUMP := 95.0
const FOOT := Vector2(30524,430)
# Source height on the intact wall, in the same order as SHARDS. Lower blocks
# break loose first; the crown has further to fall and carries more momentum.
const SOURCE_Y := [308,231,126,264,112,72,204,1,358,169,23,271,32,328,92,147,197,66,380,340,-67]

func wall_pose(seconds: float) -> Transform2D:
	var t := clampf((seconds-LEAN_START)/LEAN_SPAN,0,1)
	var angle := 0.29*t*t
	return Transform2D(angle,FOOT-FOOT.rotated(angle)+Vector2(0,SLUMP*t*t))

func release_time(j: int) -> float:
	return FRACTURE_START+FRACTURE_SPAN*(437-SOURCE_Y[j])/528.0

func shard_origin(j: int) -> Vector2:
	return wall_pose(release_time(j))*Vector2(30524+23*sin(j*4.3),SOURCE_Y[j])

func drop_speed(j: int) -> float:
	# Carry the slab's downward motion into free fall.
	return 2*SLUMP*maxf(release_time(j)-LEAN_START,0)/(LEAN_SPAN*LEAN_SPAN)

func impact_time(j: int) -> float:
	var rock: Vector4 = SHARDS[j]
	var height := rock.y-rock.w*0.5-shard_origin(j).y
	var v := drop_speed(j)
	return release_time(j)+(sqrt(v*v+2*FALL_GRAVITY*height)-v)/FALL_GRAVITY

# XY is the centre, Z the spin. The impact cues use this same trajectory.
func shard_pose(j: int,seconds: float) -> Vector3:
	var rock: Vector4 = SHARDS[j]
	var p := Vector2(30500+rock.x,rock.y-rock.w*0.5)
	if seconds>=COLLAPSE_TIME:
		return Vector3(p.x,p.y,0)
	var age := seconds-release_time(j)
	var fall := impact_time(j)-release_time(j)
	var skid := 0.24+0.23*(1-rock.z/72.0)
	if age>=fall+skid:
		return Vector3(p.x,p.y,0)
	var start := shard_origin(j)
	# Ballistic flight followed by constant friction along the floor.
	var slide := clampf((age-fall)/skid,0,1)
	var travel := minf(age,fall)+skid*slide*(1-0.5*slide)
	var fraction := travel/(fall+0.5*skid)
	p.x = lerpf(start.x,p.x,fraction)
	if age<fall:
		p.y = start.y+age*(drop_speed(j)+0.5*FALL_GRAVITY*age)
	else:
		var hop := minf(slide/0.65,1.0)
		var skip := maxf(0,(slide-0.65)/0.35)
		p.y -= (p.y-start.y)*(0.07-0.0007*rock.z)*(4*hop*(1-hop)+0.76*skip*(1-skip))
	var spin := (fraction-1)*(1.6+2.2*absf(sin(j*1.6)))*(-1 if j%3==0 else 1)
	return Vector3(p.x,p.y,spin)

func draw_spall(seconds: float) -> void:
	# Small loose grit shakes off both faces and disappears on contact.
	for k in 69:
		var j := k%SHARDS.size()
		var age := seconds-release_time(j)-0.056*sin(k*1.74)
		if age<0 or age>0.88:
			continue
		var v := Vector2(100+215*sin(k*2.13),drop_speed(j)+91*cos(k*5.2))
		var q := shard_origin(j)+Vector2(14*cos(k),12*sin(k))+v*age
		q.y += FALL_GRAVITY*0.5*age*age
		if q.y<426:
			var d := Vector2.from_angle(k+age*7)*(1.8+1.1*sin(k*3.5))
			draw_line(q-d,q+d,ink(0.29*(1-smoothstep(0.35,0.86,age))),2,true)

func draw_rubble(seconds := COLLAPSE_TIME) -> void:
	for j in SHARDS.size():
		if seconds<release_time(j):
			continue
		var rock: Vector4 = SHARDS[j]
		var pose := shard_pose(j,seconds)
		var p := Vector2(pose.x,pose.y)
		var angle := pose.z
		var edge := PackedVector2Array()
		var count := 5+j%3
		var bottom := 0.0
		for k in count:
			var v := Vector2.from_angle(k*TAU/count+1.7*j)
			v *= 0.9+0.14*sin(j*2.6+k*4.1)
			v.x += v.y*0.32*sin(j*3.6)
			var offset := v*Vector2(rock.z,rock.w)*0.5
			bottom = maxf(bottom,offset.y)
			edge.append(p+offset.rotated(angle))
		# Seat even the thin chips on the floor, independent of facet angles.
		for k in count:
			edge[k].y += rock.w*0.5-bottom
		var lit := maxf(maxf(tone(p),0.43*(1-smoothstep(1.15,COLLAPSE_TIME,seconds))),0.16)
		hull(edge,lit)
		if rock.z>24:
			charcoal_stroke(edge[1],edge[3],2.3,light(p)*0.25)
