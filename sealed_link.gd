extends Node2D

# Drum locations shared with the physical rig. Times mark the arrival of the
# same shock at each bearing, including the two different anchors on the door.
const HIGH := [Vector2(3150,760),Vector2(3090,145),Vector2(2210,223),Vector2(1810,345),Vector2(1568,469)]
const LOW := [Vector2(1200,1658),Vector2(1200,1312),Vector2(1200,900),Vector2(1526,814)]
# One playback rate keeps the camera, chain, dust and impacts in sync.
const SPEED := 1.4
const PULL := 1.84
const SNAP := 2.62
const BACK := 4.20
const END := 5.12
var rig
var active := false
var clock := 0.0
var route: Array
var times: Array
var origin: Vector2
var home: Vector2

func begin(upper: bool) -> void:
	active = true
	clock = 0
	route = HIGH if upper else LOW
	times = [0.08,0.54,1.01,1.28,1.53] if upper else [0.08,0.53,1.02,1.53]
	origin = rig.mine.camera.position
	rig.compose_camera()
	home = rig.miner.position+Vector2(205*rig.miner.turn+rig.focus,-121-rig.rise)
	rig.miner.set_physics_process(false)
	rig.toss.cancel()
	rig.toss.stones.clear()
	rig.toss.set_process_unhandled_input(false)
	rig.prompt.modulate.a = 0
	rig.art.moving_side = 1 if upper else -1
	rig.art.fall = 0
	rig.art.hardware.queue_redraw()

func finish() -> void:
	if not active:
		return
	active = false
	rig.art.moving_side = 0
	rig.art.fall = 1
	rig.art.material.set_shader_parameter("gate_echo",0.0)
	rig.art.hardware.queue_redraw()
	rig.mine.camera.position = home
	rig.mine.camera.zoom = Vector2.ONE*1.04
	rig.miner.pressed = true
	rig.miner.buffer = 0
	rig.miner.set_physics_process(true)
	rig.toss.set_process_unhandled_input(true)
	queue_redraw()

func impact(at: Vector2,clip: AudioStream,level: float,pitch: float) -> void:
	var sound: AudioStreamPlayer2D = rig.toss.sound(clip,at,level,pitch)
	sound.max_distance = 4400
	sound.panning_strength = 0.72

func _physics_process(dt: float) -> void:
	if not active:
		return
	var last := clock
	clock += dt*SPEED
	rig.miner.time += dt
	rig.miner.queue_redraw()
	rig.toss.tick(dt)
	for i in route.size():
		if last<times[i] and clock>=times[i]:
			impact(route[i],rig.PULLEY if i==1 else rig.IRON,-12 if i==1 else -9,0.89-0.054*i)
	if last<PULL and clock>=PULL:
		impact(rig.boss.position,rig.PULLEY,-9,0.84)
	if last<SNAP and clock>=SNAP:
		impact(rig.boss.position,rig.IRON,-5,0.61)
	if last<SNAP+0.64 and clock>=SNAP+0.64:
		impact(rig.GATE,rig.DEEP if rig.art.freed else rig.IRON,-6,0.56)
	# Hold both diagonals in frame before the links separate. Keep the view
	# here long enough for the remaining chain or the opening to be read.
	var out := smoothstep(0.13,1.72,clock)
	var back := smoothstep(BACK,END,clock)
	var camera: Camera2D = rig.mine.camera
	var center: Vector2 = rig.GATE-Vector2(0,399)
	var lift := sin(PI*out) * (434 if rig.art.moving_side>0 else 0)
	camera.position = (origin.lerp(center,out)-Vector2(0,lift)).lerp(home,back)
	camera.zoom = Vector2.ONE*lerpf(1.04+0.15*out-0.26*sin(PI*out),1.04,back)
	var echo := smoothstep(1.13,1.67,clock)*(1-smoothstep(BACK,END,clock))
	rig.art.material.set_shader_parameter("gate_echo",echo)
	var fall := clampf((clock-SNAP)/1.02,0,1)
	if fall!=rig.art.fall:
		rig.art.fall = fall
		rig.art.hardware.queue_redraw()
	queue_redraw()
	if clock>=END:
		finish()

# Match the crossbars on the altar ram. A second, fainter edge follows the
# sliding shaft through the fixed collars to the threshold.
func draw_guide() -> void:
	for y in [1654,1312,1204,1050]:
		var p := Vector2(1200,y)
		var arrival := remap(y,1658,1312,times[0],times[1]) if y>1312 else remap(y,1312,900,times[1],times[2])
		var age := clock-arrival
		if age<0 or age>1.24:
			continue
		var strength := 0.78*(1-smoothstep(0.07,1.24,age))
		var offset := Vector2(0,sin(age*44)*exp(-age*8)*7)
		draw_rect(Rect2(p+offset-Vector2(64,11),Vector2(128,22)),Color.BLACK)
		draw_rect(Rect2(p+offset-Vector2(64,11),Vector2(128,22)),rig.ink(strength),false,3,true)
		for side in [-1,1]:
			draw_circle(p+offset+Vector2(side*50,0),5,rig.ink(strength))
	for j in 14:
		var y := 1630-j*49
		var t := clock-remap(y,1658,900,times[0],times[2])
		if t>0 and t<0.76:
			var q := Vector2(1173,y+18*smoothstep(0,0.21,t))
			draw_line(q,q+Vector2(33,-8),rig.ink(0.53*(1-smoothstep(0,0.76,t))),3,true)

func _draw() -> void:
	if not active:
		return
	for i in route.size():
		var age: float = clock-times[i]
		var a: Vector2 = route[i]
		if age<0 or age>1.94:
			continue
		if i+1<route.size():
			var b: Vector2 = route[i+1]
			var normal := a.direction_to(b).orthogonal()
			var span: float = times[i+1]-times[i]
			for j in 30:
				var t := age-span*j/30
				if t<0:
					break
				var alpha := 0.22*(1-smoothstep(0.24,1.0,t))+0.58*(1-smoothstep(0,0.23,t))
				var u := a.lerp(b,j/30.0)
				var v := a.lerp(b,(j+1)/30.0)
				if rig.art.moving_side<0 and i<2:
					for s in [-1,1]:
						draw_line(u+normal*s*39,v+normal*s*39,rig.ink(alpha),5,true)
						draw_line(u+normal*s*51,v+normal*s*51,rig.ink(alpha*0.49),3,true)
				else:
					draw_line(u,v,rig.ink(alpha),5,true)
					draw_line(u+normal*9,v+normal*9,rig.ink(alpha*0.48),2,true)
		if rig.art.moving_side<0 and i<2:
			continue
		var tone := 0.68*(1-smoothstep(0.14,0.86,age))
		draw_arc(a,25,0,TAU,28,rig.ink(tone),4,true)
		for k in 3:
			var arm := Vector2.from_angle(k*PI/3+smoothstep(0,0.53,age)*2.6)*22
			draw_line(a-arm,a+arm,rig.ink(tone*0.64),3,true)
	if rig.art.moving_side<0:
		draw_guide()
	if clock>=times.back():
		draw_latch(self,rig.art.moving_side,withdrawal(),1-smoothstep(SNAP,SNAP+0.37,clock))

func withdrawal() -> float:
	return smoothstep(PULL,SNAP-0.08,clock)

# The two rods run from the right-hand bearings to separate keepers on the seal.
# A probe only rattles the pin. The remote drive pulls it clear of the keeper.
func draw_latch(canvas: Node2D,side: int,pull: float,alpha: float) -> void:
	if alpha<=0:
		return
	var anchor: Vector2 = HIGH.back() if side>0 else LOW.back()
	var hub: Vector2 = rig.boss.position
	var length := hub.distance_to(anchor)
	canvas.draw_set_transform(hub,hub.angle_to_point(anchor))
	var steel := Color(0.88,0.88,0.88,alpha)
	var shadow := Color(0.015,0.015,0.015,alpha)
	var shift := pull*74.0
	var tip := Vector2(59+shift,0)
	var eye := Vector2(143+shift,0)
	var end := Vector2(length-24,0)
	canvas.draw_line(eye,end,shadow,12,true)
	canvas.draw_line(eye,end,Color(0.57,0.57,0.57,alpha),4,true)
	canvas.draw_line(tip,eye,shadow,22,true)
	canvas.draw_line(tip,eye,steel,12,true)
	canvas.draw_circle(eye,14,shadow)
	canvas.draw_arc(eye,12,0,TAU,22,steel,4,true)
	for x in [83,112]:
		var collar := Rect2(x-7,-20,14,40)
		canvas.draw_rect(collar,shadow)
		canvas.draw_rect(collar,steel,false,3,true)
	canvas.draw_set_transform(Vector2.ZERO)
