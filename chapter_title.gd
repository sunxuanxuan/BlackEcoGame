extends Label

# Lives on the opening canvas, independent of camera motion and gate visibility.
var elapsed := 0.0
var handover := false

const TITLES := ["第一章　·　坍塌矿道", "第二章　·　废弃矿场", "第三章　·　沉没矿井", "第四章　·　封禁之地"]

func _init(chapter: int, delay := 0.0) -> void:
	elapsed = -delay
	handover = chapter == 2
	name = "ChapterTitle"
	text = TITLES[chapter-1]
	add_theme_font_size_override("font_size",33)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(480,64)
	position = Vector2(720,304)
	modulate.a = 0

func _physics_process(delta: float) -> void:
	elapsed += delta
	if handover:
		modulate.a = 0.9*smoothstep(0.05,0.68,elapsed)*(1-smoothstep(1.48,2.12,elapsed))
		if elapsed>=2.12:
			finish()
		return
	modulate.a = 0.9*smoothstep(0.45,1.45,elapsed)*(1-smoothstep(3.55,4.75,elapsed))
	if elapsed>=4.75:
		finish()

func finish() -> void:
	hide()
	set_physics_process(false)

func _draw() -> void:
	# A pair of dry strokes, tapered toward the dark.
	var ink := Color(0.72,0.72,0.72,0.66)
	for side in [-1,1]:
		var base := size*0.5+Vector2(185*side,0)
		var axis := Vector2(side,0)
		draw_colored_polygon([base,base+axis*9+Vector2.UP*1.6,
			base+axis*65,base+axis*16+Vector2.DOWN*1.1],ink)
		draw_line(base+axis*18+Vector2(0,3),base+axis*37+Vector2(0,2.6),Color(ink,0.25),1.3,true)
