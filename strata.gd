extends Node2D

# Static marks are batched once, then shaded in world space as the two lights move.
var ink := ShaderMaterial.new()
var contours: Array = []
var chapter := 1
const COAL := Color("242424")
const EDGE := Color("707070")
const IRON := Color("454545")
const UMBER := Color("191919")

func _ready() -> void:
	ink.shader = preload("res://patina.gdshader")
	material = ink
	z_index = -2

func illuminate(origin: Vector2, strength: float, fire: Vector2, heat: float,
		hall_lights: Array = []) -> void:
	ink.set_shader_parameter("torch",origin)
	ink.set_shader_parameter("flame",strength)
	ink.set_shader_parameter("hearth",fire)
	ink.set_shader_parameter("coals",heat)
	var packed := PackedVector4Array()
	packed.resize(12)
	for i in mini(hall_lights.size(), 12):
		var l: Dictionary = hall_lights[i]
		var p: Vector2 = l.get("position", Vector2.ZERO)
		packed[i] = Vector4(p.x, p.y, l.get("power", 0.0), l.get("radius", 1.0))
	ink.set_shader_parameter("hall_lights", packed)

func _draw() -> void:
	if chapter == 1:
		for p in [Vector2(-223,645),Vector2(1120,615),Vector2(2030,583),Vector2(3610,620),
				Vector2(4920,790),Vector2(6210,930),Vector2(6990,1135),Vector2(7830,1470),
				Vector2(8470,1312),Vector2(9390,1184),Vector2(10075,1140),Vector2(10580,1010),Vector2(11010,1010),
				Vector2(12170,1010),Vector2(12440,1044)]:
			timber(p,210 if p.y>1300 else 480)
		# The broken haul line ends over the shaft. Lower gallery keeps the remains.
		cable(Vector2(6990,767),Vector2(7192,904),27)
		hoist(Vector2(7200,1135))
		# Splintered boards seal the blind end on the upper gallery.
		draw_set_transform(Vector2(8005,1129),-0.04)
		for i in 4:
			draw_line(Vector2(-48+i*39,10),Vector2(-29+i*37,-208-62*sin(i*1.6)),UMBER,31,true)
		draw_line(Vector2(-68,-48),Vector2(110,-161),UMBER,24,true)
		draw_line(Vector2(-59,-193),Vector2(105,-81),UMBER,18,true)
		cable(Vector2(7510,1195),Vector2(7890,1190),64)
		for p in [Vector2(328,647),Vector2(3515,620),Vector2(9260,1153)]:
			helmet(p)
		# Left-behind meals and two ruined helmets make the first shift feel
		# interrupted before the cause of the collapse is ever shown.
		damaged_helmet(Vector2(1340,585),true)
		damaged_helmet(Vector2(6860,1135),false)
		lunch_tin(Vector2(404,650),-0.12)
		lunch_tin(Vector2(3440,620),0.08)
		canteen(Vector2(1272,585),-0.16)
		work_glove(Vector2(3600,620),-0.10)
		canteen(Vector2(6924,1135),0.14)
		canteen(Vector2(9182,1135),0.20)
		cart(Vector2(1595,541),-0.21)
		cart(Vector2(4000,860),-0.19)
		cart(Vector2(6620,880),0.32)
		cart(Vector2(9960,1174),-0.27)
		for p in [Vector2(-140,650),Vector2(1090,625),Vector2(2030,583),Vector2(3010,685),
				Vector2(6990,1135),Vector2(8050,1127),Vector2(7510,1465),Vector2(8220,1455),Vector2(10485,1010),Vector2(12170,1010),Vector2(12775,1105)]:
			scree(p,21)
	else:
		for p in get_parent().machinery.posts:
			timber(p,475)
			scree(p,19)
		for pair in get_parent().machinery.cables:
			cable(pair[0],pair[1],77)
		if chapter == 2:
			helmet(Vector2(12510,800))
			helmet(Vector2(15460,730))
			hoist(get_parent().machinery.LIP - Vector2(170,0))
	# Each pile leaves a local transform behind. Rims use world coordinates.
	draw_set_transform(Vector2.ZERO)
	for line in contours:
		ridge(line[0],line[1])

func ridge(line: Array, roof: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(line[0].x+15000)
	for i in range(1,line.size()):
		var a: Vector2 = line[i-1]
		var b: Vector2 = line[i]
		var count := maxi(3,int(a.distance_to(b)/4))
		var rim := PackedVector2Array()
		for j in count+1:
			var p := a.lerp(b,float(j)/count)
			var h := 1.65+0.8*sin(p.x*0.058)+0.7*sin(p.x*0.17)+rng.randf_range(-0.75,0.75)
			h *= smoothstep(0,3,mini(j,count-j))
			rim.append(p+Vector2(0,h*(4.0 if roof else -1.0)))
		# The topmost slivers catch firelight, with gaps at each ledge end.
		if not roof:
			for j in range(5,count-4,6):
				var chip := rim[j+rng.randi_range(-2,2)]
				var span := rng.randf_range(4,13)
				var peak := chip + Vector2(span*0.32,-rng.randf_range(2,7))
				draw_colored_polygon([chip+Vector2(-span,1),peak,chip+Vector2(span,1)],Color.BLACK)
				draw_line(chip+Vector2(-span,1),peak,Color(1,0.40,0,0.64),1.6,true)
		var fill := rim.duplicate()
		var inside := Vector2(0,-4 if roof else 4)
		fill.append(b+inside)
		fill.append(a+inside)
		draw_colored_polygon(fill,Color.BLACK)
		for j in range(1,count):
			var dry := 0.44+0.34*sin(rim[j].x*0.076)+rng.randf_range(-0.2,0.2)
			draw_line(rim[j-1],rim[j],Color(0,0.39,1,dry) if roof else Color(1,0.45,0,dry),rng.randf_range(0.6,2.4),true)

func timber(p: Vector2, height: float) -> void:
	draw_set_transform(p,sin(p.x)*0.046)
	var y := -height
	draw_colored_polygon([Vector2(-18,12),Vector2(-11,-88),Vector2(-16,y-74),Vector2(16,y-60),
		Vector2(10,y+125),Vector2(14,-128),Vector2(16,12)],UMBER)
	draw_line(Vector2(-11,-93),Vector2(-10,-242),COAL,2,true)
	draw_colored_polygon([Vector2(-81,y-10),Vector2(61,y-15),Vector2(177,y-22),Vector2(166,y-6),
		Vector2(181,y-4),Vector2(174,y+7),Vector2(45,y+10),Vector2(-75,y+19)],UMBER)
	draw_line(Vector2(11,y+126),Vector2(116,y+5),UMBER,18,true)
	for i in 3:
		draw_line(Vector2(-15,y+47+i*6),Vector2(14,y+43+i*6),UMBER,4,true)

func cable(a: Vector2,b: Vector2,sag: float) -> void:
	draw_set_transform(Vector2.ZERO)
	var cord := PackedVector2Array()
	for i in 41:
		var u := i/40.0
		cord.append(a.lerp(b,u)+Vector2.DOWN*4*sag*u*(1-u))
	draw_polyline(cord,Color(0,0,0,0.74),3,true)

# Snap every shard to its own point on the slope. Skip gaps and other floors.
func contact(x: float, near_y: float) -> float:
	for contour in contours:
		if contour[1]:
			continue
		var line: Array = contour[0]
		for j in range(1,line.size()):
			var a: Vector2 = line[j-1]
			var b: Vector2 = line[j]
			if a.x <= x and x <= b.x and b.x>a.x:
				var y := lerpf(a.y,b.y,inverse_lerp(a.x,b.x,x))
				if absf(near_y-y)<55:
					return y
	return INF

func scree(p: Vector2, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.x+1000)
	for i in 13:
		var dx := rng.randf_range(-1,1)
		var r := size*(1-absf(dx)*0.82)*rng.randf_range(0.38,1.2)
		var x := p.x+dx*size*2.7
		var floor_y := contact(x,p.y)
		if not is_finite(floor_y):
			continue
		draw_set_transform(Vector2(x,floor_y+1),rng.randf_range(-0.28,0.28),Vector2(r,r*rng.randf_range(0.48,1)))
		var crest := Vector2(rng.randf_range(-0.65,0.3),-1)
		draw_colored_polygon([Vector2(-1,0.5),Vector2(-0.84,-0.52),crest,Vector2(0.68,-0.66),Vector2(1,0.5)],Color.BLACK)
		draw_colored_polygon([Vector2(-0.84,-0.52),crest,Vector2(0.68,-0.66),Vector2(-0.2,-0.69)],IRON)

func hoist(p: Vector2) -> void:
	draw_set_transform(p)
	draw_line(Vector2(-47,0),Vector2(-8,-285),UMBER,19,true)
	draw_line(Vector2(33,0),Vector2(-8,-285),UMBER,15,true)
	var hub := Vector2(-8,-179)
	draw_arc(hub,52,0,TAU,48,UMBER,9,true)
	draw_circle(hub,12,UMBER)
	for i in 4:
		var spoke := Vector2.from_angle(i*PI/4+0.3)*50
		draw_line(hub-spoke,hub+spoke,UMBER,5,true)
	draw_line(hub,hub+Vector2(24,19),Color.BLACK,6,true)
	draw_line(hub+Vector2(19,18),hub+Vector2(33,21),Color.BLACK,8,true)
	draw_line(Vector2(44,-182),Vector2(44,-79),UMBER,4,true)
	draw_arc(Vector2(44,-70),9,-PI*0.5,PI,20,UMBER,5,true)
	scree(p-Vector2(38,0),13)

func helmet(p: Vector2) -> void:
	draw_set_transform(p,0.19*sin(p.x))
	draw_circle(Vector2(0,-4),18,Color.BLACK,true,-1,true)
	draw_line(Vector2(-21,-4),Vector2(26,-5),Color.BLACK,5,true)
	draw_arc(Vector2(0,-4),17,3.45,5.3,15,IRON,1.8,true)
	draw_circle(Vector2(15,-14),5,Color.BLACK)
	draw_line(Vector2(18,-17),Vector2(19,-12),EDGE,2,true)
	scree(p-Vector2(23,0),8)

func damaged_helmet(p: Vector2, split: bool) -> void:
	draw_set_transform(p,0.19*sin(p.x)+(0.11 if split else -0.13))
	if split:
		# The back shell keeps its dent and missing rim while the lamp end lies
		# separated to the right, leaving the break itself visible.
		draw_colored_polygon([Vector2(-25,-3),Vector2(-21,-17),Vector2(-12,-26),
			Vector2(-1,-30),Vector2(7,-25),Vector2(2,-20),Vector2(8,-15),
			Vector2(1,-11),Vector2(7,-5),Vector2(-20,-2)],Color.BLACK)
		draw_line(Vector2(-25,-3),Vector2(7,-4),Color.BLACK,5,true)
		draw_colored_polygon([Vector2(18,-5),Vector2(20,-16),Vector2(26,-24),
			Vector2(35,-20),Vector2(39,-8),Vector2(29,-3)],Color.BLACK)
		draw_line(Vector2(18,-5),Vector2(30,-3),Color.BLACK,4.5,true)
		draw_polyline([Vector2(-22,-17),Vector2(-12,-27),Vector2(-1,-30),
			Vector2(7,-25)],EDGE,2.0,true)
		draw_polyline([Vector2(7,-25),Vector2(2,-20),Vector2(8,-15),
			Vector2(1,-11),Vector2(7,-6)],IRON,1.6,true)
		draw_polyline([Vector2(20,-16),Vector2(26,-24),Vector2(35,-20)],EDGE,1.9,true)
		draw_circle(Vector2(32,-16),5,Color.BLACK)
		draw_arc(Vector2(32,-16),5,3.55,5.75,10,EDGE,1.8,true)
		draw_line(Vector2(33,-20),Vector2(34,-15),IRON,1.2,true)
		draw_arc(Vector2(-13,-10),8,3.64,5.58,9,COAL,1.4,true)
	else:
		# Still one object, but the crown is crushed inward and a crack runs
		# down toward the scuffed lamp bracket.
		draw_circle(Vector2(0,-4),19,Color.BLACK,true,-1,true)
		draw_line(Vector2(-23,-4),Vector2(28,-5),Color.BLACK,5,true)
		draw_arc(Vector2(0,-4),18,3.38,4.72,10,EDGE,2.0,true)
		draw_arc(Vector2(0,-4),18,4.94,5.28,8,EDGE,2.0,true)
		draw_polyline([Vector2(-9,-28),Vector2(-4,-20),Vector2(1,-15),
			Vector2(-2,-8)],IRON,1.7,true)
		draw_arc(Vector2(-12,-9),8,3.58,5.42,9,COAL,1.5,true)
		draw_circle(Vector2(15,-14),5,Color.BLACK)
		draw_arc(Vector2(15,-14),5,3.55,5.15,9,EDGE,1.8,true)
		draw_line(Vector2(18,-17),Vector2(18,-11),IRON,1.2,true)

func lunch_tin(p: Vector2, tilt: float) -> void:
	draw_set_transform(p,tilt)
	# A dented tin with its lid flipped open and the little clasp still on.
	draw_colored_polygon([Vector2(-20,0),Vector2(-16,-19),Vector2(10,-20),
		Vector2(16,-2),Vector2(10,1),Vector2(-14,1)],Color.BLACK)
	draw_line(Vector2(-16,-19),Vector2(10,-20),IRON,1.6,true)
	draw_polyline([Vector2(-19,-3),Vector2(-13,-5),Vector2(-8,-16)],IRON,1.3,true)
	draw_arc(Vector2(-3,-21),14,3.30,5.94,16,IRON,2.1,true)
	draw_circle(Vector2(10,-9),2,EDGE)
	draw_colored_polygon([Vector2(13,-11),Vector2(26,-19),Vector2(34,-17),
		Vector2(30,-8),Vector2(17,-3)],Color.BLACK)
	draw_polyline([Vector2(13,-11),Vector2(26,-19),Vector2(34,-17)],IRON,1.5,true)
	draw_line(Vector2(16,-4),Vector2(29,-9),COAL,1.2,true)
	scree(p-Vector2(25,0),5)

func canteen(p: Vector2, tilt: float) -> void:
	draw_set_transform(p,tilt)
	# A round water flask on its side, cap and strap still attached.
	draw_colored_polygon([Vector2(-15,-22),Vector2(-10,-30),Vector2(-5,-30),
		Vector2(-3,-22)],Color.BLACK)
	draw_line(Vector2(-11,-32),Vector2(-2,-32),Color.BLACK,4,true)
	draw_circle(Vector2(0,-16),14,Color.BLACK,true,-1,true)
	draw_arc(Vector2(0,-16),13,3.36,5.24,14,IRON,1.7,true)
	draw_line(Vector2(-11,-32),Vector2(-2,-32),IRON,1.4,true)
	draw_line(Vector2(-4,-27),Vector2(-2,-21),IRON,1.3,true)
	draw_polyline([Vector2(-13,-16),Vector2(-21,-7),Vector2(-28,-2),
		Vector2(-18,-1)],UMBER,2.3,true)
	draw_circle(Vector2(8,-18),1.8,EDGE)

func work_glove(p: Vector2, tilt: float) -> void:
	draw_set_transform(p,tilt,Vector2.ONE*1.25)
	# One flattened leather glove: cuff to the left, four worn finger tips up.
	draw_colored_polygon([Vector2(-18,0),Vector2(-17,-10),Vector2(-23,-13),
		Vector2(-20,-18),Vector2(-14,-15),Vector2(-13,-21),Vector2(-9,-21),
		Vector2(-8,-15),Vector2(-5,-22),Vector2(-1,-22),Vector2(-1,-14),
		Vector2(2,-20),Vector2(6,-19),Vector2(5,-12),Vector2(10,-17),
		Vector2(14,-15),Vector2(10,-6),Vector2(6,0)],Color.BLACK)
	draw_polyline([Vector2(-14,-15),Vector2(-13,-21),Vector2(-9,-21),Vector2(-8,-15),
		Vector2(-5,-22),Vector2(-1,-22),Vector2(-1,-14),Vector2(2,-20),Vector2(6,-19),
		Vector2(5,-12),Vector2(10,-17),Vector2(14,-15)],EDGE,1.2,true)
	draw_line(Vector2(-17,-10),Vector2(-17,0),EDGE,1.5,true)
	draw_line(Vector2(-13,-14),Vector2(-11,-8),IRON,1.3,true)
	draw_line(Vector2(-8,-13),Vector2(5,-11),IRON,1.3,true)
	draw_line(Vector2(-7,-7),Vector2(3,-6),COAL,1.2,true)

func cart(p: Vector2, tilt: float) -> void:
	# A low bank supports the exposed lip even where the rail bed slopes away.
	draw_set_transform(p)
	draw_colored_polygon([Vector2(-93,36),Vector2(-72,-3),Vector2(-37,-19),Vector2(35,-17),
		Vector2(70,-6),Vector2(89,31)],Color.BLACK)
	draw_set_transform(p-Vector2(0,27),tilt)
	draw_colored_polygon([Vector2(-78,35),Vector2(-66,2),Vector2(-59,-6),Vector2(-53,-29),
		Vector2(37,-31),Vector2(54,-27),Vector2(74,30),Vector2(29,29),Vector2(19,24),Vector2(5,31)],Color.BLACK)
	draw_polyline([Vector2(-81,33),Vector2(-35,30),Vector2(2,31),Vector2(18,26),Vector2(78,32)],COAL,7,true)
	draw_line(Vector2(-62,-29),Vector2(61,-31),Color.BLACK,10,true)
	for side in [-1,1]:
		var hub := Vector2(42*side,-47)
		draw_arc(hub,19,0,TAU,32,Color.BLACK,6,true)
		draw_arc(hub,21,3.55,5.13,14,IRON,1.5,true)
		draw_circle(hub,6,Color.BLACK)
		for spoke in 3:
			var axis := Vector2.from_angle(spoke*PI/3+side*0.29)*18
			draw_line(hub-axis,hub+axis,Color.BLACK,3.5,true)
		draw_line(Vector2(46*side,-24),Vector2(58*side,26),COAL,4,true)
		draw_circle(Vector2(47*side,-20),2,IRON)
	scree(p+Vector2(65*signf(tilt),0),28)
	scree(p-Vector2(54*signf(tilt),3),26)
