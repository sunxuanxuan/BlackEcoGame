extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var mine = load("res://mine.tscn").instantiate()
	root.add_child(mine)
	var p = mine.miner
	for i in 36:
		await physics_frame
	var sheet := Image.create_empty(840,320,false,Image.FORMAT_RGB8)
	p.set_physics_process(false)
	var ok := true
	for row in 2:
		if row == 1:
			p.throwing.aim = Vector2.RIGHT
			p.throwing.elapsed = 0.0
			p.throwing.charge = 0.0
		for i in 32:
			await physics_frame
			var prev: Vector2 = p.flame_position()
			p.step_motion(1.0/120,-1 if row==0 and i==0 else 0,false)
			if prev.distance_to(p.flame_position()) > 15:
				print("jump ",row," ",i," ",prev.distance_to(p.flame_position()))
				ok = false
			if i in [0,5,8,10,13,16,22]:
				var n := [0,5,8,10,13,16,22].find(i)
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				image.convert(Image.FORMAT_RGB8)
				var center := Vector2i((root.get_stretch_transform()*p.get_global_transform_with_canvas()).origin)
				sheet.blit_rect(image,Rect2i(center-Vector2i(60,143),Vector2i(120,160)),Vector2i(n*120,row*160))
		ok = ok and p.turn == (-1 if row==0 else 1)
	sheet.save_png("res://turn.png")
	ok = ok and p.throwing.stones.size()==1 and p.throwing.stones[0].v.x>0
	print("Turn and release: ",ok)
	mine.queue_free()
	await create_timer(0.4).timeout
	quit(0 if ok else 1)
