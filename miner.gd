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
var enter_hold := 0.0
var enter_dir := 0

func update_turn(delta: float) -> void:
	# Keep the walking profile at the door; a front view splays the legs and
	# lifts the torch straight above the hat.
	if entering:
		if enter_dir == 0 and absf(door_x-position.x)>1.0:
			enter_dir = int(signf(door_x-position.x))
		if enter_dir != 0:
			facing = enter_dir
	else:
		enter_dir = 0
	turn_phase = move_toward(turn_phase,float(facing),2*delta/TURN_TIME)
	turn = sin(PI*0.5*turn_phase)
	profile = -1 if turn < 0 else 1
	front = 1.0-absf(turn)

const Fire = preload("res://fire.gd")
const ACCELERATION := 2550.0
const STEP := 96.0
const STANCE := 0.40
const SEGMENT := 40.5
const SETTLE_TIME := 0.14
# Tangents at toe-off and touchdown match the ground speed.
const SWING := [
	Vector2(-24,0), Vector2(-38.4,0), Vector2(-46,14), Vector2(-40,26),
	Vector2(-23,30), Vector2(-3,26), Vector2(18,20), Vector2(36,14),
	Vector2(45,8), Vector2(38.4,0), Vector2(24,0)]

# Horizontal offsets are in world orientation. Turning to throw doesn't
# mirror a boot that's bearing weight. Height is relative to the local floor.
class Boot:
	var x: float
	var lift := 0.0
	var roll := 0.0
	var planted := false

	func _init(start: float) -> void:
		x = start

var boots: Array[Boot] = [Boot.new(12),Boot.new(-12)]
var heading := 1
var support := 0
var rest_x := 12.0
var settling := 0.0
var step_lift := 0.0
var impact := 0.0
var air := 0.0
var descent := 0.0
var landing := 0.0
var compression := 0.0
var lead := 0
var gait := 0.14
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
var washing := false
var wash_clock := 0.0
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
	if washing:
		wash_step(delta)
		return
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

var wash_start := 0.0
var wash_tip := Vector2.ZERO
var wash_pitch := 0.0
var wash_ankles: Array[Vector2] = []
var wash_flame := 1.0

func get_washed() -> void:
	washing = true
	wash_clock = 0.0
	wash_start = position.x
	wash_tip = torch*Vector2(facing,1)
	wash_pitch = pitch*profile
	wash_ankles = [ankle(boots[0]),ankle(boots[1])]
	facing = 1
	torch = wash_tip
	squall = 0.0
	gust = 0.0
	shield = 0.0
	buffer = 0
	throwing.cancel()
	throwing.sound(preload("res://audio/splash.wav"),position,-8,0.91)
	wash_step_pose()

func wash_step(delta: float) -> void:
	wash_clock += delta
	throwing.tick(delta)
	time += delta
	update_turn(delta)
	# Accelerate with the front, then coast to rest on the near bank.
	var distance := maxf(0,wash_start-24690)
	var t := clampf(wash_clock/(0.73+distance*0.00085),0,1)
	var target := wash_start-distance*(1-pow(1-t,3)*(1+3*t))
	velocity.x = (target-position.x)/delta
	velocity.y += 1850.0*delta
	move_and_slide()
	wash_step_pose()
	if wash_clock>=2.83:
		washing = false
		waking = -1
		wash_clock = 0.0
		wash_flame = 1.0
		velocity = Vector2.ZERO
		pitch = 0.055
		gaze = 0
		twist = 0
		reset_feet()
		queue_redraw()

func wash_step_pose() -> void:
	var t := wash_clock
	var fall := smoothstep(0.09,0.55,t)
	var reach := smoothstep(0.0,0.17,t)
	waking = maxf(0,(t-0.47)*2.5)
	var prop := smoothstep(1.5,3.1,waking)
	var kneel := smoothstep(3.55,4.65,waking)
	var rise := smoothstep(4.65,5.9,waking)
	torch = wash_tip.lerp(Vector2(46,-163),reach).lerp(Vector2(83,-24),fall)
	torch += Vector2(-9,-21)*prop+Vector2(-9,-42)*kneel+Vector2(-9,-72)*rise
	wash_flame = 1-smoothstep(0.24,0.41,t)
	gust = 1-wash_flame
	if t>=0.41:
		lit = false
		gust = 0
	queue_redraw()

func draw_wash_spray() -> void:
	var t := wash_clock
	for i in 28:
		var age := (t-0.014*i)/0.43
		if age<=0 or age>=1:
			continue
		var p := Vector2(61*sin(i*2.4)-age*82,-14-4*age*(1-age)*(41+79*absf(sin(i*2.31))))
		draw_line(p,p+Vector2(-5,14*age-7),Color(1,1,1,0.68*sin(PI*age)),2.0,true)
	if t>0.32 and t<0.74:
		var age := (t-0.32)/0.42
		for i in 9:
			var p := torch+Vector2(age*(i*9-54),-4*age*(1-age)*(14+16*absf(sin(i))))
			draw_circle(p,1.5,Color(1,1,1,0.65*sin(PI*age)))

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
	velocity.x = move_toward(velocity.x,direction*370,delta*ACCELERATION)
	if entering:
		velocity.x = clampf((door_x-position.x)/delta,-190,190)
	velocity.y += 1850*delta
	if grace > 0 and buffer > 0:
		velocity.y = -820
		buffer = 0
		grace = 0
	var grounded := is_on_floor()
	var fall_speed := velocity.y
	move_and_slide()
	var landed := not grounded and is_on_floor() and air>0.5
	if landed:
		landing = 1.0
		impact = lerpf(8,21,smoothstep(320,1180,fall_speed))
	landing = maxf(0,landing-delta/0.21)
	compression = impact*sin(PI*landing)*landing
	air = move_toward(air,0.0 if is_on_floor() else 1.0,delta*7.5)
	if not is_on_floor():
		descent = smoothstep(-700,740,velocity.y)
	var dx := get_position_delta().x
	if throwing.active():
		throwing.advance(delta)
	elif absf(dx)>0.01:
		facing = int(signf(dx))
	elif direction:
		facing = direction
	update_turn(delta)
	if not grounded or not is_on_floor():
		var travel := int(signf(dx)) if absf(dx)>0.01 else heading
		if grounded or travel!=heading:
			heading = travel
			lead = leading_boot()
	update_feet(delta,dx,landed,direction!=int(signf(dx)))
	if entering:
		hold_door_stride(delta)
	update_gust(delta,not entering and not throwing.active() and is_on_floor() and direction == 0 and not jump and absf(velocity.x)<1)
	gust = maxf(gust,squall)
	var beat := TAU*gait
	var walk := stride*(1-air)
	bob = 0.7*sin(time*2.8)*(1-stride) + compression
	bob += walk*(5.0+4.7*cos(2*beat-0.41)+4*absf(slope))
	# Lower the pelvis just enough to reach both ankles on a change of grade.
	for boot in boots:
		var end := ankle(boot)
		var reach := sqrt(maxf(1,4*SEGMENT*SEGMENT-end.x*end.x-16))
		bob = maxf(bob,85+end.y-reach)
	# Drive the spine from weight transfer. The head follows more slowly.
	var load := cos(2*beat-0.75)
	var ground_pitch := 0.055 + walk*(0.143+0.042*load-0.135*slope*heading)
	var flight_pitch := 0.40-0.35*smoothstep(0,0.58,descent)+0.16*smoothstep(0.58,1,descent)
	var target_pitch := lerpf(ground_pitch,flight_pitch,air)+compression*0.032
	var effort: float = throwing.weight()
	target_pitch += effort*lerpf(-0.27,0.36,throwing.swing())
	pitch = lerpf(pitch,target_pitch+shield*0.21,1-exp(-38*delta))
	var look := walk*0.035*load+air*lerpf(-0.15,0.24,descent)+compression*0.024
	look = lerpf(look,throwing.aim.y*0.45,effort)
	gaze = lerpf(gaze,look+shield*0.34,1-exp(-15*delta))
	twist = lerpf(twist,walk*1.12*cos(beat+0.18)+air*(1-1.6*descent),1-exp(-32*delta))
	# The raised arm absorbs part of the vertical motion of the torso.
	torch = Vector2(56+stride*5+walk*3.5*sin(beat-0.62),
		-159+0.42*bob+sin(time*3)*1.6+cos(beat-0.45)*walk*2-6*air)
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

func reset_feet() -> void:
	boots = [Boot.new(12),Boot.new(-12)]
	heading = 1
	gait = 0.14
	stride = 0
	air = 0
	landing = 0
	compression = 0
	slope = 0
	settling = 0
	bob = 0
	lead = 0
	descent = 0

func step_length() -> float:
	# Short steps on steep ground keep the downhill boot within reach.
	return STEP/(1.0+0.44*slope*slope)

func stride_pose(phase: float) -> Vector2:
	var pose := Vector2(STEP*(STANCE-phase*2),0)
	if phase > STANCE:
		var frame := (phase-STANCE)*8.0/(1.0-STANCE)
		var i := int(frame)+1
		pose = SWING[i].cubic_interpolate(SWING[i+1],SWING[i-1],SWING[i+2],frame-floorf(frame))
	pose.x = pose.x*step_length()/STEP-22*slope*heading
	# The higher boot has already gained height from the ground line.
	pose.y *= 1.0-0.28*absf(slope)-0.38*smoothstep(4,32,-slope*heading*pose.x)
	return Vector2(pose.x*heading,pose.y*stride)

func leading_boot() -> int:
	return 0 if boots[0].x*heading>=boots[1].x*heading else 1

func begin_step() -> void:
	# Start the cycle on the foot already closest to the next contact.
	var first := leading_boot()
	var reach: float = (boots[first].x+22*slope)*heading
	gait = first*0.5+clampf((STANCE-reach/step_length())*0.5,0,0.26)
	for i in 2:
		boots[i].planted = i==first and boots[i].lift<3

func settle_feet(dt: float,dx: float) -> void:
	# The free boot finishes one short step. Leave the weight-bearing foot
	# in place until the new support has reached the floor.
	if settling==0:
		var stop := velocity.x*absf(velocity.x)/(2*ACCELERATION)
		var a := absf(boots[0].x-stop)+boots[0].lift*2
		var b := absf(boots[1].x-stop)+boots[1].lift*2
		support = 0 if a<=b else 1
		rest_x = -12.0 if boots[support].x>stop else 12.0
		step_lift = boots[1-support].lift
		settling = SETTLE_TIME
	var anchor: Boot = boots[support]
	var free: Boot = boots[1-support]
	anchor.x -= dx
	free.x = lerpf(free.x-dx,rest_x,minf(dt/settling,1))
	settling = maxf(0,settling-dt)
	var left := settling/SETTLE_TIME
	free.lift = step_lift*left+minf(8,absf(rest_x-free.x))*sin(PI*left)
	anchor.lift = move_toward(anchor.lift,0,dt*250)
	for boot in boots:
		boot.roll = move_toward(boot.roll,0,dt*8)
		boot.planted = boot.lift<0.1
	if settling==0 and (absf(anchor.x+rest_x)>5 or anchor.lift>0):
		support = 1-support
		step_lift = anchor.lift
		rest_x = -rest_x
		settling = SETTLE_TIME

func update_feet(dt: float,dx: float,landed: bool,braking: bool) -> void:
	var speed := absf(dx)/dt
	var previous := stride
	stride = move_toward(stride,clampf(speed/250,0,1),dt*8)
	if is_on_floor():
		slope = lerpf(slope,get_floor_normal().x/maxf(0.1,-get_floor_normal().y),1-exp(-32*dt))
		if speed<1 and previous==0 and settling==0 and not landed and boots[0].lift==0 and boots[1].lift==0:
			return
		# A climb can slow horizontal displacement without braking.
		if speed<1 or (braking and speed<250 and not landed):
			settle_feet(dt,dx)
			return
		if speed>1 and (signf(dx)!=heading or settling>0 or previous==0):
			heading = int(signf(dx))
			begin_step()
		settling = 0
		if landed:
			gait = 0 if lead==0 else 0.5
			boots[lead].planted = true
		gait = fposmod(gait+absf(dx)/(2*step_length()),1.0)
	else:
		slope = move_toward(slope,0,dt*5)
		settling = 0
	for i in 2:
		var boot: Boot = boots[i]
		var phase := fposmod(gait+i*0.5,1.0)
		if not is_on_floor():
			boot.planted = false
			if velocity.y>0 and air<=0.5:
				continue
			var forward := i==lead
			var reach := lerpf(15,36,descent) if forward else lerpf(-34,-22,descent)
			var tuck := 32*(1-descent) if forward else 13+14*sin(PI*descent)
			boot.x = move_toward(boot.x,reach*heading,dt*460)
			boot.lift = move_toward(boot.lift,tuck,dt*270)
			boot.roll = move_toward(boot.roll,0.02 if forward else 0.94,dt*8)
			continue
		var pose := stride_pose(phase)
		var contact := phase<=STANCE
		if contact and boot.planted:
			boot.x -= dx
		else:
			boot.x = move_toward(boot.x,pose.x,dt*1150)
		boot.planted = contact
		var roll := shoe_roll(phase)
		if facing!=heading:
			roll = -minf(0,roll)
		boot.roll = move_toward(boot.roll,roll,dt*12)
		var lift := maxf(14*sin(boot.roll),pose.y)
		boot.lift = move_toward(boot.lift,lift,dt*340)

func hold_door_stride(delta: float) -> void:
	# Finish on one planted front boot and one lifted trailing boot instead of
	# letting the feet settle into a symmetric idle stance. The walking lean
	# and forward torch carry then fade with the miner into the doorway.
	if absf(position.x-door_x)>1.0:
		enter_hold = 0.0
		return
	enter_hold = move_toward(enter_hold,1.0,delta/0.16)
	gait = lerpf(gait,0.0,enter_hold)
	stride = lerpf(stride,1.0,enter_hold)
	for i in 2:
		var phase := 0.0 if i==0 else 0.5
		var pose := stride_pose(phase)
		boots[i].x = lerpf(boots[i].x,pose.x,enter_hold)
		boots[i].lift = lerpf(boots[i].lift,pose.y,enter_hold)
		boots[i].roll = lerpf(boots[i].roll,shoe_roll(phase),enter_hold)
		boots[i].planted = i==0

func ankle(boot: Boot) -> Vector2:
	return Vector2(boot.x,-6+boot.x*slope-boot.lift)

func knee_position(hip: Vector2,end: Vector2) -> Vector2:
	# Equal thigh and shin lengths. Fold toward the viewing direction,
	# passing through a narrow front view when the miner turns.
	var leg := end-hip
	var bend := sqrt(maxf(4,SEGMENT*SEGMENT-leg.length_squared()*0.25))
	return hip.lerp(end,0.5)+leg.orthogonal().normalized()*bend*turn

func shoe_roll(phase: float) -> float:
	var toe := smoothstep(0.30,0.49,phase)*(1-smoothstep(0.49,0.74,phase))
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

# A thin, broken graze of light just inside the silhouette. It is drawn over
# the black shapes after they exist, so it reads as the flame catching a form
# rather than as a permanent outline around the miner.
func rim_tone(alpha: float) -> Color:
	return Color(0.92,0.92,0.92,clampf(alpha,0.0,0.86))

func rim_falloff(point: Vector2,flame: Vector2) -> float:
	return 1.0-smoothstep(45.0,135.0,point.distance_to(flame))

func rim_arc(center: Vector2,radius: float,flame: Vector2,span: float,strength: float,energy: float,width: float) -> void:
	var angle := center.angle_to_point(flame)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 9:
		var u := i/8.0
		var bend := sin(PI*u)
		points.append(center+Vector2.from_angle(angle+lerpf(-span,span,u))*radius)
		colors.append(rim_tone(strength*energy*pow(bend,0.72)*rim_falloff(center,flame)))
	draw_polyline_colors(points,colors,width,true)

func rim_limb(a: Vector2,b: Vector2,r0: float,r1: float,flame: Vector2,strength: float,energy: float) -> void:
	if a.distance_squared_to(b)<1.0:
		return
	var normal := (b-a).orthogonal().normalized()
	if normal.dot(flame-(a+b)*0.5)<0:
		normal = -normal
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 5:
		var u := i/4.0
		var p: Vector2 = a.lerp(b,u)+normal*lerp(r0,r1,u)*0.70
		points.append(p)
		colors.append(rim_tone(strength*energy*rim_falloff(p,flame)*sin(PI*u)))
	# Slightly wider than one output pixel at the default window, so the lit
	# face reads as a continuous graze instead of a dotted hairline.
	draw_polyline_colors(points,colors,clampf(1.62+(r0+r1)*0.035,1.85,2.12),true)

func _draw() -> void:
	if waking >= 0:
		draw_waking()
		return
	var rim_energy := wash_flame*(1.0-0.42*gust)*(0.93+0.045*sin(time*21)+0.035*wind) if lit else 0.0
	var beat := TAU*gait
	var walk := stride*(1-air)
	for i in 2:
		var boot: Boot = boots[i]
		var heel := ankle(boot)
		var hip := Vector2((6 if i==0 else -6)*front,-85+bob)
		var knee := knee_position(hip,heel)
		taper(hip,knee,8.4,6.2)
		var calf := knee.lerp(heel,0.33)
		taper(knee,calf,6.2,6.7)
		taper(calf,heel,6.7,4.6)
		var angle := atan(slope)+boot.roll*turn
		var toe := heel+Vector2(14*turn,2).rotated(angle)
		taper(heel,toe,5.7,3.8)
	draw_set_transform(Vector2(0,bob),0,Vector2(profile,1))
	# Bend from the pelvis through the rib cage, keeping the coat hem at the hips.
	var torso_pitch := pitch*absf(turn)
	var pelvis := Vector2(0,-85)
	var waist := pelvis+Vector2(0,-13).rotated(torso_pitch*0.72)
	var chest := waist+Vector2(0,-20).rotated(torso_pitch*1.18)
	var across := Vector2.RIGHT.rotated(torso_pitch)
	var collar := chest+Vector2(0,-6).rotated(torso_pitch)
	var head := chest+Vector2(absf(turn)*(1+walk*2),-22-0.23*bob*walk).rotated(torso_pitch*0.32+gaze*0.55*absf(turn))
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
	var arm := lerpf(0.56+0.04*sin(time*2.8),0.31+0.90*cos(beat-0.19),stride)
	arm = lerpf(arm,1.18-1.5*descent,air)
	var tip := torch*Vector2(profile*facing,1)-Vector2(0,bob)
	if rim_energy > 0.01:
		# The flame-facing upper edge of the coat and the helmet shell catch the
		# first light. The lower body stays black and is carried by its silhouette.
		var side := 1.0 if across.dot(tip-chest)>=0 else -1.0
		var coat := PackedVector2Array([
			collar+across*side*6.2,
			chest+across*side*11.8,
			chest.lerp(waist,0.46)+across*side*11.4,
			waist+across*side*8.8])
		var pressure := [0.08,0.76,0.54,0.08]
		var glints := PackedColorArray()
		for i in coat.size():
			glints.append(rim_tone(0.42*rim_energy*rim_falloff(coat[i],tip)*pressure[i]))
		draw_polyline_colors(coat,glints,1.90,true)
		var helmet := head-Vector2.DOWN.rotated(brim)*5.0
		rim_arc(helmet,12.85,tip,0.74,0.66,rim_energy,1.90)
	var upper_angle := PI/2+arm
	var fore_angle := upper_angle-0.39-walk*(0.34-0.18*sin(beat))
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
	if rim_energy > 0.01:
		# The free arm only picks up light when its own swing carries it near
		# the torch; otherwise it stays part of the quiet silhouette.
		rim_limb(joint,pivot,6.7,4.9,tip,0.25,rim_energy)
		rim_limb(pivot,wrist,5.1,3.6,tip,0.28,rim_energy)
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
	if rim_energy > 0.01:
		rim_limb(shoulder,elbow,6.5,4.8,tip,0.48,rim_energy)
		rim_limb(elbow,hand,5.1,3.5,tip,0.52,rim_energy)
		rim_arc(hand,4.35,tip,0.80,0.46,rim_energy,1.70)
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
		Vector2(1-0.46*gust,1-0.75*gust)*wash_flame)
	Fire.tongue(self,Vector2(0,5),36+sin(time*14)*3,10,time*7,flicker*1.5,0.46)
	Fire.tongue(self,Vector2(0,5),29+sin(time*12)*3,7.4,time*9,flicker,1.0)
	draw_circle(Vector2(0,2),6,Color.WHITE)
	# Sparse cinders bend with the existing flame, including gusts and turns.
	for i in 4:
		var age := fposmod(time*(0.77+0.11*i)+i*0.37,1.0)
		var drift := flicker*age+sin(age*6.0+i*4.2)*7.0
		var ember := Vector2(drift,-15-age*(45+7*i))
		var strength := 0.64*sin(PI*age)*(1.0-gust)
		draw_line(ember,ember+Vector2(0.6*sin(time*6+i),2.8),Color(1,1,1,strength),1.9,true)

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
	var fall := smoothstep(0.09,0.55,wash_clock) if washing else 1.0
	if washing:
		var brace := sin(PI*clampf(wash_clock/0.32,0,1))
		hip = Vector2(0,-85+bob+11*brace).lerp(hip,fall)
		angle = lerpf(wash_pitch-0.24*brace,angle,fall)
	var chest := hip+Vector2(0,-33).rotated(angle)
	var head := chest+Vector2(1,-22).rotated(angle+0.18*sin(t*4)*(1-rise))
	for side in [-1,1]:
		var ankle := Vector2(-76,-8).lerp(Vector2(-38,-6),kneel).lerp(Vector2(side*12,-6),rise)
		var knee := Vector2(-39,-12).lerp(Vector2(2,-10),kneel).lerp(Vector2(side*6,-45),rise)
		if side == 1:
			ankle = Vector2(-64,-6).lerp(Vector2(21,-6),kneel).lerp(Vector2(12,-6),rise)
			knee = Vector2(-27,-37).lerp(Vector2(36,-40),kneel).lerp(Vector2(8,-45),rise)
		if washing and fall<1:
			var foot := wash_ankles[0 if side==1 else 1]
			ankle = foot.lerp(ankle,fall)
			knee = knee_position(hip,ankle).lerp(knee,fall)
		limb(hip,knee,15)
		limb(knee,ankle,11)
		limb(ankle,ankle+Vector2(11,0),10)
	limb(hip,chest,26)
	limb(chest,head,13)
	face(head,angle,0)
	var hand := torch+Vector2(-19,12).lerp(Vector2(-12,42),rise)
	if washing:
		hand = (torch+Vector2(-12,42)).lerp(hand,fall)
	limb(chest,chest.lerp(hand,0.5)+Vector2(0,9),12)
	limb(chest.lerp(hand,0.5)+Vector2(0,9),hand,10)
	limb(hand,torch,6)
	var search := torch+Vector2(-5-14*absf(sin((t-2.13)*5.65)),6)
	var palm := search.lerp(Vector2(5,-6),kneel).lerp(Vector2(-11,-71),rise)
	if washing:
		palm = Vector2(-17,-73).lerp(Vector2(12,-6),smoothstep(0.08,0.52,wash_clock))
		palm = palm.lerp(Vector2(5,-6),kneel).lerp(Vector2(-11,-71),rise)
	var elbow := chest.lerp(palm,0.5)+Vector2(-10,7)
	limb(chest,elbow,12)
	limb(elbow,palm,10)
	if washing:
		draw_wash_spray()
	if (washing or t >= 3.2) and lit:
		draw_flame()
	else:
		draw_circle(torch,2,Color.WHITE)
