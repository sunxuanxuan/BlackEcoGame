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

func press_e() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_E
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
	throw_at(rig.BRAKE)
	await wait_for(1.3)
	check(rig.armed and not rig.riding and rig.carrier.position.y==386,"brake releases but waits for rider")
	await walk_to(4590)
	await wait_for(1.12)
	await shot("ride")
	check(rig.riding and rig.carrier.position.y>580,"laden carrier descends")
	room.reset()
	await wait_for(0.3)
	check(not rig.riding and room.miner.is_physics_processing() and rig.carrier.position.y==386 and not rig.armed,"reset mid descent")
	await walk_to(4570)
	throw_at(rig.BRAKE)
	await wait_for(5.35)
	check(room.miner.position.y>1920 and rig.stage==rig.Stage.BELOW and room.deaths==0,"riding to lower gallery")
	await walk_to(3150)

func recovery() -> void:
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
	rig.save(rig.Stage.RELEASED,Vector2(435,1925))
	room.reset()
	await wait_for(0.4)
	press_e()
	await wait_for(1.3)
	check(rig.riding and rig.upwards,"cage moving")
	room.reset()
	await wait_for(0.4)
	check(not rig.riding and rig.art.freed and not rig.action().is_empty(),"cage reset preserves unlock")
	press_e()
	await wait_for(3.96)
	check(rig.lamps.presenting,"high route also reaches the lighting mechanism")
	press_e()
	await wait_for(0.18)
	check(rig.lamps.lit and not rig.lamps.presenting and room.miner.is_physics_processing(),"skip preserves flames and restores input")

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
	await shot("boss")
	await walk_to(1830)
	await shot("slope")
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
	await walk_to(3120)
	await shot("edge")
	await walk_to(3810)
	await shot("steps")
	sounds.clear()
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
	await walk_to(2660)
	await shot("under")
	sounds.clear()
	throw_at(Vector2(2670,1088))
	await wait_for(0.74)
	check(sounds.has(rig.IRON) and not rig.shocks.is_empty() and rig.shocks.front().below,"hit underside of cap")
	await shot("ash")
	await walk_to(1570)
	await shot("altar")
	sounds.clear()
	throw_at(rig.ALTAR+rig.art.BOWL)
	await wait_for(1.16)
	check(sounds.has(rig.KNOCK),"charged throw hits the altar bowl")
	check(rig.release==0 and rig.action()=="","clue alone cannot release latch")
	await walk_to(1100)
	throw_at(rig.CATCH)
	await wait_for(1.53)
	await shot("weight")
	await wait_for(1.6)
	check(rig.stage==rig.Stage.RELEASED and rig.art.freed,"counterweight unlocks chain")
	check(not rig.lamps.lit,"opening the lock does not light the mine")
	room.reset()
	await wait_for(0.6)
	check(rig.art.freed and rig.release==1 and rig.shocks.is_empty(),"unlocked checkpoint")
	await walk_to(450)
	check(not rig.action().is_empty(),"cage prompt")
	press_e()
	await wait_for(1.56)
	await shot("cage")
	await wait_for(2.25)
	await shot("spark")
	check(rig.stage==rig.Stage.HOME and room.deaths==0,"safe traversal")
	check(rig.lamps.presenting and rig.lamps.flame_at(rig.lamps.SPARK)>0 and rig.lamps.flame_at(rig.ALTAR)==0,"cage strikes first lamp only")
	await wait_for(1.88)
	await shot("spreading")
	await wait_for(2.75)
	await shot("panorama")
	check(room.camera.zoom.x<0.40 and rig.lamps.flame_at(rig.CARRIER)==1 and rig.lamps.flame_at(rig.ALTAR)==1,"full hall revealed")
	await wait_for(4.45)
	await shot("home")
	check(not rig.lamps.presenting and room.miner.is_physics_processing() and is_equal_approx(room.camera.zoom.x,1.04),"return control after survey")
	room.reset()
	await wait_for(0.33)
	check(rig.lamps.lit and not rig.lamps.presenting,"checkpoint retains flames")
	await walk_to(1190)
	await shot("open")
	press_e()
	await wait_for(1.17)
	await shot("pass")
	await wait_for(2.3)
	await shot("inner")
	check(rig.stage==rig.Stage.BEYOND and not room.transitioning,"portal")
	await walk_to(7080)
	await shot("beyond")
	await walk_to(6310)
	press_e()
	await wait_for(3.25)
	check(rig.stage==rig.Stage.HOME and room.miner.is_physics_processing(),"return through portal")
	check(rig.lamps.lit and not rig.lamps.presenting,"door return does not replay ignition")
	check(not room.find_child("ChapterTitle",true,false).visible,"title plays once")
	room.free()
	change_scene_to_file("res://sealed.tscn")
	await scene_changed
	room = current_scene
	rig = room.machinery
	await wait_for(0.53)
	await high_route()
	await recovery()
	room.queue_free()
	for i in 15:
		OS.delay_msec(10)
		await process_frame
	print("SEALED PASS" if failures==0 else "SEALED FAILED")
	quit(0 if failures==0 else 1)
