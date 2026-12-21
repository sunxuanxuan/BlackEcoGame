extends RefCounted

# The well follows external knocks. Roadside encounters follow their own
# clock so neither a missed sound nor a thrown stone can change the gaze.
enum Encounter { FAR, TURN, CRASH, WELL }
enum State { HIDDEN, GATHER, CRACK, OPEN, CLOSING }

const OPEN_TIME := 0.16
const CLOSE_TIME := 0.20
const LINGER := 0.25
const GATHER_TIME := 0.30
const CRACK_OPEN := 0.22
const BLINK_CLOSE := 0.07
const BLINK_HOLD := 0.035
const BLINK_OPEN := 0.135
const BLINK_TOTAL := BLINK_CLOSE + BLINK_HOLD + BLINK_OPEN
const EYE_CENTER := 30.0
const PAPER := Color(0.88,0.87,0.83)
const THEMES = [
	preload("res://audio/watch_far.wav"), preload("res://audio/watch_turn.wav"),
	preload("res://audio/watch_crash.wav"),
	preload("res://audio/watcher_theme.wav")
]
const HOLD := [2.5, 3.5, 3.95]
# The gate is the reference study. The two wind encounters are more distant.
const INK := [0.58,0.77,1.0,1.10]
var encounter := Encounter.WELL
var tension := 0.0
var darkness := 1.0
var closing_from := 1.0
var score_left := 0.0
const LEVELS_DB := [-17.0, -14.5, -14.0, -21.0]
const THEME_FADE_IN := 1.15
const THEME_FADE_OUT := 1.40

var state: int = State.HIDDEN
var state_time := 0.0
var life := 0.0
var spot := Vector2.ZERO
var size_scale := 1.0
var seed_value := 0
var wake_source := Vector2.ZERO
var goal_look := Vector2.ZERO
var look := Vector2.ZERO
var blink_times: Array[float] = []
var blink_next := 0
var blink_age := -1.0
var blinks_seen := 0
var theme_player: AudioStreamPlayer
var theme_mix := 0.0

func attach_theme(host: Node) -> void:
	theme_player = AudioStreamPlayer.new()
	theme_player.name = "WatcherTheme"
	theme_player.volume_db = -80.0
	host.add_child(theme_player)

func is_active() -> bool:
	return state != State.HIDDEN

func is_awake() -> bool:
	return state == State.OPEN and state_time >= OPEN_TIME

func begin(at: Vector2, eye_scale: float, eye_seed: int, scene: Encounter = Encounter.WELL, source := Vector2.ZERO) -> void:
	wake_source = source
	encounter = scene
	darkness = 1.0
	# The distant call still carries over the wreck after the eyes vanish.
	score_left = 5.2 if scene == Encounter.CRASH else (0.0 if scene == Encounter.WELL else 3.0)
	tension = 0.0
	spot = at
	size_scale = eye_scale
	seed_value = eye_seed
	state = State.GATHER
	state_time = 0.0
	life = 0.0
	goal_look = Vector2.ZERO
	look = Vector2.ZERO
	blink_times.clear()
	blink_next = 0
	blink_age = -1.0
	blinks_seen = 0
	_play_theme()

# The gallery crash uses only the soundtrack. Never enter a visible eye state.
func play_crash_growl() -> void:
	encounter = Encounter.CRASH
	score_left = 5.2
	_play_theme()

func _play_theme() -> void:
	if theme_player:
		theme_mix = 0.0
		theme_player.volume_db = -80.0
		theme_player.stream = THEMES[encounter]
		theme_player.play()

func crack() -> void:
	if state == State.GATHER:
		state = State.CRACK
		state_time = 0.0

func open_for(point: Vector2) -> void:
	if state == State.GATHER or state == State.CRACK or state == State.OPEN:
		if state != State.OPEN:
			state = State.OPEN
			state_time = 0.0
			var rng := RandomNumberGenerator.new()
			rng.seed = 92821 + seed_value * 7919
			var first := rng.randf_range(1.15,1.55)
			blink_times.clear()
			if encounter == Encounter.CRASH:
				blink_times.append(1.62)
			elif encounter == Encounter.WELL:
				blink_times.append(first)
				blink_times.append(first + rng.randf_range(0.65,1.10))
			else:
				blink_times.append(first * 0.47)
			blink_next = 0
			blink_age = -1.0
			blinks_seen = 0
		aim_at(point)

func retreat(remaining: float) -> void:
	# No reappearance if the miner turns away or the torch flickers.
	darkness = minf(darkness,remaining)
	if darkness <= 0.0:
		state = State.HIDDEN
		blink_age = -1.0
	elif darkness < 1.0:
		start_closing()

func start_closing() -> void:
	if state in [State.GATHER,State.CRACK,State.OPEN]:
		closing_from = openness() * (1.0 - blink_shut())
		state = State.CLOSING
		state_time = 0.0
		blink_age = -1.0

func dismiss() -> void:
	score_left = 0.0
	tension = 0.0
	state = State.HIDDEN
	state_time = 0.0
	life = 0.0
	goal_look = Vector2.ZERO
	look = Vector2.ZERO
	blink_age = -1.0
	theme_mix = 0.0
	if theme_player:
		theme_player.stop()
		theme_player.volume_db = -80.0

func aim_at(point: Vector2) -> bool:
	var d := point - spot
	# The miner, wheel and lever are all more than 230 px above the well.
	# Leave room to look higher when the wheel starts turning.
	var vertical_range := 600.0 if encounter == Encounter.WELL else 230.0
	var want := Vector2(clampf(d.x / 360.0,-1.0,1.0),clampf(d.y / vertical_range,-1.0,1.0))
	var changed := goal_look.distance_to(want) > 0.12
	goal_look = want
	return changed

func observe(miner: Vector2) -> void:
	if encounter == Encounter.WELL or not is_active():
		return
	if state == State.GATHER and life >= 0.16:
		crack()
	if state == State.CRACK and life >= 0.40:
		open_for(wake_source if encounter == Encounter.CRASH else spot)
	if state == State.OPEN:
		var pause := 0.54 if encounter == Encounter.CRASH else 0.17
		if state_time >= OPEN_TIME + pause:
			aim_at(miner + Vector2.UP * 60.0)
		if state_time >= OPEN_TIME + HOLD[encounter]:
			start_closing()

func advance(delta: float) -> void:
	score_left = maxf(0.0,score_left - delta)
	if encounter == Encounter.CRASH:
		var elapsed := 5.2 - score_left
		tension = smoothstep(2.95,3.55,elapsed) * (1.0 - smoothstep(4.3,5.05,elapsed))
	_advance_theme(delta)
	if state == State.HIDDEN:
		return
	life += delta
	state_time += delta
	look = look.lerp(goal_look,1.0 - exp(-delta * 11.0))
	if state == State.OPEN:
		if blink_age >= 0.0:
			blink_age += delta
			if blink_age >= BLINK_TOTAL:
				blink_age = -1.0
		elif blink_next < blink_times.size() and state_time >= blink_times[blink_next]:
			blink_age = 0.0
			blink_next += 1
			blinks_seen += 1
	elif state == State.CLOSING and state_time >= CLOSE_TIME + LINGER:
		state = State.HIDDEN
		state_time = 0.0
		blink_age = -1.0
		look = Vector2.ZERO

func _advance_theme(delta: float) -> void:
	if theme_player == null:
		return
	var want := 1.0 if score_left > 0 or state in [State.GATHER,State.CRACK,State.OPEN] else 0.0
	theme_mix = move_toward(theme_mix,want,delta / (THEME_FADE_IN if want > theme_mix else THEME_FADE_OUT))
	if theme_mix > 0.0:
		if not theme_player.playing:
			theme_player.play()
		theme_player.volume_db = LEVELS_DB[encounter] + linear_to_db(theme_mix)
	elif theme_player.playing:
		theme_player.stop()
		theme_player.volume_db = -80.0

func openness() -> float:
	match state:
		State.CRACK:
			return lerpf(0.0,CRACK_OPEN,smoothstep(0.0,0.22,state_time))
		State.OPEN:
			return lerpf(CRACK_OPEN,1.0,smoothstep(0.0,OPEN_TIME,state_time))
		State.CLOSING:
			return closing_from * (1.0 - smoothstep(0.0,CLOSE_TIME,state_time))
	return 0.0

func blink_shut() -> float:
	if state != State.OPEN or blink_age < 0.0:
		return 0.0
	if blink_age < BLINK_CLOSE:
		return blink_age / BLINK_CLOSE
	if blink_age < BLINK_CLOSE + BLINK_HOLD:
		return 1.0
	return clampf(1.0 - (blink_age - BLINK_CLOSE - BLINK_HOLD) / BLINK_OPEN,0.0,1.0)

func shadow_alpha() -> float:
	match state:
		State.GATHER:
			return 0.22 * smoothstep(0.0,GATHER_TIME,state_time)
		State.CRACK,State.OPEN:
			return 0.22
		State.CLOSING:
			return 0.22 * (1.0 - smoothstep(CLOSE_TIME,CLOSE_TIME + LINGER,state_time))
	return 0.0

# Both the in-game watcher and the art study use the same dry charcoal marks.
# Generate the grain once so a blink changes the lids without moving the paper.
class Hatch:
	var x: float
	var rise: float
	var fall: float
	var width: float
	var opacity: float

	func _init(rng: RandomNumberGenerator) -> void:
		x = rng.randf_range(-19.5,21)
		var curve := maxf(0.0,1.0-pow(absf(x/21),1.6))
		rise = curve*rng.randf_range(7.3,11.3)
		fall = curve*rng.randf_range(8.8,13.7)
		width = rng.randf_range(0.35,1.65)
		opacity = rng.randf_range(0.12,0.42)

static func _grain(side: int) -> Array[Hatch]:
	var marks: Array[Hatch] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 1371 + side*213
	for i in 148:
		marks.append(Hatch.new(rng))
	return marks

static var left_grain := _grain(-1)
static var right_grain := _grain(1)

func draw(host: CanvasItem) -> void:
	if not is_active():
		return
	if state != State.OPEN:
		_draw_wisps(host)
	draw_feral(host,spot,size_scale)

func _draw_wisps(host: CanvasItem) -> void:
	var shadow := shadow_alpha() * darkness
	var sink := 0.0
	if state == State.CLOSING:
		sink = smoothstep(CLOSE_TIME - 0.02,CLOSE_TIME + LINGER,state_time)
	host.draw_set_transform(spot + Vector2.DOWN * 7.0 * sink,0.0,Vector2.ONE*size_scale)

	# Faint charcoal wisps precede the lids, always inside unlit space.
	var smoke := shadow / 0.22
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var phase := fposmod(life * 0.10 + float(i) * 0.173 + float(seed_value) * 0.137,1.0)
		var wisp_alpha := 0.15 * smoke * sin(phase * PI)
		if wisp_alpha <= 0.004:
			continue
		var foot := Vector2(side * (37.0 + 5.0 * sin(i * 2.3 + 0.7)),-17.0 + 34.0 * fposmod(i * 0.29 + 0.16,1.0) - phase * 13.0)
		var dir := Vector2(side,-0.28 + 0.42 * sin(i * 1.7 + phase * 3.0))
		host.draw_line(foot,foot + dir * (7.0 + 3.5 * sin(i * 1.1 + phase * 4.0)),
			Color(0.77,0.75,0.70,wisp_alpha),1.5,true)
	if state == State.GATHER:
		var g := smoothstep(0.0,GATHER_TIME,state_time)
		for side in [-1.0,1.0]:
			var cx: float = side * EYE_CENTER
			host.draw_line(Vector2(cx - 15.0 * g,-0.4),Vector2(cx + 15.0 * g,-0.4),
				Color(0.81,0.79,0.74,0.13 * g * darkness),1.3,true)
	host.draw_set_transform(Vector2.ZERO)

func draw_feral(host: CanvasItem, center: Vector2, zoom: float) -> void:
	var opening := openness() * darkness * (1.0-blink_shut()) * (1.0-0.18*tension)
	if opening < 0.025:
		return
	var lift := 1.3*sin(life*1.38) + 3.0*(1.0-opening)
	if encounter == Encounter.WELL:
		# A full-height slit conveys elevation through the movement of the lids.
		lift += 5.0*look.y
	for side in [-1,1]:
		var origin := Vector2(side*EYE_CENTER,lift-side*0.72) + look*Vector2(2,0.9)
		host.draw_set_transform(center+origin*zoom,-0.025,Vector2(side,1)*zoom)
		var aperture := opening * (0.93 if side == 1 else 1.0)
		_draw_eye(host,aperture,look.x*side,left_grain if side == -1 else right_grain)
	host.draw_set_transform(Vector2.ZERO)

func _stroke(host: CanvasItem,a: Vector2,b: Vector2,width: float,ink: float) -> void:
	var n := (b-a).orthogonal().normalized()*width
	host.draw_colored_polygon([a,a.lerp(b,0.34)+n*0.55,b,a.lerp(b,0.55)-n*0.45],Color(PAPER,ink))

func _draw_eye(host: CanvasItem,h: float,aim_x: float,marks: Array[Hatch]) -> void:
	# Leave the slit unpainted. Both eyes turn together in world space.
	var pupil := aim_x*7.5-1.4
	var opacity: float = INK[encounter] * darkness * smoothstep(0.0,0.34,h)
	for mark in marks:
		var x := mark.x
		var light := smoothstep(2.2,3.75,absf(x-pupil))
		if light <= 0:
			continue
		var y := -x*0.13
		_stroke(host,Vector2(x+1.9,y-h*mark.rise),Vector2(x-2,y+h*mark.fall),
			mark.width,opacity*light*mark.opacity)
	_stroke(host,Vector2(-21,4),Vector2(-9,-5.5*h),1.55,0.35*opacity)
	_stroke(host,Vector2(-13,-4*h),Vector2(24,-11*h),1.38,0.55*opacity)
	_stroke(host,Vector2(9,6*h),Vector2(22,-5),1.36,0.51*opacity)
	_stroke(host,Vector2(13,-6*h),Vector2(31,-14*h),0.87,0.41*opacity)
	_stroke(host,Vector2(19,-5*h),Vector2(27,-8*h),0.72,0.35*opacity)
