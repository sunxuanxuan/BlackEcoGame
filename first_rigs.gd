extends "res://machinery.gd"

# The collapsed mine borrows two small mechanisms from the haulage gallery.
# The layout is wider and brighter than their second-level counterparts:
# the supports sit beside the gap instead of a long way up the mechanism.

const bounds := Vector2(-285,12730)
const exit_point := Vector2(12665,1105)
const RailRoom = preload("res://rail_room.gd")
var cart := RailRoom.new(10800,false)
const Deck = preload("res://hinge_deck.gd")

const RAMP_BASE := Vector2(4820,790)
const RAMP_END := Vector2(4460,860)
const RAMP_BRACE := Vector2(4432,651)
const RAMP_TOP := Vector2(4365,316)
const BRIDGE_BASE := Vector2(9880,1195)
const BRIDGE_END := Vector2(9480,1195)
const SEAT := BRIDGE_END
const WINCH := Vector2(9280,884)
const PAWL := WINCH+Vector2(59,19)
const SHEAVE := Vector2(9560,790)

# Keep the same built-in fires and wind zones as the original first level.
const hearths := [Vector2(1780,535),Vector2(3160,672),Vector2(4200,860),
	Vector2(6480,880),Vector2(9030,1120)]
const drafts := [Vector2(2110,3160),Vector2(5010,6480)]
const fires := [false,true,false,true,false]

var cracks := 0
var ramp := Deck.new(RAMP_BASE,RAMP_END,0.34,0.022,0.30)
var bridge := Deck.new(BRIDGE_BASE,BRIDGE_END,1.14,0.029,0.38)

func build(world) -> void:
	cart.build(world,self)
	for d in [ramp,bridge]:
		d.plank = slab(d.end,d.base,26)
	# Like the haulage ramp, this one can be walked under before it falls.
	ramp.plank.get_child(0).one_way_collision = true

func _ready() -> void:
	z_index = -1
	toss.impact.connect(probe)

func restore(at: Vector2) -> void:
	signals_in_air.clear()
	pulses.clear()
	delayed.clear()
	focus = 0
	rise = 0
	cart.restore(at.x>cart.gate.x)
	cracks = 2 if at.x>ramp.base.x else 0
	for d in [ramp,bridge]:
		d.fall = 1 if at.x>d.base.x else -1
		d.shake = 0
		d.sag = 0
		d.landing = 1.0
		place(d)

func place(d: Deck) -> void:
	var u := clampf(d.fall,0,1)
	var angle := lerp_angle(d.start_angle-d.sag,(d.base-d.end).angle(),u*u)
	d.plank.rotation = angle
	d.plank.position = d.base-Vector2.from_angle(angle)*d.length
	d.plank.collision_layer = 1 if d.down() else 2

func listen(wave: Dictionary) -> void:
	pulses.append({"wave":wave,"start":elapsed})

func shade(p: Vector2) -> float:
	return maxf(patina(p),glow(p))

func probe(kind: String,p: Vector2) -> void:
	if kind=="pit":
		if ramp.fall<0 and p.x>RAMP_END.x and p.x<RAMP_BASE.x:
			after(0.18,RAMP_BRACE,WOOD,0.48,0.84)
			after(0.46,RAMP_TOP+Vector2(49,56),WOOD,0.32,0.7,5)
		elif bridge.fall<0 and p.x>SEAT.x and p.x<bridge.base.x:
			after(0.13,SEAT+Vector2(-6,-7),IRON,0.55,0.72)
			after(0.49,bridge.base+Vector2(-5,-7),WOOD,0.46,0.85)
	elif kind=="wall" and ramp.fall<0 and absf(p.x-ramp.base.x)<12:
		after(0.25,ramp.base-Vector2(9,5),IRON,0.66,0.87)

func strikes_line(a: Vector2,b: Vector2,u: Vector2,v: Vector2) -> bool:
	return Geometry2D.segment_intersects_segment(a,b,u,v)!=null or near_segment(b,u,v,7)

func contact(a: Vector2,b: Vector2,hit: Dictionary) -> bool:
	var obj = hit.get("collider")
	if obj and obj.is_in_group("shaft_bed"):
		toss.impact.emit("pit",b)
		return true
	if ramp.fall<0 and near_segment(RAMP_BRACE,a,b,59):
		cracks += 1
		ramp.shake = 0.65
		flash(RAMP_BRACE,BREAK,0.94,1.15,9*cracks)
		if cracks==1:
			ramp.sag = 0.046
			place(ramp)
		else:
			ramp.fall = 0
			toss.sound(PULLEY,ramp.base,-12,0.82)
		return true
	if bridge.fall<0:
		if near_segment(PAWL,a,b,46):
			bridge.fall = 0
			flash(PAWL,IRON,0.98,1.27,6)
			after(0.16,WINCH,PULLEY,0.92,0.8)
			after(0.32,SHEAVE,IRON)
			return true
		if near_segment(WINCH,a,b,52):
			flash(b,IRON,0.86,0.7)
			return true
		if strikes_line(a,b,WINCH,SHEAVE) or strikes_line(a,b,SHEAVE,bridge.tip()) or near_segment(SHEAVE,a,b,26):
			flash(b,IRON,0.83,1.24)
			var toward := WINCH if b.x<SHEAVE.x+18 else SHEAVE
			after(0.22,b.move_toward(toward,187),PULLEY,0.61)
			return true
	for d in [ramp,bridge]:
		if obj!=null and obj==d.plank:
			var pivot: bool = b.distance_to(d.base)<44
			flash(b+hit.normal*2,IRON if pivot else WOOD,0.9,0.93,0 if pivot else 4)
			if d.fall<0 and not pivot:
				d.shake = 0.56
				if d==ramp:
					after(0.32,RAMP_BRACE+Vector2(0,-20),WOOD,0.38,0.73,6)
				else:
					after(0.28,bridge.tip(),IRON,0.58,1.27)
					after(0.54,SHEAVE,PULLEY,0.49,0.9)
			return true
	return cart.contact(a,b,obj)

func indicated_key(pointer: Vector2) -> Vector2:
	if ramp.fall<0 and pointer.distance_to(RAMP_BRACE)<70:
		return RAMP_BRACE
	if bridge.fall<0 and pointer.distance_to(PAWL)<51:
		return PAWL
	return cart.target(pointer)

func advance(dt: float) -> void:
	super.advance(dt)
	advance_cart(cart,dt)
	for d in [ramp,bridge]:
		d.shake = maxf(0,d.shake-dt)
		d.landing = minf(1.0,d.landing+dt/d.settle_time)
		if d.fall<0 or d.down():
			continue
		var prev: float = d.fall
		d.fall = minf(1,d.fall+dt*(0.94 if d==ramp else 0.58))
		place(d)
		if int(prev*6)!=int(d.fall*6):
			flash(d.tip(),WOOD if d==ramp else PULLEY,0.47,0.8+d.fall*0.3)
		if d.down():
			d.landing = 0.0
			flash(d.end+Vector2.UP*4,IRON,1.22,0.56,19)
			flash(d.base+Vector2.UP*4,GRIT,0.65)

func _draw() -> void:
	if visible_at(RAMP_BASE) or visible_at(RAMP_BRACE):
		draw_deck(ramp)
		draw_brace()
	if visible_at(WINCH) or visible_at(BRIDGE_BASE):
		draw_deck(bridge)
		draw_hoist()
	if visible_at(cart.start) or visible_at(cart.gate):
		cart.draw()
	draw_signals()

func draw_deck(d: Deck) -> void:
	var angle := d.draw_angle(elapsed)
	var tip := d.draw_tip(elapsed)
	var motion := d.motion()
	var body := segment_echo(d.base,tip)
	var a := maxf(0.61*motion,body*0.48)
	draw_set_transform(d.base,angle)
	draw_rect(Rect2(-d.length,0,d.length,26),Color.BLACK)
	for i in 12:
		var at := fposmod(0.07+i*0.083+0.02*sin(i*2.4+d.base.x*0.01),0.92)
		var span := 0.032+0.05*absf(sin(i*1.73+d.base.x*0.02))
		var x0 := -d.length*at
		var x1 := x0-d.length*span
		var y := 6.4+(i%3)*5.4+0.8*sin(i*1.4)
		var surface := light(d.base+Vector2((x0+x1)*0.5,13).rotated(angle))
		if d == bridge:
			var grain := maxf(surface*0.30,motion*0.25)
			charcoal_stroke(Vector2(x0,y),Vector2(x1,y+1.2*sin(i*1.9)),3.4,grain)
			if i%4 == 1:
				charcoal_stroke(Vector2(x0-6,y+4),Vector2(x1-10,y+3),2.1,grain*0.68)
		else:
			draw_line(Vector2(x0,y),Vector2(x1,y+0.7*sin(i*1.9)),ink(surface*0.27),1.8,true)
	var seam_x := -d.length*0.56
	var seam_light := light(d.base+Vector2(seam_x,13).rotated(angle))
	draw_line(Vector2(seam_x,2),Vector2(seam_x,24),ink(seam_light*0.15),1.7,true)
	draw_line(Vector2(seam_x-1.7,2),Vector2(seam_x-1.7,24),Color(0,0,0,0.45),2.2,true)
	var hinge_light := light(d.base+Vector2(0,13).rotated(angle))
	iron_strap(Vector2(-13,13),Vector2(0,1),26,8,hinge_light,2)
	var tip_light := light(d.base+Vector2(-d.length+9,13).rotated(angle))
	if d == bridge:
		iron_strap(Vector2(-d.length+11,13),Vector2(0,1),26,7,tip_light,2)
	else:
		draw_line(Vector2(-d.length+3,4),Vector2(-d.length+3,22),ink(tip_light*0.21),1.9,true)
	var edge := PackedVector2Array()
	var tones := PackedColorArray()
	for i in 25:
		var u := i/24.0
		var v := d.base.lerp(tip,u)
		edge.append(Vector2(-d.length*u,0))
		tones.append(ink(maxf(a,shade(v)*0.94)))
	draw_polyline_colors(edge,tones,3.8,true)
	draw_line(Vector2(-d.length,24),Vector2(0,24),ink(a*0.67),2.5,true)
	draw_line(Vector2(-d.length,0),Vector2(-d.length,24),ink(a),3,true)
	draw_set_transform(Vector2.ZERO)
	gear(d.base,22,angle,maxf(a,shade(d.base)),motion)

func draw_brace() -> void:
	var top := RAMP_TOP
	var p := RAMP_BRACE+Vector2(0,6*sin(elapsed*41)*ramp.shake)
	var a := maxf(shade(p),segment_echo(top,p)*0.65)
	var base := RAMP_BRACE-Vector2(0,67) if cracks==2 else p+Vector2(0,15)
	draw_colored_polygon([top-Vector2(10,0),top+Vector2(10,0),base.lerp(top,0.36)+Vector2(9,0),
		base+Vector2(13,0),base-Vector2(10,0),base.lerp(top,0.29)-Vector2(13,0)],Color.BLACK)
	var lit := light(base)
	charcoal_stroke(base+Vector2(-8,-12),base+Vector2(-16,-99),4,lit*0.23)
	charcoal_stroke(base+Vector2(4,-33),base+Vector2(1,-72),2.2,lit*0.25)
	var grain_top := top+Vector2(0,14)
	for i in 4:
		var at := 0.12+i*0.21+0.025*sin(i*2.3)
		var grain_start := grain_top.lerp(base,at)
		var grain_end := grain_start+top.direction_to(base)*(42.0+26.0*absf(sin(i*1.49)))
		var lateral := 3.2*sin(i*1.7+1.1)
		var mid := grain_start.lerp(grain_end,0.5)+Vector2(lateral,0)
		wood_grain(grain_start+Vector2(lateral,0),grain_end+Vector2(lateral,0),0.9,light(mid),40+i,1,1.6)
	var band := top.lerp(base,0.69)
	iron_strap(band,top.direction_to(base).orthogonal(),32,11,light(band),1)
	draw_line(top-Vector2(8,0),base-Vector2(8,0),ink(a*0.54),2.8,true)
	draw_line(top+Vector2(8,0),base+Vector2(8,0),ink(a*0.54),2.8,true)
	if cracks==2:
		return
	var heel := ramp.tip()+Vector2(0,25)
	var anchor := p+Vector2(0,15)
	# The brace hangs the free end of the plank on a short iron sling. A pinned
	# shoe spreads the pull across the timber instead of a single plain stroke.
	iron_strap(anchor-Vector2(0,7),top.direction_to(base),34,15,a,2)
	draw_set_transform(heel,ramp.plank.rotation)
	iron_strap(Vector2(14,0),Vector2(1,0),54,15,a,3)
	draw_set_transform(Vector2.ZERO)
	chain(anchor,heel,a*0.84)
	if cracks==1:
		draw_polyline([p+Vector2(-13,-11),p+Vector2(6,-4),p+Vector2(-6,3),
			p+Vector2(13,11)],ink(a),4.8,true)

func draw_hoist() -> void:
	var moving := 0.66*bridge.motion()
	var angle := maxf(0,bridge.fall)*12
	var mast := Vector2(9280,1158)
	var frame := maxf(shade(WINCH),segment_echo(WINCH,SHEAVE)*0.65)
	timber(mast,WINCH+Vector2(0,-23),25,frame*0.62)
	timber(WINCH+Vector2(-8,0),SHEAVE+Vector2(0,0),24,frame*0.55)
	chain(WINCH,SHEAVE,moving,angle)
	chain(SHEAVE,bridge.draw_tip(elapsed),moving,angle)
	gear(SHEAVE,22,angle,maxf(moving,shade(SHEAVE)),moving)
	gear(WINCH,41,angle,maxf(moving,shade(WINCH)*0.74),moving)
	var tip := PAWL+Vector2(-19,0).rotated(-clampf(bridge.fall*6,0,1)*1.9)
	var b := maxf(moving,shade(PAWL))
	draw_line(PAWL+Vector2(24,27),tip,ink(b),9,true)
	draw_circle(PAWL,6,ink(b))
	draw_circle(PAWL,2.5,Color.BLACK)
	iron_strap(PAWL+Vector2(0,26),Vector2(1,0),34,8,light(PAWL),2)
	var s := shade(SEAT)
	draw_line(SEAT-Vector2(66,4),SEAT+Vector2(2,-4),ink(s),5,true)
	draw_line(SEAT,SEAT+Vector2(0,-33),ink(s),7,true)
	iron_strap(SEAT+Vector2(0,-16),Vector2(1,0),32,7,light(SEAT),2)
