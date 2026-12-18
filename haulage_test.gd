extends SceneTree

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

func run() -> void:
	if not "--depths" in OS.get_cmdline_user_args():
		await haulage()
		if not failures:
			press_e()
			await frames(194)
	else:
		change_scene_to_file("res://depths.tscn")
		await scene_changed
	if not failures and current_scene.name=="Depths":
		world = current_scene
		p = world.miner
		gallery = world.machinery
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

func exercise_room(c) -> void:
	var x: float = c.x0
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
	await aim_at(c.brake)
	check(c.state==c.State.ROLLING,"brake release")
	await aim_at(c.lever)
	check(c.side!=c.heavy,"moving car locks points")
	await frames(115)
	await shot("run"+str(x))
	await frames(760)
	check(c.state==c.State.PARKED and not c.latched,"return from buffer or blocked track")
	await aim_at(c.lever)
	await aim_at(c.lever)
	check(c.side!=c.heavy,"can reverse points at rest")
	await aim_at(c.lever)
	check(c.side==c.heavy,"change points")
	await shot("blade"+str(x))
	await aim_at(c.brake,480)
	await shot("press"+str(x))
	await frames(720)
	if c.heavy:
		check(c.state==c.State.PARKED and c.latched and c.press==0,"bridge locked after return")
		await aim_at(c.lever)
		check(not c.side,"select main line")
		await aim_at(c.brake,700)
	check(c.state==c.State.BROKEN and c.wall.collision_layer==0,"gate opens")
	await frames(8)
	await shot("gate"+str(x))
	await move_to(x+1200)
	await frames(30)
	check(absf(p.position.y-1010)<3,"descend along staging")
	await move_to(x+1370)

func haulage() -> void:
	change_scene_to_file("res://second.tscn")
	await scene_changed
	world = current_scene
	p = world.miner
	gallery = world.machinery
	await frames(36)
	await frames(90)
	await shot("start")
	await move_to(13010)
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
	await move_to(15977)
	check(p.lit and world.checkpoint.x==15900,"fire restored")
	var first = gallery.carts[0]
	var second = gallery.carts[1]
	await exercise_room(first)
	if failures: return
	await move_to(18233)
	await move_to(second.x0+1020)
	# Exercise cancellation while the branch is loaded, independent of the
	# normal playthrough below. Do not let delayed knocks survive reset.
	second.contact(second.lever,second.lever,null)
	second.contact(second.brake,second.brake,null)
	await frames(455)
	check(second.state==second.State.STOPPED and second.press>0,"loaded plate before reset")
	world.reset()
	await frames(42)
	check(gallery.delayed.is_empty() and gallery.pulses.is_empty() and second.press==0 and second.state==second.State.PARKED and not second.latched and not second.side and first.state==first.State.BROKEN,"checkpoint reconstruction")
	await exercise_room(second)
	await move_to(20440)
	await shoot(23,0.27,540)
	await shot("eyes")
	await frames(225)
	check(gallery.knocks==3 and gallery.prompt.visible,"three replies")
	await shot("lift")

func depths() -> void:
	await frames(30)
	await move_to(22530)
	await shoot(-30,0.82,200)
	check(gallery.progress[0]==0 and gallery.platforms[0].position.y==1050,"lift waits for passenger")
	await shot("hoist")
	await move_to(22728)
	await frames(320)
	check(gallery.done(0) and absf(p.position.y-730)<2,"counterweight")
	await move_to(23550)
	await shoot(-32,0.86,215)
	await shot("ore")
	await frames(312)
	check(gallery.done(1),"boulder and hopper")
	await move_to(25124)
	await shoot(-16,0.58,147)
	await shot("sluice")
	await frames(181)
	check(gallery.done(2),"drain")
	await move_to(26180)
	await shoot(-2,0.5,193)
	check(gallery.progress[3]==0,"raft waits for passenger")
	await move_to(26400,34)
	await frames(478)
	check(gallery.done(3) and p.position.x>26900,"ride current")
	await shot("raft")
	await shoot(-32,0.57,380)
	check(gallery.done(4) and absf(p.position.y-430)<2,"raise water")
	await move_to(27720)
	await shoot(-31,0.75,194)
	await move_to(28360)
	check(gallery.done(5) and p.lit,"cover draft")
	await move_to(28700)
	await shoot(-10,0.66,161)
	check(gallery.done(6),"open fan")
	await move_to(29300)
	await shot("wind")
	await shoot(-90,0.15,369)
	check(gallery.done(7),"wind carries stone")
	await move_to(29740)
	await shoot(-15,0.67,135)
	await shot("hollow")
	check(gallery.resonance[8]>0 and gallery.progress[8]<0,"double echo")
	await shoot(0,0.53,205)
	check(gallery.done(8),"open hidden tunnel")
	await move_to(30555)
	if not failures:
		press_e()
		await frames(277)
		if current_scene.name!="Ending":
			failures += 1
