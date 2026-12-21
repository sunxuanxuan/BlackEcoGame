extends "res://machinery.gd"

# An optional listening stop. Nothing in this room unlocks or closes.
const L := 1000.0
const R := 1560.0
const FLOOR_Y := 820.0
const BELOW := Vector2(1280,1460)
const LEFT_CRACK := Vector2(625,433)
const RIGHT_CRACK := Vector2(1935,433)
const Wave = preload("res://echo_wave.gd")
const PAUSE := 1.85
const EXTRA_WAIT := 1.62
const hearths := []
const fires := []
const drafts := []
const posts := [Vector2(260,820),Vector2(752,820),Vector2(1770,820),Vector2(2480,770)]
const cables := [[Vector2(260,404),Vector2(752,390)],[Vector2(1770,390),Vector2(2480,362)]]

var entries: Array[float] = []
var last_entry := -INF
var replies: Array[Dictionary] = []
var traces: Array[Dictionary] = []
var exchanges := 0
var displaced := false

func build(world) -> void:
	world.checkpoint = Vector2(L-70,FLOOR_Y-5)
	world.floor_section([Vector2(-250,820),Vector2(400,820),Vector2(L,FLOOR_Y)])
	world.floor_section([Vector2(R,FLOOR_Y),Vector2(2160,820),Vector2(2440,770),Vector2(2950,770)])
	var roof := [Vector2(-250,50),Vector2(2950,50),Vector2(2950,345),Vector2(2510,301),
		Vector2(2230,385),Vector2(2025,375),Vector2(1973,425),RIGHT_CRACK,Vector2(1912,412),
		Vector2(1872,413),Vector2(1820,360),Vector2(1620,328),Vector2(1380,225),
		Vector2(1130,267),Vector2(970,244),Vector2(769,359),Vector2(688,416),
		Vector2(648,412),LEFT_CRACK,Vector2(587,425),Vector2(551,376),Vector2(299,390),Vector2(-250,310)]
	world.rock(roof)
	world.dress(roof.slice(2),true)
	world.rock([Vector2(-250,230),Vector2(50,295),Vector2(105,525),Vector2(60,870),Vector2(-250,870)])
	world.rock([Vector2(2700,260),Vector2(2950,260),Vector2(2950,850),Vector2(2630,850),Vector2(2720,610)])
	world.miner.collision_mask |= 4
	slab(Vector2(L-8,FLOOR_Y),Vector2(R+8,FLOOR_Y),19,4)
	rise = -74

func _ready() -> void:
	z_index = -1
	# Keep the mine bed, without the random picks and drips of the main route.
	var bed := AudioStreamPlayer.new()
	var loop: AudioStreamWAV = preload("res://audio/underground.wav").duplicate()
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length()*loop.mix_rate)
	bed.stream = loop
	bed.volume_db = -30
	add_child(bed)
	bed.play()

func clear_exchange() -> void:
	entries.clear()
	last_entry = -INF
	replies.clear()
	for trace in traces:
		if is_instance_valid(trace.voice):
			trace.voice.stop()
			trace.voice.queue_free()
	traces.clear()

func restore(_at: Vector2) -> void:
	clear_exchange()
	pulses.clear()
	exchanges = 0
	displaced = false

func listen(wave: Dictionary) -> void:
	pulses.append({"wave":wave,"start":elapsed})

func nearby() -> bool:
	return absf(miner.position.x-BELOW.x) < 685

func contact(a: Vector2,b: Vector2,_hit: Dictionary) -> bool:
	# One downward crossing per stone. Below the grate there are only vertical
	# faces, no floor to hit and no ledge that could bounce a stone back out.
	var line := FLOOR_Y+22
	if a.y < line and b.y >= line and nearby():
		var x := lerpf(a.x,b.x,(line-a.y)/(b.y-a.y))
		if x > L and x < R:
			last_entry = elapsed
			# A long barrage still postpones the reply, but loses its tail.
			if entries.size() < 3:
				entries.append(elapsed)
	return false

func prepare_reply() -> void:
	var shift := exchanges >= 2 and entries.size() == 3 and not displaced
	var at := elapsed
	for i in entries.size():
		if i > 0:
			var gap := entries[i]-entries[i-1]
			at += maxf(0.34,gap*(0.96 if i == 1 else 1.06))
		var overhead := shift and i == 2
		if overhead:
			at += EXTRA_WAIT
		replies.append({"at":at,"overhead":overhead,"beat":i})
	entries.clear()

func answer(note: Dictionary) -> void:
	var p := BELOW
	if note.overhead:
		p = LEFT_CRACK if mine.camera.position.x <= BELOW.x else RIGHT_CRACK
		displaced = true
	var pitch: float = 0.94 if note.overhead else 0.72+0.036*note.beat
	var voice: AudioStreamPlayer2D = toss.sound(KNOCK,p,-8 if note.overhead else -5,pitch)
	traces.append({"p":p,"start":elapsed,"voice":voice})
	if replies.is_empty():
		exchanges += 1

func advance(dt: float) -> void:
	super.advance(dt)
	if not nearby():
		clear_exchange()
		return
	if replies.is_empty() and not entries.is_empty():
		var wait := 2.15 if entries.size() == 1 else PAUSE
		if elapsed-last_entry >= wait:
			prepare_reply()
	if not replies.is_empty() and elapsed >= replies.front().at:
		answer(replies.pop_front())
	while not traces.is_empty() and elapsed-traces.front().start > 2.25:
		traces.pop_front()

func _draw() -> void:
	var near := 1.0-smoothstep(410,845,absf(miner.position.x-BELOW.x))
	if near > 0:
		draw_shaft(near)
	for trace in traces:
		var age: float = elapsed-trace.start
		if age > 1.0:
			continue
		if trace.p == BELOW:
			draw_return(age)
		else:
			draw_dust(trace.p,age)

func draw_shaft(near: float) -> void:
	for side in [-1,1]:
		var lip := Vector2(L if side == 1 else R,FLOOR_Y)
		var dx := Vector2(side,0)
		var post := lip+dx*15
		timber(post,post+Vector2.DOWN*203,21,near*0.2)
		timber(post+Vector2.DOWN*162,post+dx*126+Vector2.DOWN*24,15,near*0.22)
		for j in 9:
			var a := lip+Vector2.DOWN*(24+j*57)
			var b := a+Vector2.DOWN*58
			var tone := maxf(near*0.24*(1-j/9.0),segment_echo(a,b)*0.61)
			charcoal_stroke(a,b,5,tone)
			charcoal_stroke(a+dx*9,b+dx*7,2,tone*0.55)
		for h in [39,164]:
			var bolt: Vector2 = post+Vector2.DOWN*h
			draw_line(bolt-dx*15,bolt+dx*15,ink(near*0.28),9,true)
			draw_circle(bolt,3,Color.BLACK)
	# A slack, severed cable runs down one cheek, out of the firelight.
	var anchor := Vector2(R-68,FLOOR_Y+24)
	for j in 12:
		var a := anchor+Vector2(-sin(j*0.39)*12,j*29)
		var b := anchor+Vector2(-sin((j+1)*0.39)*12,(j+1)*29)
		draw_line(a,b,ink(near*0.18*(1-j/13.0)),3,true)
	for i in 20:
		var p := Vector2(L+28*i,FLOOR_Y)
		var tone := maxf(near*0.37,light(p)*0.65)
		draw_line(p,p+Vector2(28,0),Color.BLACK,8,true)
		draw_line(p,p+Vector2(25,0),ink(tone),3,true)
		draw_line(p,p+Vector2(16,22),ink(tone*0.76),3,true)
		if i%4 == 0:
			draw_line(p,p+Vector2.DOWN*22,ink(tone),5,true)
	draw_line(Vector2(L,842),Vector2(R,842),ink(near*0.25),3,true)

func draw_return(age: float) -> void:
	# Only a crest fits between the walls. This is not a survey pulse:
	# it cannot reveal terrain, hit a mechanism or start another exchange.
	for i in 2:
		var t := (age-i*Wave.SPACING)/Wave.DURATION
		if t < 0 or t >= 1:
			continue
		var r := 320+Wave.ring_radius(250,t)
		var angle := asin(272/r)
		var tone := Wave.ring_alpha(0.48 if i == 0 else 0.26,t,i)
		draw_arc(BELOW,r,-PI/2-angle,-PI/2+angle,48,ink(tone*0.74),1.9,true)
		for j in 16:
			var a := -PI/2-angle+angle*j/8.0
			var b := a+angle/8.0
			charcoal_stroke(BELOW+Vector2.from_angle(a)*r,BELOW+Vector2.from_angle(b)*r,3.4+sin(21*j),tone*0.48)

func draw_dust(p: Vector2,age: float) -> void:
	var tone := 1-smoothstep(0.04,0.59,age)
	var side := 1 if p == LEFT_CRACK else -1
	var edges := [Vector2(-64,-40),Vector2(-38,-8),Vector2(-13,-4),Vector2.ZERO,
		Vector2(23,-21),Vector2(41,-18),Vector2(63,-17),Vector2(89,-35)]
	for j in edges.size()-1:
		var a: Vector2 = p+edges[j]*Vector2(side,1)
		var b: Vector2 = p+edges[j+1]*Vector2(side,1)
		var shade := tone*(0.43-0.09*absf(j-2))
		charcoal_stroke(a,b,3+j%4,shade)
		for k in 5:
			var chip := a.lerp(b,k*0.2)+Vector2(0,-3-absf(sin(5*k+j))*14)
			charcoal_stroke(chip,chip+Vector2(4*side,-2-k*3),2+k%3,shade*0.53)
	for j in 24:
		var t := age-0.17*absf(sin(j*7.1))
		if t <= 0:
			continue
		var v := Vector2(sin(j*9.7)*80,cos(j*4.7)*45)
		var q := p+Vector2(sin(j*1.8)*37,-8)+t*v+Vector2.DOWN*335*t*t
		charcoal_stroke(q,q+Vector2.from_angle(j+5*t)*(4+j%8),2+j%3,0.52*(1-smoothstep(0.25,0.81,t)))
