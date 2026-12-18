extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var mine = load("res://mine.tscn").instantiate()
	root.add_child(mine)
	mine.miner.position = Vector2(504,640)
	mine.camera.position = mine.miner.position+Vector2(205,-155)
	var sheet := Image.create_empty(900,600,false,Image.FORMAT_RGB8)
	for i in 118:
		await physics_frame
		if i==42:
			mine.miner.throwing.launch(Vector2(548,530),Vector2(680,-145))
		if i in [40,116]:
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			frame.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(frame,Rect2i(155,190,900,300),Vector2i(0,0 if i==40 else 300))
	sheet.save_png("res://torch_comparison.png")
	mine.queue_free()
	await create_timer(0.6).timeout
	quit()
