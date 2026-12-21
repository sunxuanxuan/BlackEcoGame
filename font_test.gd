extends SceneTree

const Voice = preload("res://inner_voice.gd")
const Sealed = preload("res://sealed.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var path: String = ProjectSettings.get_setting("gui/theme/custom_font")
	var font := load(path) as FontFile
	assert(font != null, "project UI font must load")
	var missing: Array[String] = []
	var lines := Voice.LINES.values()
	lines.append_array(preload("res://chapter_title.gd").TITLES)
	lines.append_array([Sealed.RIDE_PROMPT, Sealed.ENTER_PROMPT, Sealed.RETURN_PROMPT])
	for line in lines:
		for character in String(line):
			if character == "\n" or character == " ":
				continue
			if not font.has_char(character.unicode_at(0)):
				missing.append(character)
	if not missing.is_empty():
		push_error("Missing UI glyphs: " + "".join(missing))
		quit(1)
		return
	print("Web font coverage passed")
	quit()
