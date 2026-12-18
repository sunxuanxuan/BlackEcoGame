extends RefCounted

# Each tongue tapers along a wind-bent spine. Keep both edges ordered in y.
static func tongue(canvas: Node2D, base: Vector2, height: float, width: float, phase: float, drift: float, alpha: float) -> void:
	var edge := PackedVector2Array()
	var back := PackedVector2Array()
	for i in 15:
		var u := i/14.0
		var x := drift*u*u + width*u*(0.6*sin(phase-6*u)+0.22*sin(phase*1.67-11*u))
		var center := base + Vector2(x,-height*u)
		var r := width*pow(1-u,0.86)*(0.58+0.75*sin(PI*pow(u,0.64)))
		edge.append(center-Vector2(r,0))
		if i != 14:
			back.append(center+Vector2(r,0))
	back.reverse()
	edge.append_array(back)
	canvas.draw_colored_polygon(edge,Color(1,1,1,alpha))
