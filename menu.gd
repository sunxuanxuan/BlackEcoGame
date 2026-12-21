extends Node2D

const EchoWave = preload("res://echo_wave.gd")
# The shaft echo is the playable echo four times farther and slower.
# It opens already partway through a pulse so the title never starts silent.
const ECHO_ORIGIN := Vector2(1558,998)
const ECHO_SPACE_SCALE := 4.0
const ECHO_TIME_SCALE := 4.0
const ECHO_POWER := 0.3
const ECHO_CYCLE := 4.6
const ECHO_OPEN_AGE := 0.5
var portrait = preload("res://miner.gd").new()
var halo := Sprite2D.new()
var echo_front: Polygon2D
var echo_material: ShaderMaterial
var prompt := Label.new()
var music: AudioStreamPlayer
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
	halo.z_index = -2
	add_child(halo)
	portrait.position = Vector2(1330,752)
	var gallery := Node2D.new()
	gallery.z_index = -1
	gallery.draw.connect(draw_gallery.bind(gallery))
	add_child(gallery)
	echo_front = Polygon2D.new()
	var outline := PackedVector2Array()
	var outline_radius := EchoWave.reach(1.0)*ECHO_SPACE_SCALE+24.0
	for i in EchoWave.ARC_STEPS:
		outline.append(Vector2.from_angle(i*EchoWave.STEP_ANGLE)*outline_radius)
	echo_front.polygon = outline
	echo_front.position = ECHO_ORIGIN
	echo_material = EchoWave.material(EchoWave.Style.CHARCOAL)
	echo_front.material = echo_material
	add_child(echo_front)
	var shelf := Node2D.new()
	shelf.draw.connect(draw_shelf.bind(shelf))
	add_child(shelf)
	portrait.scale = Vector2.ONE*1.18
	portrait.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(portrait)
	portrait.add_child(portrait.throwing)
	portrait.throwing.set_process_unhandled_input(false)
	var title := Node2D.new()
	title.position = Vector2(250,244)
	title.material = ShaderMaterial.new()
	title.material.shader = preload("res://title_ink.gdshader")
	title.draw.connect(draw_title.bind(title))
	add_child(title)
	title.modulate.a = 0.38
	create_tween().tween_property(title,"modulate:a",1.0,0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	prompt.text = "点击任意位置开始"
	prompt.position = Vector2(311,716)
	prompt.add_theme_font_size_override("font_size",32)
	add_child(prompt)
	music = AudioStreamPlayer.new()
	music.name = "MenuMusic"
	music.stream = preload("res://audio/underground.wav").duplicate()
	music.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	music.stream.loop_end = roundi(music.stream.get_length()*music.stream.mix_rate)
	music.volume_db = -24
	add_child(music)
	# The Web shell boots the engine from its entry-button click, so this loop
	# starts with an unlocked browser audio context instead of being discarded
	# by the first click that changes scenes.
	music.play()
	_process(0)
	var args := OS.get_cmdline_user_args()
	var debug_start := "--first-cart" in args or "--door" in args or "--lower-mine" in args or "--junction" in args
	if debug_start and not get_tree().has_meta("returned_to_menu"):
		start.call_deferred()

func _process(delta: float) -> void:
	t += delta
	portrait.time = t
	portrait.wind = sin(3.6*t)*0.7+sin(9*t)*0.3
	portrait.bob = sin(2.7*t)*0.9
	portrait.torch.y = -157+portrait.bob
	portrait.queue_redraw()
	halo.position = portrait.position+portrait.torch*portrait.scale+Vector2(4*portrait.wind,-10)
	halo.scale = Vector2(3.15,2.97)*(1+0.018*sin(6*t)+0.007*sin(17*t))
	prompt.modulate.a = 0.82+0.12*sin(t*2)
	var age := fposmod(t+ECHO_OPEN_AGE,ECHO_CYCLE)/ECHO_TIME_SCALE
	EchoWave.write_front(echo_material,EchoWave.reach(1.0)*ECHO_SPACE_SCALE,ECHO_POWER,age)
	queue_redraw()

# Two lines cut from the same broad charcoal strokes. The O is the source
# of a quieter pair of ripples, like an impact in the mine.
func draw_title(canvas: Node2D) -> void:
	var white := Color("f2f2f2")
	var ink := Color("cecece")
	var broad := 23.0
	var thin := 17.0
	# BLACK
	canvas.draw_line(Vector2(12,0),Vector2(12,160),white,broad,true)
	for y in [10,79]:
		var end := 70 if y==10 else 72
		canvas.draw_polyline([Vector2(10,y),Vector2(64,y),Vector2(80,y+15),
			Vector2(80,y+end-15),Vector2(64,y+end),Vector2(10,y+end)],white,thin,true)
	canvas.draw_polyline([Vector2(134,0),Vector2(134,150),Vector2(205,150)],white,broad,true)
	canvas.draw_polyline([Vector2(237,159),Vector2(271,10),Vector2(280,10),Vector2(312,159)],white,21,true)
	canvas.draw_line(Vector2(250,112),Vector2(300,112),white,thin,true)
	draw_c(canvas,Vector2(351,0),Vector2(89,160),20.0,white)
	canvas.draw_line(Vector2(484,0),Vector2(484,160),white,broad,true)
	canvas.draw_polyline([Vector2(557,4),Vector2(486,94)],white,broad,true)
	canvas.draw_line(Vector2(513,62),Vector2(560,155),white,22,true)
	# ECHO
	canvas.draw_line(Vector2(13,201),Vector2(13,366),white,26,true)
	for y in [212,282,355]:
		canvas.draw_line(Vector2(13,y),Vector2(89 if y==282 else 103,y),white,21,true)
	draw_c(canvas,Vector2(143,201),Vector2(105,165),23.0,white)
	for x in [301,384]:
		canvas.draw_line(Vector2(x,201),Vector2(x,366),white,25,true)
	canvas.draw_line(Vector2(300,282),Vector2(384,282),white,22,true)
	var center := Vector2(504,283)
	for ring in 3:
		var points := PackedVector2Array()
		for i in 121:
			var phi := TAU*i/120
			var r := 72.0-17*ring+1.3*sin(3*phi)+0.6*sin(17*phi+ring)
			points.append(center+Vector2.from_angle(phi)*Vector2(r*0.88,r))
		canvas.draw_polyline(points,white if ring==0 else ink,[21.0,4.4,2.2][ring],true)
	canvas.draw_colored_polygon([center+Vector2(-7,0),center+Vector2(-2,-6),center+Vector2(7,-3),
		center+Vector2(5,4),center+Vector2(-3,6)],white)

func draw_c(canvas: Node2D,at: Vector2,extent: Vector2,width: float,ink: Color) -> void:
	var a := at+Vector2.ONE*width*0.5
	var b := at+extent-Vector2.ONE*width*0.5
	canvas.draw_polyline([Vector2(b.x,a.y+33),Vector2(b.x,a.y+14),Vector2(b.x-16,a.y),
		Vector2(a.x+17,a.y),Vector2(a.x,a.y+16),Vector2(a.x,b.y-16),Vector2(a.x+16,b.y),
		Vector2(b.x-17,b.y),Vector2(b.x,b.y-16),Vector2(b.x,b.y-35)],ink,width,true)

# Far gallery, behind the lip of the shaft. Static geometry is recorded once.
func draw_gallery(canvas: Node2D) -> void:
	var far := Color(0,0,0,0.34)
	for x in [990,1200,1510,1710,1860]:
		var top := Vector2(x,399-(x-885)*0.13)
		var foot := Vector2(x+24*cos(x),1100)
		canvas.draw_line(foot,top,far,16,true)
		canvas.draw_line(top+Vector2(0,121),top+Vector2(111,-14),far,10,true)
	canvas.draw_line(Vector2(885,399),Vector2(1910,268),far,21,true)
	# The disused rail bed ends on the opposite wall.
	for depth in [0,18]:
		canvas.draw_line(Vector2(1548,773+depth),Vector2(1940,708+depth),far,8,true)
	for x in range(1600,1910,96):
		var anchor := Vector2(x,784-(x-1548)*0.165)
		canvas.draw_line(anchor,anchor+Vector2(13,322),far,16,true)
		canvas.draw_line(anchor,anchor+Vector2(102,90),far,12,true)
	var shadow := Color(0,0,0,0.86)
	canvas.draw_colored_polygon([Vector2(1725,1080),Vector2(1780,957),Vector2(1738,907),
		Vector2(1747,814),Vector2(1686,770),Vector2(1710,738),Vector2(1920,669),Vector2(1920,1080)],shadow)

func draw_shelf(canvas: Node2D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 741
	var edge := PackedVector2Array([Vector2(665,1080),Vector2(665,830),Vector2(1010,786)])
	for i in 115:
		var x := 1016.0+i*4.1
		var y := 754+32*(1-smoothstep(1010,1230,x))-12*smoothstep(1370,1450,x)
		edge.append(Vector2(x,y+2.6*sin(x*0.09)+rng.randf_range(-3,3)))
	edge.append_array([Vector2(1502,753),Vector2(1464,774),Vector2(1468,786),Vector2(1420,818),
		Vector2(1441,850),Vector2(1409,913),Vector2(1427,919),Vector2(1390,942),Vector2(1342,1080)])
	canvas.draw_colored_polygon(edge,Color.BLACK)
	for i in 46:
		var p := edge[rng.randi_range(6,115)]
		var r := rng.randf_range(3,16) if absf(p.x-1330)>55 else 3.0
		canvas.draw_colored_polygon([p+Vector2(-r,5),p+Vector2(-0.3*r,-r*0.7),p+Vector2(r*0.5,-r*0.52),p+Vector2(r,5)],Color.BLACK)
		canvas.draw_line(p+Vector2(-r,-1),p+Vector2(-0.3*r,-r*0.7),Color(1,1,1,0.18),1.5,true)
	# A low broken ceiling, with splinters and an angled pit prop.
	var roof := PackedVector2Array([Vector2(680,0),Vector2(680,367)])
	for i in 135:
		var x := 690+i*9.2
		var y := 257+absf(x-1440)*0.24+22*sin(x*0.017)+6*sin(x*0.081)
		roof.append(Vector2(x,y+rng.randf_range(-6,7)))
	roof.append(Vector2(1924,0))
	canvas.draw_colored_polygon(roof,Color.BLACK)
	for beam in [[1064,794,1109,312,42],[978,358,1456,293,33],[1096,503,1256,320,24]]:
		canvas.draw_line(Vector2(beam[0],beam[1]),Vector2(beam[2],beam[3]),Color.BLACK,beam[4],true)
	for i in 4:
		canvas.draw_line(Vector2(1078,343+i*7),Vector2(1135,332+i*7),Color.BLACK,5,true)
	for i in 3:
		canvas.draw_line(Vector2(1113-i*5,498+i*45),Vector2(1107-i*5,553+i*45),Color("191919"),1.7,true)
	var cord := PackedVector2Array()
	for i in 91:
		var u := i/90.0
		cord.append(Vector2(1220+610*u,303+4*u+137*sin(PI*u)))
	canvas.draw_polyline(cord,Color.BLACK,5,true)
	for i in 14:
		var p := cord[62]+Vector2(0.5*sin(i),12*i)
		canvas.draw_arc(p,7,0,TAU,12,Color.BLACK,3,true)
		canvas.draw_line(p-Vector2(0,6),p+Vector2(0,6),Color.BLACK,4,true)
	var hook := cord[62]+Vector2(0,176)
	canvas.draw_arc(hook,14,-1.6,3.55,20,Color.BLACK,6,true)

func _draw() -> void:
	for i in 54:
		var dust := Vector2(1390+310*sin(i*31.3)+10*sin(t+i),756-fposmod(i*131+t*(6+i%8),420))
		draw_circle(dust,1.6,Color(1,1,1,0.25*pow(sin(i+t*0.5),2)),true,-1,true)
	# Mouse icon beside the start prompt.
	draw_arc(Vector2(267,734),12,PI,TAU,18,Color.WHITE,2.4,true)
	draw_arc(Vector2(267,746),12,0,PI,18,Color.WHITE,2.4,true)
	for side in [-1,1]:
		draw_line(Vector2(267+12*side,734),Vector2(267+12*side,746),Color.WHITE,2.4,true)
	draw_line(Vector2(267,729),Vector2(267,736),Color.WHITE,3,true)

func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]) or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		start()

func start() -> void:
	if starting:
		return
	starting = true
	get_tree().change_scene_to_file("res://mine.tscn")
