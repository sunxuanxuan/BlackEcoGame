extends SceneTree

const Voice = preload("res://inner_voice.gd")
const RailRoom = preload("res://rail_room.gd")
const Depths = preload("res://depths.gd")

func _initialize() -> void:
	run.call_deferred()

func wait_frames(count: int) -> void:
	for i in count:
		await physics_frame

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		quit(1)
		assert(false, label)

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/be-thought-"+name+".png")

func survives_three_seconds(voice, id: String) -> void:
	var frames := 0
	while voice.active_id == id and voice.active_time < 3.01 and frames < 700:
		await physics_frame
		frames += 1
	check(voice.active_id == id and voice.active_time >= 3.0,
		id+" stays visible for at least three seconds")

func run() -> void:
	check(Voice.LINES.size() == 8, "eight authored thoughts")
	check(Voice.MIN_HOLD >= 3.0, "minimum hold is at least three seconds")
	await check_first_chapter()
	await check_handover_mural()
	await check_descent_mural()
	await check_first_sight()
	for frame in 24:
		OS.delay_msec(10)
		await process_frame
	print("Inner voice checks passed")
	quit()

func check_first_chapter() -> void:
	var first = load("res://mine.tscn").instantiate()
	root.add_child(first)
	await wait_frames(12)
	first.miner.position = Vector2(2200,630)
	first.miner.velocity = Vector2.ZERO
	var eye_spoke := false
	for i in 2000:
		await physics_frame
		if first.inner_voice.active_id == Voice.C1_EYE_FIRST:
			eye_spoke = true
			break
	check(eye_spoke, "the first eye earns one thought after it opens")
	check(first.inner_voice.caption.text == Voice.LINES[Voice.C1_EYE_FIRST], "eye thought text")
	check(first.inner_voice.shown.count(Voice.C1_EYE_FIRST) == 1, "eye thought fires once")
	first.miner.throwing.aiming = true
	await wait_frames(45)
	await capture("eye")
	await survives_three_seconds(first.inner_voice,Voice.C1_EYE_FIRST)
	first.miner.throwing.aiming = false
	first.queue_free()
	await wait_frames(3)

	var second = load("res://mine.tscn").instantiate()
	root.add_child(second)
	await wait_frames(12)
	second.miner.position = Vector2(4310,840)
	second.miner.velocity = Vector2.ZERO
	second.camera.position = second.miner.position + Vector2(205,-155)
	await wait_frames(30)
	check(second.inner_voice.seen.get(Voice.C1_PIT_RULE, false), "pit rule before X4460")
	check(second.inner_voice.active_id == Voice.C1_PIT_RULE, "pit rule is current")
	check(second.inner_voice.caption.text == Voice.LINES[Voice.C1_PIT_RULE], "pit rule text")
	await wait_frames(45)
	await capture("rule")
	second.miner.throwing.aiming = true
	second.miner.throwing.impact.emit("floor",second.miner.position)
	await wait_frames(10)
	check(second.inner_voice.active_id == Voice.C1_PIT_RULE,
		"aiming or impact cannot cut the pit rule short")
	second.miner.throwing.aiming = false
	second.reset()
	await wait_frames(3)
	check(second.inner_voice.active_id == Voice.C1_PIT_RULE,
		"checkpoint restore cannot cut a current thought short")
	await survives_three_seconds(second.inner_voice,Voice.C1_PIT_RULE)
	second.miner.position = Vector2(4100,850)
	await wait_frames(6)
	second.miner.position = Vector2(4310,850)
	await wait_frames(30)
	check(second.inner_voice.shown.count(Voice.C1_PIT_RULE) == 1, "pit rule does not replay")
	second.queue_free()
	await wait_frames(3)

func check_handover_mural() -> void:
	var world = load("res://second.tscn").instantiate()
	root.add_child(world)
	await wait_frames(24)
	world.miner.position = Vector2(9350,790)
	world.miner.velocity = Vector2.ZERO
	await wait_frames(10)
	Input.action_press("ui_right")
	for i in 300:
		await physics_frame
		if world.chapter_title.visible:
			check(world.inner_voice.active_id.is_empty(),"no overlap with title")
	check(world.inner_voice.latched.get(Voice.C2_MURAL_HANDOVER, false),
		"running past the handover mural remembers that it was seen")
	Input.action_release("ui_right")
	await wait_frames(12)
	check(world.inner_voice.seen.get(Voice.C2_MURAL_HANDOVER, false),
		"the handover thought appears while crossing without stopping")
	check(world.inner_voice.caption.text == Voice.LINES[Voice.C2_MURAL_HANDOVER],
		"handover thought text")
	await wait_frames(45)
	await capture("handover")
	await survives_three_seconds(world.inner_voice,Voice.C2_MURAL_HANDOVER)
	world.queue_free()
	await wait_frames(3)

func check_descent_mural() -> void:
	var world = load("res://second.tscn").instantiate()
	root.add_child(world)
	await wait_frames(24)
	var gallery = world.machinery
	gallery.cart.state = RailRoom.State.BROKEN
	gallery.cart.clock = 0.4
	gallery.crash_pending = false
	gallery.sync_descent()
	var descent_title := world.find_child("ChapterTitle",true,false) as Label
	if descent_title:
		descent_title.finish()
	world.miner.position = Vector2(18910,1000)
	world.miner.velocity = Vector2.ZERO
	world.camera.position = world.miner.position + Vector2(205,-155)
	world.workings.eyes.play_crash_growl()
	await wait_frames(20)
	check(world.inner_voice.latched.get(Voice.C2_MURAL_DESCENT, false),
		"the descent mural latches even while the crash audio is playing")
	check(not world.inner_voice.seen.get(Voice.C2_MURAL_DESCENT, false),
		"the descent thought waits only for the initial crash beat")
	gallery.cart.clock = 1.2
	await wait_frames(20)
	check(world.inner_voice.seen.get(Voice.C2_MURAL_DESCENT, false),
		"the latched descent thought appears without requiring a stop")
	check(world.inner_voice.caption.text == Voice.LINES[Voice.C2_MURAL_DESCENT],
		"descent thought text")
	await wait_frames(45)
	await capture("descent")
	await survives_three_seconds(world.inner_voice,Voice.C2_MURAL_DESCENT)
	world.queue_free()
	await wait_frames(3)

func check_first_sight() -> void:
	var world = load("res://depths.tscn").instantiate()
	root.add_child(world)
	await wait_frames(135)
	var gallery = world.machinery
	var sight_title := world.find_child("ChapterTitle",true,false) as Label
	if sight_title:
		sight_title.finish()
	gallery.progress[Depths.Device.DRAIN] = 0.15
	world.miner.position = Vector2(25520,710)
	world.miner.velocity = Vector2.ZERO
	world.miner.lit = true
	world.camera.position = world.miner.position + Vector2(205,-155)
	Input.action_press("ui_right")
	await wait_frames(30)
	check(not world.inner_voice.latched.get(Voice.C3_MURAL_FIRST_SIGHT, false),
		"the first-sight thought waits for the water to finish receding")
	gallery.progress[Depths.Device.DRAIN] = 1.0
	gallery.sync_barriers()
	await wait_frames(40)
	Input.action_release("ui_right")
	check(world.inner_voice.seen.get(Voice.C3_MURAL_FIRST_SIGHT, false),
		"the first-sight thought appears while walking under the revealed mural")
	check(world.inner_voice.caption.text == Voice.LINES[Voice.C3_MURAL_FIRST_SIGHT],
		"first-sight thought text")
	await wait_frames(45)
	await capture("first-sight")
	await survives_three_seconds(world.inner_voice,Voice.C3_MURAL_FIRST_SIGHT)
	world.queue_free()
	await wait_frames(3)
