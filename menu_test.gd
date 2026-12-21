extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func press_escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func press_numbers() -> void:
	for key in range(KEY_1, KEY_5 + 1):
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		root.push_input(event)
		event.pressed = false
		root.push_input(event)
	await process_frame
	await process_frame

func run() -> void:
	change_scene_to_file("res://menu.tscn")
	await scene_changed
	for cycle in 2:
		assert(current_scene.music != null)
		assert(current_scene.music.name == "MenuMusic" and current_scene.music.playing)
		assert(current_scene.music.stream is AudioStreamWAV)
		assert(current_scene.music.stream.get_length() > 40.0)
		assert(current_scene.music.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
		assert(current_scene.music.stream.loop_end > current_scene.music.stream.mix_rate * 40)
		assert(is_equal_approx(current_scene.music.volume_db,-24.0))
		for frame in 480:
			await physics_frame
		assert(current_scene.portrait.position == Vector2(1330,752))
		if DisplayServer.get_name() != "headless":
			root.get_texture().get_image().save_png("/tmp/black-menu.png")
		var click := InputEventMouseButton.new()
		click.position = Vector2(60,60)
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		root.push_input(click)
		await scene_changed
		assert(current_scene.checkpoint.x == 0 and current_scene.miner.waking >= 0)
		var intro = current_scene.get_child(-1)
		press_escape()
		await physics_frame
		await physics_frame
		assert(current_scene.miner.waking < 0 and not intro.chapter_title.visible)
		current_scene.checkpoint = Vector2(3500,615)
		press_escape()
		await process_frame
		assert(paused)
		var focused := root.gui_get_focus_owner() as Button
		assert(focused != null and focused.text == "继续游戏")
		for i in 14:
			await process_frame
		assert(is_equal_approx(focused.get_parent().get_parent().modulate.a,1.0))
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/be-pause.png")
		press_escape()
		assert(not paused)
		press_escape()
		await process_frame
		root.gui_get_focus_owner().get_parent().get_child(1).pressed.emit()
		await scene_changed
		assert(not paused and current_scene.name == "Menu")
	await press_numbers()
	assert(current_scene.name=="Menu" and not current_scene.starting)
	var accept := InputEventKey.new()
	accept.keycode = KEY_ENTER
	accept.pressed = true
	root.push_input(accept)
	await scene_changed
	assert(current_scene.chapter==1 and current_scene.miner.waking>=0)
	for scene in ["mine", "second", "depths", "spill_preview", "sealed"]:
		if scene != "mine":
			change_scene_to_file("res://"+scene+".tscn")
			await scene_changed
			await process_frame
			await process_frame
		var world = current_scene
		var checkpoint: Vector2 = world.checkpoint
		var start: Vector2 = world.miner.position
		await press_numbers()
		assert(current_scene == world and world.checkpoint == checkpoint)
		assert(absf(world.miner.position.x - start.x) < 1.0)
	print("Number keys do not skip chapters or checkpoints")
	press_escape()
	await process_frame
	assert(paused)
	root.gui_get_focus_owner().get_parent().get_child(1).pressed.emit()
	await scene_changed
	assert(not paused and current_scene.name == "Menu")
	print("Menu restart cycles passed")
	current_scene.queue_free()
	for frame in 24:
		OS.delay_msec(10)
		await process_frame
	quit()
