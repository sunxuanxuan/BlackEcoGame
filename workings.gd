extends Node2D

const WIND = preload("res://audio/squall.wav")
const FIRE = preload("res://audio/kindle.wav")
const PICK = preload("res://audio/pick.wav")
const ANSWER = preload("res://audio/reply.wav")
var hearths := [Vector2(1780,535),Vector2(3160,672),Vector2(4200,860),
	Vector2(6480,880),Vector2(9030,1120)]
var drafts := [Vector2(2110,3160),Vector2(5010,6480)]
const WATCHERS := [Vector2(2330,315),Vector2(5300,590),Vector2(7950,805)]
var burning := [false,true,false,true,false]
var lights: Array[Sprite2D] = []
var answered := [false,false,false]
var watcher := -1
var delay := 0.0
var pick_time := 8.0
var wind_zone := -1
var t := 0.0
@onready var mine = get_parent()
@onready var player = mine.miner

func _ready() -> void:
	player.throwing.impact.connect(on_impact)
	z_index = -2
	if mine.machinery:
		hearths = mine.machinery.hearths
		drafts = mine.machinery.drafts
		burning = mine.machinery.fires.duplicate()
	var texture := GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.width = 480
	texture.height = 480
	var additive := ShaderMaterial.new()
	additive.shader = preload("res://ember.gdshader")
	for i in hearths.size():
		var light := Sprite2D.new()
		light.texture = texture
		light.material = additive
		light.position = hearths[i]+Vector2(0,-69)
		light.z_index = -1
		light.visible = false
		lights.append(light)
		add_child(light)

func restore(at: Vector2) -> void:
	player.lit = true
	for zone in drafts:
		if at.x >= zone.x and at.x < zone.y-80:
			player.lit = false
	wind_zone = -1
	player.squall = 0
	watcher = -1
	queue_redraw()

func advance(delta: float) -> void:
	t += delta
	var x: float = player.position.x
	var zone := -1
	player.squall = 0
	for i in drafts.size():
		var end: float = drafts[i].x
		if x >= end-210 and x < end+95:
			zone = i
			if player.lit:
				player.squall = smoothstep(end-185,end,x)
				if x >= end:
					player.lit = false
	if zone != wind_zone and zone >= 0 and player.lit:
		player.throwing.sound(WIND,player.position,-7,1)
	wind_zone = zone
	for i in hearths.size():
		var base: Vector2 = hearths[i]
		if player.position.distance_to(base)<80 and player.is_on_floor() and not player.washing:
			if player.lit != burning[i]:
				player.throwing.sound(FIRE,base,-9,1)
				burning[i] = true
				player.lit = true
			if burning[i] and base.x > mine.checkpoint.x and x >= base.x:
				mine.checkpoint = base-Vector2(0,5)
		var distance: float = player.position.distance_to(base)
		var exposure: float = mine.machinery.hearth_visibility(base) if mine.chapter==3 else 1.0
		lights[i].visible = burning[i] and distance<390 and exposure>0
		lights[i].modulate.a = exposure*(1-smoothstep(235,390,distance))
		if player.lit:
			lights[i].modulate.a *= 0.64+0.36*smoothstep(80,220,distance)
		lights[i].scale = Vector2.ONE*(1+0.025*sin(t*7+i)+0.012*sin(t*17))
	if watcher >= 0:
		delay -= delta
		if delay <= 0 and delay+delta > 0:
			player.throwing.sound(ANSWER,WATCHERS[watcher],-10,0.87)
		if delay < -1.6:
			watcher = -1
	pick_time -= delta
	if pick_time <= 0 and watcher < 0 and mine.chapter == 1:
		var side := -1 if randf()<0.5 else 1
		player.throwing.sound(PICK,player.position+Vector2(610*side,-240),-21,randf_range(0.79,1.03))
		pick_time = randf_range(19,34)
	queue_redraw()

func on_impact(_kind: String,point: Vector2) -> void:
	if mine.chapter != 1 or watcher >= 0:
		return
	for i in WATCHERS.size():
		var spot: Vector2 = WATCHERS[i]
		if not answered[i] and absf(player.position.x-spot.x)<475 and absf(point.x-spot.x)<680 and player.position.y < spot.y+510:
			answered[i] = true
			watcher = i
			delay = 0.74
			return

const Fire = preload("res://fire.gd")

func brazier(i: int) -> void:
	draw_set_transform(hearths[i])
	var heat: float = lights[i].modulate.a if lights[i].visible else 0.0
	var glint := Color(0.63,0.63,0.63,heat*0.64)
	for side in [-1,1]:
		var leg := PackedVector2Array()
		for k in 13:
			var u := k/12.0
			leg.append(Vector2(side*(23+16*u+2*sin(TAU*u)), -36+38*u))
		draw_polyline(leg,Color.BLACK,5,true)
		draw_line(leg[-2],leg[-2]+Vector2(7*side,1),Color.BLACK,4,true)
		draw_arc(Vector2(side*50,-58),5,0,TAU,14,Color.BLACK,3,true)
	var bowl := PackedVector2Array()
	for k in 37:
		var x := (k-18)/18.0
		bowl.append(Vector2(50*x,-56+23*sqrt(1-x*x)+0.8*sin(k*1.7)))
	draw_colored_polygon(bowl,Color.BLACK)
	draw_line(Vector2(-51,-55),Vector2(51,-55),Color.BLACK,5,true)
	draw_line(Vector2(-47,-57),Vector2(46,-57),glint,1.7,true)
	if heat == 0:
		return
	for j in range(-2,3):
		var phase := 7*t+i+2.3*j
		var h := 49-absf(j)*14+6*sin(phase)+4*sin(1.7*phase)
		Fire.tongue(self,Vector2(j*11,-56),h,10,phase,8*sin(t*5+i),heat*(0.93-0.19*absf(j)))
	for k in 5:
		var age := fmod(t*0.68+k*0.2,1)
		draw_circle(Vector2(sin(t+k)*18+age*11,-57-age*86),1.8*(1-age),Color(1,1,1,heat*(1-age)))

func _draw() -> void:
	for i in hearths.size():
		brazier(i)
	draw_set_transform(Vector2.ZERO)
	if watcher >= 0 and delay < -0.22:
		var alpha := smoothstep(0.22,0.38,-delay)*(1-smoothstep(1.04,1.5,-delay))
		for side in [-1,1]:
			var eye: Vector2 = WATCHERS[watcher]+Vector2(10*side,0)
			draw_line(eye-Vector2(3,-side),eye+Vector2(3,-side),Color(1,1,1,0.76*alpha),3,true)
