extends Node2D

# Static cut stone, ironwork and reliefs. Keep fine incisions out of the echo layer.
var gate: Vector2
var well: Vector2
var altar: Vector2
var cap: float
const BOSS := Vector2(0,-226)
const BOWL := Vector2(0,-234)
var wicks: Array[Vector2] = []
var rng := RandomNumberGenerator.new()
# Cache the hall on this canvas. Only the moving chains, seal and opening
# need new draw commands during a release. Both layers share the same ink.
var hardware := Node2D.new()
const Batch = preload("res://sealed_batch.gd")
var batch: Batch
var masonry: ArrayMesh
var resting_hardware: ArrayMesh
var upper_loose := false
var lower_loose := false
var moving_side := 0
var fall := 1.0
var freed: bool:
	get:
		return upper_loose and lower_loose

func set_chains(upper: bool,lower: bool) -> void:
	if upper_loose!=upper or lower_loose!=lower:
		upper_loose = upper
		lower_loose = lower
		hardware.queue_redraw()

func compose(g: Vector2,w: Vector2,a: Vector2,r: float) -> void:
	# Composite the relief over the torch, before the structure and stone traces.
	z_index = -2
	gate = g
	well = w
	altar = a
	cap = r
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://sealed_ink.gdshader")
	surface.set_shader_parameter("landmarks",PackedVector2Array([g,w,a]))
	material = surface
	hardware.use_parent_material = true
	hardware.draw.connect(draw_hardware)
	add_child(hardware)

func gray(value: float,alpha := 1.0) -> Color:
	return Color(value/255,value/255,value/255,alpha)

func line(a: Vector2,b: Vector2,value: float,width := 2.0) -> void:
	path([a,b],value,width)

func path(points: PackedVector2Array,value: float,width := 2.0) -> void:
	if batch:
		batch.stroke(points,gray(value),width)
	else:
		hardware.draw_polyline(points,gray(value),width,true)

func stone(points: PackedVector2Array,value: float) -> void:
	if batch:
		batch.polygon(points,gray(value))
	else:
		hardware.draw_colored_polygon(points,gray(value))

func distant(points: PackedVector2Array,value: float) -> void:
	# Green tags stone behind the shaft. Only these faces fade into the haze.
	batch.polygon(points,Color(value/255,1,0))

func arc(p: Vector2,r: float,a: float,b: float,tone: float,width := 2.0) -> void:
	var count := maxi(6,ceili(r*absf(b-a)/8))
	var points := PackedVector2Array()
	for i in count+1:
		points.append(p+Vector2.from_angle(lerpf(a,b,float(i)/count))*r)
	path(points,tone,width)

func disc(p: Vector2,r: float,v: float) -> void:
	if not batch:
		hardware.draw_circle(p,r,gray(v),true,-1,true)
		return
	var points := PackedVector2Array()
	var count := clampi(ceili(r*0.9),10,80)
	for i in count:
		points.append(p+Vector2.from_angle(TAU*i/count)*r)
	stone(points,v)

func block(x: float,y: float,w: float,h: float,tone: float) -> void:
	var k := minf(10,minf(w,h)*0.19)
	var p := Vector2(x,y)
	var rim := PackedVector2Array([p+Vector2(0,k),p+Vector2(k,0),p+Vector2(w-k*2,1),
		p+Vector2(w,k),p+Vector2(w-1,h-k),p+Vector2(w-k,h),p+Vector2(k,h-1),p+Vector2(0,h-k)])
	stone(rim,tone)
	path(rim.slice(0,4),tone*1.44+12,2.7)
	line(rim[4],rim[5],tone*0.55,3)
	for j in int(w/19):
		var q := p+Vector2(rng.randf_range(k,w-k),2)
		line(q,q+Vector2(-k*0.4,rng.randf_range(2,h*0.75)),tone*0.58,1.6)

func _draw() -> void:
	draw_rect(Rect2(-850,-910,9700,3200),Color.RED)
	if not masonry:
		batch = Batch.new()
		build_masonry()
		masonry = batch.bake()
		batch = null
	draw_mesh(masonry,null)

func build_masonry() -> void:
	rng.seed = 44031
	wicks.clear()
	# A distant, ragged colonnade, then the collapsed ribs of the closer vault.
	for i in 39:
		var x := i*133+rng.randf_range(-41,41)
		var h := rng.randf_range(285,725)
		var w := rng.randf_range(42,155)
		distant([Vector2(x,1100),Vector2(x+9,h+88),Vector2(x+0.32*w,h+20),Vector2(x+0.86*w,h),
			Vector2(x+w,h+117),Vector2(x+w+35,1100)],rng.randf_range(12,40))
		line(Vector2(x+9,h+88),Vector2(x+0.32*w,h+20),58,3)
	for x in [350,1940,2120,3245,3430,4900]:
		for side in [-1,1]:
			batch.place(Vector2(x,0),0,Vector2(side,1))
			distant([Vector2(-2,-240),Vector2(380,0),Vector2(259,201),Vector2(217,335),
				Vector2(171,370),Vector2(111,523),Vector2(87,684),Vector2(215,942),
				Vector2(225,1030),Vector2(-2,1030)],9)
			for i in 13:
				var q := Vector2(rng.randf_range(1,211),rng.randf_range(30,270))
				stone([q,q+Vector2(32,-27),q+Vector2(16,rng.randf_range(90,320))],rng.randf_range(6,24))
	batch.place(Vector2.ZERO)
	# A broken second order of pillars below the shaft.
	for i in 20:
		var x := i*242+rng.randf_range(-60,60)
		var y := rng.randf_range(1160,1640)
		var w := rng.randf_range(45,130)
		stone([Vector2(x,1940),Vector2(x+11,y+42),Vector2(x+w*0.7,y),
			Vector2(x+w,y+16),Vector2(x+w+18,1940)],rng.randf_range(7,24))
		line(Vector2(x+11,y+42),Vector2(x+4,y+201),34)
	for i in 5:
		var x := 2410+i*433
		var y := -56+sin(i*3.4)*57
		distant([Vector2(x-44,1060),Vector2(x-35,-224),Vector2(x+37,-255),
			Vector2(x+56,1060)],13)
		block(x-58,y+66,111,25,26)
		chain(Vector2(x+22,y+101),Vector2(x+29,298),16,14)
	batch.place(gate)
	draw_door()
	batch.place(well)
	draw_well()
	batch.place(altar)
	draw_altar()
	draw_inner()
	batch.place(Vector2.ZERO)

func draw_inner() -> void:
	batch.place(Vector2(6310,900))
	for i in 5:
		var r := 94+i*17
		var level := 18+i*8
		arc(Vector2(0,-232),r,PI,TAU,level,7)
		for s in [-1,1]:
			line(Vector2(s*r,-232),Vector2(s*r,0),level,6)
	mark(Vector2(0,-306),32,105)
	for i in 9:
		var x := 507+i*131
		var y := -478+rng.randf_range(-154,186)
		var w := rng.randf_range(53,113)
		stone([Vector2(x,144),Vector2(x-7,y+35),Vector2(x+w*0.23,y-56),
			Vector2(x+w,y-8),Vector2(x+w-4,144)],rng.randf_range(4,26))
		line(Vector2(x-7,y+35),Vector2(x+w*0.23,y-56),56,4)
		for j in 3:
			rune(Vector2(x+w*0.45,y+j*45+31),Vector2.UP,15,50,j+i)
	rubble(200,0,117,95,47)
	rubble(1400,140,164,155,77)

func rubble(x: float,y: float,spread: float,height: float,n: int) -> void:
	for i in n:
		var u := rng.randf_range(-1,1)
		var p := Vector2(x+u*spread,y-height*pow(1-absf(u),2)*(1-i/float(n)))
		var r := rng.randf_range(6,49)*(1-0.81*i/n)
		var edge := PackedVector2Array([p+Vector2(-r,0),p+Vector2(-r*0.5,-0.57*r),p+Vector2(0.37*r,-0.74*r),p+Vector2(r,-0.28*r)])
		stone([edge[0],edge[1],edge[2],edge[3],p+Vector2(0.7*r,r*0.55)],rng.randf_range(4,28))
		path(edge,rng.randf_range(27,76),2.0)

func split(p: Vector2,dir: Vector2,n: int,width: float) -> void:
	for i in n:
		var q := p+dir+dir.orthogonal()*rng.randf_range(-0.95,0.95)
		var w := width*(1.0-i/float(n))
		line(p+Vector2(w,0),q+Vector2(w,0),61,maxf(1,w*0.65))
		line(p,q,2,maxf(1,w*1.75))
		if i%3==1:
			path([q,q+dir.rotated(1.2),q+dir.rotated(0.8)*2.2],4,w*0.58)
		p = q

func bolt(p: Vector2,r: float) -> void:
	disc(p,r,5)
	arc(p,r,3.2,5.8,139,2.6)
	disc(p,r*0.47,62)

func chain(a: Vector2,b: Vector2,sag: float,size: float,glint := 0.0) -> void:
	var count := ceili(a.distance_to(b)/size)
	var p := a
	for i in count:
		var u := (i+1.0)/count
		var q := a.lerp(b,u)+Vector2.DOWN*sag*4*u*(1-u)
		var d := p.direction_to(q)
		if i%2==0:
			var n := d.orthogonal()*size*0.35
			var loop := PackedVector2Array()
			for k in 9:
				loop.append(q+n*cos(k*PI/8)+d*size*0.35*sin(k*PI/8))
			for k in 9:
				loop.append(p-n*cos(k*PI/8)-d*size*0.35*sin(k*PI/8))
			loop.append(q+n)
			path(loop,2,size*0.39)
			path(loop,65+glint*132,size*0.21)
			path(loop.slice(14),128+glint*100,maxf(1.4,size*0.09))
		else:
			var edge := d.orthogonal()*size*0.08
			line(p-d*size*0.39,q+d*size*0.39,3,size*0.42)
			line(p-d*size*0.33,q+d*size*0.33,57+glint*140,size*0.25)
			line(p+edge,q+edge,113,maxf(1.4,size*0.06))
		p = q

# The same broken, barbed carving recurs under successively newer hardware.
func mark(center: Vector2,r: float,v: float) -> void:
	for s in [-1,1]:
		var scale_xy := Vector2(s,1)*r
		var points := PackedVector2Array()
		for point in [Vector2(0,0.82),Vector2(0.16,0.23),Vector2(0.66,-0.19),Vector2(0.51,-0.55),Vector2(0.42,-0.29),Vector2(0,0.02)]:
			points.append(center+point*scale_xy)
		path(points,4,r*0.13)
		path(points,v,r*0.052)
		line(center+Vector2(0.34,-0.2)*scale_xy,center+Vector2(0.26,-0.69)*scale_xy,v,r*0.04)
		arc(center,r*0.87,0.07 if s==1 else PI*0.64,PI*0.36 if s==1 else PI-0.07,v*0.67,r*0.04)
	line(center+Vector2.UP*r*0.97,center+Vector2.UP*r*0.22,v,r*0.067)
	disc(center+Vector2.UP*r*0.22,r*0.071,v)

func rune(p: Vector2,axis: Vector2,size: float,value: float,index: int) -> void:
	var u := axis*size
	var v := u.orthogonal()*0.58
	line(p-u,p+u,value,2.4)
	match index%5:
		0: path([p-u+v,p-v,p+u+v],value,2)
		1: path([p-v,p+u*0.5+v,p+u+v],value,2)
		2:
			line(p-u*0.4-v,p-u*0.4+v,value)
			line(p+u*0.3-v,p+u*0.3+v,value)
		3: path([p-u*0.65,p+v,p+u*0.5,p-v,p-u*0.65],value)
		4: path([p-u*0.7-v,p+u*0.6-v,p+u*0.1+v],value)

func ring(c: Vector2,r: float,width: float,count: int,start: float,end: float,broken: bool) -> void:
	for i in count:
		if broken and i in [3,4,13,23]:
			continue
		var a := lerpf(start,end,(i+0.03)/count)
		var b := lerpf(start,end,(i+0.97)/count)
		var d := Vector2.from_angle((a+b)*0.5)
		var offset := c+d*rng.randf_range(-3,3)
		var inner := r-width*0.5
		var outer := r+width*0.5
		var value := rng.randf_range(30,63)
		var edge := PackedVector2Array([offset+Vector2.from_angle(a)*inner,offset+Vector2.from_angle(a)*outer,
			offset+d*(outer+1),offset+Vector2.from_angle(b)*outer,offset+Vector2.from_angle(b)*inner,offset+d*inner])
		stone(edge,value)
		path(edge.slice(0,4),value+41,3.0)
		path(edge.slice(3),10,4)
		rune(offset+d*r,d,width*0.29,value+67,i)

func draw_door() -> void:
	var crown := Vector2(0,-385)
	disc(crown,385,5)
	stone([Vector2(-397,-385),Vector2(397,-385),Vector2(397,0),Vector2(-397,0)],4)
	for s in [-1,1]:
		batch.place(gate,0,Vector2(s,1))
		# Two recessed stone leaves with a thin broken line of light at the joint.
		var leaf := PackedVector2Array([Vector2(5,0),Vector2(5,-686)])
		for j in 16:
			leaf.append(crown+Vector2.from_angle(lerpf(-PI/2+0.025,0,j/15.0))*302)
		leaf.append(Vector2(302,0))
		stone(leaf,23)
		arc(crown,292,-PI/2+0.03,0,63,5)
		line(Vector2(292,-385),Vector2(292,0),64,4)
		for i in 5:
			var x := 12+i*53
			var top := -385-sqrt(281*281-x*x)
			line(Vector2(x,top),Vector2(x,-38),6,5)
			line(Vector2(x+3,top),Vector2(x+3,-38),46)
		for i in 3:
			var y := -518+i*188
			block(36,y,237,26,17)
			for k in 4:
				bolt(Vector2(53+k*62,y+12),6)
		for j in 7:
			block(320,-62*(j+1),84,61,38+rng.randf_range(-10,8))
			rune(Vector2(359,-62*j-31),Vector2.UP,16,96,j)
		for j in 3:
			block(288+j*57,-385,17,385,42)
		block(301,-117,132,115,25)
		block(294,-129,147,28,51)
		block(298,-414,137,41,47)
		# Tapered buttresses, their feet buried in scree.
		stone([Vector2(413,-5),Vector2(422,-522),Vector2(468,-586),Vector2(504,-492),
			Vector2(511,-221),Vector2(591,-15)],16)
		path([Vector2(413,-5),Vector2(422,-522),Vector2(468,-586),Vector2(470,-122)],64,4)
		block(402,-183,126,168,21)
		split(Vector2(455,-409),Vector2(0,27),7,5)
		split(Vector2(275,-281),Vector2(-14,20),10,5)
		for i in 46:
			var q := Vector2(rng.randf_range(35,282),rng.randf_range(-451,-48))
			line(q,q+Vector2(-2,rng.randf_range(2,38)),rng.randf_range(12,45),1.3)
	batch.place(gate)
	ring(crown,363,80,23,PI,TAU,false)
	arc(crown,316,PI,TAU,86,7)
	arc(crown,414,PI,TAU,31,13)
	arc(crown,420,PI,TAU,81,3)
	block(-38,-820,76,142,26)
	mark(Vector2(0,-753),40,158)
	for i in 9:
		var y := -648+68*i
		line(Vector2(0,y),Vector2(0,y+rng.randf_range(25,66)),rng.randf_range(41,115),2.3)
	for s in [-1,1]:
		var top := Vector2(368*s,-431)
		chain(top,Vector2(465*s,-112),49,18)
		bolt(Vector2(465*s,-112),17)
		rubble(s*478,0,194,112,78)
	for j in 9:
		block(-324+j*72,-22,71,22,29)

func place_lock(stretch := 1.0) -> void:
	if batch:
		batch.place(gate,0,Vector2(stretch,1))
	else:
		hardware.draw_set_transform(gate,0,Vector2(stretch,1))

func draw_hardware() -> void:
	# Keep the fast immediate path while links are falling. Batch only once
	# when the chain settles, including when the player skips the cutaway.
	if moving_side==0:
		batch = Batch.new()
	paint_lock()
	if batch:
		resting_hardware = batch.bake()
		batch = null
		hardware.draw_mesh(resting_hardware,null)

func paint_lock() -> void:
	place_lock()
	for s in [-1,1]:
		var top := Vector2(368*s,-431)
		var foot := Vector2(-326*s,-86)
		var t := fall if s==moving_side else 1.0
		var glint := 0.0
		if s==moving_side:
			glint = 1-smoothstep(0.2,0.79,t)
		elif moving_side!=0 and not freed:
			glint = 0.45*smoothstep(0.4,0.7,fall)
		if t>0 and (upper_loose if s>0 else lower_loose):
			# Both halves start at the same link under the seal. The long
			# half swings out past its resting place, then rocks back.
			var joint := (top+foot)*0.5+Vector2.DOWN*37
			var u := minf(1,t/0.63)
			var swing := sin(PI*t)*sin(PI*t*2.6)*57
			var tail := joint.lerp(Vector2(s*247,-66),u*u)
			tail.x += s*swing
			var stub := joint.lerp(Vector2(-s*141,-24),minf(1,t*t*4))
			chain(top,tail,lerpf(9,109,u),32,glint)
			chain(foot,stub,lerpf(9,37,u),31,glint)
		else:
			chain(top,foot,37,32,glint)
		bolt(top,24)
		bolt(foot,20)
	var opening := smoothstep(0.36,1,fall) if freed else 0.0
	if opening>0:
		place_lock(opening)
		var passage := PackedVector2Array([Vector2(-104,0)])
		for j in 21:
			passage.append(Vector2(0,-564)+Vector2.from_angle(PI+j*PI/20)*104)
		passage.append(Vector2(104,0))
		stone(passage,1)
		path(passage,56,4)
		for i in 5:
			var r := 102-i*17
			arc(Vector2(0,-327),r,PI,TAU,43-i*8,3)
			for s in [-1,1]:
				line(Vector2(s*r,-327),Vector2(s*r,-26-i*13),48-i*9,3)
			line(Vector2(-r,-26-i*13),Vector2(r,-26-i*13),47-i*9)
	place_lock()
	var lock := BOSS.lerp(Vector2(-218,-88),smoothstep(0.03,0.63,fall)) if freed else BOSS
	disc(lock,91,3)
	disc(lock,79,39)
	arc(lock,78,0,TAU,121,4)
	arc(lock,63,0,TAU,5,8)
	for j in 10:
		bolt(lock+Vector2.from_angle(j*TAU/10)*70,4)
	mark(lock,53,154)

func draw_well() -> void:
	# The plank and rail repairs are younger than the masonry they hold down.
	for s in [-1,1]:
		batch.place(well,0,Vector2(s,1))
		var frame := Vector2(431,-488)
		stone([Vector2(357,0),frame,frame+Vector2(58,-14),Vector2(524,0)],14)
		path([Vector2(357,0),frame,frame+Vector2(58,-14),Vector2(524,0)],67,4)
		for i in 5:
			block(383+8*i,-67-i*91,135-5*i,24,38)
		for i in 4:
			bolt(Vector2(409+7*i,-56-i*91),7)
		line(Vector2(458,-320),Vector2(617,-20),4,38)
		line(Vector2(470,-320),Vector2(629,-20),69,3)
		block(326,-82,234,86,28)
		rubble(477,0,162,94,55)
		# Thin layers of stone disappear into the uncapped void below the lid.
		for j in 7:
			var base := Vector2(cap,91+65*j)
			var fade := 1-j/7.0
			line(base,base+Vector2(0,64),85*fade,6)
			line(base,base+Vector2(-21,64),41*fade,3)
			line(base-Vector2(28,0),base-Vector2(26,-65),39*fade,9)
		line(Vector2(cap-28,227),Vector2(cap-168,87),33,16)
		line(Vector2(cap-32,234),Vector2(cap-177,89),57,2)
	batch.place(well)
	# The old shaft lining curves away behind the bolted cover.
	for j in 13:
		var theta := PI+j*PI/13
		var end := theta+PI/13-0.009
		var outer := Vector2(305,96)
		var inner := Vector2(265,63)
		var a := Vector2.from_angle(theta)
		var b := Vector2.from_angle(end)
		var rim := PackedVector2Array([a*inner,a*outer,b*outer,b*inner])
		stone(rim,rng.randf_range(27,49))
		path(rim,67,2)
	stone([Vector2(-263,0),Vector2(-228,-30),Vector2(-135,-52),Vector2(0,-62),
		Vector2(135,-52),Vector2(228,-30),Vector2(263,0)],5)
	for j in 10:
		block(-cap+j*70,-26,69,113,rng.randf_range(24,44))
		split(Vector2(-cap+j*70+35,-22),Vector2(-2,13),4,3)
	for y in [-10,56]:
		block(-cap-13,y,cap*2+26,25,17)
		for j in 20:
			bolt(Vector2(-332+j*35,y+12),5)
	for j in 5:
		block(-295+j*136,-31,46,124,46)
		for y in [-13,69]:
			bolt(Vector2(-272+j*136,y),9)
	for s in [-1,1]:
		chain(Vector2(445*s,-449),Vector2(117*s,-16),47,26)
		bolt(Vector2(445*s,-449),24)
		chain(Vector2(409*s,-212),Vector2(272*s,-13),28,17)
		bolt(Vector2(409*s,-212),12)
		chain(Vector2(-328*s,5),Vector2(325*s,61),8,19)
		bolt(Vector2(-328*s,5),11)
		bolt(Vector2(325*s,61),11)
		bolt(Vector2(117*s,-15),13)
	chain(Vector2(-224,83),Vector2(-204,504),0,16)
	chain(Vector2(198,77),Vector2(193,244),0,17)
	disc(Vector2(0,34),51,6)
	arc(Vector2(0,34),46,0,TAU,97,5)
	mark(Vector2(0,33),36,134)

func curl(start: Vector2,handle: Vector2,center: Vector2,radius: float,angle: float,weight: float) -> void:
	# A fluted, tapering stone volute. The ridge and pits follow the tangent.
	var curve := PackedVector2Array()
	var end := center+Vector2.from_angle(angle)*radius
	var tangent := Vector2.from_angle(angle-PI*0.5)
	for j in 25:
		curve.append(start.bezier_interpolate(handle,end-tangent*radius*0.7,end,j/25.0))
	for j in 48:
		var f := j/47.0
		curve.append(center+Vector2.from_angle(angle-7.8*f)*radius*(1-0.94*f))
	for k in 3:
		for i in curve.size()-1:
			var a := curve[i]
			var b := curve[i+1]
			var n := a.direction_to(b).orthogonal()
			var w := weight*pow(1-i/73.0,1.5)+1
			if k==0:
				disc(a,w*0.6+2,3)
				line(a,b,3,w*1.2+4)
			elif k==1:
				disc(a,w*0.48,42)
				line(a,b,42,w*0.96)
			else:
				line(a+n*w*0.33,b+n*w*0.33,112,maxf(1.5,w*0.09))
				if i%2==0 and w>10:
					disc(a-n*w*0.18,w*0.135,10)
					arc(a-n*w*0.18,w*0.12,3.2,5.9,84,1.7)

func draw_altar() -> void:
	var c := Vector2(0,-391)
	disc(c,322,8)
	disc(c,241,25)
	ring(c,294,54,31,0,TAU,true)
	arc(c,255,0.27,4.15,93,4)
	arc(c,252,4.47,6.07,63,8)
	for i in 55:
		var d := Vector2.from_angle(i*TAU/55)
		line(c+d*229,c+d*(194 if i%5==0 else 218),69,3.2)
	for s in [-1,1]:
		batch.place(altar,0,Vector2(s,1))
		# Leaning stelae with inward-facing hooked crowns.
		for j in 2:
			var h := 660-j*226-(39 if s<0 else 0)
			var x := 315+j*125
			var rim := PackedVector2Array([Vector2(x-36,-38),Vector2(x+11,-h+154),Vector2(x-19,-h+48),
				Vector2(x-66,-h),Vector2(x+4,-h+23),Vector2(x+74,-h+99),Vector2(x+98,-54)])
			stone(rim,13)
			path(rim,51,4)
			line(rim[5],Vector2(x+43,-96),44,10)
			for i in (8-j*4):
				rune(Vector2(x+40-i*3,-h+131+i*46),Vector2.UP,14,81,i+j)
			split(Vector2(x+11,-h+219),Vector2(14,12),5,4)
		curl(Vector2(107,-82),Vector2(207,-260),Vector2(316,-389+s*28),87,0.12,78)
		curl(Vector2(51,-120),Vector2(246,-199),Vector2(201,-291),49,0.24,43)
		curl(Vector2(216,-98),Vector2(328,-231),Vector2(474,-295-s*32),62,0.08,53)
		curl(Vector2(119,-529),Vector2(271,-572),Vector2(198,-647),56,-0.27,43)
		split(Vector2(343,-469+s*28),Vector2(7,16),9,5)
		split(Vector2(365,-209),Vector2(8,14),5,7)
		rubble(420,0,210,104,86)
	batch.place(altar)
	# The center has been cut out. The mark belongs to the stonework, never a face.
	disc(c,155,9)
	arc(c,157,0.17,4.52,68,7)
	arc(c,157,4.85,6.04,93,4)
	mark(c,140,127)
	for j in 15:
		var angle := j*TAU/15
		var d := Vector2.from_angle(angle)
		if j%5!=2:
			rune(c+d*180,d,13,rng.randf_range(41,96),j)
	split(c+Vector2(-138,-66),Vector2(18,10),15,6)
	split(c+Vector2(-67,127),Vector2(8,-13),6,5)
	split(c+Vector2(-41,-282),Vector2(8,19),9,8)
	split(c+Vector2(165,-172),Vector2(-16,17),8,6)
	for i in 4:
		var half := 392-i*56
		block(-half,-26*(i+1),half*2,26,21+i*5)
		for j in 5:
			line(Vector2(-half+j*half*0.42,-26*(i+1)),Vector2(-half+j*half*0.42+7,-26*i),2,3)
	block(-154,-189,308,85,22)
	block(-197,-216,394,35,46)
	for i in 11:
		rune(Vector2(i*25-125,-144),Vector2.UP,14,83,i)
	stone([BOWL-Vector2(71,0),BOWL+Vector2(71,0),Vector2(47,-218),Vector2(-46,-218)],4)
	line(BOWL-Vector2(71,0),BOWL+Vector2(71,0),112,4)
	for s in [-1,1]:
		for i in 7:
			var p := Vector2(s*(94+i*15),-216 if i<6 else -105)
			var top := p+Vector2.UP*rng.randf_range(13,46)
			line(p,top,rng.randf_range(80,145),8)
			if i in [0,3,6]:
				wicks.append(altar+top)
