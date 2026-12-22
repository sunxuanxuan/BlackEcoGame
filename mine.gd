extends Node2D

signal checkpoint_restored

@onready var miner = $Miner
@onready var camera = $Camera
var fill := ShaderMaterial.new()
var bounce := Polygon2D.new()
var haze := Polygon2D.new()
var mist := ShaderMaterial.new()
var glow := Polygon2D.new()
var material_light := ShaderMaterial.new()
var corners: Array[Vector2] = []
var workings = preload("res://workings.gd").new()
@export var chapter := 1
@export var preview_rig: Script
var transitioning := false
var time := 0.0
var checkpoint := Vector2(0, 640)

const SAFE_DROP := 350.0
const CHECKPOINTS := [Vector2(1780,530),Vector2(3500,615),Vector2(4200,855),
	Vector2(4880,785),Vector2(5400,1085),Vector2(6500,875),Vector2(7000,1130),Vector2(7390,1460),
	Vector2(8880,1115),Vector2(10150,1114),Vector2(12260,1005)]
var last_ground := 640.0
var deaths := 0
var blackout := ColorRect.new()
var strata = preload("res://strata.gd").new()

func rock(points: Array, radius := 13.0) -> StaticBody2D:
	# Round the same polygon used by collision, shading and shadow rays.
	var poly := PackedVector2Array()
	for i in points.size():
		var p: Vector2 = points[i]
		var a: Vector2 = p+(points[i-1]-p).limit_length(radius)
		var b: Vector2 = p+(points[(i+1)%points.size()]-p).limit_length(radius)
		poly.append(a)
		poly.append(a.lerp(b,0.5).lerp(p,0.5))
		poly.append(b)
	var body := StaticBody2D.new()
	var shape := CollisionPolygon2D.new()
	shape.polygon = poly
	body.add_child(shape)
	add_child(body)
	corners.append_array(poly)
	# Solid terrain masks both direct light and dim indirect light.
	var surface := Polygon2D.new()
	surface.polygon = poly
	surface.color = Color.BLACK
	surface.z_index = -1
	add_child(surface)
	return body

func floor_section(surface: Array) -> void:
	surface.append(Vector2(surface.back().x, 2060))
	surface.append(Vector2(surface.front().x, 2060))
	rock(surface,6.0)
	dress(surface.slice(0,-2),false)

func dress(line: Array, roof: bool) -> void:
	strata.contours.append([line,roof])

func build_first() -> void:
	floor_section([Vector2(-750,650),Vector2(-320,642),Vector2(-170,650),Vector2(200,650),Vector2(365,646),Vector2(540,650)])
	floor_section([Vector2(725,675),Vector2(940,675),Vector2(1210,585),Vector2(1400,585),Vector2(1620,535),Vector2(1880,535),Vector2(2240,650),Vector2(2570,650)])
	floor_section([Vector2(2780,685),Vector2(3100,685),Vector2(3400,620),Vector2(3800,620)])
	# Break up the shafts with traversable inclines.
	floor_section([Vector2(3750,860),Vector2(4460,860)])
	floor_section([Vector2(4820,790),Vector2(5110,790)])
	floor_section([Vector2(5060,1090),Vector2(5640,1090)])
	floor_section([Vector2(5808,980),Vector2(6040,980),Vector2(6380,880),Vector2(6740,880)])
	floor_section([Vector2(6690,1135),Vector2(7250,1135)])
	# The far lip doubles as the ceiling of the lower passage.
	floor_section([Vector2(7200,1465),Vector2(7650,1465),Vector2(8120,1475),
		Vector2(8210,1460),Vector2(8810,1120),Vector2(9120,1120),
		Vector2(9440,1195),Vector2(9480,1195)])
	# Beyond the drawbridge, enter under the first cart. The staging boards
	# at the far end are the only route back up to the brake.
	floor_section([Vector2(9880,1195),Vector2(10200,1105),Vector2(10420,1010),
		Vector2(12350,1010),Vector2(12600,1105),Vector2(13000,1105)])
	# Shaft beds catch both the miner and stones.
	for bed in [Rect2(-600,1300,4200,900),Rect2(3600,1760,4900,440)]:
		rock([bed.position,Vector2(bed.end.x,bed.position.y),bed.end,Vector2(bed.position.x,bed.end.y)]).add_to_group("shaft_bed")
	var roof := [Vector2(-750,-500),Vector2(13000,-500),Vector2(13000,590),
		Vector2(12600,545),Vector2(12200,478),Vector2(11920,275),
		Vector2(10750,89),Vector2(10420,320),Vector2(10200,545),Vector2(9810,655),Vector2(9500,602),Vector2(9130,490),
		Vector2(8870,670),Vector2(8710,864),Vector2(8180,1180),
		Vector2(7850,1206),Vector2(7480,1200),Vector2(7480,1135),
		Vector2(7810,1135),Vector2(8100,1125),Vector2(8080,925),
		Vector2(8110,740),Vector2(8090,570),Vector2(7630,580),
		Vector2(7030,530),Vector2(6540,390),Vector2(5850,458),Vector2(5500,490),
		Vector2(5040,268),Vector2(4470,310),Vector2(3900,146),Vector2(3260,176),Vector2(2950,98),Vector2(2430,220),Vector2(2120,178),Vector2(1800,54),Vector2(1400,86),Vector2(1050,156),Vector2(720,125),Vector2(530,192),Vector2(400,166),Vector2(184,162),Vector2(85,122),Vector2(-112,157),Vector2(-198,145),Vector2(-376,205),Vector2(-750,208)]
	rock(roof)
	dress(roof.slice(2,16),true)
	dress(roof.slice(16,19),false)
	dress(roof.slice(21),true)
	rock([Vector2(-750,0),Vector2(-408,0),Vector2(-360,315),Vector2(-410,535),Vector2(-325,700),Vector2(-750,710)])
	rock([Vector2(12830,420),Vector2(13000,420),Vector2(13000,1250),Vector2(12830,1250),Vector2(12850,860),Vector2(12810,720)])
	machinery = preload("res://first_rigs.gd").new()
	machinery.build(self)
	miner.throwing.machinery = machinery

var machinery
var hall
var descent
var chapter_title: Label
var inner_voice

func build_gallery() -> void:
	if preview_rig:
		machinery = preview_rig.new()
	elif chapter == 2:
		machinery = preload("res://haulage.gd").new()
	elif chapter == 4:
		machinery = preload("res://sealed.gd").new()
	else:
		machinery = preload("res://depths.gd").new()
	machinery.build(self)
	miner.throwing.machinery = machinery

func _ready() -> void:
	strata.chapter = chapter
	if chapter == 1:
		build_first()
	else:
		build_gallery()
	camera.zoom = Vector2.ONE*1.14
	material_light.shader = preload("res://glow.gdshader")
	glow.material = material_light
	glow.z_index = -3
	fill.shader = preload("res://bounce.gdshader")
	bounce.material = fill
	bounce.polygon = PackedVector2Array([Vector2(-580,-580),Vector2(580,-580),Vector2(580,580),Vector2(-580,580)])
	bounce.z_index = -4
	add_child(bounce)
	add_child(glow)
	mist.shader = preload("res://haze.gdshader")
	haze.material = mist
	haze.polygon = bounce.polygon
	haze.z_index = -1
	add_child(haze)
	# Composite echoes above decorative rubble but behind the solid rock silhouettes.
	miner.throwing.z_index = -2
	add_child(strata)
	add_child(workings)
	if chapter == 2:
		# Add the hall before throwing so its z=-2 ink draws first, below echo rings
		# and the white surface trace. Solid ground still covers anything at y>800.
		hall = preload("res://handover_hall.gd").new()
		hall.position = machinery.HALL_OFFSET
		add_child(hall)
		# The second mural sits at the old Haulage shaft. It shares the hall's ink
		# material, and its own wall torches fill the remaining shader slots.
		descent = preload("res://descent_mural.gd").new()
		descent.position.x = machinery.cart.gate.x - 17950
		add_child(descent)
	elif chapter == 3:
		machinery.encounter.position = Vector2(machinery.BASIN.position.x+48,300)
		add_child(machinery.encounter)
	add_child(miner.throwing)
	if machinery:
		add_child(machinery)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(blackout)
	blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blackout.color = Color(0,0,0,0)
	var entering_depths := chapter == 3 and not has_node("Preview")
	if chapter == 2 or entering_depths or (chapter == 4 and not preview_rig):
		var delay: float = machinery.DOCK_TIME if entering_depths else 0.0
		chapter_title = preload("res://chapter_title.gd").new(chapter,delay)
		layer.add_child(chapter_title)
	if chapter > 1:
		blackout.color.a = 1
		create_tween().tween_property(blackout,"color:a",0.0,1.1)
	elif "--door" in OS.get_cmdline_user_args() and not get_tree().has_meta("returned_to_menu"):
		checkpoint = Vector2(12575,1090)
	elif "--first-cart" in OS.get_cmdline_user_args() and not get_tree().has_meta("returned_to_menu"):
		checkpoint = CHECKPOINTS[9]
	elif "--junction" in OS.get_cmdline_user_args() and not get_tree().has_meta("returned_to_menu"):
		checkpoint = CHECKPOINTS[6]
	elif "--lower-mine" in OS.get_cmdline_user_args() and not get_tree().has_meta("returned_to_menu"):
		checkpoint = CHECKPOINTS[1]
	reset()
	if entering_depths:
		machinery.arrive()
	add_child(preload("res://pause_menu.gd").new())
	if preview_rig:
		return
	inner_voice = preload("res://inner_voice.gd").new()
	add_child(inner_voice)
	if chapter == 4:
		# The gallery owns its doors, ambience and interaction prompts.
		layer.add_child(machinery.prompt)
		return
	add_child(preload("res://gate.gd").new())
	if checkpoint.x == 0 and ("--script" not in OS.get_cmdline_args() or "--intro-test" in OS.get_cmdline_user_args()):
		var guide = preload("res://opening.gd").new()
		add_child(guide)
	else:
		add_child(preload("res://cave.gd").new())

func reset() -> void:
	miner.throwing.reset()
	workings.restore(checkpoint)
	if machinery:
		machinery.restore(checkpoint)
	last_ground = checkpoint.y
	miner.position = checkpoint
	miner.grace = 0
	miner.buffer = 0
	miner.washing = false
	miner.waking = -1
	miner.wash_clock = 0.0
	miner.wash_flame = 1.0
	miner.gust = 0.0
	miner.reset_feet()
	miner.velocity = Vector2.ZERO
	miner.facing = 1
	miner.turn_phase = 1.0
	miner.update_turn(0.0)
	camera.position = checkpoint + Vector2(205,-155)
	camera.reset_smoothing()
	if inner_voice:
		inner_voice.on_checkpoint_restored()
	checkpoint_restored.emit()

func _physics_process(delta: float) -> void:
	if transitioning:
		update_light(miner.flame_position())
		return
	if miner.waking >= 0 and not miner.washing:
		update_light(miner.flame_position())
		return
	if Input.is_key_pressed(KEY_R):
		reset()
	elif miner.position.y > 2010 or (miner.is_on_floor() and miner.position.y-last_ground > SAFE_DROP):
		deaths += 1
		blackout.color.a = 1
		create_tween().tween_property(blackout,"color:a",0.0,0.48)
		reset()
		miner.throwing.sound(preload("res://audio/deep.wav"),checkpoint,-9,0.64)
	elif miner.is_on_floor():
		last_ground = miner.position.y
		if chapter==1:
			for point in CHECKPOINTS:
				if point.x >= checkpoint.x and miner.position.x >= point.x and absf(miner.position.y-point.y)<30:
					checkpoint = point
	workings.advance(delta)
	if machinery:
		machinery.advance(delta)
	if hall:
		hall.advance(delta)
	if descent:
		descent.advance(delta)
	if inner_voice and not transitioning:
		inner_voice.advance(delta)
	time += delta
	var target: Vector2 = miner.position + Vector2(205 * miner.turn,-155)
	# Leave room below the feet for echoes from lower landings.
	target.x += machinery.focus
	target.y += 34-machinery.rise
	if chapter==1:
		var lower := 120*smoothstep(3150,3650,miner.position.x)
		target.y += (lower-34)*(1-smoothstep(10150,10550,miner.position.x))
	target.y = minf(target.y,last_ground+170)
	if miner.throwing.active():
		camera.position.x += miner.get_position_delta().x
	else:
		camera.position.x = move_toward(camera.position.x, target.x, 570 * delta)
	camera.position.y = lerpf(camera.position.y, target.y, 1.0 - exp(-4.0*delta))
	update_light(miner.flame_position())

# A sudden depth change between rays marks the start of a cast shadow.
var last_sealed_origin := Vector2.INF

func update_light(origin: Vector2) -> void:
	var hearth := Vector2.ZERO
	var heat := 0.0
	for light in workings.lights:
		if light.visible and light.modulate.a > heat:
			hearth = light.position
			heat = light.modulate.a
	var hall_lights: Array = []
	if hall:
		hall_lights.append_array(hall.sconce_lights())
	if descent:
		hall_lights.append_array(descent.sconce_lights())
	if chapter == 3:
		machinery.illuminate_basin(origin,(1.0-miner.gust)*miner.wash_flame if miner.lit else 0.0)
	strata.illuminate(origin, (1.0-miner.gust) if miner.lit else 0.0, hearth, heat, hall_lights)
	for layer in [glow,bounce,haze]:
		layer.modulate.a = miner.wash_flame
	glow.visible = miner.lit
	bounce.visible = miner.lit
	haze.visible = miner.lit
	if not miner.lit:
		return
	bounce.position = origin
	glow.position = origin
	haze.position = origin
	# Only the outer falloff sways. Keep wall occlusion anchored at the flame.
	var sway := Vector2(42.0*miner.wind-65.0*miner.gust*miner.facing, 0.0)
	for layer in [material_light,fill,mist]:
		layer.set_shader_parameter("gust",miner.gust)
		layer.set_shader_parameter("sway",sway)
	var radius := 188.0+3*sin(time*6)+1.5*sin(time*17)
	material_light.set_shader_parameter("radius",radius)
	fill.set_shader_parameter("radius",radius)
	# Only chapter four has a fixed light-blocking layer. During a cutaway
	# the flame can stay still for seconds while its shader keeps flickering.
	if chapter == 4 and not preview_rig:
		if last_sealed_origin == origin:
			return
		last_sealed_origin = origin
	var angles: Array[float] = []
	for i in 96:
		angles.append(-PI + TAU*i/96)
	for p in corners:
		if p.distance_to(origin) < 610:
			var a := (p-origin).angle()
			angles.append(a-0.0001)
			angles.append(a+0.0001)
	angles.sort()
	var space := get_world_2d().direct_space_state
	var excluded: Array[RID] = [miner.get_rid()]
	if chapter == 3:
		# The water barrier still stops the miner and stones. Only light
		# uses the actual moving plank edge instead of that fixed slab.
		excluded.append(machinery.sluice.get_rid())
		var edge: Vector2 = machinery.sluice_bottom() - origin
		var shade := 1.0 - smoothstep(0.84,1.0,machinery.sluice_lift())
		material_light.set_shader_parameter("sluice_edge",Vector3(edge.x,edge.y,shade))
	var query := PhysicsRayQueryParameters2D.create(origin,origin,1,excluded)
	var outline := PackedVector2Array()
	for a in angles:
		query.to = origin + Vector2.from_angle(a)*600
		var hit := space.intersect_ray(query)
		outline.append(hit.get("position",query.to)-origin)
	var edges := PackedVector2Array()
	for i in outline.size():
		var a := outline[i-1]
		var b := outline[i]
		if absf(a.angle_to(b)) < 0.001 and absf(a.length()-b.length()) > 24 and edges.size() < 16:
			edges.append(a if a.length_squared() < b.length_squared() else b)
	material_light.set_shader_parameter("edge_count",edges.size())
	edges.resize(16)
	material_light.set_shader_parameter("edges",edges)
	glow.polygon = outline
