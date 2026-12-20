extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var mine = load("res://mine.tscn").instantiate()
	root.add_child(mine)
	var p = mine.miner
	var w = mine.workings
	p.set_physics_process(false)
	var jumps := [485,2515,4420,5600]
	var thresholds := [1800,2290,2650,2780,3240,4250,5350,6580]
	for i in 2500:
		await physics_frame
		var x: float = p.position.x
		var jump: bool = not jumps.is_empty() and x >= jumps.front()
		if jump:
			jumps.pop_front()
		p.step_motion(1.0/120,1,jump)
		if x < thresholds.front():
			continue
		var marker = thresholds.pop_front()
		print(marker," lit=",p.lit," checkpoint=",mine.checkpoint)
		match marker:
			1800:
				assert(w.burning[0] and mine.checkpoint.x == 1780)
			2290:
				assert(not p.lit and not mine.glow.visible and not mine.haze.visible and not mine.bounce.visible)
				p.throwing.launch(Vector2(2380,570),Vector2.ZERO)
			2650:
				assert(w.answered[0] and w.watcher == 0)
			2780:
				assert(w.delay < -0.22 and not w.lights[1].visible)
			3240:
				assert(p.lit and mine.checkpoint.x == 3160)
			4250:
				assert(w.burning[2])
				# Lower the folded ramp before continuing to the second wind zone.
				var rigs = mine.machinery
				for strike in 2:
					rigs.contact(rigs.RAMP_BRACE,rigs.RAMP_BRACE,{})
					await physics_frame
				for frame in 160:
					await physics_frame
				assert(rigs.ramp.down())
			5350:
				assert(not p.lit)
			6580:
				assert(p.lit and mine.deaths == 0)
		if DisplayServer.get_name() != "headless" and marker in [1800,2290,2650,2780,3240]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/work%d.png"%marker)
		if thresholds.is_empty():
			break
	assert(thresholds.is_empty())
	mine.checkpoint = Vector2(5400,1085)
	mine.reset()
	assert(not p.lit)
	mine.checkpoint = Vector2(1780,530)
	mine.reset()
	assert(p.lit and w.burning[0])
	print("Fire and echoes passed")
	quit()
