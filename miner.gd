extends CharacterBody2D

var facing := 1
# Input changes immediately. A reversible pose track passes through front view.
const TURN_TIME := 0.19
var turn_phase := 1.0
var turn := 1.0
var profile := 1
var front := 0.0

var entering := false
var door_x := 0.0

func update_turn(delta: float) -> void:
	var entering_door := entering and absf(position.x-door_x)<1.0
	turn_phase = move_toward(turn_phase,0.0 if entering_door else float(facing),2*delta/TURN_TIME)
	turn = sin(PI*0.5*turn_phase)
	profile = -1 if turn < 0 else 1
	front = 1.0-absf(turn)

const Fire = preload("res://fire.gd")
const STEP := 84.0
const STANCE := 0.42
# One reach before and after the swing supplies the ground-speed tangents.
const SWING := [
	Vector2(-23.1,0), Vector2(-35.28,0), Vector2(-43,12), Vector2(-38,23),
	Vector2(-20,26), Vector2(1,22), Vector2(21,16), Vector2(37,11),
	Vector2(42,6), Vector2(35.28,0), Vector2(23.1,0)]
var air := 0.0
var descent := 0.0
var landing := 0.0
var compression := 0.0
var lead := 1
var gait := 0.08
var slope := 0.0
var stride := 0.0
var time := 0.0
var grace := 0.0
var buffer := 0.0
var pressed := false
var pitch := 0.055
var gaze := 0.0
var twist := 0.0
var bob := 0.0
var idle_delay := 6.0
var gust_time := -1.0
var gust := 0.0
var shield := 0.0
var wind := 0.0
var lit := true
var in_daylight := false
var squall := 0.0
var torch := Vector2(59,-157)

var throwing = preload("res://throws.gd").new()
var throw_hand := Vector2.ZERO

func _ready() -> void:
	throwing.miner = self
	var collider := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 19
	capsule.height = 147
	collider.shape = capsule
	collider.position.y = -74
	add_child(collider)
	floor_snap_length = 9
	process_physics_priority = -1

var waking := -1.0
var guided := false

func _physics_process(delta: float) -> void:
	if entering:
		step_motion(delta,int(signf(door_x-position.x)),false)
		return
	var right := Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right")
	var left := Input.is_key_pressed(KEY_A) or Input.is_action_pressed("ui_left")
	var jump := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W) or Input.is_action_pressed("ui_up")
	var direction := int(right)-int(left)
	if guided and is_on_floor() and position.x >= 423 and direction > 0 and not jump:
		direction = 0
	step_motion(delta,direction,jump)

# A gust hits before the miner reacts. Hold the hand up through recovery.
func update_gust(delta: float, idle: bool) -> void:
	if not idle or not lit:
		idle_delay = 6.0
		gust_time = -1.0
	if gust_time < 0:
		gust = move_toward(gust,0,delta*6)
		shield = move_toward(shield,0,delta*7)
		if idle and lit:
			idle_delay -= delta
			if idle_delay <= 0:
				gust_time = 0
		return
	gust_time += delta
	var t := gust_time
	var rush := smoothstep(0,0.29,t)*(1-smoothstep(0.78,1.96,t))
	gust = rush*(0.89+0.07*sin(23*t)+0.04*sin(41*t))
	shield = smoothstep(0.12,0.65,t)*(1-smoothstep(1.76,2.52,t))
	if t >= 2.52:
		gust_time = -1.0
		idle_delay = randf_range(10.0,18.0)

func step_motion(delta: float, direction: int, jump: bool) -> void:
	time += delta
	wind = 0.68*sin(time*3.6)+0.23*sin(time*6.3)+0.09*sin(time*12)
	buffer = 0.12 if jump and not pressed else buffer-delta
	pressed = jump
	grace = 0.10 if is_on_floor() else grace-delta
	velocity.x = move_toward(velocity.x,direction*370,delta*2550)
	if entering:
		velocity.x = clampf((door_x-position.x)/delta,-190,190)
	velocity.y += 1850*delta
	if grace > 0 and buffer > 0:
		velocity.y = -820
		buffer = 0
		grace = 0
	var grounded := is_on_floor()
	move_and_slide()
	if grounded and not is_on_floor():
		lead = 1 if foot(gait,1).x >= 0 else -1
	# Keep the airborne pose through first contact and absorb the impact.
	if not grounded and is_on_floor() and air > 0.5:
		landing = 1.0
		gait = 0.0 if lead == 1 else 0.5
	landing = maxf(0,landing-delta/0.21)
	compression = 14*sin(PI*landing)*landing
	air = move_toward(air,0.0 if is_on_floor() else 1.0,delta*7.5)
	if not is_on_floor():
		descent = smoothstep(-700,740,velocity.y)
	# Face actual travel through braking. A half cycle covers one planted step.
	var dx := get_position_delta().x
	if throwing.active():
		throwing.advance(delta)
	elif absf(dx) > 0.01:
		var travel := int(signf(dx))
		if travel != facing:
			gait = fposmod(0.5 - gait, 1.0)
		facing = travel
	elif direction:
		facing = direction
	update_turn(delta)
	if is_on_floor():
		gait = fposmod(gait + absf(dx)/(2.0*STEP),1.0)
		slope = lerpf(slope,get_floor_normal().x * facing / maxf(0.1,-get_floor_normal().y),1-exp(-32*delta))
	else:
		slope = move_toward(slope,0,delta*5)
	update_gust(delta,not entering and not throwing.active() and is_on_floor() and direction == 0 and not jump and absf(velocity.x)<1)
	gust = maxf(gust,squall)
	var speed := clampf(absf(dx)/delta/250.0,0,1)
	stride = move_toward(stride,speed,delta*8)
	var beat := TAU*gait
	var walk := stride*(1-air)
	bob = 0.7*sin(time*2.8)*(1-stride) + compression
	bob += walk*(4.2+3.7*cos(2*beat-1.05))
	# Drive the spine from weight transfer. The head follows more slowly.
	var load := cos(2*beat-0.75)
	var ground_pitch := 0.055 + walk*(0.105+0.055*load-0.15*slope)
	var flight_pitch := 0.38-0.33*smoothstep(0,0.58,descent)+0.16*smoothstep(0.58,1,descent)
	var target_pitch := lerpf(ground_pitch,flight_pitch,air)+compression*0.032
	var effort: float = throwing.weight()
	target_pitch += effort*lerpf(-0.27,0.36,throwing.swing())
	pitch = lerpf(pitch,target_pitch+shield*0.21,1-exp(-38*delta))
	var look := walk*0.06*load+air*lerpf(-0.15,0.24,descent)+compression*0.024
	look = lerpf(look,throwing.aim.y*0.45,effort)
	gaze = lerpf(gaze,look+shield*0.34,1-exp(-20*delta))
	twist = lerpf(twist,walk*cos(beat+0.18)+air*(1-1.6*descent),1-exp(-32*delta))
	# The raised arm absorbs part of the vertical motion of the torso.
	torch = Vector2(56+stride*5+walk*4*sin(beat-0.4),
		-159+0.52*bob+sin(time*3)*1.6+cos(beat-0.45)*walk*2-6*air)
	torch += Vector2(-14,34)*shield + Vector2(-3+2*sin(time*26),sin(time*33)*2)*gust
	torch += Vector2(-10,22)*effort
	# Lift the flame above the hat as the hand crosses the body.
	torch.x *= turn*facing
	torch.y = lerpf(torch.y,-193.0+bob,(1-turn*turn))
	if entering:
		queue_redraw()
		return
	var start := position + Vector2(0,-110)
	var ray := PhysicsRayQueryParameters2D.create(start, flame_position(),1,[get_rid()])
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	if hit:
		torch = (hit.position-position+hit.normal*7)*Vector2(facing,1)
	if throwing.is_inside_tree():
		var angle := release_angle()
		throw_hand = free_shoulder()+Vector2.from_angle(angle+0.14)*26+Vector2.from_angle(angle-0.14)*24+Vector2(0,bob)
		throwing.tick(delta)
	queue_redraw()

func release_angle() -> float:
	return atan2(throwing.aim.y,absf(throwing.aim.x))

func free_shoulder() -> Vector2:
	return (Vector2(0,-85)+Vector2(0,-13).rotated(pitch*0.72)+Vector2(0,-20).rotated(pitch*1.18)
		-Vector2.RIGHT.rotated(pitch)*6-Vector2(5*twist,-2.8*twist))

func flame_position() -> Vector2:
	return position + scale*torch*Vector2(facing,1)

func limb(a: Vector2,b: Vector2,w: float) -> void:
	draw_line(a,b,Color.BLACK,w,true)
	draw_circle(a,w/2,Color.BLACK)
	draw_circle(b,w/2,Color.BLACK)

func foot(phase: float, side: int) -> Vector2:
	var pose := Vector2(STEP*(STANCE-phase*2),0)
	if phase > STANCE:
		var frame := (phase-STANCE)*8.0/(1.0-STANCE)
		var i := int(frame)+1
		pose = SWING[i].cubic_interpolate(SWING[i+1],SWING[i-1],SWING[i+2],frame-floorf(frame))
	var x := lerpf(side*12,pose.x,stride)
	var roll := shoe_roll(phase)
	var heel := maxf(0,14*sin(roll))
	var ground := Vector2(x,-6-maxf(heel,pose.y*stride)+slope*x)
	var flying := Vector2(19+10*descent,-36+29*descent) if side == lead else Vector2(-26+5*descent,-20-11*sin(PI*descent))
	return ground.lerp(flying,smoothstep(0,1,air))

func shoe_roll(phase: float) -> float:
	var toe := smoothstep(0.31,0.51,phase)*(1-smoothstep(0.51,0.76,phase))
	var heel := smoothstep(0.77,0.94,phase)*(1-smoothstep(0.94,1.08,phase))
	if phase < 0.08:
		heel = 1-smoothstep(0.94,1.08,phase+1)
	return stride*(0.85*toe-0.34*heel)

# Tapered silhouettes keep a continuous contour as the joints flex.
func taper(a: Vector2,b: Vector2,r: float,end: float) -> void:
	var n := (b-a).orthogonal().normalized()
	if n.length_squared() > 0.5:
		draw_colored_polygon([a-n*r,a+n*r,b+n*end,b-n*end],Color.BLACK)
	draw_circle(a,r,Color.BLACK,true,-1,true)
	draw_circle(b,end,Color.BLACK,true,-1,true)

func face(center: Vector2, angle: float, frontal: float) -> void:
	var along := Vector2.RIGHT.rotated(angle)
	var down := Vector2.DOWN.rotated(angle)
	var profile_width := 1-frontal
	draw_circle(center-down*2,12.6,Color.BLACK,true,-1,true)
	draw_circle(center-down*5,13.8,Color.BLACK,true,-1,true)
	var chin := center+along*6*profile_width+down*9
	taper(center,chin,11,4.8)
	var nose := center+along*profile_width*14+down*3
	draw_colored_polygon([center-down*7,nose,chin,center-along*7],Color.BLACK)
	taper(center-along*16-down*4,center+along*(17+4*profile_width)-down*3,2.2,1.5)

func _draw() -> void:
	if waking >= 0:
		draw_waking()
		return
	draw_set_transform(Vector2.ZERO,0,Vector2(profile,1))
	var beat := TAU*gait
	var walk := stride*(1-air)
	for side in [-1,1]:
		var phase := fposmod(gait+(0.5 if side == -1 else 0.0),1.0)
		var ankle := foot(phase,side)
		var hip := Vector2(0,-85+bob)
		var leg := ankle-hip
		var lift := maxf(0,-ankle.y-6+ankle.x*slope*(1-air))
		var bend := 1.5+walk*(4.0+3.2*cos(2*beat-1.9))+compression*1.3
		bend = minf(27,bend+lift*0.77)
		var knee := hip.lerp(ankle,0.5)+leg.orthogonal().normalized()*bend
		var spread: float = side*profile
		hip.x = 6*spread*front
		knee = knee.lerp(Vector2(10*spread,-45+bob),front)
		ankle = ankle.lerp(Vector2(13*spread,-6+13*side*slope*facing),front)
		taper(hip,knee,8.4,6.2)
		var calf := knee.lerp(ankle,0.33)
		taper(knee,calf,6.2,6.7)
		taper(calf,ankle,6.7,4.6)
		var angle := atan(slope)+lerpf(shoe_roll(phase),0.09 if side==lead else 0.92,air)
		var toe := ankle+Vector2(12,2).rotated(angle).lerp(Vector2(4*spread,2),front)
		taper(ankle,toe,5.7,3.8)
	draw_set_transform(Vector2(0,bob),0,Vector2(profile,1))
	# Bend from the pelvis through the rib cage, keeping the coat hem at the hips.
	var torso_pitch := pitch*absf(turn)
	var pelvis := Vector2(0,-85)
	var waist := pelvis+Vector2(0,-13).rotated(torso_pitch*0.72)
	var chest := waist+Vector2(0,-20).rotated(torso_pitch*1.18)
	var across := Vector2.RIGHT.rotated(torso_pitch)
	var collar := chest+Vector2(0,-6).rotated(torso_pitch)
	var head := chest+Vector2(absf(turn),-22).rotated(torso_pitch*0.32+gaze*0.55*absf(turn))
	taper(chest,head,7.4,5.7)
	var brim := gaze*absf(turn)
	face(head,brim,front)
	across *= 1+0.34*front
	taper(chest,waist,13.2+front*4,10.6+front*3)
	taper(waist,pelvis,10.6+front*3,12.4+front*2)
	draw_colored_polygon([collar-across*7,collar+across*8,chest+across*13,
		waist+across*10,Vector2(12,-81),Vector2(-14,-78),waist-across*11,chest-across*13],Color.BLACK)
	# Opposite shoulder travel reads as torso rotation in side view.
	var offset := Vector2(5*twist,-2.8*twist)
	var shoulder := chest+offset.lerp(Vector2(13*profile,0),front)
	var joint := free_shoulder()
	var arm := lerpf(0.56+0.04*sin(time*2.8),0.26+0.83*cos(beat-0.12),stride)
	arm = lerpf(arm,1.18-1.5*descent,air)
	var tip := torch*Vector2(profile*facing,1)-Vector2(0,bob)
	var upper_angle := PI/2+arm
	var fore_angle := upper_angle-0.39-walk*(0.29-0.19*sin(beat))
	const UPPER := 26.0
	const FORE := 24.0
	if throwing.active():
		var angle := release_angle()+0.65*smoothstep(0.23,0.34,throwing.elapsed)
		var sweep: float = throwing.swing()
		if throwing.elapsed > 0.30:
			upper_angle += TAU
			fore_angle += TAU
		upper_angle = lerpf(upper_angle,lerpf(TAU-3.25,TAU+angle+0.14,sweep),throwing.weight())
		fore_angle = lerpf(fore_angle,lerpf(TAU-2.12,TAU+angle-0.14,sweep),throwing.weight())
	elif shield > 0:
		# Roll the shoulder forward and solve the elbow with fixed bone lengths.
		joint += across*14*shield
		var target := tip+Vector2(15,3)-joint
		var d := clampf(target.length(),UPPER-FORE+0.1,UPPER+FORE-0.1)
		var bend := acos(clampf((UPPER*UPPER+d*d-FORE*FORE)/(2*UPPER*d),-1,1))
		var target_upper := target.angle()+bend
		var target_fore := (target.normalized()*d-Vector2.from_angle(target_upper)*UPPER).angle()
		upper_angle = lerp_angle(upper_angle,target_upper,shield)
		fore_angle = lerpf(fore_angle,target_fore,shield)
	var pivot := joint+Vector2.from_angle(upper_angle)*UPPER
	var wrist := pivot+Vector2.from_angle(fore_angle)*FORE
	joint = joint.lerp(Vector2(-14*profile,-118),front)
	pivot = pivot.lerp(Vector2(-25*profile,-96),front)
	wrist = wrist.lerp(Vector2(-29*profile,-73-29*throwing.weight()),front)
	taper(joint,pivot,6.7,4.9)
	taper(pivot,wrist,5.1,3.6)
	taper(wrist,wrist+Vector2.from_angle(fore_angle)*4*(1-shield)*(1-throwing.weight()),4.1,3.6)
	if throwing.active() and throwing.elapsed < 0.23:
		draw_circle(wrist,4.0,Color.WHITE)
	if shield > 0:
		var palm := wrist+Vector2(1,-6)*shield
		limb(wrist,palm,7)
		limb(palm,palm+Vector2(-3,-4)*shield,4)
	var hand := tip + Vector2(-6*absf(turn),36-9*shield)
	var reach := hand-shoulder
	var elbow := shoulder.lerp(hand,0.5)-reach.orthogonal().normalized()*clampf(39-reach.length()*0.52,7,24)
	elbow = elbow.lerp(Vector2(27*profile,-139),front)
	taper(shoulder,elbow,6.5,4.8)
	taper(elbow,hand,5.1,3.5)
	draw_circle(hand,5.6,Color.BLACK)
	limb(hand+Vector2(-2*absf(turn),10),tip+Vector2(0,6),6)
	draw_circle(tip+Vector2(0,8),7,Color.BLACK)
	if lit:
		draw_flame()
	elif not in_daylight:
		var blink := smoothstep(0.015,0.095,absf(fmod(time,3.7)-2.8))
		var eyes := head+Vector2(4*absf(turn),2).rotated(brim)
		draw_set_transform(Vector2(0,bob)+eyes*Vector2(profile,1),brim*profile,Vector2(1,blink))
		if blink > 0.05:
			for side in [-1,1]:
				draw_circle(Vector2(side*5,0),3.1,Color.WHITE)

func draw_flame() -> void:
	var flicker := 6.5*wind+1.2*sin(time*21)-stride*6*turn
	# Keep the wick alight even at the strongest point of the gust.
	var tilt := gust*(-1.15+0.22*sin(time*29))
	draw_set_transform(torch*Vector2(facing,1),tilt*turn,
		Vector2(1-0.46*gust,1-0.75*gust))
	Fire.tongue(self,Vector2(0,5),36+sin(time*14)*3,10,time*7,flicker*1.5,0.46)
	Fire.tongue(self,Vector2(0,5),29+sin(time*12)*3,7.4,time*9,flicker,1.0)
	draw_circle(Vector2(0,2),6,Color.WHITE)

# Lie on one side, brace on an elbow, kneel and straighten.
func wake_pose(t: float) -> void:
	waking = t
	time = t
	wind = sin(t*5)*0.5
	torch = Vector2(83,-24).lerp(Vector2(74,-45),smoothstep(1.4,2.8,t))
	torch += Vector2(-9,-42)*smoothstep(3.4,4.65,t)+Vector2(-9,-70)*smoothstep(4.65,5.9,t)
	queue_redraw()

func draw_waking() -> void:
	var t := waking
	var prop := smoothstep(1.5,3.1,t)
	var kneel := smoothstep(3.55,4.65,t)
	var rise := smoothstep(4.65,5.9,t)
	var hip := Vector2(0,-15-5*prop-23*kneel-42*rise)
	var angle := 1.54-0.54*prop-0.51*kneel-0.435*rise
	var chest := hip+Vector2(0,-33).rotated(angle)
	var head := chest+Vector2(1,-22).rotated(angle+0.18*sin(t*4)*(1-rise))
	for side in [-1,1]:
		var ankle := Vector2(-76,-8).lerp(Vector2(-38,-6),kneel).lerp(Vector2(side*12,-6),rise)
		var knee := Vector2(-39,-12).lerp(Vector2(2,-10),kneel).lerp(Vector2(side*6,-45),rise)
		if side == 1:
			ankle = Vector2(-64,-6).lerp(Vector2(21,-6),kneel).lerp(Vector2(12,-6),rise)
			knee = Vector2(-27,-37).lerp(Vector2(36,-40),kneel).lerp(Vector2(8,-45),rise)
		limb(hip,knee,15)
		limb(knee,ankle,11)
		limb(ankle,ankle+Vector2(11,0),10)
	limb(hip,chest,26)
	limb(chest,head,13)
	face(head,angle,0)
	var hand := torch+Vector2(-19,12).lerp(Vector2(-12,42),rise)
	limb(chest,chest.lerp(hand,0.5)+Vector2(0,9),12)
	limb(chest.lerp(hand,0.5)+Vector2(0,9),hand,10)
	limb(hand,torch,6)
	var search := torch+Vector2(-5-14*absf(sin((t-2.13)*5.65)),6)
	var palm := search.lerp(Vector2(5,-6),kneel).lerp(Vector2(-11,-71),rise)
	var elbow := chest.lerp(palm,0.5)+Vector2(-10,7)
	limb(chest,elbow,12)
	limb(elbow,palm,10)
	if t >= 3.2:
		draw_flame()
	else:
		draw_circle(torch,2,Color.WHITE)
