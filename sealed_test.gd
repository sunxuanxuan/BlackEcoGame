extends SceneTree

var room
var rig
var failures := 0
var sounds: Array = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func wait_for(seconds: float) -> void:
	for i in roundi(seconds*Engine.physics_ticks_per_second):
		await physics_frame

func shot(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png("/tmp/sealed-"+label+".png")
		if label in ["gate","steps","well","altar","brake","panorama"]:
			var ratio := Vector2(image.get_size())/Vector2(root.content_scale_size)
			var flame: Vector2 = ratio*(room.get_canvas_transform()*room.miner.flame_position())
			var bright := 0
			var total := 0
			for y in range(3,image.get_height(),6):
				for x in range(3,image.get_width(),6):
					if Vector2(x,y).distance_to(flame)<390*ratio.x*room.camera.zoom.x:
						continue
					total += 1
					if image.get_pixel(x,y).r>0.03:
						bright += 1
			var fraction := float(bright)/maxi(total,1)
			print(label," distant light ",fraction)
			check(fraction>0.14 if label=="panorama" else fraction<0.005,"light outside torch at "+label)

func walk_to(x: float) -> void:
	var sign_x := signf(x-room.miner.position.x)
	var key := "ui_right" if sign_x>0 else "ui_left"
	Input.action_press(key)
	for i in 1900:
		await physics_frame
		if (x-room.miner.position.x)*sign_x <= 0:
			break
	Input.action_release(key)
	await wait_for(0.58)
	print("walk ",x," -> ",room.miner.position," stage ",rig.stage," deaths ",room.deaths)
	check(absf(room.miner.position.x-x)<75 and room.miner.is_on_floor(),"walk to "+str(x))

func press_key(code := KEY_E) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	root.push_input(key)
	key.pressed = false
	root.push_input(key)

func throw_at(p: Vector2) -> void:
	var toss = room.miner.throwing
	toss.charge = 1.0
	toss.target(p)
	toss.elapsed = 0.0

func high_route() -> void:
	await walk_to(1640)
	for i in 4:
		Input.action_press("ui_up")
		Input.action_press("ui_right")
		await wait_for(0.15)
		Input.action_release("ui_up")
		await wait_for(0.42)
		Input.action_release("ui_right")
		await wait_for(0.35)
		print("step ",i," ",room.miner.position)
		check(absf(room.miner.position.y-rig.STEPS[i].y)<3,"jump onto step "+str(i))
	await shot("high")
	await walk_to(4120)
	await shot("brake")
	throw_at(rig.FORK)
	await wait_for(1.2)
	throw_at(rig.BRAKE)
	await wait_for(1.4)
	check(rig.mesh==0 and rig.slip_at>0 and not rig.riding,"empty carrier cannot be primed")
	await walk_to(4590)
	check(rig.tension==1 and rig.mesh==0 and not rig.riding,"walking only raises the pinion")
	check(rig.reaction(rig.FORK)>0 and rig.signals_in_air.is_empty(),"weight cues only the fork without extra waves")
	await shot("loaded")
	throw_at(rig.BRAKE)
	await wait_for(1.37)
	check(not rig.riding and rig.elapsed-rig.slip_at<1.3,"loaded brake still needs the fork")
	check(rig.reaction(rig.FORK)>0,"slipping drive leads back to the fork")
	await shot("slip")
	throw_at(rig.FORK)
	for i in 240:
		await physics_frame
		if rig.mesh==1:
			break
	check(rig.mesh==1 and not rig.riding,"fork meshes the loaded drive without moving")
	await shot("mesh")
	# Jump off immediately after engagement, before the brake cue arrives.
	if not rig.lower_free:
		Input.action_press("ui_up")
		await wait_for(0.1)
		Input.action_release("ui_up")
		await wait_for(0.45)
		check(rig.mesh==0 and rig.reaction(rig.BRAKE)==0,"unloaded drive cancels brake cue")
		await wait_for(0.65)
	await walk_to(4270)
	check(rig.mesh==0 and rig.tension==0 and rig.fork.collision_layer==2,"leaving unloads the fork")
	await walk_to(4590)
	check(not rig.riding and rig.mesh==0,"reboarding cannot start the ride")
	await start_carrier()
	await wait_for(1.77)
	await shot("ride")
	check(rig.riding and rig.carrier.position.y>580,"laden carrier descends")
	var lower: bool = rig.lower_free
	room.reset()
	await wait_for(0.3)
	check(not rig.riding and room.miner.is_physics_processing() and rig.carrier.position.y==386
		and rig.mesh==0 and not rig.upper_free and rig.lower_free==lower,"reset mid descent preserves the other chain")
	await walk_to(4590)
	await start_carrier()
	await wait_for(2.9)
	check(rig.riding and not rig.upper_free and not rig.art.freed,"chain stays taut until landing")
	await shot("trolley")
	await wait_for(2.72)
	check(rig.upper_free and rig.lower_free==lower and rig.stage==rig.Stage.EDGE
		and room.miner.position.distance_to(rig.LANDING)<8 and room.deaths==0,"upper ride returns to lip without bypassing gap")
	await check_link(1)
	if lower:
		press_key()
		await wait_for(0.18)
		check(not rig.link.active and not room.transitioning and room.miner.is_physics_processing(),"skip returns to lip")
	else:
		await wait_for(1.0)
		check(not rig.link.active and room.miner.is_physics_processing(),"return to lip")
	room.reset()
	await wait_for(0.45)
	check(rig.upper_free and rig.carrier.position.y==1000 and rig.brake.collision_layer==0
		and rig.art.freed==lower and not rig.lamps.lit,"upper chain persists, no early ignition")

func start_carrier() -> void:
	throw_at(rig.FORK)
	await wait_for(1.45)
	throw_at(rig.BRAKE)

func check_link(side: int) -> void:
	check(rig.link.active and rig.art.moving_side==side and not room.miner.is_physics_processing(),"show the correct chain")
	check(rig.link.END/rig.link.SPEED<3.7,"release sequence finishes within 3.7 seconds")
	await wait_for((1.81-rig.link.clock)/rig.link.SPEED)
	check(rig.link.active and room.camera.position.distance_to(rig.GATE-Vector2(0,399))<180
		and rig.art.fall==0 and not rig.lamps.lit,"frame taut chain before release")
	await shot("chain-"+str(side))
	await wait_for((rig.link.SNAP-0.13-rig.link.clock)/rig.link.SPEED)
	check(rig.link.withdrawal()>0.95 and rig.art.fall==0,"pin clears keeper before chain drops")
	await shot("pin-clear-"+str(side))
	await wait_for((rig.link.SNAP+1.28-rig.link.clock)/rig.link.SPEED)
	check(rig.link.active and rig.art.fall==1 and not rig.lamps.lit and rig.action()=="","release chain before returning control")
	await shot("fallen-"+str(side))

func missed_jump() -> void:
	rig.save(rig.Stage.EDGE,Vector2(3160,995))
	room.reset()
	await wait_for(0.25)
	Input.action_press("ui_right")
	for i in 560:
		await physics_frame
		if room.deaths>0:
			break
	Input.action_release("ui_right")
	await wait_for(0.5)
	check(room.deaths==1 and room.miner.position.distance_to(room.checkpoint)<10,"missed jump returns to rim")

func finish_lower_route() -> void:
	await walk_to(2790)
	throw_at(rig.TRIP)
	await wait_for(2.23)
	await walk_to(1540)
	throw_at(rig.PIN)
	await wait_for(2.32)
	await walk_to(1100)
	throw_at(rig.CATCH)
	await wait_for(2.45)
	check(rig.stage==rig.Stage.RELEASED and rig.art.freed,"second chain opens gate without probing bowl or jam")
	await check_link(-1)
	await wait_for(1.0)
	check(not rig.link.active and room.miner.is_physics_processing(),"return to altar")
	await walk_to(450)
	press_key()
	await wait_for(1.3)
	check(rig.riding and rig.upwards,"cage moving")
	check(rig.delayed.is_empty() and rig.reaction(Vector2(1200,1648))==0,"no remote altar cues during ascent")
	room.reset()
	await wait_for(0.4)
	check(not rig.riding and rig.art.freed and rig.stage==rig.Stage.RELEASED,"cage reset preserves unlock")
	await walk_to(450)
	press_key()
	await wait_for(3.96)
	check(rig.lamps.presenting,"high route also reaches the lighting mechanism")
	press_key(KEY_SPACE)
	Input.action_press("ui_up")
	await wait_for(0.18)
	Input.action_release("ui_up")
	check(room.miner.is_on_floor(),"holding jump through panorama skip must not launch miner")
	check(rig.lamps.lit and not rig.lamps.presenting and room.miner.is_physics_processing(),"skip preserves flames and restores input")

func lower_route() -> void:
	if room.miner.position.x<3000:
		await walk_to(3120)
	await shot("edge")
	await walk_to(3810)
	await shot("steps")
	sounds.clear()
	var toss = room.miner.throwing
	toss.charge = 0.23
	toss.target(Vector2(4400,1352))
	toss.elapsed = 0
	await wait_for(1.06)
	check(sounds.has(rig.WOOD),"probe broken span")
	await shot("probe")
	Input.action_press("ui_right")
	Input.action_press("ui_up")
	await wait_for(0.17)
	Input.action_release("ui_up")
	await wait_for(0.98)
	Input.action_release("ui_right")
	await wait_for(0.25)
	check(absf(room.miner.position.y-1700)<4,"jump over broken span")
	await walk_to(4510)
	check(rig.stage==rig.Stage.BELOW,"side route reaches lower floor")
	await shot("bottom")

func record(node: Node) -> void:
	if node is AudioStreamPlayer2D:
		sounds.append(node.stream)

func run() -> void:
	change_scene_to_file("res://sealed.tscn")
	await scene_changed
	room = current_scene
	rig = room.machinery
	var toss = room.miner.throwing
	toss.child_entered_tree.connect(record)
	await wait_for(1.6)
	await shot("title")
	await wait_for(3.3)
	await shot("gate")
	toss.launch(Vector2(880,740),Vector2(275,45))
	await wait_for(0.9)
	check(sounds.has(rig.KNOCK),"threshold")
	toss.charge=1.0
	toss.target(rig.boss.position)
	toss.elapsed=0.0
	await wait_for(0.73)
	check(sounds.has(rig.IRON),"charged throw hits the boss")
	check(rig.signals_in_air.filter(func(mark): return mark.p.distance_to(rig.boss.position)<94).size()==1,"one stone impact at the seal")
	await wait_for(0.49)
	check(rig.reaction(rig.GATE+Vector2(368,-431))>0 and rig.signals_in_air.all(
		func(mark): return mark.p.distance_to(rig.GATE+Vector2(368,-431))>100),"chain anchor responds without surveying the wall")
	await shot("boss")
	await wait_for(0.57)
	check(rig.gate_hit>0 and sounds.has(rig.DEEP) and rig.reply_due==INF,"seal transmits to threshold without door reply")
	await walk_to(1830)
	await shot("slope")
	check(room.inner_voice.shown==["C4_CHAIN"],"hand flame reveals chain")
	await walk_to(2430)
	await shot("well")
	sounds.clear()
	toss.target(rig.WELL)
	toss.elapsed=0.0
	await wait_for(0.78)
	check(sounds.has(rig.IRON) and not sounds.has(rig.DEEP),"metal hit precedes cavity")
	await wait_for(0.36)
	await shot("echo")
	check(sounds.has(rig.DEEP),"delayed resonance")
	await lower_route()
	await walk_to(2660)
	await shot("under")
	sounds.clear()
	throw_at(Vector2(2670,1088))
	await wait_for(0.74)
	check(sounds.has(rig.IRON) and not rig.shocks.is_empty() and rig.shocks.front().below,"hit underside of cap")
	await shot("ash")
	check(not rig.trip_known and rig.reaction(rig.TRIP)==0,"lid does not reveal hidden handle")
	await walk_to(1570)
	await shot("altar")
	sounds.clear()
	throw_at(rig.ALTAR+rig.art.BOWL)
	await wait_for(1.16)
	check(sounds.has(rig.KNOCK),"charged throw hits the altar bowl")
	check(rig.trip_known and rig.trip_hint_pending,"altar primes return cue")
	check(rig.release==0 and rig.action()=="","clue alone cannot release latch")
	check(rig.reaction(rig.PIN)>0 and rig.signals_in_air.all(func(mark): return mark.p.distance_to(rig.PIN)>110),"pin responds to bowl without a second ripple")
	throw_at(rig.PIN)
	await wait_for(0.72)
	await shot("jam")
	check(rig.jam_at>0 and rig.ejection==0 and rig.stage==rig.Stage.BELOW,"loaded pin jams")
	await walk_to(1100)
	check(room.inner_voice.shown==["C4_CHAIN","C4_ALTAR"],"altar seen by torch")
	throw_at(rig.CATCH)
	await wait_for(1.15)
	check(rig.release==0 and not rig.art.freed,"pawl alone cannot release bolt")
	await walk_to(2790)
	throw_at(rig.TRIP)
	await wait_for(1.18)
	await shot("weight")
	check(rig.load_drop>0 and rig.load_drop<1,"falling weight")
	await wait_for(1.2)
	check(rig.stage==rig.Stage.LIFTED and rig.bolt_bottom()<1500 and rig.ejection==0,"weight lifts ram and leaves pin")
	room.reset()
	await wait_for(0.3)
	check(rig.load_drop==1 and rig.trip.collision_layer==0 and rig.pin.collision_layer==2,"lifted checkpoint")
	await walk_to(1540)
	throw_at(rig.PIN)
	await wait_for(0.83)
	await shot("pin")
	check(rig.ejection>0 and rig.ejection<1,"pin slides out")
	room.reset()
	await wait_for(0.35)
	check(rig.ejection==0 and rig.load_drop==1 and rig.pin.collision_layer==2,"restore interrupted pin")
	throw_at(rig.PIN)
	await wait_for(2.4)
	check(rig.stage==rig.Stage.PIN_OUT and rig.pin.collision_layer==0 and rig.release==0,"pin out, pawl holding")
	await shot("loose")
	await walk_to(1100)
	throw_at(rig.CATCH)
	await wait_for(1.23)
	await shot("drop")
	check(rig.release>0 and rig.release<1 and not rig.art.freed,"falling bolt")
	room.reset()
	await wait_for(0.3)
	check(rig.stage==rig.Stage.PIN_OUT and rig.release==0 and rig.ejection==1,"restore interrupted release")
	await walk_to(1100)
	throw_at(rig.CATCH)
	await wait_for(2.45)
	check(rig.stage==rig.Stage.RELEASED and rig.lower_free and not rig.art.freed,"ram releases only lower chain")
	check(not rig.lamps.lit,"opening the lock does not light the mine")
	await check_link(-1)
	room.reset()
	await wait_for(0.6)
	check(not rig.link.active and rig.art.moving_side==0 and is_equal_approx(room.camera.zoom.x,1.04),"reset interrupts camera")
	check(rig.art.lower_loose and not rig.art.upper_loose and rig.release==1 and rig.shocks.is_empty(),"single-chain checkpoint")
	await walk_to(450)
	check(not rig.action().is_empty(),"cage prompt")
	press_key()
	await wait_for(1.56)
	await shot("cage")
	await wait_for(2.25)
	check(rig.stage==rig.Stage.HOME and not rig.lamps.lit and not rig.art.freed,"lower route alone stays dark")
	await walk_to(1190)
	press_key()
	check(not room.transitioning and rig.action()=="" and rig.boss.collision_layer==2,"upper chain blocks door")
	sounds.clear()
	throw_at(rig.boss.position)
	await wait_for(0.65)
	check(rig.elapsed-rig.gate_hit<0.7,"throw directly below the seal still detects the boss")
	await shot("upper-taut")
	await wait_for(1.4)
	check(sounds.has(rig.PULLEY) and not sounds.has(rig.DEEP),"only the overhead transmission answers")
	await high_route()
	await walk_to(1420)
	await wait_for(0.63)
	await shot("spark")
	check(rig.stage==rig.Stage.HOME and room.deaths==0 and rig.art.freed,"both routes complete, lower first")
	check(rig.lamps.presenting and rig.lamps.flame_at(rig.lamps.SPARK)>0 and rig.lamps.flame_at(rig.ALTAR)==0,"both chains release first lamp only")
	await wait_for(1.88)
	await shot("spreading")
	await wait_for(2.75)
	await shot("panorama")
	check(room.inner_voice.active_id=="C4_HALL","thought at full reveal")
	check(room.camera.zoom.x<0.40 and rig.lamps.flame_at(rig.CARRIER)==1 and rig.lamps.flame_at(rig.ALTAR)==1,"full hall revealed")
	await wait_for(4.45)
	await shot("home")
	check(room.inner_voice.shown.count("C4_HALL")==1 and room.inner_voice.active_id=="","hall thought fades before return")
	check(not rig.lamps.presenting and room.miner.is_physics_processing() and is_equal_approx(room.camera.zoom.x,1.04),"return control after survey")
	room.reset()
	await wait_for(0.33)
	check(rig.lamps.lit and not rig.lamps.presenting,"checkpoint retains flames")
	throw_at(rig.GATE+Vector2(-143,-240))
	await wait_for(1.1)
	check(rig.reply_due>rig.elapsed and rig.reply_due<INF,"actual door hit schedules a reply")
	room.reset()
	await wait_for(0.4)
	check(rig.reply_due==INF and rig.replied_at==-INF,"reset cancels pending reply")
	throw_at(rig.GATE+Vector2(-143,-240))
	await wait_for(1.17)
	var due: float = rig.reply_due
	await wait_for(1.86)
	check(rig.replied_at>=due and rig.replied_at<due+0.02,"one knock two seconds after contact")
	await shot("reply")
	room.reset()
	await wait_for(0.3)
	throw_at(rig.GATE+Vector2(-143,-240))
	await wait_for(1.17)
	check(rig.reply_due==INF and rig.reply_spent and rig.replied_at==-INF,"reply does not repeat after reset")
	await walk_to(1190)
	await shot("open")
	press_key()
	await wait_for(1.17)
	await shot("pass")
	await wait_for(2.3)
	await shot("inner")
	check(rig.stage==rig.Stage.BEYOND and not room.transitioning,"portal")
	await walk_to(7080)
	await shot("beyond")
	await walk_to(6310)
	press_key()
	await wait_for(3.25)
	check(rig.stage==rig.Stage.HOME and room.miner.is_physics_processing(),"return through portal")
	check(rig.lamps.lit and not rig.lamps.presenting,"door return does not replay ignition")
	check(not room.find_child("ChapterTitle",true,false).visible,"title plays once")
	room.free()
	change_scene_to_file("res://sealed.tscn")
	await scene_changed
	room = current_scene
	rig = room.machinery
	room.miner.throwing.child_entered_tree.connect(record)
	await wait_for(0.53)
	await high_route()
	await walk_to(1190)
	press_key()
	check(not room.transitioning and rig.action()=="" and not rig.lamps.lit and not rig.art.freed
		and rig.art.upper_loose and not rig.art.lower_loose,"lower chain blocks door after upper route")
	sounds.clear()
	throw_at(rig.boss.position)
	await wait_for(0.68)
	check(rig.elapsed-rig.gate_hit<0.7,"throw directly below the seal still detects the boss")
	await shot("lower-taut")
	await wait_for(1.25)
	check(sounds.has(rig.DEEP) and not sounds.has(rig.PULLEY),"only the threshold answers")
	await lower_route()
	await walk_to(2790)
	throw_at(rig.TRIP)
	await wait_for(1.1)
	check(rig.load_drop>0 and rig.load_drop<1,"high route can act before seeing the pin")
	room.reset()
	await wait_for(0.3)
	check(rig.upper_free and rig.load_drop==0 and rig.trip.collision_layer==2,"reset during counterweight fall")
	await finish_lower_route()
	await walk_to(1190)
	throw_at(rig.GATE+Vector2(158,-248))
	await wait_for(0.9)
	check(rig.reply_due<INF,"right leaf can also trigger the optional reply")
	press_key()
	await wait_for(3.3)
	check(rig.stage==rig.Stage.BEYOND and rig.reply_due==INF and not rig.reply_spent,
		"enter immediately without waiting for or carrying over the reply")
	await missed_jump()
	room.queue_free()
	for i in 15:
		OS.delay_msec(10)
		await process_frame
	print("SEALED PASS" if failures==0 else "SEALED FAILED")
	quit(0 if failures==0 else 1)
