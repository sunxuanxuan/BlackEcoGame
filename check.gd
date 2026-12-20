extends SceneTree

var failures := 0
var max_slide := 0.0
var contacts := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1

func step(p,direction: int,jump := false) -> void:
	var before := []
	for boot in p.boots:
		before.append(p.position.x+boot.x if boot.planted else null)
	p.step_motion(1.0/120,direction,jump)
	for i in 2:
		var boot = p.boots[i]
		if before[i]!=null and boot.planted:
			max_slide = maxf(max_slide,absf(p.position.x+boot.x-before[i]))
			contacts += 1

func run() -> void:
	var mine = load("res://mine.tscn").instantiate()
	root.add_child(mine)
	var p = mine.miner
	p.set_physics_process(false)
	for i in 510:
		await physics_frame
		step(p,1 if i<162 else -1)
		if i in [90,151,238,505] and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://check%d.png"%i)
	check(contacts>200 and max_slide<0.02,"both directions, max support drift "+str(max_slide))
	mine.queue_free()
	await process_frame
	change_scene_to_file("res://second.tscn")
	await scene_changed
	mine = current_scene
	p = mine.miner
	p.set_physics_process(false)
	mine.checkpoint = Vector2(11850,795)
	mine.reset()
	var last := 0.0
	var steps := 0
	var reverse := 0
	var compressed := false
	var hopped := false
	for i in 440:
		await physics_frame
		if i==118:
			p.throwing.aim = Vector2.LEFT
			p.throwing.elapsed = 0
			p.throwing.charge = 1
		var phase: float = fmod(p.gait,0.5)
		var hop: bool = i==205 or (not hopped and p.is_on_floor() and p.position.x>=12270)
		hopped = hopped or hop
		step(p,1 if i>=20 and i<310 else 0,hop)
		# The new pit shortens the flat run; keep sampling the stride after landing.
		if i in range(52,310) and fmod(p.gait,0.5)<phase:
			if last>0 and absf(p.position.x-last-96)<3.2:
				steps += 1
			last = p.position.x
		if p.turn==-1 and p.velocity.x>360 and (p.boots[0].planted or p.boots[1].planted):
			reverse += 1
		if hopped and p.compression>5:
			compressed = true
	check(steps>=3 and reverse>15,"96-unit steps and backward throw")
	check(compressed and p.is_on_floor() and p.settling==0 and p.boots[0].lift==0 and p.boots[1].lift==0,
		"jump, landing and stop")
	check(max_slide<0.02,"support drift through throw and braking "+str(max_slide))
	mine.checkpoint = Vector2(15370,725)
	mine.reset()
	var climbs := 0
	var descents := 0
	var stretch := 0.0
	for i in 305:
		await physics_frame
		step(p,1 if i<145 else -1)
		if absf(p.slope)<0.6 or absf(p.turn)<1 or p.stride<0.9:
			continue
		if p.heading>0:
			descents += 1
		else:
			climbs += 1
		var hip := Vector2(0,-85+p.bob)
		for boot in p.boots:
			var ankle: Vector2 = p.ankle(boot)
			var knee: Vector2 = p.knee_position(hip,ankle)
			stretch = maxf(stretch,absf(hip.distance_to(knee)+knee.distance_to(ankle)-81))
	check(climbs>50 and descents>50 and stretch<0.1,"slope stride, leg length error "+str(stretch))
	mine.reset()
	check(p.stride==0 and p.settling==0 and p.boots[0].x==12 and p.boots[1].x==-12,"checkpoint clears step")
	mine.queue_free()
	await create_timer(0.4).timeout
	print("Gait failures: ",failures)
	quit(1 if failures else 0)
