extends CanvasLayer

var resume := Button.new()
var center := CenterContainer.new()
var reveal: Tween

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	var shade := ColorRect.new()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0,0,0,0.81)
	shade.draw.connect(draw_pause_mark.bind(shade))
	shade.resized.connect(shade.queue_redraw)
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 108
	var choices := VBoxContainer.new()
	choices.add_theme_constant_override("separation",24)
	center.add_child(choices)
	var back := Button.new()
	resume.text = "继续游戏"
	back.text = "返回主菜单并重新开始"
	for button in [resume,back]:
		button.flat = true
		button.add_theme_font_size_override("font_size",32)
		for state in ["normal","focus","pressed","hover","hover_pressed"]:
			button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		button.add_theme_color_override("font_color",Color("999999"))
		for state in ["font_focus_color","font_hover_color","font_pressed_color"]:
			button.add_theme_color_override(state,Color.WHITE)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.draw.connect(draw_selection.bind(button))
		button.custom_minimum_size = Vector2(430,76)
		choices.add_child(button)
	resume.pressed.connect(close)
	back.pressed.connect(return_to_menu)

# Echo rings share the title mark's irregular edge. They stay still on pause.
func draw_pause_mark(shade: ColorRect) -> void:
	var origin := shade.size*0.5-Vector2(0,119)
	for i in 3:
		var points := PackedVector2Array()
		for j in 97:
			var angle := TAU*j/96
			var r := 41.0+i*12+0.8*sin(5*angle+i)+0.6*sin(17*angle)
			points.append(origin+Vector2.from_angle(angle)*r)
		shade.draw_polyline(points,Color(1,1,1,0.68-i*0.25),2.7-i*0.45,true)
	for side in [-1,1]:
		shade.draw_rect(Rect2(origin+Vector2(8*side-3,-14),Vector2(6,28)),Color.WHITE)

func draw_selection(button: Button) -> void:
	if not button.has_focus():
		return
	var font := button.get_theme_font("font")
	var width := font.get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,button.get_theme_font_size("font_size")).x
	for side in [-1,1]:
		var p := button.size*0.5+Vector2(side*(width*0.5+24),0)
		button.draw_colored_polygon([p-Vector2(0,2),p+Vector2(52*side,0),p+Vector2(0,2)],Color("bcbcbc"))

func _input(event: InputEvent) -> void:
	if get_parent().transitioning or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if visible:
		close()
	else:
		if get_parent().miner.throwing.aiming:
			get_parent().miner.throwing.cancel()
		get_tree().paused = true
		show()
		resume.grab_focus()
		center.modulate.a = 0.38
		reveal = create_tween()
		reveal.tween_property(center,"modulate:a",1.0,0.16).set_trans(Tween.TRANS_SINE)

func close() -> void:
	if reveal:
		reveal.kill()
	hide()
	get_tree().paused = false

func return_to_menu() -> void:
	close()
	get_tree().set_meta("returned_to_menu",true)
	get_tree().change_scene_to_file("res://menu.tscn")
