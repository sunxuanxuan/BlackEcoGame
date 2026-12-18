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
	press_e()
	assert(not mine.transitioning)
	mine.checkpoint = Vector2(10175,1105)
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
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("/tmp/daybreak.png")
	await scene_changed
	if not "--demo" in OS.get_cmdline_user_args():
		assert(current_scene.name=="SecondMine" and current_scene.chapter==2)
		for i in 120:
			await physics_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/entry-gate.png")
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
	quit()

func make_escape() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	return event
