extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var mine = load("res://mine.tscn").instantiate()
	root.add_child(mine)
	var p = mine.miner
	p.set_physics_process(false)
	var jumps := [485,2515]
	var last := 0
	for i in 2000:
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
		if p.position.x>4300:
			break
	print("Reached the folded ramp ",p.position)
	if p.position.x<=4300:
		quit(1)
		return
	# The bent support takes two hits, then the deck falls toward the far rim.
	var hit := {"collider":mine.machinery.ramp.plank,"normal":Vector2.UP}
	mine.machinery.contact(mine.machinery.RAMP_BRACE,mine.machinery.RAMP_BRACE,hit)
	await physics_frame
	mine.machinery.contact(mine.machinery.RAMP_BRACE,mine.machinery.RAMP_BRACE,hit)
	for i in 300:
		await physics_frame
	print("Ramp down ",mine.machinery.ramp.down())
	assert(mine.machinery.ramp.down())
	# Cross it and continue over the original shafts.
	jumps = [4420,5600]
	for i in 2600:
		await physics_frame
		var jump: bool = not jumps.is_empty() and p.position.x >= jumps.front()
		if jump:
			jumps.pop_front()
		p.step_motion(1.0/120,1,jump)
		if mine.deaths:
			print("Unexpected death after ramp at ",p.position)
			quit(1)
			return
		if p.position.x>9050:
			break
	print("Reached old checkpoint ",p.position," checkpoint=",mine.checkpoint)
	assert(mine.checkpoint == Vector2(9030,1115))
	# Stop before the new bridge gap, hit the pawl and wait for the deck to drop.
	for i in 600:
		await physics_frame
		p.step_motion(1.0/120,1,false)
		if p.position.x>9360:
			break
	print("At bridge ",p.position)
	mine.machinery.contact(mine.machinery.PAWL,mine.machinery.PAWL,{"collider":null})
	for i in 300:
		await physics_frame
	print("Bridge down ",mine.machinery.bridge.down())
	assert(mine.machinery.bridge.down())
	var jumped := false
	for i in 900:
		await physics_frame
		var jump: bool = not jumped and p.position.x >= 9410
		if jump:
			jumped = true
		p.step_motion(1.0/120,1,jump)
		if mine.deaths:
			print("Unexpected death after bridge at ",p.position)
			quit(1)
			return
		if p.position.x>10170:
			break
	print("Route reached ",p.position," checkpoint=",mine.checkpoint)
	if p.position.x<=10170:
		quit(1)
		return
	assert(mine.checkpoint == Vector2(10150,1114))
	mine.reset()
	assert(mine.machinery.ramp.down() and mine.machinery.bridge.down())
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
	for entry in [[Vector2(4200,855),Vector2(4200,855)], [Vector2(5400,1085),Vector2(9030,1115)],
			[Vector2(350,645),Vector2(9030,1115)], [Vector2(2350,645),Vector2(9030,1115)],
			[Vector2(9600,1195),Vector2(9030,1115)], [Vector2(9400,1195),Vector2(9030,1115)]]:
		var marker: Vector2 = entry[0]
		mine.checkpoint = entry[1]
		mine.reset()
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
