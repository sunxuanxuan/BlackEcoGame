extends Node2D

var portrait = preload("res://miner.gd").new()
var halo := Sprite2D.new()
var prompt := Label.new()
var shortcut := Label.new()
var t := 0.0
var starting := false

func _ready() -> void:
	var texture := GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.width = 512
	texture.height = 512
	halo.texture = texture
	halo.material = ShaderMaterial.new()
	halo.material.shader = preload("res://ember.gdshader")
	halo.z_index = -1
	add_child(halo)
	portrait.position = Vector2(1330,752)
	portrait.scale = Vector2.ONE*0.87
	portrait.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(portrait)
	portrait.add_child(portrait.throwing)
	portrait.throwing.set_process_unhandled_input(false)
	var title := Label.new()
	title.text = "BLACK ECHO"
	var face := FontVariation.new()
	face.base_font = ThemeDB.fallback_font
	face.spacing_glyph = 17
	face.variation_embolden = -0.24
	title.add_theme_font_override("font",face)
	title.add_theme_font_size_override("font_size",86)
	title.position = Vector2(268,425)
	title.modulate = Color("e1e1e1")
	add_child(title)
	prompt.text = "点击任意位置开始"
	prompt.position = Vector2(275,582)
	prompt.add_theme_font_size_override("font_size",29)
	add_child(prompt)
	shortcut.text = "按 2   ·   废弃矿场"
	shortcut.add_theme_font_size_override("font_size",22)
	shortcut.position = Vector2(277,638)
	shortcut.modulate = Color(0.57,0.57,0.57)
	add_child(shortcut)
	var music := AudioStreamPlayer.new()
	music.stream = preload("res://audio/underground.wav").duplicate()
	music.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	music.stream.loop_end = roundi(music.stream.get_length()*music.stream.mix_rate)
	music.volume_db = -30
	add_child(music)
	music.play()
	_process(0)
	if "--second" in OS.get_cmdline_user_args() and not get_tree().has_meta("returned_to_menu"):
		start.call_deferred(2)
	elif ("--door" in OS.get_cmdline_user_args() or "--lower-mine" in OS.get_cmdline_user_args() or "--junction" in OS.get_cmdline_user_args()) and not get_tree().has_meta("returned_to_menu"):
		start.call_deferred()

func _process(delta: float) -> void:
	t += delta
	portrait.time = t
	portrait.wind = sin(3.6*t)*0.7+sin(9*t)*0.3
	portrait.bob = sin(2.7*t)*0.9
	portrait.torch.y = -157+portrait.bob
	portrait.queue_redraw()
	halo.position = portrait.position+portrait.torch*portrait.scale+Vector2(4*portrait.wind,-10)
	halo.scale = Vector2(2.72,2.44)*(1+0.018*sin(6*t)+0.007*sin(17*t))
	prompt.modulate.a = 0.66+0.16*sin(t*2)
	queue_redraw()

func _draw() -> void:
	draw_colored_polygon([Vector2(650,1080),Vector2(650,820),Vector2(1040,785),Vector2(1130,748),Vector2(1210,760),Vector2(1300,751),Vector2(1405,754),Vector2(1460,744),Vector2(1490,756),Vector2(1482,789),Vector2(1460,801),Vector2(1452,876),Vector2(1430,918),Vector2(1440,1080)],Color.BLACK)
	draw_colored_polygon([Vector2(660,0),Vector2(660,343),Vector2(970,368),Vector2(1060,330),Vector2(1140,351),Vector2(1270,322),Vector2(1380,338),Vector2(1440,291),Vector2(1580,305),Vector2(1690,397),Vector2(1770,411),Vector2(1920,523),Vector2(1920,0)],Color.BLACK)
	for beam in [[1140,784,1165,330,30],[1060,387,1510,345,26],[1160,505,1290,363,18]]:
		draw_line(Vector2(beam[0],beam[1]),Vector2(beam[2],beam[3]),Color.BLACK,beam[4],true)
	var previous := Vector2(1210,365)
	for i in range(1,61):
		var u := i/60.0
		var point := Vector2(1210+510*u,365+21*u+91*sin(PI*u))
		draw_line(previous,point,Color.BLACK,4,true)
		previous = point
	var ground := PackedVector2Array([Vector2(1210,790),Vector2(1210,760)])
	for i in 88:
		var x := 1210+i*3.1
		var bank := 5.4+4.1*sin(i*0.13)+1.5*sin(i*0.7)+0.9*sin(i*3.9)
		ground.append(Vector2(x,750+10*(1-smoothstep(1210,1270,x))-bank*smoothstep(1370,1480,x)+sin(i*1.91)))
	ground.append(Vector2(1479,790))
	draw_colored_polygon(ground,Color.BLACK)
	for i in 36:
		var dust := Vector2(1380+270*sin(i*31.3)+10*sin(t+i),730-fposmod(i*131+t*(6+i%8),340))
		draw_circle(dust,1.5,Color(1,1,1,0.16*pow(sin(i+t*0.5),2)))

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_2:
		get_viewport().set_input_as_handled()
		start(2)
		return
	if (event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]) or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		start()

func start(chapter := 1) -> void:
	if starting:
		return
	starting = true
	get_tree().change_scene_to_file("res://second.tscn" if chapter == 2 else "res://mine.tscn")
