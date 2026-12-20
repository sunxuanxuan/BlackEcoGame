extends Node2D

const DRIP = preload("res://audio/drip.wav")
const WINGS = preload("res://audio/wings.wav")
var miner: CharacterBody2D
var drip_timer := 1.6
var bat_timer := 4.0
var drops: Array[Dictionary] = []
var bats: Array[Dictionary] = []
var music := AudioStreamPlayer.new()
var dust := Node2D.new()
const Rat = preload("res://cave_rat.gd")
var rat = Rat.new()
var wildlife: Node2D

func _ready() -> void:
	miner = get_parent().get_node("Miner")
	# In the depths, even the lit drips must sit behind the sealed rock face.
	if get_parent().chapter==3:
		z_index = -2
	dust.z_as_relative = false
	dust.z_index = -3
	dust.draw.connect(draw_dust)
	add_child(dust)
	add_child(rat)
	get_parent().checkpoint_restored.connect(rat.reset)
	if get_parent().chapter <= 2:
		wildlife = preload("res://wildlife.gd").new()
		add_child(wildlife)
	var loop: AudioStreamWAV = preload("res://audio/underground.wav").duplicate()
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_begin = 0
	loop.loop_end = roundi(loop.get_length()*loop.mix_rate)
	music.stream = loop
	music.volume_db = -48
	add_child(music)
	music.play()
	create_tween().tween_property(music,"volume_db",-24,2.0)

func sound(stream: AudioStream, at: Vector2, db: float) -> void:
	var voice := AudioStreamPlayer2D.new()
	voice.stream = stream
	voice.position = at
	voice.volume_db = db
	voice.pitch_scale = randf_range(0.85,1.15)
	voice.max_distance = 1200
	voice.panning_strength = 2
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()

func spawn_event(flock: bool) -> void:
	var space := get_world_2d().direct_space_state
	var bounds: Vector2 = get_parent().machinery.bounds
	var from := Vector2(clampf(miner.position.x+miner.facing*randf_range(65,230),bounds.x,bounds.y),get_parent().last_ground-190)
	var ray := PhysicsRayQueryParameters2D.create(from,from+Vector2.UP*1050,1,[miner.get_rid()])
	var roof := space.intersect_ray(ray)
	if roof.is_empty():
		return
	var origin: Vector2 = roof.position
	if flock:
		var direction: int = -miner.facing
		if origin.x < bounds.x+195 or origin.x > bounds.y-170:
			direction = 1 if origin.x < bounds.x+195 else -1
		sound(WINGS,origin,-11)
		for i in randi_range(2,3):
			bats.append({"origin":origin,"age":-i*0.115,"vx":direction*randf_range(365,450),"depth":randf_range(130,191),"size":randf_range(0.7,1.0)})
	else:
		ray.to = from+Vector2.DOWN*1300
		var ground := space.intersect_ray(ray)
		if ground and not ground.collider.is_in_group("shaft_bed"):
			drops.append({"origin":origin,"age":0.0,"floor":ground.position})

func _physics_process(delta: float) -> void:
	dust.visible = miner.lit
	if dust.visible:
		dust.queue_redraw()
	# Keep incidental wings and drops out of the watcher's quiet passages.
	var observer = get_parent().workings.eyes
	if observer.theme_mix <= 0.0:
		drip_timer -= delta
		bat_timer -= delta
	if observer.encounter == observer.Encounter.CRASH and not get_parent().transitioning:
		music.volume_db = -24.0 - 3.0 * observer.tension
	if drip_timer <= 0:
		spawn_event(false)
		drip_timer = randf_range(2.3,6.8)
	if bat_timer <= 0:
		spawn_event(true)
		bat_timer = randf_range(19,38)
	for drop in drops.duplicate():
		var impact := sqrt((drop.floor.y-drop.origin.y)/900.0)+0.22
		drop.age += delta
		if drop.age >= impact and drop.age-delta < impact:
			sound(DRIP,drop.floor,-13)
		if drop.age > impact+0.19:
			drops.erase(drop)
	for bat in bats.duplicate():
		bat.age += delta
		if bat.age > 2.5:
			bats.erase(bat)
	queue_redraw()

# Sample a small moving window of a world-space dust field. No emitter
# state follows the player across a checkpoint or outlives the torch.
func draw_dust() -> void:
	var light: Vector2 = miner.flame_position()
	var cell := Vector2i((light/64).floor())
	for x in range(cell.x-4,cell.x+5):
		for y in range(cell.y-4,cell.y+5):
			var seed_angle := float((x*347+y*773)%997)
			var phase: float = miner.time*0.64+seed_angle
			var p := Vector2(x,y)*64+Vector2(31+27*sin(seed_angle),32+30*cos(seed_angle*4.3))
			p += Vector2(15*sin(phase),21*cos(phase*0.73))
			var intensity := 1.0-smoothstep(60,192,p.distance_to(light))
			if intensity > 0:
				var tone: float = intensity*(0.19+0.13*sin(phase*2.0))*(1.0-miner.gust)
				dust.draw_circle(p,1.1+0.55*cos(seed_angle),Color(1,1,1,tone),true,-1,true)

func _draw() -> void:
	for drop in drops:
		var t: float = drop.age-0.22
		var p: Vector2 = drop.origin+Vector2.DOWN*(900*pow(maxf(0,t),2))
		var range_to_light := p.distance_to(get_parent().glow.position) if miner.lit else INF
		var ink := Color(0.85,0.85,0.85,0.66*(1-smoothstep(240,490,range_to_light)))
		if p.y < drop.floor.y:
			draw_line(p,p+Vector2.DOWN*(4+9*maxf(0,t)),ink,2,true)
			draw_circle(p+Vector2.DOWN*(4+9*maxf(0,t)),2.3,ink)
		else:
			var u := (t-sqrt((drop.floor.y-drop.origin.y)/900.0))/0.19
			for side in [-1,1]:
				draw_circle(drop.floor+Vector2(side*16*u,-36*u*(1-u)),2*(1-u),ink)
	for bat in bats:
		var t: float = bat.age
		if t < 0:
			continue
		var p: Vector2 = bat.origin+Vector2(bat.vx*t*smoothstep(0,0.48,t),bat.depth*(1-exp(-5*t))+19*sin(8*t))
		var wing := 16*sin(t*39+bat.size*5)
		draw_set_transform(p,0,Vector2.ONE*bat.size)
		draw_circle(Vector2.ZERO,4,Color.BLACK)
		for side in [-1,1]:
			draw_colored_polygon([Vector2.ZERO,Vector2(side*10,wing*0.65-6),Vector2(side*25,wing),Vector2(side*16,wing*0.6+2),Vector2(side*12,wing*0.4+6),Vector2(side*8,wing*0.25+3),Vector2(0,6)],Color.BLACK)
	draw_set_transform(Vector2.ZERO)
