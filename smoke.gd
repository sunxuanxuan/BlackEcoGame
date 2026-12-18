extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var mine = load("res://mine.tscn").instantiate()
	root.add_child(mine)
	var player = mine.miner
	player.set_physics_process(false)
	var jumps := [485,2515]
	for i in 1300:
		await physics_frame
		var jump: bool = jumps.size()>0 and player.position.x >= jumps.front()
		if jump:
			jumps.pop_front()
		player.step_motion(1.0/120,1 if i>30 else 0,jump)
		if i == 25 and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://preview.png")
		if player.position.x > 3200 and player.is_on_floor():
			print("Passed all gaps ",player.position)
			player.position = Vector2(2650,1190)
			player.velocity = Vector2(0,1000)
			for frame in 20:
				await physics_frame
				player.step_motion(1.0/120,0,false)
			await physics_frame
			await physics_frame
			var passed := absf(player.position.x-1780)<2
			mine.queue_free()
			await create_timer(0.4).timeout
			quit(0 if passed else 1)
			return
	print("Traversal failed ",player.position)
	quit(1)
