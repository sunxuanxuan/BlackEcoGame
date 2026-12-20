extends CanvasLayer

@onready var miner = get_parent().miner
var veil := ColorRect.new()
var chapter_title := preload("res://chapter_title.gd").new(1)
var caption := Label.new()
var voice := AudioStreamPlayer.new()
var elapsed := 0.0
var playing := true
var lesson := ""
var clue := ""
const DEMO_INTERVAL := 3.0
var demonstrated := false
var demo_finished := false
var next_throw := 0.0
var holding_right := false
var demo_origin := Vector2.ZERO
var crossed := false
var fade := 0.0

func _ready() -> void:
	layer = 2
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color.BLACK
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The chapter name sits above the waking miner, separate from the dialogue.
	add_child(chapter_title)
	add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.offset_top = 790
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size",32)
	caption.add_theme_color_override("font_color",Color(0.78,0.78,0.78))
	add_child(voice)
	voice.stream = preload("res://audio/awakening.wav")
	voice.volume_db = -9
	voice.play()
	miner.set_physics_process(false)
	miner.throwing.set_process_unhandled_input(false)
	miner.throwing.impact.connect(on_impact)
	miner.position.y = 649
	miner.wake_pose(0)

func _input(event: InputEvent) -> void:
	if demonstrated and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		demo_finished = true
	if playing and event.is_action_pressed("ui_cancel"):
		chapter_title.finish()
		elapsed = 8.5
		get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	elapsed += delta
	if playing:
		var t := elapsed
		miner.wake_pose(t)
		var light := 0.12*smoothstep(0.8,1.8,t)
		for strike in [2.13,2.71,3.22]:
			light += 0.39*exp(-absf(t-strike)*17)
		veil.color.a = 1-clampf(light+0.88*smoothstep(3.2,4.1,t),0,1)
		caption.text = "矿道塌了。得找到出去的路。"
		caption.modulate.a = smoothstep(5.4,6.1,t)*(1-smoothstep(7.8,8.5,t))
		if t < 8.5:
			return
		voice.stop()
		veil.hide()
		playing = false
		miner.waking = -1
		miner.guided = true
		miner.set_physics_process(true)
		miner.throwing.set_process_unhandled_input(true)
		get_parent().add_child(preload("res://cave.gd").new())
		elapsed = 0
	var x: float = miner.position.x
	if not crossed and x >= 725 and miner.is_on_floor() and miner.position.y < 710:
		crossed = true
		miner.guided = false
	if crossed:
		fade += delta
		caption.modulate.a = 1-smoothstep(0,0.45,fade)
		if fade >= 0.45:
			queue_free()
		return
	if not demo_finished:
		update_demo(x)
	var message := ""
	if miner.position.y < 730:
		if x < 365:
			message = "A / D 或 ← / →   左右移动       空格   跳跃"
		elif clue.is_empty():
			message = "投石问路　·　鼠标左键轻投，按住蓄力"
		else:
			message = clue
	if message != lesson:
		lesson = message
		caption.modulate.a = 0
		caption.text = lesson
	caption.modulate.a = move_toward(caption.modulate.a,1,delta*5)

func update_demo(x: float) -> void:
	var toss = miner.throwing
	var right := Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right")
	var pressed_right := right and not holding_right
	holding_right = right
	if demonstrated:
		if pressed_right or not miner.is_on_floor() or absf(miner.velocity.x) > 1 or miner.position.distance_to(demo_origin) > 2:
			demo_finished = true
			if toss.elapsed >= 0 and not toss.released:
				toss.cancel()
			return
		if elapsed + 0.0001 < next_throw:
			return
	if x < 365 or x >= 540 or not miner.is_on_floor() or absf(miner.velocity.x) > 1 or toss.active():
		return
	demonstrated = true
	demo_origin = miner.position
	next_throw = elapsed + DEMO_INTERVAL
	toss.aim = Vector2.RIGHT
	toss.elapsed = 0.0

func on_impact(kind: String, point: Vector2) -> void:
	if kind == "pit" and point.x < 725:
		if not crossed:
			miner.throwing.reveal_shaft(Vector2(630,740))
		clue = "回声很深，前面是竖井。按住 D 或 →，同时按空格跳过。"
	elif kind in ["floor","slope"] and point.x >= 725 and point.x < 1440:
		clue = "对岸有落脚点。按住 D 或 →，同时按空格跳过深坑。"
