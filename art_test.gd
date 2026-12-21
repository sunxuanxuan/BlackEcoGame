extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var menu = load("res://menu.tscn").instantiate()
	root.add_child(menu)
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/artmenu.png")
	menu.queue_free()
	await process_frame
	var mine = load("res://mine.tscn").instantiate()
	root.add_child(mine)
	var p = mine.miner
	p.set_physics_process(false)
	for at in [Vector2(0,649),Vector2(1480,560),Vector2(1540,552),Vector2(1695,534),Vector2(423,646),Vector2(1240,585),Vector2(3420,620),Vector2(6800,1135),Vector2(7130,1134),Vector2(7800,1465),Vector2(7970,1125),Vector2(9100,1124),Vector2(12570,1088),Vector2(2330,648)]:
		mine.checkpoint = at
		mine.reset()
		mine.workings.burning[0] = true
		for i in 26:
			await physics_frame
			p.step_motion(1.0/120,0,false)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/art%d.png"%at.x)
	mine.queue_free()
	await process_frame
	var second = load("res://second.tscn").instantiate()
	root.add_child(second)
	second.checkpoint = Vector2(14175,833)
	second.reset()
	for i in 155:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/artsecond.png")
	quit()
