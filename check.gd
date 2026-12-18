extends SceneTree
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var mine = load("res://mine.tscn").instantiate()
	root.add_child(mine)
	var p = mine.miner
	p.set_physics_process(false)
	for i in 510:
		await physics_frame
		var old_x: float = p.position.x
		var phase: float = fmod(p.gait,0.5)
		var planted: float = old_x+p.facing*p.foot(phase,1).x
		p.step_motion(1.0/120,1 if i<162 else -1,false)
		if i in [90, 151, 238, 505]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://check%d.png"%i)
		if i in range(30,70) or i in range(255,290):
			var next: float = fmod(p.gait,0.5)
			if next>phase and absf(planted-p.position.x-p.facing*p.foot(next,1).x)>0.02:
				quit(1)
				return
	print("Both directions passed")
	mine.queue_free()
	await create_timer(0.4).timeout
	quit()
