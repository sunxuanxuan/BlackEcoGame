# Run with --script echo_preview.gd. This comparison does not ship with the game.
extends SceneTree

func _initialize() -> void:
	open.call_deferred()

func open() -> void:
	change_scene_to_file("res://second.tscn")
	await scene_changed
	current_scene.add_child(Comparison.new())

class Comparison extends CanvasLayer:
	const NAMES := ["矿尘","柔波","炭纹"]
	const NOTES := ["微尘随声扬起，缓缓散去","两道柔和的波纹先后展开","边缘带有炭笔的粗细变化"]
	var panel := Control.new()
	var sample := preload("res://throws.gd").new()
	var waves: Array[Dictionary] = []
	var phase := 1.5
	var caption: Label
	var playing := false
	var game

	func label(parent: Node,content: String,center: Vector2,size: int,opacity: float) -> Label:
		var text := Label.new()
		text.text = content
		text.size = Vector2(960,80)
		text.position = center-text.size*0.5
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.add_theme_font_size_override("font_size",size)
		text.modulate.a = opacity
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(text)
		return text

	func _ready() -> void:
		layer = 3
		process_mode = Node.PROCESS_MODE_ALWAYS
		game = get_parent()
		add_child(panel)
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var bg := ColorRect.new()
		bg.color = Color(0.006,0.006,0.006,0.96)
		panel.add_child(bg)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label(panel,"B L A C K    E C H O     /     回 声 试 映",Vector2(960,149),25,0.64)
		panel.add_child(sample)
		sample.set_process_unhandled_input(false)
		for i in 3:
			var x := 390+570*i
			label(panel,str(i+1)+"    "+NAMES[i],Vector2(x,728),36,0.94)
			label(panel,NOTES[i],Vector2(x,792),23,0.59)
		label(panel,"按 1、2、3 选择并试玩     ·     Tab 返回对比",Vector2(960,950),25,0.76)
		caption = label(self,"",Vector2(960,65),25,0.0)
		get_window().title = "Black Echo · 回声对比试玩"
		get_tree().paused = true

	func _process(delta: float) -> void:
		if playing:
			caption.modulate.a = maxf(0,caption.modulate.a-delta*0.24)
			return
		phase += delta
		if phase>=1.42:
			phase = 0
			waves.clear()
			var limits := PackedFloat32Array()
			limits.resize(sample.ARC_STEPS+1)
			limits.fill(150)
			for i in 3:
				var pulse := {"age":0.0,"p":Vector2(390+570*i,455),"reach":148.0,
					"power":1.0,"arrivals":[],"limits":limits}
				sample.echo_style = i
				sample.attach_front(pulse)
				waves.append(pulse)
		for w in waves:
			sample.advance_ripple(w,delta)

	func _input(event: InputEvent) -> void:
		if not event is InputEventKey or not event.pressed or event.echo or game.transitioning:
			return
		if playing and get_tree().paused:
			return
		var key: int = event.keycode
		if key==KEY_TAB or (not playing and key==KEY_ESCAPE):
			if playing:
				game.miner.throwing.cancel()
				playing = false
				panel.show()
				caption.modulate.a = 0
				get_tree().paused = true
				get_viewport().set_input_as_handled()
				return
			key = KEY_1+game.miner.throwing.echo_style
		if key<KEY_1 or key>KEY_3:
			return
		playing = true
		panel.hide()
		game.miner.throwing.echo_style = key-KEY_1
		caption.text = NAMES[key-KEY_1]+"    ·    1 / 2 / 3 切换    ·    Tab 对比"
		caption.modulate.a = 0.94
		get_tree().paused = false
		get_viewport().set_input_as_handled()
