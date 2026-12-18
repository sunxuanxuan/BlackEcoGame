extends "res://machinery.gd"

# A separate playable proving ground below the second chapter.
const bounds := Vector2(21900,30800)
const exit_point := Vector2(30600,430)
const hearths := [Vector2(23300,730),Vector2(24900,730),Vector2(26090,730),
	Vector2(27550,430),Vector2(28600,430),Vector2(30120,430)]
const fires := [false,false,false,false,true,false]
var drafts := [Vector2(28150,28600)]
var posts := [Vector2(22200,1050),Vector2(23200,730),Vector2(23650,730),Vector2(24800,730),
	Vector2(25700,730),Vector2(26120,730),Vector2(27430,430),Vector2(28420,430),Vector2(30300,430)]
var cables := [[Vector2(23200,318),Vector2(23650,345)],[Vector2(25700,359),Vector2(26120,303)]]

enum Device { LIFT, ORE, DRAIN, RAFT, FILL, VENT, FAN, WINCH, SEAM }
const PINS := [Vector2(22865,803),Vector2(23814,499),Vector2(25342,582),
	Vector2(26537,690),Vector2(27174,510),Vector2(27963,210),Vector2(28960,302),
	Vector2(29300,-239),Vector2(29987,337)]
const BASIN := Rect2(25400,446,537,285)
const CURRENT := Rect2(26300,730,900,310)
const CHIMNEY := Rect2(29080,-315,440,765)
var platforms: Array[StaticBody2D] = []
var causeway: StaticBody2D
var sluice: StaticBody2D
var shutter: StaticBody2D
var shell: StaticBody2D
var progress := PackedFloat32Array()
var resonance := PackedFloat32Array()
var aftershock := -1.0
var old_chain := 0.0

func build(world) -> void:
	world.checkpoint = Vector2(22000,1045)
	world.floor_section([Vector2(21700,1050),Vector2(22960,1050),Vector2(22960,730),
		Vector2(24120,730)])
	world.floor_section([Vector2(24660,730),Vector2(26300,730)])
	world.floor_section([Vector2(27200,430),Vector2(31000,430)])
	world.rock([Vector2(21700,1680),Vector2(31000,1680),Vector2(31000,2110),Vector2(21700,2110)]).add_to_group("shaft_bed")
	var roof := [Vector2(21700,-770),Vector2(31000,-770),Vector2(31000,-73),Vector2(30170,-46),
		Vector2(29700,-72),Vector2(29540,-335),Vector2(29090,-372),Vector2(28720,-95),
		Vector2(28120,-72),Vector2(27500,-138),Vector2(27090,-30),Vector2(26500,154),
		Vector2(25400,111),Vector2(24650,220),Vector2(23970,130),Vector2(23200,203),
		Vector2(22600,214),Vector2(21700,421)]
	world.rock(roof)
	world.dress(roof.slice(2),true)
	slab(Vector2(21810,420),Vector2(21810,1050),40)
	slab(Vector2(30800,-100),Vector2(30800,430),32)
	platforms.append(slab(Vector2(22600,1050),Vector2(22960,1050),28))
	platforms.append(slab(Vector2(26296,730),Vector2(26620,730),24))
	causeway = slab(Vector2(24112,730),Vector2(24668,730),100)
	sluice = slab(Vector2(25400,131),Vector2(25400,731),36)
	shutter = slab(Vector2(29598,-315),Vector2(29598,430),41)
	shell = slab(Vector2(30030,-75),Vector2(30030,430),44)
	progress.resize(PINS.size())
	resonance.resize(PINS.size())

func _ready() -> void:
	z_index = -1

func restore(at: Vector2) -> void:
	progress.fill(-1)
	resonance.fill(0)
	signals_in_air.clear()
	aftershock = -1
	for i in PINS.size():
		if at.x>PINS[i].x:
			progress[i] = 1
	old_chain = progress[Device.ORE]
	platforms[0].position = Vector2(22600,1050-320*u(Device.LIFT))
	platforms[1].position = Vector2(26296+584*u(Device.RAFT),730-300*u(Device.FILL))
	sync_barriers()

func sync_barriers() -> void:
	causeway.collision_layer = 1 if done(Device.ORE) else 0
	sluice.collision_layer = 0 if done(Device.DRAIN) else 1
	shutter.collision_layer = 0 if done(Device.WINCH) else 1
	shell.collision_layer = 0 if done(Device.SEAM) else 1
	drafts[0] = Vector2(40000,40000) if done(Device.VENT) else Vector2(28150,28600)

func done(i: int) -> bool:
	return progress[i]>=1

func u(i: int) -> float:
	return smoothstep(0,1,progress[i])

func stone_force(p: Vector2) -> Vector2:
	if done(Device.FAN) and CHIMNEY.has_point(p):
		return Vector2(0,-2320)
	return Vector2.ZERO

func listen(wave: Dictionary) -> void:
	for i in PINS.size():
		if progress[i]<0 and i!=Device.SEAM:
			listen_at(wave,PINS[i],func(): resonance[i] = maxf(resonance[i],1.8))
	if progress[Device.ORE]<0:
		var brace := Geometry2D.get_closest_point_to_segment(wave.p,Vector2(24136,390),Vector2(24102,730))
		listen_at(wave,brace,func(): resonance[Device.ORE] = maxf(resonance[Device.ORE],2.1))
	if progress[Device.WINCH]<0:
		var grate := Geometry2D.get_closest_point_to_segment(wave.p,Vector2(29114,426),Vector2(29520,426))
		listen_at(wave,grate,func(): resonance[Device.WINCH] = maxf(resonance[Device.WINCH],2.2))

func contact(a: Vector2,b: Vector2,hit: Dictionary) -> bool:
	for i in PINS.size():
		if progress[i]>=0 or not near_segment(PINS[i],a,b,64 if i!=Device.WINCH else 91):
			continue
		if i==Device.WINCH and not done(Device.FAN):
			continue
		if i==Device.SEAM and resonance[i]<=0:
			reveal_void(b)
			return true
		progress[i] = 0
		resonance[i] = 2.2
		flash(PINS[i],GRIT if i in [Device.FILL,Device.SEAM] else BREAK,0.86,1.1,18)
		if i in [Device.FAN,Device.VENT]:
			toss.sound(mine.workings.WIND,PINS[i],-14,1.2)
		return true
	var body = hit.get("collider")
	if body==shell:
		reveal_void(b+hit.normal*1.5)
		return true
	if body==shutter or body==sluice:
		resonance[Device.WINCH if body==shutter else Device.DRAIN] = 2.0
		flash(b+hit.normal*1.5,IRON,0.94)
		return true
	if body in platforms:
		resonance[Device.LIFT if body==platforms[0] else Device.RAFT] = 1.95
		flash(b+hit.normal*1.5,WOOD,0.79,0.9,6)
		return true
	if body==causeway:
		flash(b+hit.normal*1.5,GRIT,0.76,1.15,9)
		return true
	var depth := 730-300*u(Device.FILL)
	if (b.x>26300 and b.x<27200 and b.y>=depth) or (not done(Device.DRAIN) and b.x>=25400 and b.x<=BASIN.end.x and b.y>=446+285*u(Device.DRAIN)):
		flash(b,WATER,0.84,0.95,5)
		return true
	return false

func reveal_void(p: Vector2) -> void:
	resonance[Device.SEAM] = 3.6
	flash(p,DEEP,0.96,0.84)
	aftershock = 0.32

func aboard(platform: StaticBody2D) -> bool:
	var delta: Vector2 = miner.position-platform.position
	return absf(delta.y)<6 and delta.x>8 and delta.x<(354 if platform==platforms[0] else 318) and miner.is_on_floor()

func transport(platform: StaticBody2D,pos: Vector2) -> void:
	if platform.position==pos:
		return
	if aboard(platform):
		miner.position += pos-platform.position
	platform.position = pos

func advance(dt: float) -> void:
	super.advance(dt)
	rise = 104*smoothstep(22000,22500,miner.position.x)*(1-u(Device.LIFT))
	rise += 195*smoothstep(28700,29090,miner.position.x)*(1-smoothstep(29480,29700,miner.position.x))
	if aftershock>0:
		aftershock -= dt
		if aftershock<=0:
			flash(Vector2(30100,310),DEEP,0.7,0.63)
	for i in PINS.size():
		resonance[i] = maxf(0,resonance[i]-dt)
		if progress[i]<0 or done(i):
			continue
		# An early release arms the ride. It never leaves without its passenger.
		if progress[i]==0:
			if i==Device.LIFT and not aboard(platforms[0]):
				continue
			if i==Device.RAFT and not aboard(platforms[1]):
				continue
			if i==Device.FILL and (not done(Device.RAFT) or not aboard(platforms[1])):
				continue
			if i in [Device.LIFT,Device.WINCH,Device.DRAIN]:
				flash(PINS[i],PULLEY,0.8,0.74)
		var duration: float = [2.25,3.35,1.8,3.55,2.05,0.6,0.6,1.2,0.8][i]
		progress[i] = minf(1,progress[i]+dt/duration)
		if done(i):
			sync_barriers()
			flash(PINS[i],WATER if i in [Device.RAFT,Device.FILL,Device.DRAIN] else IRON,0.84,0.74)
	var chain := progress[Device.ORE]
	if chain>0:
		for beat in [0.13,0.25,0.39,0.54,0.71,0.87]:
			if old_chain<beat and chain>=beat:
				if beat<0.39:
					flash(boulder(),GRIT,0.54,0.75,6)
				elif beat==0.39:
					flash(Vector2(24130,558),BREAK,1.13,0.84,22)
				elif beat==0.54:
					flash(Vector2(24267,452),IRON,1.05,0.55)
				else:
					flash(Vector2(24390,700),GRIT,1.0,0.61,27)
		old_chain = chain
	transport(platforms[0],Vector2(22600,1050-320*u(Device.LIFT)))
	transport(platforms[1],Vector2(26296+584*u(Device.RAFT),730-300*u(Device.FILL)))
	if platforms[0].position.y<915 and miner.position.y>platforms[0].position.y+120 and miner.position.x<22960:
		mine.reset()
		return
	if miner.position.x>26308 and miner.position.x<27195 and miner.position.y>775-300*u(Device.FILL):
		mine.reset()

func boulder() -> Vector2:
	var f := clampf(progress[Device.ORE]/0.39,0,1)
	return Vector2(23751,443).lerp(Vector2(24128,553),f*f)

func strength(i: int) -> float:
	return maxf(patina(PINS[i]),smoothstep(0,1,resonance[i]))

func _draw() -> void:
	if visible_at(platforms[0].position):
		draw_hoist()
	if visible_at(Vector2(24150,730)):
		draw_ore()
	if visible_at(Vector2(25480,730)):
		draw_drain()
	if visible_at(platforms[1].position) or visible_at(PINS[Device.FILL]):
		draw_river()
	if visible_at(PINS[Device.VENT]):
		draw_vent()
	if visible_at(PINS[Device.WINCH]):
		draw_fan()
	if visible_at(PINS[Device.SEAM]):
		draw_wall()
	for i in PINS.size():
		if visible_at(PINS[i]) and progress[i]<0 and (i!=Device.SEAM or resonance[i]>0):
			hint(PINS[i],strength(i))
	draw_signals()

func draw_hoist() -> void:
	var p := platforms[0].position
	var a := maxf(strength(Device.LIFT),maxf(patina(p+Vector2(100,0)),patina(p+Vector2(265,0))))
	if progress[Device.LIFT]>0 and not done(Device.LIFT):
		a = maxf(a,0.88*(1-smoothstep(0.7,1.0,u(Device.LIFT))))
	var y := 797+320*u(Device.LIFT)
	var angle := u(Device.LIFT)*9
	for x in [22772,22903]:
		wheel(Vector2(x,450),37,angle,a)
	draw_line(Vector2(22772,413),Vector2(22903,413),ink(a),3,true)
	draw_line(Vector2(22735,450),Vector2(22735,p.y),ink(a*0.66),3,true)
	draw_line(Vector2(22940,450),Vector2(22940,y-95),ink(a*0.66),4,true)
	draw_rect(Rect2(22876,y-102,84,102),ink(a*0.23))
	draw_rect(Rect2(22876,y-102,84,102),ink(a),false,3,true)
	for j in 12:
		draw_circle(Vector2(22887+j%4*20,y-13-floorf(j/4.0)*25),9,ink(0.52*a))
	draw_line(p,p+Vector2(360,0),ink(a),6,true)
	for j in 12:
		draw_rect(Rect2(p+Vector2(30*j,5),Vector2(27,17)),ink(a*0.6))

func draw_ore() -> void:
	var f := progress[Device.ORE]
	var a := maxf(strength(Device.ORE),1-smoothstep(0.55,1.0,f) if f>=0 else 0.0)
	var q := boulder()
	draw_line(Vector2(23650,465),Vector2(24150,610),ink(a*0.64),8,true)
	if f<0.39:
		draw_circle(q,49,Color.BLACK)
		draw_arc(q,49,0,TAU,21,ink(a),3,true)
		draw_arc(q,35,q.x/40,q.x/40+2.9,9,ink(a*0.6),5,true)
		draw_line(Vector2(24136,390),Vector2(24102,730),ink(a*0.73),12,true)
	draw_set_transform(Vector2(24270,440),1.76*smoothstep(0.39,0.64,f))
	draw_polyline([Vector2(-141,-67),Vector2(-99,63),Vector2(93,63),Vector2(137,-68)],ink(a),8,true)
	for i in 20:
		var stone := Vector2(-88+19*(i%10),34-35*floorf(i/10.0))
		var fall := smoothstep(0.52+i*0.009,0.91+i*0.004,f)
		if fall<1:
			draw_circle(stone+Vector2(272*fall,6*sin(i*fall)),10,ink(a*0.47))
	draw_set_transform(Vector2.ZERO)
	wheel(Vector2(24270,440),27,6*f,a)
	if f>0.58:
		for i in 29:
			var x := 24118+i*19.45
			var p := Vector2(x,730+242*(1-smoothstep(0.59,1,f)))
			var bright := maxf(patina(p),1-smoothstep(0,1,absf(f-0.82)*6))
			if done(Device.ORE):
				bright = patina(p)
			draw_arc(p+Vector2(0,15),15,-PI,0,7,ink(bright),2,true)
			draw_line(p,p+Vector2(20,1),ink(bright*0.85),2,true)

func waterline(from: float,to: float,y: float,a: float) -> void:
	for j in 3:
		var last := Vector2(from,y+j*13)
		for i in range(1,61):
			var x := lerpf(from,to,i/60.0)
			var point := Vector2(x,y+j*13+sin(i*0.6-elapsed*3+j)*3+1.7*sin(i*0.88+elapsed*5))
			var value := maxf(a,patina(point))*(0.55-j*0.18)
			draw_line(last,point,ink(value),2,true)
			last = point

func draw_drain() -> void:
	var a := maxf(strength(Device.DRAIN),patina(Vector2(25390,615)))
	var g := u(Device.DRAIN)
	if g<1:
		waterline(25400,BASIN.end.x,446+285*g,maxf(a,0.25))
		var bottom := 730-g*602
		for i in 3:
			draw_line(Vector2(25371+i*13,130),Vector2(25371+i*13,bottom),ink(a*0.74),7,true)
		for j in 9:
			var y := bottom-j*68
			if y>130:
				draw_line(Vector2(25360,y),Vector2(25407,y),ink(a),5,true)
		wheel(Vector2(25383,bottom-147),31,7*g,a)

func draw_river() -> void:
	var p := platforms[1].position
	var a := maxf(strength(Device.RAFT),patina(p+Vector2(143,0)))
	for i in [Device.RAFT,Device.FILL]:
		if progress[i]>0 and not done(i):
			a = maxf(a,0.87*(1-smoothstep(0.68,1.0,u(i))))
	waterline(CURRENT.position.x,CURRENT.end.x,p.y+5,maxf(a*0.85,0.27))
	for i in 13:
		draw_circle(p+Vector2(12+25*i,9),12,Color.BLACK)
		draw_arc(p+Vector2(12+25*i,9),11,0,TAU,12,ink(a),2,true)
	draw_line(p,p+Vector2(324,0),ink(a),3,true)
	if progress[Device.RAFT]<0:
		draw_line(p+Vector2(234,0),PINS[Device.RAFT],ink(a),5,true)
	if progress[Device.FILL]<0:
		for j in 4:
			var pos: Vector2 = PINS[Device.FILL]+Vector2(j*4,28*j-51)
			draw_arc(pos,22,-2.7,2.2,7,ink(strength(Device.FILL)),3,true)
	elif not done(Device.FILL):
		for j in 22:
			var t := fposmod(j*0.113+elapsed*1.7,1.0)
			draw_circle(PINS[Device.FILL]+Vector2(-165*t,239*t*t-56*t+j),2.5,ink(1-t))

func breeze(x: float,y: float,h: float,direction: int,a: float) -> void:
	for i in 29:
		var u := fposmod(elapsed*0.78+i*0.073,1.0)
		var p := Vector2(x+117*sin(i*8.3)+13*cos(u*5+i),y+direction*h*u)
		draw_line(p,p+Vector2(3*sin(i+u*7),direction*(13+10*sin(i))),ink(sin(PI*u)*a*0.63),1.6,true)

func draw_vent() -> void:
	var a := maxf(strength(Device.VENT),patina(Vector2(28150,310)))
	var g := u(Device.VENT)
	if g<1:
		breeze(28150,18,412,1,maxf(a,0.37))
	draw_line(Vector2(27963,210),Vector2(28020,27),ink(a),4,true)
	draw_set_transform(Vector2(28020,27),1.02*(1-g))
	draw_rect(Rect2(0,0,267,19),ink(0.6*a))
	draw_set_transform(Vector2.ZERO)

func draw_fan() -> void:
	var a := strength(Device.FAN)
	var g := u(Device.FAN)
	if g>0:
		breeze(29300,431,682,-1,0.65*g)
	wheel(Vector2(29014,316),54,elapsed*g*5,a)
	draw_line(PINS[Device.FAN],Vector2(29014,316),ink(a),5,true)
	a = maxf(a,patina(Vector2(29300,430)))
	for j in 8:
		draw_line(Vector2(29114+53*j,429),Vector2(29150+53*j,429),ink(a),6,true)
	if not done(Device.WINCH):
		a = maxf(strength(Device.WINCH),patina(Vector2(29578,304)))
		var y := 430-u(Device.WINCH)*688
		draw_line(PINS[Device.WINCH],Vector2(29565,-239),ink(a),3,true)
		wheel(Vector2(29565,-239),24,0,a)
		draw_rect(Rect2(29560,-240,38,y+240),ink(a*0.4))
		draw_line(Vector2(29560,y),Vector2(29600,y),ink(a),7,true)

func draw_wall() -> void:
	if done(Device.SEAM):
		return
	var a := maxf(strength(Device.SEAM),patina(PINS[Device.SEAM]))
	var x := 29986+u(Device.SEAM)*54
	for i in 18:
		var y := 430-i*26
		draw_line(Vector2(x+sin(i)*8,y),Vector2(x+sin(i+1)*8,y-26),ink(a),3,true)
		if aftershock<=0 and resonance[Device.SEAM]>0:
			draw_line(Vector2(x+85+sin(i)*5,y),Vector2(x+85+sin(i+1)*5,y-26),ink(a*0.56),3,true)

func indicated_key(pointer: Vector2) -> Vector2:
	for i in PINS.size():
		if i!=Device.WINCH and progress[i]<0 and pointer.distance_to(PINS[i])<59 and (light(PINS[i])>0.1 or resonance[i]>0):
			return PINS[i]
	return Vector2.ZERO
