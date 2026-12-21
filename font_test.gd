extends SceneTree

const Voice = preload("res://inner_voice.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var path: String = ProjectSettings.get_setting("gui/theme/custom_font")
	var font := load(path) as FontFile
	assert(font != null, "project UI font must load")
	var missing: Array[String] = []
	for id in Voice.LINES:
		for character in String(Voice.LINES[id]):
			if character == "\n" or character == " ":
				continue
			if not font.has_char(character.unicode_at(0)):
				missing.append(character)
	assert(missing.is_empty(), "missing inner-voice glyphs: " + "".join(missing))
	print("Web font coverage passed")
	quit()
