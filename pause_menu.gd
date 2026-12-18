extends CanvasLayer

var resume := Button.new()

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	var shade := ColorRect.new()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0,0,0,0.86)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var choices := VBoxContainer.new()
	choices.add_theme_constant_override("separation",24)
	center.add_child(choices)
	var back := Button.new()
	resume.text = "继续游戏"
	back.text = "返回主菜单并重新开始"
	for button in [resume,back]:
		button.flat = true
		button.add_theme_font_size_override("font_size",34)
		button.custom_minimum_size = Vector2(430,76)
		choices.add_child(button)
	resume.pressed.connect(close)
	back.pressed.connect(return_to_menu)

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

func close() -> void:
	hide()
	get_tree().paused = false

func return_to_menu() -> void:
	close()
	get_tree().set_meta("returned_to_menu",true)
	get_tree().change_scene_to_file("res://menu.tscn")
