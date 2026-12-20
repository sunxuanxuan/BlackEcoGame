extends RefCounted

# One hinged timber span shared by the haulage ramp, the bridge and the two
# mechanisms in the collapsed mine. The collider is placed by the owning
# mechanism; this object only tracks and draws the span's motion.

var base: Vector2
var end: Vector2
var start_angle: float
var plank: StaticBody2D
var length: float
var fall := -1.0
var shake := 0.0
var sag := 0.0
# Normalized time since the free end first hit its seat. Restored decks
# start settled so loading a checkpoint never replays the impact.
var landing := 1.0
var rebound_angle: float
var settle_time: float

func _init(a: Vector2,b: Vector2,angle: float,bounce: float,duration: float):
	base = a
	end = b
	length = a.distance_to(b)
	start_angle = angle
	rebound_angle = bounce
	settle_time = duration

func down() -> bool:
	return fall>=1

func tip() -> Vector2:
	return base+Vector2.from_angle(plank.rotation+PI)*length

func motion() -> float:
	return 1.0 if fall>=0 and not down() else 1.0-smoothstep(0.35,1.0,landing)

func draw_angle(time: float) -> float:
	var angle := plank.rotation+shake*0.019*sin(43*time)
	if landing >= 1.0:
		return angle
	# Two ballistic arcs. The second lasts 40% as long and reaches 16%
	# of the height. Keep the walkable plank seated throughout.
	var t := landing*1.4
	var height := rebound_angle
	if t >= 1.0:
		t = (t-1.0)/0.4
		height *= 0.16
	return angle+height*4*t*(1-t)

func draw_tip(time: float) -> Vector2:
	return base-Vector2.from_angle(draw_angle(time))*length
