extends SceneTree

var hits := []
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var mine = load("res://mine.tscn").instantiate()
	root.add_child(mine)
	var t = mine.miner.throwing
	t.impact.connect(func(kind,point): hits.append(kind))
	for i in 32:
		await physics_frame
	# A wall strike near the dead-end floor must stop at the corner.
	var wall = t.cast_ray(Vector2(7990,1090),Vector2(8160,1090))
	t.strike(wall.position+wall.normal*0.65,wall.normal,"wall",1,true)
	var wave = t.waves.back()
	var longest := 0
	for line in wave.lines:
		longest = maxi(longest,line.size())
		for point in line:
			assert(point.y < 1127)
	assert(longest > 15)
	assert(wave.limits[0] < 2 and wave.limits[t.ARC_STEPS/4] < 55)
	assert(wave.limits[t.ARC_STEPS/2] > 120 and wave.limits[5*t.ARC_STEPS/8] > 120)
	t.reset()
	t.reveal_shaft(Vector2(630,740))
	assert(t.waves.size() == 2)
	for lip in t.waves:
		for line in lip.lines:
			assert(line.size() > 20)
	print("Corner clipping and shaft contours passed")
	for test in [["floor",Vector2(180,440),Vector2(200,0)],["wall",Vector2(0,464),Vector2(-1180,0)],["ceiling",Vector2(0,460),Vector2(0,-1170)],["slope",Vector2(1040,420),Vector2(0,0)],["pit",Vector2(640,490),Vector2(0,0)],["floor",Vector2(3900,510),Vector2.ZERO],["pit",Vector2(4550,750),Vector2.ZERO],["floor",Vector2(5240,740),Vector2.ZERO],["pit",Vector2(5710,995),Vector2.ZERO],["floor",Vector2(6820,810),Vector2.ZERO],["floor",Vector2(7430,1080),Vector2.ZERO],["floor",Vector2(7660,990),Vector2.ZERO],["wall",Vector2(7980,970),Vector2(960,0)],["floor",Vector2(7660,1290),Vector2.ZERO],["slope",Vector2(8450,1180),Vector2.ZERO]]:
		t.reset()
		hits.clear()
		t.launch(test[1],test[2])
		for i in 150:
			await physics_frame
		print(test[0]," -> ",hits)
		if hits.is_empty() or hits[0]!=test[0]:
			quit(1)
			return
	t.reset()
	hits.clear()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	t._unhandled_input(click)
	for i in 82:
		await physics_frame
	click.pressed = false
	t._unhandled_input(click)
	t.aim = Vector2(1,-0.5).normalized()
	for i in 220:
		await physics_frame
		if i==33 and t.stones.size()!=1:
			quit(1)
			return
		if i==166 and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://throw_preview.png")
	print("charged: ",hits)
	var ok := hits.size()>0
	t.reset()
	click.pressed = true
	root.push_input(click)
	await physics_frame
	ok = ok and t.aiming
	var cancel := InputEventMouseButton.new()
	cancel.button_index = MOUSE_BUTTON_RIGHT
	cancel.pressed = true
	root.push_input(cancel)
	await physics_frame
	ok = ok and not t.active()
	for attempt in 2:
		root.push_input(click)
		var release := click.duplicate()
		release.pressed = false
		root.push_input(release)
		t.aim = Vector2.RIGHT
		var count := 0
		for i in 68:
			await physics_frame
			if t.released and i < 32:
				count = t.stones.size()
		ok = ok and count == 1
		t.reset()
	print("input checks: ",ok)
	mine.queue_free()
	await create_timer(0.35).timeout
	quit(0 if ok else 1)
