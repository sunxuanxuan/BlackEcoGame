extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var world = load("res://mine.tscn").instantiate()
	root.add_child(world)
	var rat = world.get_child(-1).rat
	var p = world.miner
	var collisions := root.find_children("*","CollisionObject2D",true,false).size()
	for start in [Vector2(7660,1460),Vector2(8500,1288),Vector2(510,645)]:
		world.checkpoint = start
		world.reset()
		check(not rat.visible and rat.path.point_count==0,"reset clears run")
		rat.rng.seed = 71
		rat.timer = 0.24
		for frame in 48:
			await physics_frame
		if start.x == 510:
			check(not rat.try_cross(),"reject path at pit lip")
			continue
		check(rat.visible and rat.path.point_count > 20,"starts on dry ground")
		check(root.find_children("*","CollisionObject2D",true,false).size()==collisions,"no bodies added")
		var before: Vector2 = p.position
		var seen := false
		for frame in 350:
			await physics_frame
			if not rat.visible:
				break
			if not seen and rat.modulate.a > 0.7 and absf(rat.position.x-p.position.x-90) < 6:
				seen = true
				if DisplayServer.get_name() != "headless":
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("/tmp/rat-%d.png"%int(start.x))
		check(seen,"rat passes through torch pool")
		check(not rat.visible and rat.timer >= 16,"single crossing with cooldown")
		check(before.distance_to(p.position) < 1.0 and p.throwing.waves.is_empty(),"no movement or echo")
		check(rat.try_cross(),"start another crossing before reset")
	world.queue_free()
	await process_frame
	print("Rat failures: ",failures)
	quit(1 if failures else 0)
