extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func press_e() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func run() -> void:
	change_scene_to_file("res://mine.tscn")
	await scene_changed
	var mine = current_scene
	for i in 12:
		await physics_frame
	for child in mine.get_children():
		if child.get_script() == preload("res://gate.gd"):
			# The gate sits below the strata linework and the echo/contact
			# layer so its artwork cannot hide either feedback.
			assert(child.z_index < mine.miner.throwing.z_index and child.z_index < mine.strata.z_index)
	press_e()
	assert(not mine.transitioning)
	mine.checkpoint = mine.machinery.exit_point-Vector2(90,15)
	mine.reset()
	for i in 80:
		await physics_frame
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("/tmp/gate.png")
	press_e()
	press_e()
	assert(mine.transitioning)
	for i in 150:
		await physics_frame
	# Entering keeps the side-on last step; it must not turn to a splayed front
	# view with the torch overhead.
	assert(mine.miner.turn > 0.99 and absf(mine.miner.front) < 0.01 and mine.miner.enter_hold > 0.99)
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("/tmp/daybreak.png")
	await scene_changed
	if not "--demo" in OS.get_cmdline_user_args():
		assert(current_scene.name=="SecondMine" and current_scene.chapter==2)
		var entry=null
		for child in current_scene.get_children():
			if child.get_script()==preload("res://gate.gd"):
				entry=child
		assert(entry!=null and entry.position==Vector2(8900,800) and current_scene.checkpoint.x==9020)
		var title := current_scene.find_child("ChapterTitle",true,false) as Label
		assert(title!=null and title.text=="第二章　·　废弃矿场")
		for i in 144:
			await physics_frame
		assert(title.modulate.a>0.85 and title.visible)
		var screen_pos := title.get_global_transform_with_canvas().origin
		assert(screen_pos==Vector2(720,304))
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/entry-gate.png")
		Input.action_press("ui_right")
		for i in 60:
			await physics_frame
		Input.action_release("ui_right")
		for i in 140:
			await physics_frame
		assert(current_scene.miner.position.x>8240 and title.get_global_transform_with_canvas().origin==screen_pos)
		assert(not title.visible)
		for i in 150:
			await physics_frame
		assert(not title.visible)
		current_scene.queue_free()
		for frame in 24:
			OS.delay_msec(10)
			await process_frame
		print("Gate to haulage gallery passed")
		quit()
		return
	assert(current_scene.name == "Ending" and not paused)
	root.push_input(make_escape())
	assert(not current_scene.leaving)
	for i in 750:
		await physics_frame
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("/tmp/demo_end.png")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click)
	assert(current_scene.leaving)
	await scene_changed
	assert(current_scene.name == "Menu")
	current_scene.start()
	await scene_changed
	assert(current_scene.chapter == 1 and current_scene.checkpoint.x == 0)
	print("Gate, daylight, ending and restart passed")
	current_scene.queue_free()
	for frame in 24:
		OS.delay_msec(10)
		await process_frame
	quit()

func make_escape() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	return event
