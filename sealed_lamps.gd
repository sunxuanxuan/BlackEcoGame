extends Node2D

const Fire = preload("res://fire.gd")
const KINDLE = preload("res://audio/kindle.wav")
const SPARK := Vector2(628,699)
const SPEED := 1180.0
const TOTAL := 9.0
const WIDE := Vector2(2550,925)
const CUPS := [
	SPARK,Vector2(882,474),Vector2(1518,474),Vector2(1693,743),
	Vector2(2140,814),Vector2(2670,672),Vector2(3165,797),
	Vector2(2496,233),Vector2(3038,171),Vector2(3648,225),Vector2(4228,200),
	Vector2(4764,742),Vector2(3430,1064),Vector2(3790,1260),Vector2(4280,1504),
	Vector2(4540,1740),Vector2(3575,1719),Vector2(2990,1480),Vector2(2352,1480),
	Vector2(1770,1716),Vector2(974,1442),Vector2(1426,1442),Vector2(622,1726),
	Vector2(6530,731),Vector2(7034,733),Vector2(7610,842)
]
var rig
var lit := false
var presenting := false
var clock := -1.0
var from_position := Vector2.ZERO
var return_view := Vector2.ZERO
var pool := GradientTexture2D.new()

func install(owner_rig) -> void:
	rig = owner_rig
	for surface in [rig.art.material,rig.architecture.material]:
		surface.set_shader_parameter("spark",SPARK)
		surface.set_shader_parameter("speed",SPEED)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0,0.08,0.32,0.64,1])
	ramp.colors = PackedColorArray([Color(1,1,1,0.25),Color(1,1,1,0.15),
		Color(1,1,1,0.062),Color(1,1,1,0.024),Color(1,1,1,0)])
	pool.gradient = ramp
	pool.width = 256
	pool.height = 256
	pool.fill = GradientTexture2D.FILL_RADIAL
	pool.fill_from = Vector2(0.5,0.5)
	pool.fill_to = Vector2(1,0.5)
	z_index = -2

func illuminate() -> void:
	var flame: Vector2 = rig.miner.flame_position()
	var hand := Vector3(flame.x,flame.y,1.0 if rig.miner.lit else 0.0)
	for surface in [rig.art.material,rig.architecture.material]:
		surface.set_shader_parameter("hand_light",hand)
		surface.set_shader_parameter("ignition",clock)
	queue_redraw()

func reset() -> void:
	presenting = false
	clock = TOTAL if lit else -1.0
	illuminate()

func strike() -> void:
	if lit or not rig.art.freed:
		return
	lit = true
	presenting = true
	rig.architecture.queue_redraw()
	clock = -0.28
	from_position = rig.mine.camera.position
	return_view = Vector2(880 if rig.miner.position.x<785 else 1200,560)
	rig.toss.cancel()
	rig.toss.set_process_unhandled_input(false)
	rig.miner.set_physics_process(false)
	rig.toss.sound(rig.IRON,SPARK,-8,0.78)

func finish() -> void:
	clock = TOTAL
	presenting = false
	rig.architecture.queue_redraw()
	# Space also jumps. Consume it until release, as in the chain cutaway.
	rig.miner.pressed = true
	rig.miner.buffer = 0
	rig.miner.set_physics_process(true)
	rig.toss.set_process_unhandled_input(true)
	rig.mine.camera.position = return_view
	rig.mine.camera.zoom = Vector2.ONE*1.04
	illuminate()

func flame_at(p: Vector2) -> float:
	return smoothstep(0,0.29,clock-p.distance_to(SPARK)/SPEED)

# Runs after the normal camera follow, so both the survey and the return
# use the exact same room geometry and moving flames as normal play.
func _physics_process(dt: float) -> void:
	if presenting:
		var last := clock
		clock += dt
		rig.miner.time += dt
		rig.miner.queue_redraw()
		rig.toss.tick(dt)
		for index in [0,2,20,5,8,12,15]:
			var source: Vector2 = CUPS[index]
			var at := source.distance_to(SPARK)/SPEED
			if last<at and clock>=at:
				# Keep the far end audible as the camera leaves the miner.
				var sound: AudioStreamPlayer2D = rig.toss.sound(KINDLE,source,-12 if index==0 else -18,0.77+0.06*(index%5))
				sound.max_distance = 4700
				sound.panning_strength = 0.75
		var out := smoothstep(0.16,4.09,clock)
		var back := smoothstep(6.52,TOTAL,clock)
		var camera: Camera2D = rig.mine.camera
		camera.position = from_position.lerp(WIDE,out).lerp(return_view,back)
		# Interpolate the visible width so the lift stays in frame as we pull back.
		camera.zoom = Vector2.ONE/lerpf(1.0/1.04,1.0/0.374,out*(1.0-back))
		if clock>=TOTAL:
			finish()
	illuminate()

func draw_holders(canvas: Node2D) -> void:
	# The cage roof lifts the short arm, bringing the flint onto the first cup.
	var turn := smoothstep(0,1,clampf((935-rig.lift.position.y)/35.0,0,1)) if rig.art.freed else 0.0
	var pivot := Vector2(574,642)
	var end := pivot+Vector2(59,39).rotated((turn-1.0)*0.79)
	canvas.beam(pivot-(end-pivot)*1.65,end,14,0.5)
	canvas.fastener(pivot,12)
	canvas.beam(end+Vector2(-6,-6),end+Vector2(8,6),19,0.72)
	for p in CUPS:
		if not rig.in_frame(p):
			continue
		var base: Vector2 = p
		canvas.beam(base+Vector2(0,19),base+Vector2(0,68),11,0.36)
		canvas.fastener(base+Vector2(0,58),7)
		var edge := PackedVector2Array([base+Vector2(-32,0),base+Vector2(-21,21),
			base+Vector2(0,30),base+Vector2(21,21),base+Vector2(32,0)])
		canvas.draw_colored_polygon(edge,Color.BLACK)
		canvas.draw_polyline(edge,Color(1,1,1,0.48),3,true)
		canvas.beam(base-Vector2(35,0),base+Vector2(35,0),7,0.7)

func _draw() -> void:
	if clock<0:
		return
	for i in CUPS.size():
		var p: Vector2 = CUPS[i]
		var strength := flame_at(p)
		if strength<=0 or not rig.in_frame(p):
			continue
		var phase: float = rig.elapsed*6.4+i*23
		var flicker := 0.95+0.07*sin(phase)+0.03*sin(phase*2.79)
		var size := 264*strength*flicker
		var center := p+Vector2.UP*23
		draw_texture_rect(pool,Rect2(center-Vector2.ONE*size,Vector2.ONE*size*2),false,Color(1,1,1,strength))
		draw_texture_rect(pool,Rect2(center-Vector2.ONE*78,Vector2.ONE*156),false,Color(1,1,1,strength))
		for j in 3:
			var drift := 8*sin(phase+j)+4*cos(phase*2.7)
			var h := (62 if j==1 else 39)*strength*(flicker+0.15*sin(j+phase))
			if h>1:
				Fire.tongue(self,p+Vector2((j-1)*12,-3),h,12,phase+j*7,drift,strength*0.87)
		for k in 4:
			var t := fposmod(phase*0.12+k*0.27,1.0)
			var mote := p+Vector2(15*sin(k*5+t*4),-28-t*79)
			draw_line(mote,mote+Vector2(-1,4),Color(1,1,1,strength*(1-t)*0.78),2,true)
