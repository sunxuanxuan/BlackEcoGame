# Run from the project root with godot --headless --script pack_demo.gd -- /path/to/demo.pck
extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	var pack := PCKPacker.new()
	var result := pack.pck_start(args[0])
	if result != OK:
		quit(result)
		return
	var files := PackedStringArray(["project.godot",".godot/global_script_class_cache.cfg","second.tscn","depths.tscn","machinery.gd","haulage.gd","rail_room.gd","depths.gd","menu.tscn","mine.tscn","ending.tscn",
		"menu.gd","mine.gd","miner.gd","opening.gd","chapter_title.gd","pause_menu.gd","gate.gd","ending.gd",
		"workings.gd","strata.gd","throws.gd","fire.gd","cave.gd"])
	for file in DirAccess.get_files_at("res://"):
		if file.get_extension() in ["gdshader","gdshaderinc"]:
			files.append(file)
	for file in DirAccess.get_files_at("res://audio"):
		if file.ends_with(".wav.import"):
			var info := ConfigFile.new()
			if info.load("res://audio/"+file) != OK:
				quit(1)
				return
			files.append("audio/"+file)
			files.append(info.get_value("remap","path").trim_prefix("res://"))
	for file in files:
		result = pack.add_file("res://"+file,"res://"+file)
		if result != OK:
			push_error(file)
			quit(result)
			return
	quit(pack.flush())
