extends Node2D

# The cage's front lattice is painted by an overlay above the miner, so the
# passenger reads as being inside the lift rather than in front of its mesh.
var haulage

func _process(_delta: float) -> void:
	if haulage != null:
		queue_redraw()

func _draw() -> void:
	if haulage != null:
		haulage.draw_cage_front(self)
