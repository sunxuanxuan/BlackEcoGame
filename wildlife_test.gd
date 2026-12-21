extends SceneTree
const Rat = preload("res://cave_rat.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func shot(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/be-wildlife-"+label+".png")

func run() -> void:
	for chapter in [1,2]:
		var world = load("res://mine.tscn" if chapter == 1 else "res://second.tscn").instantiate()
		root.add_child(world)
		var cave = world.get_child(-1)
		var wildlife = cave.wildlife
		var toss = world.miner.throwing
		var start := Vector2(1200,580) if chapter == 1 else Vector2(9020,795)
		world.checkpoint = start
		world.reset()
		cave.bat_timer = 60
		cave.rat.timer = 60
		await frames(145)
		var bodies := root.find_children("*","CollisionObject2D",true,false).size()
		var hand := start + Vector2(55,-110)
		toss.impact.emit("pit",start)
		toss.impact.emit("wood",start)
		toss.impact.emit("floor",Vector2(4200,860))
		check(wildlife.resting.is_empty(),"non-shelter or wrong material")
		toss.launch(hand,Vector2(140,300))
		await frames(65)
		toss.impact.emit("slope",start)
		for child in cave.get_children():
			if child is Rat:
				check(child == cave.rat,"only the ambient rat remains")
		check(not cave.rat.visible and wildlife.resting.is_empty(),"ground impacts stay quiet")
		check(not wildlife.wing_sound.playing and wildlife.sound_delay <= 0,"no ground cue")
		toss.launch(hand,Vector2(0,-1260))
		if chapter == 1:
			for i in 95:
				await physics_frame
				if not wildlife.flock.is_empty():
					break
		else:
			# The new handover hall is a quiet stretch: its rock roof has no roost.
			await frames(95)
			check(wildlife.flock.is_empty() and wildlife.resting.is_empty() and wildlife.sound_delay <= 0,
				"handover hall roof stays quiet")
			world.checkpoint = Vector2(13290,555)
			world.reset()
			await frames(230)
			toss.impact.emit("ceiling",Vector2(13420,180))
			await frames(30)
		check(wildlife.flock.size() >= 7 and wildlife.wing_sound.stream == wildlife.WINGS,"roof flock")
		await frames(62)
		await shot("bats-"+str(chapter))
		check(root.find_children("*","CollisionObject2D",true,false).size()==bodies,"no animal collisions")
		var roof: Vector2 = wildlife.wing_sound.position
		world.reset()
		check(wildlife.flock.is_empty() and not wildlife.wing_sound.playing,"clear on reset")
		await frames(230)
		toss.impact.emit("ceiling",roof)
		check(wildlife.flock.is_empty() and wildlife.sound_delay <= 0,"roost stays empty after reset")
		if chapter==2:
			world.checkpoint = Vector2(13010,795)
			world.reset()
			await frames(230)
			toss.launch(Vector2(13060,685),Vector2(790,-720))
			await frames(65)
			check(wildlife.flock.size() >= 7 and wildlife.wing_sound.position.y < 616,"high wall")
			await shot("wall")
		print("Chapter ",chapter," roosts ",wildlife.resting.size())
		world.queue_free()
		await process_frame
	print("Wildlife failures: ",failures)
	quit(1 if failures else 0)
