extends Node2D

const WIND = preload("res://audio/squall.wav")
const FIRE = preload("res://audio/kindle.wav")
const PICK = preload("res://audio/pick.wav")
const WatcherEyes = preload("res://watcher_eyes.gd")
var hearths := [Vector2(1780,535),Vector2(3160,672),Vector2(4200,860),
	Vector2(6480,880),Vector2(9030,1120)]
var drafts := [Vector2(2110,3160),Vector2(5010,6480)]
# World-space clearings above the two wind zones.
const WATCHERS := [Vector2(3020,244),Vector2(5920,622)]
const APPROACH := 910.0
const SIZES := [0.74,0.88]
var burning := [false,true,false,true,false]
var lights: Array[Sprite2D] = []
var answered := [false,false]
var watcher := -1
var eyes = WatcherEyes.new()
var pick_time := 8.0
var wind_zone := -1
var t := 0.0
@onready var mine = get_parent()
@onready var player = mine.miner

func _ready() -> void:
	eyes.attach_theme(self)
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
	eyes.dismiss()
	queue_redraw()

func advance(delta: float) -> void:
	t += delta
	eyes.advance(delta)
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
	update_watcher(x)
	pick_time -= delta
	if pick_time <= 0 and watcher < 0 and mine.chapter == 1:
		var side := -1 if randf()<0.5 else 1
		player.throwing.sound(PICK,player.position+Vector2(610*side,-240),-21,randf_range(0.79,1.03))
		pick_time = randf_range(19,34)
	queue_redraw()

func watcher_in_frame(spot: Vector2) -> bool:
	# Do not spend a one-shot cue outside the camera after a backward throw.
	var half_view: Vector2 = get_viewport_rect().size * 0.5 / mine.camera.zoom
	var offset: Vector2 = (spot - mine.camera.position).abs()
	return offset.x + 78.0 < half_view.x and offset.y + 32.0 < half_view.y

# Distance left before even the outermost stroke could enter a pool of light.
# Haze extends 378 px and can drift 42 px. Gust shrinks it faster than it
# shifts. Embers cover a 240 px radius with up to 3.7% flicker expansion.
const EYE_MARGIN := Vector2(90,57)
const MIN_GAP := 300.0
const RETREAT := 100.0

func dark_clearance(spot: Vector2) -> float:
	var gap: float = spot.x - player.position.x - MIN_GAP
	if player.lit:
		var delta: Vector2 = (spot - player.flame_position()).abs() - EYE_MARGIN
		gap = minf(gap,delta.max(Vector2.ZERO).length() - 420.0)
	for light in lights:
		if light.visible and light.modulate.a > 0:
			var offset := (spot - light.position).abs() - EYE_MARGIN
			gap = minf(gap,offset.max(Vector2.ZERO).length() - 250.0)
	return gap

func can_appear(spot: Vector2) -> bool:
	return watcher_in_frame(spot) and dark_clearance(spot) >= RETREAT

func keep_in_darkness(observer: WatcherEyes) -> void:
	if observer.is_active():
		observer.retreat(smoothstep(0.0,RETREAT,dark_clearance(observer.spot)))

func update_watcher(x: float) -> void:
	if eyes.is_active():
		keep_in_darkness(eyes)
		eyes.observe(player.position)
		return
	watcher = -1
	if mine.chapter == 1:
		for i in WATCHERS.size():
			var distance: float = WATCHERS[i].x - x
			if not answered[i] and distance <= APPROACH and can_appear(WATCHERS[i]):
				answered[i] = true
				watcher = i
				eyes.begin(WATCHERS[i],SIZES[i],i,i)
				break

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
	eyes.draw(self)
