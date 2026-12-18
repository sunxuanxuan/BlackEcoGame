extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var mine = load("res://mine.tscn").instantiate()
	root.add_child(mine)
	var cave = mine.get_child(-1)
	cave.drip_timer = 0.45
	cave.bat_timer = 0.64
	var events := {}
	for i in 250:
		await physics_frame
		for child in cave.get_children():
			if child is AudioStreamPlayer2D and child.playing:
				events[child.stream.resource_path] = true
		if i == 134:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://cave_preview.png")
	var success: bool = events.size()==2 and cave.music.playing
	print(events," loop playing: ",cave.music.playing)
	mine.queue_free()
	await create_timer(0.4).timeout
	quit(0 if success else 1)
