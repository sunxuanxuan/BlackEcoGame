extends SceneTree

const WatcherEyes = preload("res://watcher_eyes.gd")

var world
var p
var gallery
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ",what," @ ",p.position)
	if not ok:
		failures += 1

func move_to(x: float,tolerance := 12.0) -> void:
	Input.action_press("ui_right")
	for i in 900:
		await physics_frame
		if p.position.x>=x-25:
			break
	Input.action_release("ui_right")
	await frames(35)
	check(absf(x-p.position.x)<tolerance,"walk to "+str(x))

func hop_to(x: float,lip: float,tolerance := 12.0) -> void:
	Input.action_press("ui_right")
	for i in 900:
		await physics_frame
		if p.is_on_floor() and p.position.x>=lip:
			Input.action_press("ui_up")
			await frames(4)
			Input.action_release("ui_up")
			break
	for i in 600:
		await physics_frame
		if p.position.x>=x-25:
			break
	Input.action_release("ui_right")
	await frames(35)
	check(absf(x-p.position.x)<tolerance,"jump to "+str(x))

func shoot(degrees: float, strength: float, wait := 230) -> void:
	var t = p.throwing
	t.aim = Vector2.RIGHT.rotated(deg_to_rad(degrees))
	t.charge = strength
	t.elapsed = 0.0
	await frames(wait)

func shot(label: String) -> void:
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/be-"+label+".png")

func has_voice(who: Node,file_name: String) -> bool:
	for child in who.get_children():
		if child is AudioStreamPlayer2D and child.stream and child.stream.resource_path.get_file() == file_name:
			return true
	return false

func run() -> void:
	var pacing := "--pacing" in OS.get_cmdline_user_args()
	if pacing:
		await pacing_checks()
		change_scene_to_file("res://depths.tscn")
		await scene_changed
	elif not "--depths" in OS.get_cmdline_user_args():
		await first_cart()
		if not failures:
			await haulage()
		if not failures:
			press_e()
			await frames(158)
			var cage_front = gallery.get_node_or_null("cage_front")
			check(cage_front != null and cage_front.z_as_relative and gallery.z_index+cage_front.z_index > p.z_index,
				"cage front lattice renders over the passenger")
			check(world.transitioning and p.position.y>1100,"cage descends with passenger")
			await shot("descent")
			await frames(261)
	else:
		change_scene_to_file("res://depths.tscn")
		await scene_changed
	if not failures and current_scene.name=="Depths":
		world = current_scene
		p = world.miner
		gallery = world.machinery
		if pacing:
			await landing_checks()
		else:
			await depths()
	else:
		failures += 1
	print("Route failures: ",failures)
	current_scene.queue_free()
	# Let the audio thread release playback streams even under --fixed-fps.
	for i in 24:
		OS.delay_msec(10)
		await process_frame
	quit(1 if failures else 0)

func pacing_checks() -> void:
	change_scene_to_file("res://second.tscn")
	await scene_changed
	world = current_scene
	p = world.miner
	gallery = world.machinery
	world.checkpoint = Vector2(15900,1005)
	world.reset()
	await frames(145)
	await move_to(16620)
	check(world.deaths==0 and p.is_on_floor() and gallery.knocks==0,
		"walk across open grate with no jump or interaction")
	await back_to(16260)
	await shot("grate")
	var clips := []
	var growl_times: Array[float] = []
	var growl_positions: Array[Vector2] = []
	p.throwing.child_entered_tree.connect(func(child):
		if child is AudioStreamPlayer2D:
			var clip: String = child.stream.resource_path.get_file()
			clips.append(clip)
			if clip=="seam_1.wav":
				growl_times.append(gallery.elapsed)
				growl_positions.append(child.position))
	for x in [16120,16390,16260]:
		clips.clear()
		p.throwing.launch(Vector2(x,895),Vector2.DOWN*355)
		await frames(85)
		await shot("well-"+str(x))
		await frames(280)
		print("Well at ",x," ",clips)
		check("deep.wav" in clips and "knock.wav" not in clips and gallery.answer<0 and gallery.knocks==0
			and not gallery.eyes.is_active() and gallery.delayed.is_empty()
			and not gallery.released and gallery.cart.state==gallery.cart.State.PARKED,
			"well reaches bed without replies or progress")
		if x==16120:
			check(clips==["toss.wav","timber.wav","iron.wav","deep.wav"],
				"first drop only echoes")
		if x==16390:
			check("iron.wav" in clips,"right rail rings on contact")
		if x==16260:
			check(clips==["toss.wav","deep.wav","seam_1.wav"],"clear central drop answers from the bed")
	check(growl_times.size()==1,"only the third drop answers")
	check(growl_positions.size()==1 and absf(growl_positions[-1].y-1788)<0.1
		and growl_positions[-1].x>gallery.GRATE.x and growl_positions[-1].x<gallery.GRATE.y,
		"the answer is placed at the exploration bed, not the chapter-end shaft")
	await shoot(90,0.0,86)
	check(not p.throwing.stones.is_empty() and p.throwing.stones[0].p.y>1010,
		"miner can throw through the grate")
	world.reset()
	await frames(12)
	check(p.throwing.stones.is_empty() and gallery.signals_in_air.is_empty()
		and gallery.rise==0 and not world.descent.visible,"reset cancels the probe")
	p.throwing.launch(Vector2(16242,895),Vector2.DOWN*355)
	p.throwing.launch(Vector2(16272,895),Vector2.DOWN*355)
	await frames(190)
	check(growl_times.size()==1 and gallery.well_drops==5,"no repeat after reset or simultaneous drops")
	world.reset()
	await frames(12)
	world.checkpoint = Vector2(19890,1005)
	world.reset()
	await frames(45)
	await back_to(19090)
	await shot("mural-clear")
	var edge: float = world.descent.to_global(Vector2(18872,1010)).x
	var surface = p.throwing.cast_ray(Vector2(edge+455,970),Vector2(edge+455,1060))
	check(not surface.is_empty() and world.descent.modulate.a==1
		and world.descent.sconce_lights()[0].position==Vector2(18682,552),
		"mural, safe floor and sconces restored at the new gate")

func landing_checks() -> void:
	var title := world.find_child("ChapterTitle",true,false) as Label
	await frames(70)
	check(world.transitioning and gallery.cage_offset<0
		and is_equal_approx(p.position.y,1050+gallery.cage_offset)
		and title.modulate.a==0,"passenger descends before the title")
	await shot("arrival")
	await frames(270)
	check(not world.transitioning and p.is_on_floor() and title.text=="第三章　·　沉没矿井"
		and title.modulate.a>0.85 and not gallery.has_node("cage_front"),"title after docking")
	await shot("title-three")
	await move_to(22530)
	await frames(165)
	world.reset()
	await frames(90)
	check(not title.visible and not world.transitioning and p.is_on_floor(),"reset skips arrival")

func press_e() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func back_to(x: float,jump := false) -> void:
	Input.action_press("ui_left")
	if jump:
		Input.action_press("ui_up")
	for i in 400:
		await physics_frame
		if p.position.x<x+24:
			break
	Input.action_release("ui_left")
	Input.action_release("ui_up")
	await frames(110 if jump else 35)
	check(absf(p.position.x-x)<12,"return to "+str(x))

func aim_at(target: Vector2,wait := 118) -> void:
	var t = p.throwing
	t.charge = 1.0
	t.target(target)
	t.elapsed = 0.0
	await frames(wait)

func crash_run(c) -> void:
	var observer = world.workings.eyes
	var mural_leaked := false
	check(not observer.is_active() and not observer.theme_player.playing,"no wake on wrong track or counterweight")
	await aim_at(c.brake,1)
	for i in 700:
		await physics_frame
		if c.heavy and c.state!=c.State.BROKEN and (
			world.descent.visible or not world.descent.sconce_lights().is_empty()):
			mural_leaked = true
		if c.state==c.State.BROKEN:
			break
	check(c.state==c.State.BROKEN and c.wall.collision_layer==0,"gate opens")
	check(not c.wreck.visible and not c.debris.is_empty(),"boards detach before cart lands")
	await frames(28)
	check(not observer.is_active(),"impact leaves the wall clear")
	if c.heavy:
		check(world.descent.visible and world.descent.modulate.a<0.3,
			"impact dust subdues the painting")
	var reach := 0.0
	var above_ground := true
	for part in c.debris:
		reach = maxf(reach,part.center.x)
		above_ground = above_ground and part.center.y+absf(part.arm.y)+part.width*0.5<0.1
	check(reach>120 and above_ground,"timber flies forward above floor")
	await shot("splinter"+str(c.x0))
	await frames(43)
	check(not c.wreck.visible and c.clock>c.FIRST_CONTACT,"cart rebounds before settling")
	await shot("rebound"+str(c.x0))
	await frames(90)
	check(c.wreck.visible and c.debris.is_empty(),"wreck remains after debris fades")
	if not c.heavy:
		check(not observer.is_active() and not observer.theme_player.playing,"first cart does not wake watcher")
		return
	check(not mural_leaked,"timber gate hides the second mural and all four lights until it breaks")
	check(world.descent.visible and world.descent.sconce_lights().size()==4,
		"breaking the loaded cart reveals the mural and its rock lighting together")
	check(observer.theme_player.playing and observer.theme_player.stream.resource_path.get_file()=="watch_crash.wav",
		"gate crash plays the growl score")
	await shot("crash-wall")
	var clear := true
	for frame in 297:
		clear = clear and not observer.is_active() and not gallery.eyes.is_active()
		await physics_frame
	check(clear and observer.tension > 0.9,"growl without eyes over the mural")
	await shot("crash-growl")

func exercise_room(c,already_at_room := false) -> void:
	var x: float = c.x0
	if c.heavy:
		check(not world.descent.visible and world.descent.sconce_lights().is_empty(),
			"loaded cart barrier hides mural before the collision test")
	if not already_at_room:
		await move_to(x+1020)
	await shoot(0,0.7,132)
	check(c.state==c.State.PARKED and c.side!=c.heavy and gallery.glow(c.lever)==0 and gallery.glow(c.brake)==0,"gate does not reveal controls")
	check(gallery.glow(c.track(657 if c.heavy else 847,false))>0,"short rail answer")
	await shot("reply"+str(x))
	Input.action_press("ui_up")
	await frames(7)
	Input.action_release("ui_up")
	await frames(120)
	check(absf(p.position.y-845)<3,"climb first board")
	await back_to(x+735,true)
	check(absf(p.position.y-735)<3,"climb second board")
	await back_to(x+519,true)
	check(p.position.y<660,"upper track")
	await back_to(x+286)
	await shoot(-154,0.78,100)
	check(c.state==c.State.PARKED and gallery.glow(c.start-Vector2(0,98))>0,"probe tub")
	await shot("tub"+str(x))
	await shoot(10,1,149)
	check(gallery.glow(c.track(c.SIDING,true))>0 and c.side!=c.heavy,"probe upper siding without switching")
	await shoot(29,1,149)
	var destination: Vector2 = c.track(c.STOP if c.heavy else c.RUN,false)
	check(gallery.glow(destination)>0 and c.side!=c.heavy,"probe main line without switching")
	await shot("route"+str(x))
	if c.heavy:
		await shoot(-3,0.98,116)
		await shot("weight")
		check(c.tremor>0 and not c.latched,"light load cannot latch the bridge")
		check(c.reply_at(c.drum)>0 and gallery.signals_in_air.all(
			func(mark): return mark.p.distance_to(c.drum)>75),"plate answers at drum without a new wave")
	await aim_at(c.brake)
	check(c.state==c.State.ROLLING,"brake release")
	await aim_at(c.lever)
	check(c.side!=c.heavy,"moving car locks points")
	await frames(115)
	await shot("run"+str(x))
	await frames(760)
	check(c.state==c.State.PARKED and not c.latched and not c.wreck.visible and c.debris.is_empty(),"return from buffer or blocked track")
	await aim_at(c.lever)
	await aim_at(c.lever)
	check(c.side!=c.heavy,"can reverse points at rest")
	await aim_at(c.lever)
	check(c.side==c.heavy,"change points")
	await shot("blade"+str(x))
	if c.heavy:
		var chosen: Vector2 = c.track(c.FORK+131,true)
		check(c.reply_at(chosen)>0 and c.reply_at(c.track(c.FORK+131,false))==0,
			"switch highlights only the selected branch")
		await aim_at(c.brake,480)
		check(gallery.signals_in_air.is_empty() and c.press>0,"wheel beats do not emit survey waves")
		await shot("press"+str(x))
		await frames(720)
		check(c.state==c.State.PARKED and c.latched and c.press==0,"bridge locked after return")
		await aim_at(c.lever)
		check(not c.side,"select main line")
	await crash_run(c)
	await shot("gate"+str(x))
	await move_to(x+1200)
	await frames(30)
	check(absf(p.position.y-1010)<3,"descend along staging")
	check(c.wreck.visible and c.wreck.get_parent()==world.strata,"wreck stays in background")
	var ray_start: Vector2 = c.gate+Vector2(-30,-65)
	var ray_end := ray_start+Vector2(290,0)
	check(p.throwing.cast_ray(ray_start,ray_end,7).is_empty() and not c.contact(ray_start,c.gate+Vector2(46,-65),null),
		"stone clears wreck and broken gate")
	await shot("wreck"+str(x))
	var deaths: int = world.deaths
	await move_to(x+1370)
	await shot("pass-wreck"+str(x))
	if not c.heavy:
		await move_to(x+1530)
	check(world.deaths==deaths and absf(p.position.y-1010)<3,"walk through wreck")

func first_cart() -> void:
	change_scene_to_file("res://mine.tscn")
	await scene_changed
	world = current_scene
	p = world.miner
	gallery = world.machinery
	world.checkpoint = Vector2(10150,1114)
	world.reset()
	await frames(36)
	var first = gallery.cart
	check(gallery.bridge.down() and not first.heavy and first.side,"first chapter introduces the buffer siding after the bridge")
	await move_to(first.x0+1020)
	check(p.is_on_floor() and absf(p.position.y-1010)<2,"lower tunnel leads to the closed timber gate")
	first.contact(first.brake,first.brake,null)
	await frames(140)
	world.reset()
	await frames(36)
	check(first.state==first.State.PARKED and first.side and first.wall.collision_layer==1 and not first.wreck.visible and gallery.focus==0,
		"first cart reset restores the brake and camera")
	await exercise_room(first)
	if failures: return
	check(world.checkpoint.x>first.gate.x,"checkpoint beyond first cart")
	world.reset()
	await frames(36)
	check(first.state==first.State.BROKEN and first.wreck.visible and gallery.bridge.down(),"first wreck persists through reset")
	await move_to(gallery.exit_point.x-75)
	press_e()
	await frames(270)
	world = current_scene
	p = world.miner
	gallery = world.machinery
	check(world.name=="SecondMine","walk from first cart into the second chapter")
	check(world.hall.get_index()<p.throwing.get_index() and world.hall._front.z_index==-2,
		"hall ink sits below throw echoes and the white surface trace")
	check(world.hall._mural.position.x==-975.0 and world.hall._mural.get_index()<world.hall._back.get_index()
		and world.checkpoint==Vector2(9020,795),
		"mural stays behind the staging at the new entrance")
	check(world.hall.get_index()<world.descent.get_index()
		and world.descent.get_index()<p.throwing.get_index() and world.descent._wall.z_index==-2
		and world.descent._front.z_index==-2
		and world.descent._front.get_index()>world.descent._wall.get_index(),
		"second mural and its front wreckage sit below throw echoes and the white surface trace")
	check(world.descent.TORCHES.size()==4 and not world.descent.visible
		and world.descent.sconce_lights().is_empty(),
		"second mural and all four sconce lights stay hidden behind the unbroken gate")
	var mural_left: float = world.hall._mural.global_position.x + 9570.0
	var mural_right: float = world.hall._mural.global_position.x + 10455.0
	check(is_equal_approx(mural_left - world.checkpoint.x, 475.0)
		and is_equal_approx(gallery.FIRST_PIT.x - mural_right, 1177.5),
		"spacing inside the hall is preserved")
	check(world.hall.WRECK_SHIFT == -1220.0
		and world.hall.position.x + 11668.0 + world.hall.WRECK_SHIFT < gallery.FIRST_PIT.x,
		"the broken hoist, cart and loose wreckage sit before the pit")

func haulage() -> void:
	await frames(36)
	await frames(90)
	await shot("start")
	check(gallery.FIRST_PIT.y - gallery.FIRST_PIT.x == 180.0
		and gallery.BRACE.x - gallery.FIRST_PIT.y == 864.5, "short run from pit to brace")
	check(world.hall.sconce_lights()[0].position == world.hall.to_global(world.hall.TORCHES[0]),
		"the light follows the relocated wall bracket")
	await move_to(gallery.FIRST_PIT.x - 750)
	await hop_to(12260,gallery.FIRST_PIT.x - 27.5)
	await hop_to(13010,12270)
	await shoot(0,0.45,116)
	check(gallery.glow(gallery.ramp.base)>0 and gallery.glow(gallery.BRACE)==0,"wall echoes only at hinge")
	await shoot(-133,0.64,121)
	await shot("support")
	check(gallery.cracks==0 and gallery.glow(gallery.BRACE)>0,"ordinary probe leaves support intact")
	await aim_at(gallery.BRACE)
	check(gallery.cracks==1 and not gallery.ramp.down(),"first hit cracks brace")
	await shot("crack")
	await aim_at(gallery.BRACE,220)
	check(gallery.ramp.down(),"ramp seated")
	await shot("ramp")
	check(absf(p.position.y-800)<4,"ramp can settle above the miner")
	await back_to(12560)
	if failures: return
	await move_to(14370)
	check(not p.lit and world.checkpoint.x==14040,"wind and checkpoint")
	await shoot(30,0.13,203)
	await shot("seat")
	check(gallery.glow(gallery.SEAT)>0 and gallery.glow(gallery.PAWL)==0,"only bridge seat")
	Input.action_press("ui_right")
	await frames(140)
	Input.action_release("ui_right")
	await frames(75)
	check(not world.workings.eyes.is_active(),"no watcher at bridge pit")
	check(world.deaths==1 and gallery.ramp.down() and not gallery.bridge.down(),"pit reset")
	await move_to(14370)
	await shoot(-48,1.0,139)
	await shot("beam")
	check(gallery.glow(gallery.bridge.tip())>0 and gallery.bridge.fall<0,"discover beam and chain")
	await aim_at(gallery.PAWL,121)
	await shot("winch")
	await frames(218)
	check(gallery.bridge.down(),"winch release")
	if failures: return
	await move_to(14620)
	await frames(102)
	check(not world.workings.eyes.is_active() and not world.workings.eyes.theme_player.playing,
		"settled bridge stays quiet")
	await move_to(15977)
	check(p.lit and world.checkpoint.x==15900,"fire restored")
	var second = gallery.cart
	check(second.heavy,"only the weighted siding remains in the gallery")
	await hop_to(second.x0+1020,16720)
	# Exercise cancellation while the branch is loaded, independent of the
	# normal playthrough below. Do not let delayed knocks survive reset.
	second.contact(second.lever,second.lever,null)
	second.contact(second.brake,second.brake,null)
	await frames(455)
	check(second.state==second.State.STOPPED and second.press>0,"loaded plate before reset")
	world.reset()
	await frames(42)
	check(gallery.delayed.is_empty() and gallery.pulses.is_empty() and second.replies.is_empty() and second.press==0 and second.state==second.State.PARKED and not second.latched and not second.side,"checkpoint reconstruction")
	check(not second.wreck.visible,"restore only cleared wrecks")
	check(not world.descent.visible and world.descent.sconce_lights().is_empty(),
		"reset to an earlier checkpoint closes the mural and withdraws its lighting")
	await hop_to(second.x0+1020,16720)
	await exercise_room(second,true)
	await hop_to(20340,19930)
	check(world.checkpoint.x==19890,"checkpoint past second gate")
	world.reset()
	await frames(42)
	check(not gallery.crash_pending and not world.workings.eyes.is_active() and not world.workings.eyes.theme_player.playing,"restored gate remains quiet")
	check(second.state==second.State.BROKEN and second.wall.collision_layer==0 and second.wreck.visible and second.debris.is_empty(),
		"cleared gate restores without replay")
	check(world.descent.visible and world.descent.sconce_lights().size()==4,
		"restoring a cleared gate keeps the mural and its lighting open")
	await hop_to(20340,19930)
	check(gallery.indicated_key(gallery.CALL)==Vector2.ZERO,"lift handle not assisted before the well replies")
	check(not gallery.contact(gallery.CALL-Vector2(12,0),gallery.CALL+Vector2(12,0),{}) and not gallery.released,
		"lift handle inert before the well replies")
	await shoot(23,0.27,540)
	check(gallery.eyes.state==WatcherEyes.State.OPEN and gallery.eyes.is_awake() and gallery.knocks==3,"well eyes fully open on the third reply")
	var miner_gaze: Vector2 = gallery.eyes.goal_look
	check(has_voice(p.throwing,"watch.wav"),"watcher breath accompanies the opened eyes")
	check(gallery.eyes.theme_player.playing and gallery.eyes.theme_player.volume_db > -35.0
		and gallery.eyes.theme_player.stream.resource_path.get_file()=="watcher_theme.wav",
		"an uneasy low theme rises with the watcher")
	await shot("eyes")
	await frames(225)
	check(gallery.eyes.is_awake() and gallery.eye_winch_look and gallery.eyes.goal_look.y < -0.9 and gallery.eyes.goal_look.x < -0.7 and gallery.eyes.blinks_seen >= 1,
		"watcher glances up at the hoist wheel and blinks")
	var wheel_gaze: Vector2 = gallery.eyes.goal_look
	check(wheel_gaze.y < miner_gaze.y - 0.35,"well eyes lift from the miner to the wheel")
	await shot("eyes-winch")
	check(gallery.knocks==3 and not gallery.prompt.visible and gallery.deck.collision_layer==0,"three replies before boarding")
	check(gallery.indicated_key(gallery.CALL)==gallery.CALL,"lift handle unlocked after three replies")
	await aim_at(gallery.CALL,202)
	check(gallery.eye_lever_look and gallery.eye_closing and gallery.released and gallery.travel > 0.0,
		"watcher follows the lever and withdraws as the cage wakes")
	check(gallery.eyes.goal_look.y > wheel_gaze.y + 0.15,"well eyes lower toward the released lever")
	await shot("cage-up")
	await frames(200)
	check(gallery.travel==1 and gallery.deck.collision_layer==1 and not gallery.prompt.visible,"cage docked, boarding required")
	check(not gallery.eyes.is_active(),"watcher is gone before the cage docks")
	for frame in 200:
		await physics_frame
		if not gallery.eyes.theme_player.playing:
			break
	check(not gallery.eyes.theme_player.playing,"watcher theme dies away with the eyes")
	await move_to(20612)
	check(gallery.prompt.visible,"enter the cage")
	await shot("lift")

func check_ore_clearance() -> void:
	var clearance := INF
	var all_out := true
	for j in gallery.LOAD.size():
		var rock: Vector3 = gallery.LOAD[j]
		var crossed := false
		for frame in range(390,1001):
			var f := frame/1000.0
			var local: Vector2 = (gallery.ore_position(j,f)-gallery.PIVOT).rotated(-gallery.bucket_angle(f))
			if not crossed and local.y<=-68:
				crossed = true
				all_out = all_out and absf(local.x)+rock.z<137
			for side in 3:
				var q := Geometry2D.get_closest_point_to_segment(local,gallery.BUCKET[side],gallery.BUCKET[side+1])
				clearance = minf(clearance,q.distance_to(local)-rock.z)
		all_out = all_out and crossed
	check(all_out and clearance>=5,"all rocks exit through mouth, wall clearance "+str(clearance))

var rear_growls: Array[String] = []

func note_wall_voice(voice: Node) -> void:
	if not voice is AudioStreamPlayer2D:
		return
	if not voice.stream:
		return
	var clip: String = voice.stream.resource_path.get_file()
	if clip.begins_with("seam_"):
		rear_growls.append(clip)
		check(voice.global_position.x < minf(p.position.x,world.camera.get_screen_center_position().x),
			"growl left of miner and camera: "+clip)

func depths() -> void:
	check_ore_clearance()
	await frames(65)
	await move_to(22530)
	await shoot(-27,0.77,160)
	check(gallery.load_count==0,"brushing the counterweight can't fill it")
	await shoot(-64,0.54,198)
	check(gallery.load_count==1 and gallery.progress[0]<0,"first load takes up slack")
	await shoot(-64,0.54,200)
	check(gallery.progress[0]==0 and gallery.platforms[0].position.y==1050,"lift waits for passenger")
	await move_to(22728)
	await frames(85)
	await shot("hoist")
	await frames(245)
	check(gallery.done(0) and absf(p.position.y-730)<2,"counterweight")
	if failures: return
	await move_to(23550)
	await shoot(-32,0.86,143)
	check(gallery.miss>0 and gallery.causeway.collision_layer==0,"open chute drops the rock")
	await shot("spill")
	await frames(180)
	check(gallery.miss<0 and gallery.progress[1]<0,"hopper feeds next rock")
	await move_to(24067)
	await aim_at(gallery.GUIDE)
	check(gallery.route_set,"set deflector from pit side")
	await back_to(23550)
	await aim_at(gallery.POINTS[1],250)
	await shot("ore")
	await frames(300)
	check(gallery.done(1),"boulder and hopper")
	if failures: return
	await move_to(24940)
	var painting = gallery.encounter
	check(painting.z_index == -2 and painting.get_index() < p.throwing.get_index()
		and painting.get_index() > world.strata.get_index(), "wet pigment stays behind throw feedback")
	check(painting.water_edge.size() == 73 and painting.water_edge[0].x == gallery.BASIN.position.x
		and painting.water_edge[-1].x == gallery.BASIN.end.x
		and painting.water_edge[49].y < painting.position.y+160, "the full basin conceals the lamp and eye")
	await shot("reservoir")
	await aim_at(gallery.POINTS[2],1)
	var lit_at_impact := false
	var dimming := false
	var last_y: float = gallery.basin_surface()
	var draining := true
	var partial := false
	var raised_while_draining := false
	var join_error := 0.0
	var slope_error := 0.0
	for frame in 304:
		await physics_frame
		var y: float = gallery.basin_surface()
		draining = draining and y>=last_y
		if gallery.progress[2] >= 0.24 and gallery.progress[2] < 0.86:
			var lip: Vector2 = painting.water_edge[0]
			var next: Vector2 = painting.water_edge[1]
			var g: float = gallery.progress[2]
			var jet: float = gallery.BED-gallery.stream_height(lip.x,g)
			join_error = maxf(join_error,absf(jet-lip.y))
			var upstream := (next.y-lip.y)/(next.x-lip.x)
			var downstream: float = jet-gallery.water_y(lip.x-1,g)
			slope_error = maxf(slope_error,absf(upstream-downstream))
		if gallery.progress[2] > 0.5 and gallery.progress[2] < 0.8:
			raised_while_draining = gallery.sluice_bottom().y < 150 and gallery.sluice.collision_layer == 1
		if y>485 and y<535:
			partial = partial or absf(painting.water_edge[49].y-gallery.pool_y(
				painting.water_edge[49].x,gallery.progress[2])) < 0.1
		last_y = y
		if p.washing and p.lit:
			lit_at_impact = true
			dimming = dimming or (p.wash_flame>0 and p.wash_flame<1)
	check(partial and join_error<0.01 and slope_error<0.02,
		"continuous flood surface at sluice, gap %.4f slope difference %.4f" % [join_error,slope_error])
	check(raised_while_draining,"raised sluice clears the light while the flood still blocks passage")
	check(lit_at_impact and dimming,"torch fades during fall")
	check(draining and last_y==730 and gallery.stream_height(24900,1)==0,"basin and flood drain completely")
	check(gallery.done(2),"open sluice")
	check(partial and painting.water_edge[49].y == 730,"moving water masks the mural until the pool drains")
	check(p.washing and not p.lit and p.position.x<24910,"sluice burst knocks the miner back and puts out the torch")
	await shot("sluice")
	check(gallery.can_unhook() and not gallery.returning,"open sluice leaves raft moored")
	for i in 300:
		await physics_frame
		if not p.washing:
			break
	check(not p.washing and not p.lit and p.is_on_floor() and p.position.x<24740,"the miner gets back up after the wash")
	if failures: return
	await move_to(25830)
	check(p.lit and gallery.encounter.visible,"relit torch reaches the revealed wall")
	await shot("first-sight")
	# Run the second flood in the focused test to keep the full route under 16000 frames.
	if "--depths" in OS.get_cmdline_user_args():
		# Return to the pre-flood fire before the raft checkpoint is reached.
		world.reset()
		await frames(12)
		check(not gallery.done(2) and painting.water_edge[49].y < painting.position.y+160
			and gallery.sluice.collision_layer == 1, "reset refills basin and hides the painting")
		await move_to(25255)
		await aim_at(gallery.POINTS[2],1)
		for i in 720:
			await physics_frame
			if gallery.done(2) and not p.washing:
				break
		check(gallery.done(2) and not p.washing,"sluice reopens after reset")
	await move_to(26860,80)
	await frames(120)
	var latch: Vector2 = gallery.POINTS[3]
	check(gallery.aboard(gallery.platforms[1]) and gallery.can_unhook() and gallery.platforms[1].position.x==26796,
		"boarding alone cannot unhook the raft")
	await shot("moored")
	await aim_at(latch,100)
	check(gallery.progress[3]>0,"hitting the mooring releases the raft")
	if failures: return
	await back_to(26700,true)
	await frames(300)
	check(gallery.can_unhook() and gallery.platforms[1].position.x==26796,"abandoned raft returns and hooks back on")
	await back_to(26590)
	await aim_at(latch,125)
	check(gallery.progress[3]==0,"early release waits at bank")
	world.reset()
	await frames(12)
	check(gallery.can_unhook(),"checkpoint restores the chain")
	check(painting.water_edge[49].y == 730 and gallery.done(2),"raft checkpoint leaves the painting exposed")
	await move_to(26860,80)
	await aim_at(latch,107)
	await shot("raft")
	await frames(490)
	check(gallery.progress[3]>0.4 and gallery.progress[3]<0.65 and gallery.aboard(gallery.platforms[1]),"quiet drift carries passenger")
	await shot("drift")
	for i in 750:
		await physics_frame
		if gallery.done(3):
			break
	check(gallery.done(3) and p.position.x>27400,"ride current")
	await frames(2)
	await shot("locks")
	for i in 600:
		await physics_frame
		if gallery.done(4):
			break
	await frames(8)
	check(gallery.done(4) and absf(p.position.y-430)<2,"arrival raises the raft with its passenger")
	if failures: return
	await move_to(28410)
	await frames(90)
	var trip: Vector2 = gallery.POINTS[5]
	check(p.lit and gallery.light(trip)==0 and gallery.light(gallery.vent_tip())==0 and gallery.strength(5)==0,
		"passing torch cannot reveal the high vent or its chain")
	await shot("vent-dark")
	await move_to(29200)
	await aim_at(gallery.POINTS[6],161)
	check(gallery.glow(trip)>0 and gallery.resonance[5]>0,"stalled fan reveals the high bypass by echo")
	await shot("vent-reply")
	check(not gallery.done(6) and not gallery.done(5),"fan stalls while the bypass is open")
	await move_to(29800)
	await shoot(-90,0.15,261)
	check(not gallery.done(7),"weak air stream cannot lift stone")
	await back_to(29000)
	await back_to(28220)
	await aim_at(trip,1)
	for i in 150:
		await physics_frame
		if gallery.progress[5]>=0:
			break
	check(gallery.progress[5]>=0,"charged stone reaches the raised release")
	await frames(80)
	check(gallery.done(5),"close bypass")
	await back_to(28015)
	check(p.lit,"relight at refuge")
	await move_to(29180)
	await aim_at(gallery.POINTS[6],161)
	check(gallery.done(6),"sealed bypass starts the fan")
	await move_to(30000)
	var fire = world.workings.lights[gallery.hearths.find(gallery.FAN_HEARTH)]
	check(not fire.visible and fire.modulate.a==0,"closed boards hide the burning brazier and its halo")
	await shot("shutter-closed")
	await back_to(29800)
	await shot("wind")
	await shoot(-90,0.15,1)
	for i in 300:
		await physics_frame
		if gallery.progress[7]>0.45:
			break
	var gate = gallery.shutter
	var low: Dictionary = p.throwing.cast_ray(Vector2(30000,310),Vector2(30140,310))
	var high: Dictionary = p.throwing.cast_ray(Vector2(30000,40),Vector2(30140,40))
	check(gallery.progress[7]<0.6 and low.is_empty() and high.get("collider")==gate,
		"only the raised boards still block torch rays during travel")
	await shot("lifting")
	await frames(180)
	check(gallery.done(7),"wind carries stone")
	if failures: return
	await move_to(30000)
	check(fire.visible and fire.modulate.a>0.9,"open shutter reveals the brazier at the same distance")
	await shot("shutter-open")
	p.throwing.child_entered_tree.connect(note_wall_voice)
	await move_to(30240)
	check(rear_growls.is_empty(),"approaching the wall does not wake the growl")
	await shoot(0,0.65,140)
	check(rear_growls == ["seam_1.wav"],"first strike wakes a distant growl")
	check(not gallery.seam_found and gallery.seam_hits==1,"first blow still sounds solid")
	await shoot(0,0.65,132)
	check(rear_growls == ["seam_1.wav"],"second strike adds no growl")
	check(not gallery.seam_found and gallery.seam_hits==2,"repeated blows sound more hollow")
	await shoot(0,0.65,140)
	check(rear_growls == ["seam_1.wav"],"hollow echo stays clear of a new growl")
	await shot("hollow")
	check(gallery.seam_found and not gallery.seam_split and gallery.progress[8]<0,"the wall reveals its cavity only after three knocks")
	await shoot(0,0.65,1)
	for i in 160:
		await physics_frame
		if gallery.progress[8]>=0:
			break
	await frames(60)
	check(rear_growls == ["seam_1.wav","seam_4.wav"],"breaking the wall triggers the second growl")
	check(gallery.shell.collision_layer==4 and gallery.progress[8]<gallery.PATH_CLEAR,
		"broken wall no longer shades the gap before the path clears")
	await frames(60)
	check(gallery.progress[8]>gallery.PATH_CLEAR and not gallery.done(8) and gallery.shell.collision_layer==0,
		"wall opens while the last fragments are still falling")
	var last_impact := 0.0
	var steady := true
	for j in gallery.SHARDS.size():
		var hit: float = gallery.impact_time(j)
		last_impact = maxf(last_impact,hit)
		var before: Vector3 = gallery.shard_pose(j,gallery.COLLAPSE_TIME-0.001)
		var final_pose: Vector3 = gallery.shard_pose(j,gallery.COLLAPSE_TIME)
		steady = steady and before.is_equal_approx(final_pose)
	check(last_impact-gallery.impact_time(18)>0.7 and steady,"staggered impacts settle without snapping")
	await shot("falling")
	for i in 200:
		await physics_frame
		if gallery.done(8):
			break
	check(gallery.done(8),"the cracked shell gives way")
	var rubble_ready := true
	for body in gallery.rubble_blocks:
		rubble_ready = rubble_ready and body.collision_layer==1
	check(gallery.shell.collision_layer==0 and rubble_ready,"rubble fills the path")
	if failures: return
	await shot("rubble")
	check(rear_growls.size()==2,"falling debris never repeats the growl")
	await hop_to(31055,30550)
	if not failures:
		await enter_sealed()

func enter_sealed() -> void:
	await shot("depths-exit")
	press_e()
	press_e()
	await frames(120)
	check(world.transitioning and p.entering and world.blackout.material == null
		and world.blackout.color.r == 0 and world.blackout.color.a > 0.4,
		"the mine gate fades to black without daylight")
	await shot("depths-crossing")
	await frames(280)
	if current_scene.name != "SealedGallery":
		failures += 1
		push_error("Expected the sealed gallery after the depths")
		return
	world = current_scene
	p = world.miner
	gallery = world.machinery
	check(world.chapter == 4 and world.checkpoint == gallery.START and p.is_on_floor()
		and p.position.distance_to(gallery.START)<8 and p.lit and not gallery.lamps.lit
		and gallery.stage == gallery.Stage.ENTRY, "arrive with only the torch left of the locked gate")
	check(not world.transitioning and not p.entering and p.scale == Vector2.ONE
		and p.throwing.is_processing_unhandled_input() and p.throwing.stones.is_empty()
		and p.throwing.waves.is_empty(), "fresh controls and no carried stones or echoes")
	var title = world.chapter_title
	check(title != null and title.text == "第四章　·　封禁之地" and title.modulate.a > 0.85
		and world.blackout.color.a == 0, "chapter four title over the playable gallery")
	await shot("title-four")
	await aim_at(gallery.boss.position,88)
	check(gallery.last_hit > 0 and not gallery.delayed.is_empty(), "first throw reaches the iron seal")
	await move_to(1180)
	press_e()
	check(not world.transitioning and gallery.stage == gallery.Stage.ENTRY, "giant gate stays locked")
	await frames(180)
	world.reset()
	await frames(90)
	check(p.position.distance_to(gallery.START)<8 and not title.visible and not gallery.lamps.lit,
		"reset stays in chapter four without replaying the title")
