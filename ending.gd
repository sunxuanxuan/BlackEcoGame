extends Node2D

var miner = preload("res://miner.gd").new()
var sky := ShaderMaterial.new()
var veil := ColorRect.new()
var title: Label
var caption: Label
var prompt: Label
var audio := AudioStreamPlayer.new()
var elapsed := 0.0
var leaving := false
const RETURN_TIME := 4.8

func label_at(words: String,y: float,size: int,spacing: int) -> Label:
	var label := Label.new()
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.spacing_glyph = spacing
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = words
	label.size = Vector2(760,100)
	label.position = Vector2(930,y)
	label.modulate = Color(0.07,0.07,0.07,0)
	add_child(label)
	return label

func _ready() -> void:
	var background := ColorRect.new()
	background.size = Vector2(1920,1080)
	background.z_index = -1
	sky.shader = preload("res://dawn.gdshader")
	background.material = sky
	add_child(background)
	miner.process_mode = Node.PROCESS_MODE_DISABLED
	miner.in_daylight = true
	miner.lit = false
	miner.position = Vector2(516,735)
	miner.scale = Vector2.ONE*0.88
	add_child(miner)
	miner.add_child(miner.throwing)
	miner.throwing.set_process_unhandled_input(false)
	title = label_at("重见天日",306,67,19)
	caption = label_at("BLACK ECHO   ·   试玩结束",411,23,5)
	prompt = label_at("点击或按回车返回主菜单",502,24,2)
	veil.size = background.size
	veil.color = Color.WHITE
	add_child(veil)
	audio.stream = preload("res://audio/dawn.wav")
	audio.volume_db = -13
	add_child(audio)
	audio.play()

func _process(delta: float) -> void:
	elapsed += delta
	sky.set_shader_parameter("elapsed",elapsed)
	var relax := smoothstep(0.6,3.3,elapsed)
	miner.time = elapsed
	miner.bob = sin(elapsed*2.4)*1.1
	miner.pitch = lerpf(0.15,0.013,relax)
	miner.gaze = lerpf(0.13,-0.26,relax)
	miner.torch = Vector2(57,-154).lerp(Vector2(32,-111),relax)+Vector2(0,miner.bob)
	miner.queue_redraw()
	if not leaving:
		veil.color.a = 1-smoothstep(0,2.5,elapsed)
	title.modulate.a = smoothstep(2.5,4.2,elapsed)
	caption.modulate.a = smoothstep(3.45,4.85,elapsed)*0.79
	prompt.modulate.a = smoothstep(RETURN_TIME,5.8,elapsed)*(0.72+0.08*sin(elapsed*2))
	queue_redraw()

func _draw() -> void:
	# A dark shelf from the mine opens onto the white valley.
	draw_colored_polygon([Vector2(0,645),Vector2(87,672),Vector2(148,680),Vector2(268,716),
		Vector2(319,712),Vector2(386,732),Vector2(431,727),Vector2(490,735),
		Vector2(549,735),Vector2(587,730),Vector2(648,743),Vector2(663,765),Vector2(650,792),
		Vector2(616,799),Vector2(620,842),Vector2(581,872),Vector2(567,958),Vector2(528,974),
		Vector2(546,1015),Vector2(514,1080),Vector2(0,1080)],Color.BLACK)
	for i in 78:
		var tuft := floorf(i/13.0)
		var x := 34+tuft*69+24*sin(i*31.7)
		var base := Vector2(x,650+minf(x*0.25,86))
		var h := (12+29*absf(sin(i*4.34)))*(1-x/610)
		var tip := base+Vector2(h*(0.48+0.2*sin(elapsed*2+i)), -h)
		draw_colored_polygon([base+Vector2(-2,9),tip,base+Vector2(1,9)],Color.BLACK)
	# Birds bank across the sun and drift off into the distance.
	for i in 5:
		var u := fposmod(elapsed+0.7*i,32.0)
		var pos := Vector2(320+61*u,405-21*u+38*sin(i*4.2)+16*sin(u*0.72))
		var wing := 6*sin((4.7+i*0.26)*u+i)-3
		var ink := Color(0.13,0.13,0.13,smoothstep(0,2,u)*(1-smoothstep(9,12,u)))
		for side in [-1,1]:
			var span: float = (10+3*sin(i*4.3))*side
			draw_colored_polygon([pos,pos+Vector2(span*0.42,wing*0.61-3),
				pos+Vector2(span,wing),pos+Vector2(span*0.43,wing*0.68-1),pos+Vector2(0,2)],ink)

func _input(event: InputEvent) -> void:
	if leaving or elapsed < RETURN_TIME:
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if click or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		leaving = true
		get_tree().set_meta("returned_to_menu",true)
		var fade := create_tween()
		fade.tween_property(veil,"color",Color.BLACK,0.65)
		fade.parallel().tween_property(audio,"volume_db",-62.0,0.65)
		fade.tween_callback(func(): get_tree().change_scene_to_file("res://menu.tscn"))
