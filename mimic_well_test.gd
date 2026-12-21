extends SceneTree

var room
var well
var toss
var times: Array[float] = []
var sources: Array[Vector2] = []
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)

func step(seconds: float) -> void:
	for i in roundi(seconds*Engine.physics_ticks_per_second):
		await physics_frame

func snapshot(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/mimic-"+label+".png")

func listen(node: Node) -> void:
	if node is AudioStreamPlayer2D and node.stream == well.KNOCK:
		times.append(well.elapsed)
		sources.append(node.position)

func throw_in() -> void:
	check(not toss.active(),"overlapping throws")
	toss.target(Vector2(1280,830))
	toss.elapsed = 0.0

func run() -> void:
	change_scene_to_file("res://mimic_well.tscn")
	await scene_changed
	room = current_scene
	well = room.machinery
	toss = room.miner.throwing
	toss.child_entered_tree.connect(listen)
	await step(1.4)
	await snapshot("start")
	Input.action_press("ui_right")
	await step(3.4)
	Input.action_release("ui_right")
	check(room.miner.position.x > well.R and room.miner.is_on_floor() and room.deaths == 0,"walk across grate")
	check(well.entries.is_empty() and times.is_empty(),"walking must be silent")
	room.reset()
	check(room.miner.position.x < well.L,"reset returns to the near bank")
	toss.launch(Vector2(680,700),Vector2(-110,20))
	await step(3.0)
	check(times.is_empty() and well.entries.is_empty(),"missed stone")
	throw_in()
	await step(1.9)
	check(well.entries.size() == 1 and times.is_empty() and toss.waves.is_empty(),"silent fall before first knock")
	await step(1.0)
	await snapshot("reply")
	check(sources == [well.BELOW],"one stone, one answer")
	throw_in()
	await step(0.85)
	throw_in()
	await step(3.7)
	check(times.size() == 3 and absf(times[2]-times[1]-0.85)<0.09,"paired interval")
	for attempt in 2:
		throw_in()
		await step(0.64)
		throw_in()
		await step(1.24)
		throw_in()
		await step(4.0)
		var start := 3+3*attempt
		check(times.size() == start+2 and absf(times[start+1]-times[start]-0.64)<0.08,"two early knocks")
		if attempt == 0:
			await step(2.13)
			await snapshot("dust")
			check(sources.size() == 6 and sources.back() == well.LEFT_CRACK and times[5]-times[4] > 2.75,"displaced last knock")
		else:
			await step(0.85)
			check(sources.size() == 9 and sources.back() == well.BELOW and absf(times[8]-times[7]-1.24)<0.11,"ordinary third knock")
	print("Knock times ",times," sources ",sources)
	for i in 5:
		throw_in()
		await step(0.6)
	await step(3.9)
	check(times.size()==12 and well.replies.is_empty(),"bounded barrage")
	throw_in()
	await step(0.9)
	Input.action_press("ui_left")
	await step(2.4)
	Input.action_release("ui_left")
	check(times.size()==12 and well.entries.is_empty() and well.traces.is_empty(),"no replies after leaving")
	room.reset()
	await step(0.25)
	throw_in()
	await step(0.85)
	throw_in()
	await step(2.65)
	check(times.size()==13 and not well.replies.is_empty(),"reset during a reply")
	room.reset()
	await step(1.35)
	check(times.size()==13 and well.exchanges==0 and not well.displaced and well.traces.is_empty(),"reset clears sound, delay and memory")
	room.queue_free()
	for i in 15:
		OS.delay_msec(10)
		await process_frame
	print("MIMIC WELL PASS" if failures==0 else "MIMIC WELL FAILED")
	quit(0 if failures==0 else 1)
