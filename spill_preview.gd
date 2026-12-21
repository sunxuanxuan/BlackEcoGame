extends Node

# Select a development checkpoint once, at launch.
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var start := 26590 if "--raft" in args else 23550
	if "--drain" in args:
		start = 24940
	elif "--vent" in args:
		start = 28050
	elif "--seam" in args:
		start = 30240
	start_at.call_deferred(start)

func start_at(x: float) -> void:
	var world = get_parent()
	world.checkpoint = Vector2(x,425 if x>=27700 else 725)
	world.reset()
