extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var mine = load("res://mine.tscn").instantiate()
	root.add_child(mine)
	var p = mine.miner
	var samples := [20,70,120,195,233,349]
	var sheet := Image.create_empty(960,170,false,Image.FORMAT_RGB8)
	for i in 370:
		if i == 30:
			p.idle_delay = 0
		await physics_frame
		var n := samples.find(i)
		if n < 0:
			continue
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		var center := Vector2i((root.get_stretch_transform()*p.get_global_transform_with_canvas()).origin)
		sheet.blit_rect(frame,Rect2i(center-Vector2i(64,140),Vector2i(160,170)),Vector2i(n*160,0))
	sheet.save_png("res://gust.png")
	assert(p.shield == 0 and p.gust == 0)
	p.set_physics_process(false)
	p.idle_delay = 0
	for i in 95:
		await physics_frame
		p.step_motion(1.0/120,0,false)
	assert(p.shield > 0.99)
	for i in 24:
		await physics_frame
		p.step_motion(1.0/120,1,i==0)
	assert(p.shield == 0 and p.gust == 0 and p.velocity.y < 0 and p.velocity.x > 0)
	print("Recovery and jump interruption passed")
	quit()
