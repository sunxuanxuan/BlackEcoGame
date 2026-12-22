extends "res://machinery.gd"

# Timber, steel and moving rigging sit in front of the much older masonry.
var rig

func _ready() -> void:
	z_index = -2
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://sealed_works.gdshader")
	material = shade

func tone(a: float) -> Color:
	return Color(1,1,1,a)

func beam(a: Vector2,b: Vector2,w: float,light: float) -> void:
	var n := a.direction_to(b).orthogonal()*w/2
	draw_colored_polygon([a-n,a+n,b+n,b-n],Color.BLACK)
	draw_line(a+n,b+n,tone(light),2.6,true)
	draw_line(a-n,b-n,tone(light*0.48),2,true)

func fastener(p: Vector2,r: float) -> void:
	draw_circle(p,r,Color.BLACK)
	draw_arc(p,r,0,TAU,18,tone(0.46),2,true)
	draw_circle(p,r*0.45,tone(0.38))

func decking(a: Vector2,b: Vector2,level: float) -> void:
	var n := ceili(a.distance_to(b)/57)
	beam(a+Vector2.DOWN*13,b+Vector2.DOWN*13,21,level)
	for i in n:
		var p := a.lerp(b,i/float(n))
		var q := a.lerp(b,(i+1.0)/n)
		draw_line(p,q-Vector2(3,0),tone(level),4,true)
		draw_line(p,p+Vector2(4,18),tone(level*0.58),2,true)
		if i%3==0:
			fastener(p+Vector2(12,12),3.3)

func girder(a: Vector2,b: Vector2,level := 0.52) -> void:
	var n := ceili(a.distance_to(b)/106)
	beam(a+Vector2.DOWN*69,b+Vector2.DOWN*69,11,level*0.55)
	for i in n:
		var p := a.lerp(b,i/float(n))
		var q := a.lerp(b,(i+1.0)/n)
		beam(p+Vector2.DOWN*(69 if i%2==0 else 15),q+Vector2.DOWN*(15 if i%2==0 else 69),10,level*0.59)
	decking(a,b,level)

func walkways() -> void:
	if rig.in_frame(rig.WELL):
		girder(Vector2(2317,1660),Vector2(3023,1660))
		for x in [2320,3020]:
			beam(Vector2(x,1510),Vector2(x,1660),13,0.32)
		for i in 28:
			var u := i/28.0
			var v := (i+1)/28.0
			draw_line(Vector2(2320+700*u,1522+sin(u*PI)*86),
				Vector2(2320+700*v,1522+sin(v*PI)*86),tone(0.27),3,true)
	for i in rig.STEPS.size():
		var s: Vector3 = rig.STEPS[i]
		var a := Vector2(s.x,s.y)
		var b := Vector2(s.z,s.y)
		if i==3:
			girder(a,b)
			for x in [2440,2960,3520,4035,4390]:
				beam(Vector2(x,-235),Vector2(x,s.y),7,0.19)
				beam(Vector2(x-5,s.y-74),Vector2(x-5,s.y+55),15,0.38)
				fastener(Vector2(x-5,s.y+12),6)
		else:
			var post := a+Vector2(144,0)
			var depth := 900+clampf((post.x-1870)*100/380,0,100)
			beam(post,Vector2(post.x,depth),15,0.21)
			beam(post+Vector2.DOWN*92,a+Vector2(27,17),11,0.3)
			decking(a,b,0.57)
	for i in rig.LEDGES.size():
		var s: Vector3 = rig.LEDGES[i]
		var a := Vector2(s.x,s.y)
		var b := Vector2(s.z,s.y)
		var x := a.x+38
		var level := 0.5
		if i==2:
			# A broken span. A real impact traces the third landing even
			# while the torch is too far away to pick out the wood grain.
			level = maxf(0.16+0.36*smoothstep(3900,4190,rig.miner.position.x),rig.segment_echo(a,b))
		beam(Vector2(x,456),Vector2(x,1930),18,0.2)
		beam(a+Vector2(38,179),a+Vector2(175,60),13,level*0.62)
		beam(a+Vector2(38,-155),a+Vector2(164,0),11,level*0.55)
		girder(a,b,level)
		fastener(a+Vector2(38,18),7)
		if i==1:
			for k in 4:
				var tip := b+Vector2(16+9*sin(7*k),16+k*21)
				beam(b+Vector2(-29,6+14*k),tip,6,0.34)
		for k in 6:
			var p := b-Vector2(14+k*29,0)
			draw_line(p,p+Vector2(3,20),tone(level*0.5),4,true)

func lever(p: Vector2,tipped: bool) -> void:
	var axle := p+Vector2(-80,52)
	var tip := p+Vector2(0,98) if tipped else p
	beam(axle,tip,18,0.52)
	var t := maxf(rig.glow(tip),rig.light(tip)*0.55)
	var grip := axle.direction_to(tip).orthogonal()
	beam(tip-grip*34,tip+grip*34,21,0.66+t*0.31)
	for s in [-1,1]:
		var end: Vector2 = tip+grip*s*30
		var cross := grip.orthogonal()*14
		beam(end-cross,end+cross,8,0.56+t*0.36)
	fastener(tip,6)
	fastener(axle,15)

func drum(p: Vector2,travel: float,r: float) -> void:
	draw_circle(p,r+4,Color.BLACK)
	draw_arc(p,r,0,TAU,36,tone(0.49),4,true)
	draw_arc(p,r-7,0,TAU,36,tone(0.28),3,true)
	for i in 4:
		var d := Vector2.from_angle(i*PI/4+travel/r)*(r-6)
		draw_line(p-d,p+d,tone(0.32),4,true)
	fastener(p,9)

func suspension() -> void:
	var base: Vector2 = rig.carrier.position+Vector2(151,0)
	var bend: Vector2 = rig.trolley_at(0.32)-Vector2(0,240)
	var end: Vector2 = rig.LANDING-Vector2(0,240)
	var wheel_pos := base-Vector2(0,240)
	var drive: Vector2 = rig.DRIVE
	var dog: Vector2 = rig.driven_center()
	var angle: float = rig.drive_angle()
	# The two wheels meet when the fork slides its pinion along the shaft.
	beam(Vector2(3820,147),drive,19,0.31)
	beam(rig.FORK+Vector2(-80,52),dog,14,0.45)
	lever(rig.FORK,rig.mesh>0)
	beam(drive,Vector2(4590,55),14,0.37)
	gear(drive,40,angle,0.58)
	gear(dog,38,-angle*rig.mesh,0.58)
	# The hauling cable returns over the stair to the high anchor.
	var route: Array = rig.link.HIGH
	draw_line(route[1],dog,tone(0.4),4,true)
	for i in range(1,route.size()):
		draw_line(route[i-1],route[i],tone(0.4),4,true)
		drum(route[i],-angle*39,23)
	# Short vertical guides let the trolley clear the last plank.
	beam(Vector2(4590,55),bend,15,0.34)
	beam(bend,end,15,0.42)
	for at in [bend,end]:
		beam(at,at+Vector2(0,-76),11,0.32)
		fastener(at,12)
	draw_line(Vector2(4590,55),Vector2(4590,wheel_pos.y),tone(0.51),5,true)
	beam(Vector2(4360,56),Vector2(4900,56),26,0.48)
	beam(Vector2(4640,63),rig.BRAKE+Vector2(-80,52),14,0.37)
	drum(Vector2(4590,55),angle*54,54)
	lever(rig.BRAKE,(rig.riding and not rig.upwards) or rig.upper_free or rig.elapsed-rig.slip_at<0.23)
	for s in [-1,1]:
		beam(wheel_pos,base+Vector2(s*54,-213),9,0.46)
		beam(base+Vector2(s*54,-213),base+Vector2(s*130,0),10,0.35)
		beam(base+Vector2(s*144,0),base+Vector2(s*144,-72),14,0.54)
	drum(wheel_pos,base.y-base.x,23)
	beam(base+Vector2(-70,-213),base+Vector2(70,-213),16,0.58)
	decking(base-Vector2(151,0),base+Vector2(151,0),0.78)

func hoist() -> void:
	var base: Vector2 = rig.lift.position+Vector2(152,0)
	for s in [-1,1]:
		var x: float = base.x+151*s
		beam(Vector2(x,432),Vector2(x,1930),13,0.19)
		draw_line(Vector2(base.x+s*26,461),base+Vector2(s*8,-268),tone(0.36),4,true)
	beam(Vector2(258,449),Vector2(630,449),22,0.31)
	drum(Vector2(433,461),base.y,34)
	for i in 15:
		var a := Vector2(269+i*21,900)
		draw_line(a,a+Vector2(18,0),tone(0.46),3,true)
		draw_line(a,a+Vector2(16,16),tone(0.29),3,true)
	draw_line(Vector2(269,916),Vector2(585,916),tone(0.31),3,true)
	# The broken gate chain hangs into the return shaft beside the cage.
	var loose := smoothstep(0.68,1,rig.release)
	chain(Vector2(837,1090),Vector2(837-132*loose,1375+269*loose),0.47,loose*16)
	drum(Vector2(833,1160),loose*210,33)

func counterweight() -> void:
	var w: Vector2 = rig.weight_center()
	var drop: float = w.y-1235
	var crown: Vector2 = rig.CABLE[0]
	beam(Vector2(2375,1103),Vector2(2549,1103),17,0.38)
	for side in [-1,1]:
		beam(crown+Vector2(side*46,-51),crown,11,0.47)
		draw_line(crown+Vector2(side*25,0),w+Vector2(side*25,-46),tone(0.53),5,true)
	beam(Vector2(2508,1090),Vector2(2508,1390),12,0.27)
	drum(crown,drop,28)
	for i in 4:
		var p := w+Vector2(0,i*30-45)
		beam(p-Vector2(61,0),p+Vector2(61,0),28,0.64)
	for side in [-1,1]:
		beam(w+Vector2(side*42,-64),w+Vector2(side*42,64),12,0.55)
		for y in [-46,46]:
			fastener(w+Vector2(side*42,y),5)
	if rig.trip_known or rig.load_drop>0:
		var axle: Vector2 = rig.TRIP+Vector2(-80,52)
		var latch := Vector2(-92,85).rotated(1.24*smoothstep(0,0.14,rig.load_drop))
		beam(axle,axle+latch,13,0.52)
		beam(axle+latch,axle+latch+Vector2(86,0).rotated(1.24*smoothstep(0,0.14,rig.load_drop)),15,0.67)
		lever(rig.TRIP,rig.load_drop>0)
	for i in rig.CABLE.size()-1:
		var a: Vector2 = rig.CABLE[i]
		var b: Vector2 = rig.CABLE[i+1]
		draw_line(a,b,tone(0.42),5,true)
		draw_line(a+Vector2.DOWN*8,b+Vector2.DOWN*8,tone(0.24),2,true)
	for i in range(1,rig.CABLE.size()):
		var p: Vector2 = rig.CABLE[i]
		beam(p-Vector2(32,57),p,13,0.27)
		drum(p,drop*0.32,26)

func altar_lock() -> void:
	var pivot: Vector2 = rig.PIVOT
	var bottom: float = rig.bolt_bottom()
	var angle: float = rig.lever_angle()
	var tip := pivot+Vector2(200,0).rotated(angle)
	var heel := pivot-Vector2(200,0).rotated(angle)
	var disengage := smoothstep(0.02,0.29,rig.release)
	beam(Vector2(1070,1340),Vector2(1070,1698),14,0.32)
	beam(Vector2(1330,1340),Vector2(1330,1698),14,0.32)
	for x in [1155,1245]:
		beam(Vector2(x,1080),Vector2(x,1658),12,0.38)
	# The ram disappears into a socket behind the altar as it falls.
	var foot := minf(bottom,1658)
	beam(Vector2(1200,1050),Vector2(1200,foot),76,0.61)
	for i in 12:
		var y := bottom-27-i*49
		if y>1100 and y<foot:
			draw_line(Vector2(1173,y),Vector2(1206,y-8),tone(0.22),3,true)
	for y in [1204,1312,bottom-12,bottom-86,1654]:
		if y>1658:
			continue
		beam(Vector2(1136,y),Vector2(1264,y),22,0.59)
		for side in [-1,1]:
			fastener(Vector2(1200+side*50,y),6)
	# Short fork withdraws as the pawl releases the toothed hub.
	beam(heel.lerp(pivot,disengage*0.44),tip,25,0.62)
	draw_line(rig.CABLE[-1],tip,tone(0.46),5,true)
	fastener(tip,11)
	beam(Vector2(738,1677),Vector2(944,1510),14,0.37)
	draw_line(Vector2(944,1510),pivot+Vector2(-22,24),tone(0.5),6,true)
	drum(Vector2(944,1510),angle*35,24)
	gear(pivot,39,angle,0.62)
	lever(rig.CATCH,rig.release>0)
	for side in [-1,1]:
		var mount: Vector2 = rig.PIN+Vector2(side*76,0)
		beam(mount+Vector2(-18,27),mount+Vector2(18,27),14,0.55)
		fastener(mount,24)
	var pin: Vector2 = rig.pin_center(rig.ejection)
	var roll := smoothstep(0.16,0.48,rig.ejection)
	var axis := Vector2.from_angle(roll*0.72)
	var radius := lerpf(103,8,roll)
	beam(pin-axis*radius,pin+axis*radius,29,0.78)
	var cap := pin+axis*(radius-6)
	fastener(cap,19)
	var notch := Vector2.from_angle(rig.ejection*18+0.7)*14
	draw_line(cap-notch,cap+notch,tone(0.64),4,true)

func _draw() -> void:
	if rig==null or rig.mine==null:
		return
	if rig.mine.camera.position.x>5500:
		rig.lamps.draw_holders(self)
		return
	walkways()
	if rig.in_frame(rig.WELL) or rig.in_frame(rig.ALTAR):
		counterweight()
		altar_lock()
	suspension()
	if rig.in_frame(rig.CATCH):
		hoist()
		cage(rig.lift.position+Vector2(152,0),0.61,1.0 if rig.riding and rig.upwards else 0.0)
	if rig.in_frame(Vector2(3890,1470)):
		chain(Vector2(3860,1533),Vector2(3847,1661),0.28)
	rig.lamps.draw_holders(self)
