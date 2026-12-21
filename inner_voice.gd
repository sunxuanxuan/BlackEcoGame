extends CanvasLayer

# Sparse, one-shot thoughts. Gameplay discoveries and presentation stay in
# their owning systems; this layer only watches for a few readable moments.
const WatcherEyes = preload("res://watcher_eyes.gd")
const RailRoom = preload("res://rail_room.gd")
const Depths = preload("res://depths.gd")

const C1_PIT_RULE := "C1_PIT_RULE"
const C1_EYE_FIRST := "C1_EYE_FIRST"
const C2_MURAL_HANDOVER := "C2_MURAL_HANDOVER"
const C2_MURAL_DESCENT := "C2_MURAL_DESCENT"
const C3_MURAL_FIRST_SIGHT := "C3_MURAL_FIRST_SIGHT"

const LINES := {
	C1_PIT_RULE: "老矿工说，听不见底，\n就别再扔第二颗。",
	C1_EYE_FIRST: "刚才……谁在看我？",
	C2_MURAL_HANDOVER: "交班先交灯。\n接班的人呢？",
	C2_MURAL_DESCENT: "那只手……在等人拉一把？",
	C3_MURAL_FIRST_SIGHT: "老矿工说的……就是这个？",
}

# The rule is recalled before the wide shaft at X4460, well clear of the
# tutorial gap and the two first-chapter eye encounters.
const RULE_SPAN := Vector2(4240,4455)
# Seeing the painting latches one thought. It does not require standing still,
# and later title or eye trailers cannot make the opportunity disappear.
const HANDOVER_SPAN := Vector2(9520,10380)
const DESCENT_SPAN := Vector2(18628,19512)
const FIRST_SIGHT_SPAN := Vector2(25448,26388)

const FADE_IN := 0.28
const FADE_OUT := 0.40
const MIN_HOLD := 3.1
const MAX_HOLD := 4.8
const HOLD_BASE := 1.65
const HOLD_PER_CHAR := 0.075

var mine
var caption := Label.new()
var seen: Dictionary[String, bool] = {}
var shown: Array[String] = []
var latched: Dictionary[String, bool] = {}
var active_id := ""
var active_time := 0.0
var active_hold := 0.0

func _ready() -> void:
	mine = get_parent()
	layer = 2
	caption.name = "InnerVoice"
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.offset_left = 180
	caption.offset_top = 806
	caption.offset_right = -180
	caption.offset_bottom = -72
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size", 30)
	caption.add_theme_color_override("font_color", Color(0.79,0.79,0.77))
	caption.modulate.a = 0.0
	add_child(caption)

func advance(delta: float) -> void:
	_advance_caption(delta)
	_latch_visual_passages()
	if not active_id.is_empty():
		return
	if mine.transitioning or mine.miner.washing or mine.miner.throwing.active():
		return
	if _first_eye_ready() and _begin(C1_EYE_FIRST):
		return
	if _rule_ready() and _begin(C1_PIT_RULE):
		return
	if _trigger_latched(C2_MURAL_HANDOVER, _handover_ready()):
		return
	if _trigger_latched(C2_MURAL_DESCENT, _descent_ready()):
		return
	if _trigger_latched(C3_MURAL_FIRST_SIGHT, _first_sight_ready()):
		return

func _advance_caption(delta: float) -> void:
	if active_id.is_empty():
		return
	active_time += delta
	var fade_out_at := active_hold
	if active_time < FADE_IN:
		caption.modulate.a = smoothstep(0.0, FADE_IN, active_time)
	elif active_time <= fade_out_at:
		caption.modulate.a = 1.0
	else:
		caption.modulate.a = 1.0 - smoothstep(fade_out_at, fade_out_at + FADE_OUT, active_time)
	if active_time >= fade_out_at + FADE_OUT:
		dismiss_current()

func _begin(id: String) -> bool:
	if seen.get(id, false):
		return false
	seen[id] = true
	shown.append(id)
	active_id = id
	active_time = 0.0
	var length: int = String(LINES[id]).replace("\n", "").length()
	active_hold = clampf(HOLD_BASE + float(length) * HOLD_PER_CHAR, MIN_HOLD, MAX_HOLD)
	caption.text = LINES[id]
	caption.modulate.a = 0.0
	return true

func _trigger_latched(id: String, ready: bool) -> bool:
	return latched.get(id, false) and ready and _begin(id)

func _latch_visual_passages() -> void:
	if mine.chapter == 2:
		if mine.hall and not latched.get(C2_MURAL_HANDOVER, false) \
				and _in_span(HANDOVER_SPAN):
			latched[C2_MURAL_HANDOVER] = true
		if mine.descent and mine.descent.revealed \
				and not latched.get(C2_MURAL_DESCENT, false) and _in_span(DESCENT_SPAN):
			latched[C2_MURAL_DESCENT] = true
	elif mine.chapter == 3:
		var machinery = mine.machinery
		if not latched.get(C3_MURAL_FIRST_SIGHT, false) \
				and machinery.progress[Depths.Device.DRAIN] >= 1.0 \
				and machinery.encounter.visible and mine.miner.lit \
				and _in_span(FIRST_SIGHT_SPAN):
			latched[C3_MURAL_FIRST_SIGHT] = true

func _in_span(span: Vector2) -> bool:
	var x: float = mine.miner.position.x
	return x >= span.x and x <= span.y

func _first_eye_ready() -> bool:
	if mine.chapter != 1:
		return false
	var eyes = mine.workings.eyes
	return eyes.encounter == WatcherEyes.Encounter.FAR and eyes.is_active() \
		and eyes.blinks_seen >= 1 and eyes.blink_age < 0.0

func _rule_ready() -> bool:
	if mine.chapter != 1:
		return false
	if mine.workings.eyes.is_active():
		return false
	var p: Vector2 = mine.miner.position
	return mine.miner.is_on_floor() and p.x >= RULE_SPAN.x and p.x <= RULE_SPAN.y

func _handover_ready() -> bool:
	if mine.chapter != 2 or mine.hall == null:
		return false
	return not mine.chapter_title.visible and not mine.machinery.eyes.is_active()

func _descent_ready() -> bool:
	if mine.chapter != 2 or mine.descent == null or not mine.descent.revealed:
		return false
	var machinery = mine.machinery
	return machinery.cart.state == RailRoom.State.BROKEN \
		and machinery.cart.clock >= 1.15

func _first_sight_ready() -> bool:
	if mine.chapter != 3 or not mine.miner.lit:
		return false
	var machinery = mine.machinery
	return machinery.progress[Depths.Device.DRAIN] >= 1.0 \
		and machinery.encounter.visible and not mine.miner.washing

func dismiss_current() -> void:
	active_id = ""
	active_time = 0.0
	active_hold = 0.0
	caption.text = ""
	caption.modulate.a = 0.0

func on_checkpoint_restored() -> void:
	# Never cut a thought short on respawn. Seen/latched state also survives,
	# so the same passage is neither repeated nor stranded behind the player.
	pass
