extends Node2D

# Occupied stretches of rock, deliberately away from hoists, gates and the well.
# Check the struck surface too: a stone crossing a shelter cannot wake it.
const ROOSTS := {
	1: [Rect2(1110,20,600,160), Rect2(3220,95,500,130), Rect2(8060,700,80,244)],
	2: [Rect2(11890,190,565,150), Rect2(13170,550,45,66), Rect2(13300,65,560,270), Rect2(15410,270,530,215)]
}
const WINGS = preload("res://audio/wings.wav")
@onready var cave = get_parent()
@onready var mine = cave.get_parent()
@onready var miner = mine.miner
var rng := RandomNumberGenerator.new()
var resting := {}
var clock := 0.0
var quiet_until := 0.0
var flock: Array[Dictionary] = []
var wing_sound := AudioStreamPlayer2D.new()
var sound_delay := 0.0

func _ready() -> void:
	z_index = -2
	wing_sound.stream = WINGS
	wing_sound.volume_db = -10.0
	wing_sound.max_distance = 1650
	wing_sound.panning_strength = 1.6
	add_child(wing_sound)
	miner.throwing.impact.connect(on_impact)
	mine.checkpoint_restored.connect(clear_motion)

func clear_motion() -> void:
	flock.clear()
	wing_sound.stop()
	sound_delay = 0.0
	queue_redraw()

func on_impact(kind: String, point: Vector2) -> void:
	if clock < quiet_until or mine.transitioning or mine.workings.eyes.theme_mix > 0:
		return
	if kind != "ceiling" and kind != "wall":
		return
	for site: Rect2 in ROOSTS[mine.chapter]:
		if not site.has_point(point) or resting.get(site,0.0) > clock:
			continue
		flush_bats(point,kind == "wall")
		# Allow the impact to speak first. Suppress the stone's later bounces,
		# then let this particular shelter stay empty for a while.
		quiet_until = clock + 1.8
		resting[site] = clock + 24.0
		wing_sound.position = point
		wing_sound.pitch_scale = rng.randf_range(0.92,1.06)
		sound_delay = 0.09
		return

func flush_bats(point: Vector2, wall: bool) -> void:
	cave.bat_timer = maxf(cave.bat_timer,6.0)
	for i in rng.randi_range(7,10):
		var side := -1 if wall or i%2 == 0 else 1
		var dive := rng.randf_range(40,95) if wall else rng.randf_range(114,210)
		flock.append({"origin":point,"age":-0.05-i*0.042,"side":side,
			"speed":rng.randf_range(255,475),"dive":dive,
			"phase":rng.randf_range(0,TAU),"size":rng.randf_range(0.63,1.04)})

func _physics_process(delta: float) -> void:
	clock += delta
	if sound_delay > 0:
		sound_delay -= delta
		if sound_delay <= 0:
			wing_sound.play()
	if flock.is_empty():
		return
	for i in range(flock.size()-1,-1,-1):
		flock[i].age += delta
		if flock[i].age > 1.36:
			flock.remove_at(i)
	queue_redraw()

func _draw() -> void:
	for bat in flock:
		var t: float = bat.age
		if t <= 0:
			continue
		var beat: float = bat.phase + t * (40.0 - bat.size * 6.0)
		var x: float = bat.side * bat.speed * t * smoothstep(0,0.42,t)
		var y: float = bat.dive * (1.0 - exp(-6.0*t)) - 85.0*smoothstep(0.52,1.36,t)
		var p: Vector2 = bat.origin + Vector2(x,y+sin(beat)*5)
		var alpha := smoothstep(0,0.09,t)*(1.0-smoothstep(0.87,1.36,t))
		var fade := 1.0 - smoothstep(0.32,1.1,t)
		var darkness := smoothstep(120,240,p.distance_to(miner.flame_position())) if miner.lit else 1.0
		var tone := 0.015 + 0.18 * darkness * fade
		var ink := Color(tone,tone,tone,alpha)
		var rim := Color(0.62,0.62,0.59,alpha*0.61*fade)
		draw_set_transform(p,0.25*bat.side*cos(t*4),Vector2.ONE*bat.size)
		draw_colored_polygon([Vector2(-5,-8),Vector2(0,-4),Vector2(5,-8),Vector2(4,2),
			Vector2(0,8),Vector2(-4,2)],ink)
		for side in [-1,1]:
			var wrist := Vector2(side*12,10*sin(beat)-8)
			var tip := Vector2(side*(24+4*cos(beat)),18*sin(beat-0.48))
			# Three trailing points sweep behind the leading edge of the wing.
			var membrane := PackedVector2Array([Vector2.ZERO,wrist,tip,
				wrist.lerp(tip,0.48)+Vector2.DOWN*4,wrist.lerp(tip,0.32)+Vector2.DOWN*8,
				wrist+Vector2.DOWN*6,wrist*0.74+Vector2.DOWN*10,
				wrist*0.44+Vector2.DOWN*6,Vector2(0,7)])
			draw_colored_polygon(membrane,ink)
			draw_polyline(membrane.slice(0,3),rim,1.6,true)
			draw_polyline(membrane.slice(2),Color(rim,0.40*rim.a),1.1,true)
	draw_set_transform(Vector2.ZERO)
