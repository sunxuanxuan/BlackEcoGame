extends SceneTree

const WatcherEyes = preload("res://watcher_eyes.gd")

func _initialize() -> void:
	run.call_deferred()

func snap(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/"+name+".png")

func run() -> void:
	var mine = load("res://mine.tscn").instantiate()
	root.add_child(mine)
	var p = mine.miner
	var w = mine.workings
	p.set_physics_process(false)
	var jumps := [485,2515,4420,5600]
	var thresholds := [1800,2150,2230,2650,2780,3240,4250,5350,5630,6580,8050,8340,8950]
	for i in 3200:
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
			2150:
				assert(w.answered[0] and w.watcher == 0 and w.eyes.state == WatcherEyes.State.GATHER)
				await snap("work-watcher-gather")
			2230:
				assert(not p.lit and not mine.glow.visible and not mine.haze.visible and not mine.bounce.visible)
				assert(w.eyes.state == WatcherEyes.State.CRACK and w.eyes.openness() < 0.25)
				await snap("work-watcher-crack")
				for frame in 36:
					await physics_frame
				assert(w.eyes.is_awake() and w.eyes.goal_look == Vector2.ZERO)
				assert(w.eyes.theme_player.playing and w.eyes.theme_player.volume_db > -35.0)
				assert(w.eyes.theme_player.stream.resource_path.get_file() == "watch_far.wav")
				await snap("work-watcher-open")
				for frame in 50:
					await physics_frame
				p.throwing.impact.emit("wood",w.WATCHERS[0]+Vector2(450,-80))
				assert(w.eyes.goal_look.x < -0.9 and w.eyes.look.x < -0.8)
				await snap("work-watcher-gaze")
				for frame in 120:
					await physics_frame
					if w.eyes.blink_shut() > 0.75:
						break
				assert(w.eyes.blink_shut() > 0.75)
				await snap("work-watcher-blink")
			2650:
				assert(w.eyes.state == WatcherEyes.State.CLOSING and w.eyes.goal_look.x < 0)
			2780:
				assert(not w.eyes.is_active() and not w.lights[1].visible)
				for frame in 420:
					await physics_frame
				assert(w.watcher == -1 and not w.eyes.is_active() and w.eyes.blinks_seen == 1)
				assert(not w.eyes.theme_player.playing)
				await snap("work-watcher-closed")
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
				assert(not p.lit and w.watcher == 1)
				assert(w.eyes.theme_player.stream.resource_path.get_file() == "watch_turn.wav")
				for frame in 2:
					await physics_frame
				await snap("work-watcher-turn")
			5630:
				assert(not w.eyes.is_active())
			6580:
				assert(p.lit and mine.deaths == 0)
			8050,8340,8950:
				assert(w.answered == [true,true])
				assert(not w.eyes.is_active() and not w.eyes.theme_player.playing)
		if DisplayServer.get_name() != "headless" and marker in [1800,2230,2650,2780,3240]:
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
	w.update_watcher(2300)
	assert(not w.eyes.is_active() and w.watcher == -1 and w.answered[0] and not w.eyes.theme_player.playing)
	# A jump or a suddenly exposed brazier must hide all strokes immediately.
	var spot: Vector2 = w.WATCHERS[1]
	p.position = spot - Vector2(725,-280)
	p.torch = Vector2(60,-160)
	p.facing = 1
	for light in w.lights:
		light.hide()
	w.eyes.begin(spot,0.88,1,WatcherEyes.Encounter.TURN)
	w.eyes.open_for(p.position)
	w.eyes.advance(0.25)
	w.keep_in_darkness(w.eyes)
	assert(w.eyes.is_awake())
	p.position.x += 200.0
	w.keep_in_darkness(w.eyes)
	assert(not w.eyes.is_active())
	p.position.x -= 250.0
	w.keep_in_darkness(w.eyes)
	assert(not w.eyes.is_active())
	w.eyes.begin(spot,0.88,1,WatcherEyes.Encounter.TURN)
	w.lights[0].position = spot - Vector2(320,0)
	w.lights[0].visible = true
	w.lights[0].modulate.a = 0.05
	w.keep_in_darkness(w.eyes)
	assert(not w.eyes.is_active())
	mine.reset()
	assert(not w.eyes.theme_player.playing)
	print("Fire and echoes passed")
	quit()
