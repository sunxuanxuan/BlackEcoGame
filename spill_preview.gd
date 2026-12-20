extends Node

# Only the standalone preview has these shortcuts. Use the same stable
# checkpoints as the normal route, with no changes to the main scenes.
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var start := 26090 if "--raft" in args else 23550
	if "--drain" in args:
		start = 24940
	elif "--vent" in args:
		start = 27550
	start_at.call_deferred(start)

func start_at(x: float) -> void:
	var world = get_parent()
	world.checkpoint = Vector2(x,425 if x>=27200 else 725)
	world.reset()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo:
		match event.keycode:
			KEY_1: start_at(23550)
			KEY_2: start_at(24940)
			KEY_3: start_at(26090)
			KEY_4: start_at(27550)
			KEY_5: start_at(29694)
