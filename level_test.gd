extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var mine = load("res://mine.tscn").instantiate()
	root.add_child(mine)
	var p = mine.miner
	p.set_physics_process(false)
	var jumps := [485,2515,4420,5600]
	var last := 0
	for i in 3800:
		await physics_frame
		var jump: bool = not jumps.is_empty() and p.position.x >= jumps.front()
		if jump:
			jumps.pop_front()
		p.step_motion(1.0/120,1,jump)
		if mine.deaths:
			print("Unexpected death after ",last)
			quit(1)
			return
		if p.is_on_floor():
			last = int(p.position.x)
		if last>10300:
			break
	print("Route reached ",last)
	if last<10300:
		quit(1)
		return
	assert(mine.checkpoint == Vector2(9030,1115))
	mine.checkpoint = Vector2(7000,1130)
	mine.reset()
	for i in 420:
		await physics_frame
		p.step_motion(1.0/120,1,i == 72)
	print("Upper dead end ",p.position)
	assert(p.is_on_floor() and p.position.x > 8030 and p.position.x < 8110 and p.position.y < 1140)
	for i in 300:
		await physics_frame
		p.step_motion(1.0/120,-1,false)
	print("Backtrack into shaft ",p.position)
	assert(p.is_on_floor() and p.position.y > 1460 and mine.deaths == 0)
	for i in 680:
		await physics_frame
		p.step_motion(1.0/120,1,false)
	print("Beyond ramp ",p.position)
	assert(p.position.x > 8980 and mine.checkpoint == Vector2(9030,1115))
	for marker in [Vector2(4200,855),Vector2(5400,1085),Vector2(350,645),Vector2(2350,645)]:
		p.position = marker
		p.velocity = Vector2.ZERO
		mine.last_ground = marker.y
		var count: int = mine.deaths
		for i in 320:
			await physics_frame
			if mine.deaths>count:
				break
			p.step_motion(1.0/120,1,false)
		print("Shaft from ",marker," respawn ",p.position)
		if mine.deaths==count or p.position.distance_to(mine.checkpoint)>10:
			quit(1)
			return
	mine.queue_free()
	await create_timer(0.5).timeout
	quit()
