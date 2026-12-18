extends Node2D

@onready var mine = get_parent()
@onready var player = mine.miner
var prompt := Label.new()
var opening := 0.0
var daylight := ShaderMaterial.new()
var exit_gate := true

func _ready() -> void:
	exit_gate = mine.chapter != 2
	# Leave a clear stretch of wall between the chapter-2 boundary and the
	# sealed gallery gate; the player now starts to its right.
	position = Vector2(10265,1105) if exit_gate else Vector2(11940,800)
	if mine.chapter == 3:
		position = mine.machinery.exit_point
	z_index = -2
	if exit_gate:
		material = ShaderMaterial.new()
		material.shader = preload("res://portal.gdshader")
		material.set_shader_parameter("center",position)
	else:
		material = ShaderMaterial.new()
		material.shader = preload("res://gate_fade.gdshader")
	add_child(prompt)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.size = Vector2(460,54)
	prompt.position = Vector2(-230,-335)
	prompt.add_theme_font_size_override("font_size",25 if exit_gate else 29)
	prompt.text = "E   通过矿门" if exit_gate else "第二关　·　废弃矿场"
	prompt.modulate.a = 0
	if not exit_gate:
		var intro := create_tween()
		intro.tween_property(prompt,"modulate:a",0.9,0.85)
		intro.tween_interval(1.6)
		intro.tween_property(prompt,"modulate:a",0.0,0.7)

func nearby() -> bool:
	return exit_gate and not mine.transitioning and player.is_on_floor() and player.position.distance_to(position)<137

func _process(delta: float) -> void:
	modulate.a = 1-smoothstep(310,560,player.position.distance_to(position))
	if exit_gate:
		material.set_shader_parameter("flame",player.flame_position())
		material.set_shader_parameter("strength",1.0-player.gust*0.75 if player.lit else 0.0)
		material.set_shader_parameter("opening",opening)
		prompt.modulate.a = move_toward(prompt.modulate.a,0.78 if nearby() else 0.0,delta*5)
	if mine.transitioning:
		var center := get_global_transform_with_canvas()*Vector2(0,-113)
		daylight.set_shader_parameter("origin",center/get_viewport_rect().size)
		queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E and nearby():
		get_viewport().set_input_as_handled()
		enter()

func enter() -> void:
	mine.transitioning = true
	player.throwing.reset()
	player.throwing.set_process_unhandled_input(false)
	player.door_x = position.x
	player.entering = true
	player.throwing.sound(preload("res://audio/knock.wav"),position,-6,0.52)
	daylight.shader = preload("res://daylight.gdshader")
	var to_gallery: bool = mine.chapter == 1 and not "--demo" in OS.get_cmdline_user_args()
	if not to_gallery:
		mine.blackout.material = daylight
	mine.blackout.color = Color.WHITE
	for child in mine.get_children():
		if child.get_script() == preload("res://cave.gd"):
			child.set_physics_process(false)
			create_tween().tween_property(child.music,"volume_db",-58.0,1.65)
	var tween := create_tween()
	tween.tween_property(self,"opening",1.0,0.85).set_trans(Tween.TRANS_SINE)
	if to_gallery:
		mine.blackout.color = Color(0,0,0,0)
		tween.parallel().tween_property(mine.blackout,"color:a",1.0,1.25).set_delay(0.3)
	else:
		tween.parallel().tween_method((func(value): daylight.set_shader_parameter("exposure",value)),0.0,1.0,1.72).set_delay(0.22)
	tween.parallel().tween_property(player,"scale",Vector2.ONE*0.78,0.82).set_delay(0.85)
	tween.tween_callback(func(): get_tree().change_scene_to_file("res://second.tscn" if to_gallery else "res://ending.tscn"))

func _draw() -> void:
	if exit_gate:
		draw_portal()
		return
	draw_arrival()

# The rounded head is cut from the same profile in the recess and door leaf.
func crown(x: float) -> float:
	return -151.0-74.0*sqrt(maxf(0,1-x*x/(77*77)))

func draw_portal() -> void:
	portal_back()
	portal_mouth(Color.WHITE)
	portal_leaves(opening)
	portal_front()

# The doorway at the start of the haulage gallery is the same tunnel mouth
# the miner just passed through, now closed and braced from the gallery side.
# It is a one-way backdrop: no interaction and no bright portal behind it.
func draw_arrival() -> void:
	portal_back(1.55)
	portal_mouth(Color("0a0a0a"))
	portal_leaves(0.0,1.6)
	portal_face_grain()
	portal_braces()

func portal_face_grain() -> void:
	# Grain for the closed gate face. The first-level exit gets its texture
	# from the portal shader; this darkened gate needs explicit strokes.
	var marks := [
		[Vector2(-68,-176),Vector2(-67,-148)],
		[Vector2(-65,-120),Vector2(-64,-93)],
		[Vector2(-67,-58),Vector2(-66,-36)],
		[Vector2(-43,-198),Vector2(-42,-168)],
		[Vector2(-37,-128),Vector2(-36,-97)],
		[Vector2(-42,-84),Vector2(-41,-58)],
		[Vector2(-14,-209),Vector2(-13,-179)],
		[Vector2(-18,-108),Vector2(-17,-79)],
		[Vector2(-9,-58),Vector2(-8,-32)],
		[Vector2(9,-208),Vector2(10,-178)],
		[Vector2(16,-134),Vector2(17,-103)],
		[Vector2(9,-79),Vector2(10,-53)],
		[Vector2(37,-201),Vector2(38,-173)],
		[Vector2(42,-120),Vector2(43,-90)],
		[Vector2(34,-70),Vector2(35,-43)],
		[Vector2(62,-176),Vector2(63,-151)],
		[Vector2(66,-123),Vector2(67,-96)],
		[Vector2(59,-72),Vector2(60,-46)],
	]
	for i in marks.size():
		var a: Vector2 = marks[i][0]
		var b: Vector2 = marks[i][1]
		var tone := 0.29+0.025*(i%3)
		draw_line(a,b,Color(tone,tone,tone,0.9),1.6,true)

func portal_braces() -> void:
	# These braces are only on the gallery side. They make the lost return
	# route legible without adding an interaction or a permanent light.
	portal_brace(Vector2(-61,-15),Vector2(55,-168),15,0.12,210,0.31)
	portal_brace(Vector2(58,-18),Vector2(-53,-160),13,0.105,230,0.29)
	# Iron pin where the braces cross.
	draw_circle(Vector2(1,-92),7.0,Color(0.07,0.07,0.07))
	draw_arc(Vector2(1,-92),7.0,0,TAU,20,Color(0.34,0.34,0.34),2.2,true)
	draw_circle(Vector2(1,-92),2.2,Color(0.32,0.32,0.32))

func portal_brace(a: Vector2,b: Vector2,width: float,tone: float,salt: int,edge_tone: float) -> void:
	var direction := a.direction_to(b)
	var across := direction.orthogonal()
	var normal := across*width*0.5
	var corners := PackedVector2Array([a-normal,b-normal,b+normal,a+normal])
	draw_colored_polygon(corners,Color(tone,tone,tone))
	draw_line(a-normal,b-normal,Color(edge_tone,edge_tone,edge_tone),2.2,true)
	draw_line(a+normal,b+normal,Color(0.055,0.055,0.055),2.2,true)
	var length := a.distance_to(b)
	for i in 2:
		var offset := across*width*(0.14+0.18*i)*(1 if i==0 else -1)
		var start := a+direction*(length*0.12)+offset
		var finish := b-direction*(length*0.12)+offset
		var grain_tone := 0.24+0.02*absf(sin(salt*0.1+i))
		draw_line(start,finish,Color(grain_tone,grain_tone,grain_tone,0.9),1.4,true)
	for i in [0.1,0.9]:
		var bolt := a.lerp(b,i)
		draw_circle(bolt,2.4,Color(0.4,0.4,0.4))
		draw_circle(bolt,0.9,Color(0.08,0.08,0.08))

func tint(color: Color, gain: float) -> Color:
	return Color(clampf(color.r*gain,0.0,1.0),clampf(color.g*gain,0.0,1.0),clampf(color.b*gain,0.0,1.0),color.a)

func portal_back(gain := 1.0) -> void:
	# Broken rock follows the tunnel mouth and disappears into the damp wall.
	var ledge := PackedVector2Array([Vector2(-95,24),Vector2(-101,-66),Vector2(-96,-129),
		Vector2(-88,-179),Vector2(-63,-218),Vector2(-27,-240),Vector2(11,-247),
		Vector2(56,-231),Vector2(84,-200),Vector2(98,-163),Vector2(92,-99),Vector2(99,12)])
	draw_colored_polygon(ledge,tint(Color("090909"),gain))
	# A continuous bank of stone fades into the shaft instead of a masonry trim.
	var bank := PackedVector2Array([Vector2(-175,32),Vector2(-179,-161),Vector2(-133,-279),
		Vector2(-41,-314),Vector2(100,-292),Vector2(171,-205),Vector2(174,24)])
	draw_colored_polygon(bank,tint(Color(0.04,0.04,0.04,0.83),gain))
	for i in [1,3,6,8]:
		var a := ledge[i]
		var b := ledge[i+1]
		var n := (b-a).normalized().orthogonal()
		draw_colored_polygon([a,a+n*51,b+n*32,b],Color(0,0,0,0.28))

func portal_mouth(fill: Color) -> void:
	var mouth := PackedVector2Array([Vector2(-77,5)])
	for i in 41:
		var x := lerpf(-77,77,i/40.0)
		mouth.append(Vector2(x,crown(x)))
	mouth.append(Vector2(77,5))
	draw_colored_polygon(mouth,fill)

func portal_leaves(fold: float,gain := 1.0) -> void:
	if fold < 0.997:
		draw_set_transform(Vector2(-77,0),0,Vector2(1-fold,1))
		var edges := [0,23,51,78,103,129,151]
		for i in edges.size()-1:
			var a: float = edges[i]
			var b: float = edges[i+1]
			var plank := PackedVector2Array([Vector2(a,4)])
			for j in 9:
				var x := lerpf(a,b,j/8.0)
				plank.append(Vector2(x,crown(x-77)+1.2))
			plank.append_array([Vector2(b,-112),Vector2(b-1,-84),Vector2(b,3)])
			var v := 0.126+0.022*sin(4.2*i)
			draw_colored_polygon(plank,tint(Color(v,v,v),gain))
			draw_polyline([Vector2(a,crown(a-77)+3),Vector2(a,-109),Vector2(a-1,-42),Vector2(a,4)],Color("070707"),2.8,true)
		for y in [-145,-38]:
			draw_line(Vector2(0,y),Vector2(69,y+2),Color("080808"),10,true)
			draw_circle(Vector2(63,y+2),2,Color("434343"))
		draw_line(Vector2(126,-105),Vector2(126,-85),Color.BLACK,10,true)
		draw_arc(Vector2(126,-89),8,0,TAU,24,Color("666666"),2.6,true)
		draw_set_transform(Vector2.ZERO)

func portal_front(gain := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 402
	for side in [-1,1]:
		draw_set_transform(Vector2.ZERO,0,Vector2(side,1))
		draw_colored_polygon([Vector2(74,8),Vector2(78,-154),Vector2(89,-173),
			Vector2(94,-119),Vector2(91,-98),Vector2(98,14)],tint(Color("101010"),gain))
		for i in 8:
			var x := rng.randf_range(57,121)
			var h := rng.randf_range(7,32)+(x-67)*0.25
			draw_colored_polygon([Vector2(x-23,17),Vector2(x-12,-h*0.71),Vector2(x+4,-h),
				Vector2(x+15,-h*0.53),Vector2(x+23,17)],tint(Color("080808"),gain))
			draw_colored_polygon([Vector2(x-12,-h*0.71),Vector2(x+4,-h),Vector2(x+9,-h*0.78)],tint(Color("323232"),gain))
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon([Vector2(-122,-258),Vector2(3,-255),Vector2(118,-259),Vector2(113,-231),
		Vector2(18,-233),Vector2(-117,-230)],tint(Color(0.012,0.012,0.012),gain))
	draw_line(Vector2(0,-251),Vector2(0,-236),tint(Color(0.73,0.73,0.73),gain),4)
