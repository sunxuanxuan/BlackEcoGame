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
	for s in [-1,1]:
		var x: float = base.x+s*144
		beam(Vector2(x,-85),Vector2(x,1930),9,0.16)
		draw_line(Vector2(base.x+s*54,52),base+Vector2(s*54,-213),tone(0.41),4,true)
		beam(base+Vector2(s*54,-213),base+Vector2(s*130,0),10,0.35)
		beam(base+Vector2(s*144,0),base+Vector2(s*144,-72),14,0.54)
	beam(Vector2(4360,56),Vector2(4900,56),26,0.48)
	beam(base+Vector2(-70,-213),base+Vector2(70,-213),16,0.58)
	beam(Vector2(4640,63),Vector2(4748,217),14,0.37)
	drum(Vector2(4590,55),base.y,54)
	decking(base-Vector2(151,0),base+Vector2(151,0),0.78)
	lever(rig.BRAKE,rig.armed)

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
	# The counterweight pulls on the chain entering the door's left pier.
	var drop := smoothstep(0.12,0.9,rig.release*rig.release)*401
	var weight: Vector2 = rig.weight_center()
	var crown := Vector2(696,1210)
	beam(Vector2(618,1155),Vector2(618,1930),16,0.25)
	beam(Vector2(607,1194),Vector2(833,1194),18,0.34)
	beam(Vector2(624,1288),Vector2(718,1194),13,0.29)
	draw_line(Vector2(833,1090),Vector2(833,1210),tone(0.47),6,true)
	draw_line(Vector2(833,1210),crown,tone(0.42),6,true)
	drum(Vector2(833,1210),-drop,25)
	draw_line(crown,weight,tone(0.6),6,true)
	drum(crown,drop,35)
	beam(Vector2(735,1677),Vector2(735,1470+drop*0.04),10,0.4)
	lever(rig.CATCH,rig.release>0.01)
	for i in 4:
		var p := weight+Vector2(0,i*29-49)
		beam(p-Vector2(57,0),p+Vector2(57,0),28,0.55)
		for s in [-1,1]:
			fastener(p+Vector2(s*42,0),5)
	draw_rect(Rect2(weight-Vector2(10,69),Vector2(20,126)),tone(0.27))
	if rig.release<0.1:
		beam(Vector2(624,1452),Vector2(747,1452),15,0.48)
	beam(Vector2(920,1565),Vector2(835,1612),7,0.28)
	beam(Vector2(920,1565),Vector2(997,1556),7,0.29)
	fastener(Vector2(997,1556),8)

func _draw() -> void:
	if rig==null or rig.mine==null:
		return
	if rig.mine.camera.position.x>5500:
		rig.lamps.draw_holders(self)
		return
	walkways()
	if rig.in_frame(rig.CARRIER):
		suspension()
	if rig.in_frame(rig.CATCH):
		hoist()
		cage(rig.lift.position+Vector2(152,0),0.61,1.0 if rig.riding and rig.upwards else 0.0)
	if rig.in_frame(Vector2(3890,1470)):
		chain(Vector2(3860,1533),Vector2(3847,1661),0.28)
	rig.lamps.draw_holders(self)
