extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var mine = load("res://mine.tscn").instantiate()
	root.add_child(mine)
	var p = mine.miner
	p.set_physics_process(false)
	var sheet := Image.create_empty(980,360,false,Image.FORMAT_RGB8)
	var samples := [30,64,69,74,79,84,89,206,225,247,273,297,312,335]
	for i in 340:
		await physics_frame
		p.step_motion(1.0/120,1 if i>32 else 0,i==198)
		var n := samples.find(i)
		if n < 0:
			continue
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		var center := Vector2i((root.get_stretch_transform() * p.get_global_transform_with_canvas()).origin)
		sheet.blit_rect(frame,Rect2i(center-Vector2i(62,155),Vector2i(140,180)),Vector2i(n%7*140,n/7*180))
	sheet.save_png("/tmp/artwalk.png")
	quit()
