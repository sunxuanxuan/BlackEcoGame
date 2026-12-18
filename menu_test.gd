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

func run() -> void:
	change_scene_to_file("res://menu.tscn")
	await scene_changed
	for cycle in 2:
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
		press_escape()
		await physics_frame
		await physics_frame
		assert(current_scene.miner.waking < 0)
		current_scene.checkpoint = Vector2(3500,615)
		press_escape()
		await process_frame
		assert(paused)
		press_escape()
		assert(not paused)
		press_escape()
		await process_frame
		root.gui_get_focus_owner().get_parent().get_child(1).pressed.emit()
		await scene_changed
		assert(not paused and current_scene.name == "Menu")
	print("Menu restart cycles passed")
	quit()
