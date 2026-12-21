extends RefCounted

# Woodcut shapes in lamp-local coordinates. The two walls share the same
# lantern and the younger miner turns from receiving it to lowering it.
const BLACK := 0.065
const ASH := 0.32
const CHALK := 0.91

static func fill(c: Node2D, value: float, xy: Array) -> void:
	var points := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		points.append(Vector2(xy[i], xy[i+1]))
	c.draw_colored_polygon(points, Color(value, value, value))
	# Soften the cut edge in paint space, leaving the player and fire sharp.
	points.append(points[0])
	c.draw_polyline(points, Color(0.36,0.36,0.36,0.35), 3.2, true)

static func miner(c: Node2D, lamp: Vector2, receive: bool, lowering := false) -> void:
	c.draw_set_transform(lamp, 0.19 if lowering else 0.0, Vector2(-1 if receive else 1, 1))
	# Bent back, folded collar and the trailing edge of the coat.
	fill(c, BLACK, [-341,154,-328,57,-307,7,-260,-23,-242,-56,-192,-39,-205,-5,
		-175,18,-171,101,-155,156,-200,148,-246,164,-301,149])
	fill(c, ASH, [-328,81,-307,13,-263,-15,-287,10,-300,17])
	fill(c, CHALK, [-266,-23,-250,-32,-195,1,-186,25,-215,-3])
	fill(c, ASH, [-279,-15,-249,-14,-215,14,-243,1])
	fill(c, ASH, [-302,128,-282,63,-269,49,-288,106,-262,77])
	# In profile the brim, nose and chin must all clear the lamp handle.
	fill(c, BLACK, [-267,-111,-167,-106,-166,-83,-148,-62,-161,-58,-161,-48,
		-166,-45,-162,-40,-169,-25,-201,-29,-240,-40,-260,-69])
	fill(c, CHALK, [-201,-92,-170,-92,-171,-82,-156,-65,-171,-64,-173,-55,
		-192,-50,-180,-69,-192,-77,-169,-78])
	fill(c, ASH, [-224,-81,-213,-74,-219,-58,-233,-73])
	fill(c, CHALK, [-187,-41,-167,-43,-172,-34,-181,-34])
	if not receive and not lowering:
		fill(c, BLACK, [-204,-49,-165,-42,-170,-12,-182,-17,-183,-9,-209,-23])
		fill(c, ASH, [-199,-41,-178,-23,-193,-30])
	# Ribbed hard hat with a rectangular headlamp above the visor.
	fill(c, BLACK, [-289,-104,-276,-113,-267,-139,-248,-157,-222,-165,-193,-161,
		-173,-148,-161,-123,-139,-110,-136,-99,-288,-94])
	fill(c, CHALK, [-269,-120,-256,-144,-231,-155,-245,-145,-258,-119])
	fill(c, ASH, [-223,-158,-207,-149,-196,-120,-205,-120])
	fill(c, CHALK, [-283,-103,-236,-111,-142,-106,-206,-103])
	fill(c, BLACK, [-185,-141,-159,-144,-153,-111,-180,-110])
	fill(c, CHALK, [-171,-135,-162,-136,-159,-118,-168,-118])
	# One palm supports the base. The other grips the bail from above.
	if receive:
		fill(c, BLACK, [-264,31,-230,5,-130,66,-78,53,-63,87,-150,119,-223,86,-271,53])
		fill(c, ASH, [-248,28,-221,24,-141,81,-182,63])
		fill(c, CHALK, [-201,29,-129,65,-90,55,-128,76])
		fill(c, BLACK, [-83,59,-62,47,-49,29,-42,34,-49,51,-8,54,1,60,-8,70,-48,80,-76,79])
		fill(c, CHALK, [-85,55,-74,52,-61,88,-70,90])
		fill(c, ASH, [-50,63,-14,60,-33,67])
	else:
		fill(c, BLACK, [-271,45,-264,13,-234,-2,-153,19,-65,-67,-42,-34,-129,72,-156,79,-238,65])
		fill(c, ASH, [-261,25,-233,9,-154,32,-178,39,-232,24])
		fill(c, CHALK, [-238,0,-153,17,-71,-61,-149,31])
		fill(c, ASH, [-139,57,-113,13,-73,-23])
		fill(c, CHALK, [-76,-60,-68,-67,-40,-32,-47,-24])
		fill(c, BLACK, [-69,-62,-42,-80,-4,-81,11,-68,6,-48,-18,-46,-33,-55,-51,-38])
		for i in 3:
			var x := -25 + 10*i
			fill(c, ASH, [x,-65,x+5,-68,x+6,-51])
	c.draw_set_transform(Vector2.ZERO)

static func lantern(c: Node2D, lamp: Vector2, scale_factor := 1.0) -> void:
	c.draw_set_transform(lamp,0.0,Vector2.ONE*scale_factor)
	for i in 16:
		var dir := Vector2.from_angle(i*TAU/16.0)
		var p := dir*65.0
		c.draw_colored_polygon(PackedVector2Array([p-dir.orthogonal()*3, p+dir.orthogonal()*3,
			dir*(101 if i%2==0 else 84)]),Color(0.95,0.95,0.95,0.72))
	c.draw_arc(Vector2(0,-34),30,PI,TAU,28,Color(0.06,0.06,0.06),8,true)
	fill(c, BLACK, [-46,-24,-18,-44,17,-44,46,-24,44,-16,34,-15,39,38,46,42,45,55,-46,55,-46,43,-39,38,-34,-16,-46,-17])
	fill(c, CHALK, [-36,-23,-14,-29,32,-23])
	fill(c, 0.33, [-25,-14,25,-14,29,37,-29,37])
	fill(c, 1.0, [-15,32,-18,19,-9,6,-9,17,3,-11,14,11,18,23,12,32])
	fill(c, CHALK, [-37,43,40,43,22,47,-37,48])
	c.draw_set_transform(Vector2.ZERO)

# Fixed dry-brush gaps and branching cracks, with a clear centre for the exchange.
static func wear(c: Node2D, lamp: Vector2) -> void:
	c.draw_set_transform(lamp)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(lamp.x)
	for i in 340:
		var x := rng.randf_range(-376,376)
		var y := rng.randf_range(-167,157)
		if absf(x)<155 and absf(y)<93:
			continue
		var size := rng.randf_range(1,6) * (2.5 if absf(x)>278 or y>115 else 1.0)
		var p := Vector2(x,y)
		c.draw_line(p,p+Vector2(size,-size*0.51),Color(0.59,0.59,0.59,0.64),size*0.43,true)
	for side in [-1,1]:
		c.draw_set_transform(lamp,0,Vector2(side,1))
		fill(c, 0.19, [380,103,354,80,345,51,315,29,326,13,298,-27,335,12,322,28,357,49,361,73])
		fill(c, 0.22, [348,49,365,33,359,10,369,33])
		fill(c, 0.28, [252,172,227,122,234,102,204,80,241,99,235,122,265,164])
	c.draw_set_transform(Vector2.ZERO)

# Fracture paths use lamp-relative (x, y, half-width) knots. One exposed
# plaster lip follows the jagged break, tapering to a hairline at each tip.
static func fracture(c: Node2D, lamp: Vector2, knots: Array) -> void:
	c.draw_set_transform(lamp)
	for i in range(1, knots.size()):
		var a: Vector3 = knots[i-1]
		var b: Vector3 = knots[i]
		var start := Vector2(a.x,a.y)
		var end := Vector2(b.x,b.y)
		var n := (end-start).normalized().orthogonal()
		var outer := start + n*a.z
		var tip := end + n*b.z
		# Keep tiny spalls fixed as the camera and flames move.
		var rng := RandomNumberGenerator.new()
		rng.seed = int(lamp.x + a.x*173 + a.y*311)
		for j in int(start.distance_to(end)/3.0):
			var t := rng.randf()
			var width := lerpf(a.z,b.z,t)
			var edge := start.lerp(end,t) + n * width * (-1 if j%2 else 1)
			var chip := edge + n*rng.randf_range(-0.5,0.5)*width
			var size := rng.randf_range(0.15,0.68)*width
			c.draw_line(chip,chip + Vector2(size,-size*0.6), Color(0.09,0.09,0.09,0.75),size,true)
		c.draw_line(outer,tip,Color(0.81,0.81,0.81,0.55),2.0,true)
		c.draw_colored_polygon(PackedVector2Array([outer,tip,end-n*b.z,start-n*a.z]),
			Color(0.025,0.025,0.025))
		c.draw_circle(start,a.z*0.91,Color(0.025,0.025,0.025))
		if a.z >= 5:
			c.draw_colored_polygon(PackedVector2Array([outer,outer+n*a.z*1.6+(end-start)*0.28,
				outer.lerp(tip,0.73)]),Color(0.15,0.15,0.15))
	c.draw_set_transform(Vector2.ZERO)
