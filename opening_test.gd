extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var mine = load("res://mine.tscn").instantiate()
	root.add_child(mine)
	var p = mine.miner
	var guide = mine.get_child(-1)
	for i in 1060:
		await physics_frame
		if i==240:
			assert(guide.chapter_title.text=="第一章　·　坍塌矿道")
			assert(guide.chapter_title.modulate.a>0.85 and guide.caption.modulate.a==0)
		if i==830:
			assert(not guide.chapter_title.visible and guide.caption.modulate.a>0.95)
		if i in [240,406,830] and DisplayServer.get_name() != "headless":
			root.get_texture().get_image().save_png("/tmp/intro%d.png"%i)
	assert(p.guided)
	var hits := []
	p.throwing.impact.connect(func(kind,_point): hits.append(kind))
	Input.action_press("ui_right")
	for i in 200:
		await physics_frame
	print("stop ",p.position)
	Input.action_release("ui_right")
	for i in 200:
		await physics_frame
	print("feedback ",guide.clue)
	assert(hits.count("pit") == 1 and not guide.clue.is_empty())
	assert(p.throwing.waves.size() >= 2)
	for count in [2,3]:
		for i in 360:
			await physics_frame
		assert(hits.count("pit") == count)
		assert(p.throwing.waves.size() >= 2)
	print("Repeated pit hits ",hits)
	Input.action_press("ui_left")
	for i in 12:
		await physics_frame
	Input.action_release("ui_left")
	for i in 480:
		await physics_frame
	assert(hits.count("pit") == 3 and guide.demo_finished)
	print("Demo stopped at ",p.position)
	Input.action_press("ui_right")
	Input.action_press("ui_up")
	for i in 130:
		await physics_frame
	print("landing ",p.position)
	assert(not p.guided and p.is_on_floor() and mine.deaths == 0)
	mine.queue_free()
	await create_timer(0.25,true,false,true).timeout
	quit()
